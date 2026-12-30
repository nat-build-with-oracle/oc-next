import Darwin
import Foundation
import OracleCore

/// The other end of the pipe: one runner for one plugin, started when it is needed, ended a minute after the last call. A plugin that is slow or breaks its runner holds up
/// nobody else. One call at a time; it waits, so never on the main thread of an app
final class Bench: @unchecked Sendable {
  private struct Line { var pid: pid_t = 0, to: Int32 = -1, from: Int32 = -1, before = 0 }
  private let lock = NSLock()
  private var line = Line(), calls = 0, isBusy = false, isStopped = false, isOver = false
  /// the process at this moment, 0: none
  var process: pid_t { lock.withLock { line.pid } }
  deinit { if line.pid > 0 { kill(line.pid, SIGKILL); _ = Self.reap(line) } }

  func run(_ ask: Ask, _ wasm: Data = Data(), _ input: Data = Data()) throws -> (Said, Data) {
    let n = lock.withLock { calls += 1; isBusy = true; isStopped = isOver; return calls }
    defer { lock.withLock { isBusy = false } }
    guard !lock.withLock({ isOver }) else { throw PluginStop(.busy, "it was switched off") }
    // (one that ended while nobody called it is no mistake of this call)
    if let old = lock.withLock({ () -> Line? in var s: Int32 = 0; guard line.pid > 0, waitpid(line.pid, &s, WNOHANG) == line.pid else { return nil }; let l = line; line = Line(); return l }) { close(old.to); close(old.from) }
    if process == 0 { try start() }
    let me = lock.withLock { line }, late = Flag()
    // the last stop, from outside: for whatever the runner itself does not notice
    let end = DispatchWorkItem { [self] in late.isUp = true; lock.withLock { if line.pid == me.pid { _ = kill(me.pid, SIGKILL) } } }
    DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + .milliseconds(ask.limits.clock + 1000), execute: end)
    defer { end.cancel() }
    if let h = try? JSONEncoder().encode(ask), Pipes.write(me.to, h), Pipes.write(me.to, wasm), Pipes.write(me.to, input), let d = Pipes.read(me.from), let said = try? JSONDecoder().decode(Said.self, from: d), let out = Pipes.read(me.from) {
      lock.withLock { line.before = said.cpu }
      DispatchQueue.global().asyncAfter(deadline: .now() + 60) { [weak self] in self?.rest(n) }
      return (said, out)
    }
    let gone = lock.withLock { let l = line; line = Line(); return l }, (status, cpu) = Self.reap(gone), worked = cpu - gone.before >= ask.limits.time, how = status & 0x7F, code = status >> 8 & 0xFF
    if lock.withLock({ isStopped }) { throw PluginStop(.busy, "it was switched off") }
    if how == 0, code == End.memory { throw PluginStop(.memory, "more than \(PluginRunner.mostMemory >> 20) MB, while its program was read or run") }
    if how == 0, code == End.wall { throw PluginStop(.runner, "macOS did not put up the wall around the runner, and without it nothing runs") }
    if (how == 0 && code == End.time) || (late.isUp && worked) { throw PluginStop(.time, "more than \(ask.limits.time / 1000) s of work, in few and slow steps") }
    if late.isUp { throw PluginStop(.busy, "the Mac was too busy") }
    throw PluginStop(.runner, how == 0 ? "the runner ended (\(code))" : "the runner ended (signal \(how))")
  }
  /// nobody has called for a minute
  private func rest(_ n: Int) {
    let old = lock.withLock { () -> Line? in guard calls == n, !isBusy, line.pid > 0 else { return nil }; let l = line; line = Line(); return l }
    if let old { _ = Self.reap(old) }
  }
  /// Ends a call that runs, from any thread: it is given up, and whoever waits for it hears so. None begins after it
  func end() { lock.withLock { (isStopped, isOver) = (true, true); if line.pid > 0 { kill(line.pid, SIGKILL) } } }
  private func start() throws {
    var a: [Int32] = [0, 0], b: [Int32] = [0, 0]
    guard pipe(&a) == 0, pipe(&b) == 0 else { throw PluginStop(.busy, "no pipe: \(String(cString: strerror(errno)))") }
    for f in a + b { _ = fcntl(f, F_SETFD, FD_CLOEXEC) }
    // (a runner that has just ended must not end the app that writes to it)
    _ = fcntl(a[1], F_SETNOSIGPIPE, 1)
    var files: posix_spawn_file_actions_t?, how: posix_spawnattr_t?
    posix_spawn_file_actions_init(&files); posix_spawnattr_init(&how)
    defer { posix_spawn_file_actions_destroy(&files); posix_spawnattr_destroy(&how) }
    posix_spawn_file_actions_adddup2(&files, a[0], 0); posix_spawn_file_actions_adddup2(&files, b[1], 1)
    posix_spawn_file_actions_addopen(&files, 2, "/dev/null", O_WRONLY, 0)
    // nothing that is open here, no signal that is ignored here, and an empty environment
    var all = sigset_t()
    sigfillset(&all); posix_spawnattr_setsigdefault(&how, &all)
    posix_spawnattr_setflags(&how, Int16(POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF))
    let path = Bundle.main.executablePath ?? CommandLine.arguments[0]
    var args: [UnsafeMutablePointer<CChar>?] = [strdup(path), strdup(PluginRunner.word), nil], none: [UnsafeMutablePointer<CChar>?] = [nil], p: pid_t = 0
    defer { args.forEach { free($0) } }
    let r = posix_spawn(&p, path, &files, &how, &args, &none)
    close(a[0]); close(b[1])
    guard r == 0 else { close(a[1]); close(b[0]); throw PluginStop(.busy, "the runner did not start: \(String(cString: strerror(r)))") }
    lock.withLock { line = Line(pid: p, to: a[1], from: b[0]) }
  }
  /// Waits until it is gone: without its pipe it ends by itself. How it ended, and how much of a processor it had in all, in milliseconds
  private static func reap(_ l: Line) -> (Int32, Int) {
    var status: Int32 = 0, u = rusage(), waited = 0
    close(l.to)
    // (an end that did not come within a second is made)
    while wait4(l.pid, &status, WNOHANG, &u) == 0 { waited += 1; if waited == 200 { kill(l.pid, SIGKILL) }; usleep(5000) }
    close(l.from)
    return (status, (Int(u.ru_utime.tv_sec) + Int(u.ru_stime.tv_sec)) * 1000 + (Int(u.ru_utime.tv_usec) + Int(u.ru_stime.tv_usec)) / 1000)
  }
}
private final class Flag: @unchecked Sendable { private let lock = NSLock(); private var up = false; var isUp: Bool { get { lock.withLock { up } } set { lock.withLock { up = newValue } } } }
