import Darwin
import Foundation
import OracleCore
@_spi(Fuzzing) import WasmKit

// The runner: a process of its own that has nothing but a pipe. It gets a program and the bytes of one call, runs it in a fresh instance and gives bytes back.
// Two walls stand around the program: WasmKit (it imports nothing, so it can only calculate), and around that macOS's own sandbox "pure-computation": no file, no
// network, no other program.

struct Ask: Codable { var limits: PluginLimits; var look = false; var peek: String? }
struct Said: Codable { var kind: PluginStop.Kind?; var why = "", trace: [String] = []; var cost = PluginCost(); /** of this process in all, in milliseconds */ var cpu = 0 }

/// numbered frames on a pipe: how many bytes, then the bytes
enum Pipes {
  static func write(_ f: Int32, _ d: Data) -> Bool { withUnsafeBytes(of: UInt32(d.count).littleEndian) { all(f, $0) } && d.withUnsafeBytes { all(f, $0) } }
  private static func all(_ f: Int32, _ b: UnsafeRawBufferPointer) -> Bool {
    var at = 0
    while at < b.count { let n = Darwin.write(f, b.baseAddress! + at, b.count - at); if n < 0, errno == EINTR { continue }; if n <= 0 { return false }; at += n }
    return true
  }
  static func read(_ f: Int32, most: Int = 16 << 20) -> Data? {
    guard let h = exactly(f, 4) else { return nil }
    let n = h.reduce((0, 0)) { ($0.0 | Int($1) << $0.1, $0.1 + 8) }.0
    return n <= most ? exactly(f, n) : nil
  }
  private static func exactly(_ f: Int32, _ n: Int) -> Data? {
    var d = Data(count: n), at = 0
    while at < n { let k = d.withUnsafeMutableBytes { Darwin.read(f, $0.baseAddress! + at, n - at) }; if k < 0, errno == EINTR { continue }; if k <= 0 { return nil }; at += k }
    return d
  }
}

/// how a runner ends when it cannot say why
enum End { static let memory: Int32 = 7, time: Int32 = 8, wall: Int32 = 9 }

@_silgen_name("sandbox_init") private func sandbox(_ profile: UnsafePointer<CChar>, _ flags: UInt64, _ error: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32

public enum PluginRunner {
  /// the word this program is started with, to be a runner and no app
  public static let word = "plugin-runner"
  /// Call it before anything else. When the program was started as a runner, it is one, and never comes back
  public static func takeOver() { if CommandLine.arguments.dropFirst().first == word { main() } }

  /// all that this process may use, also while WasmKit reads a program: no steps are counted there, and its limit does not see that memory
  static let mostMemory = 256 << 20
  private static let engine = Engine(configuration: EngineConfiguration(fuelMetering: true, epochInterruption: true))
  private static func main() -> Never {
    var e: UnsafeMutablePointer<CChar>?
    // never without the second wall
    guard sandbox("pure-computation", 1, &e) == 0 else { exit(End.wall) }
    while let h = Pipes.read(0), let ask = try? JSONDecoder().decode(Ask.self, from: h), let wasm = Pipes.read(0), let input = Pipes.read(0) {
      var said = Said(), out = Data()
      let clock = Clock(ask.limits, engine.epochTicker), t = Clock.now
      if let p = ask.peek { out = Data(reach(p).utf8) } else { (said, out) = run(ask, [UInt8](wasm), [UInt8](input), clock) }
      clock.end()
      (said.cost.ms, said.cpu) = (Double(Clock.now - t) / 1e6, Int(Clock.cpu / 1_000_000))
      guard let d = try? JSONEncoder().encode(said), Pipes.write(1, d), Pipes.write(1, out) else { break }
    }
    exit(0)
  }
  private static func run(_ a: Ask, _ wasm: [UInt8], _ input: [UInt8], _ clock: Clock) -> (Said, Data) {
    var s = Said()
    let l = a.limits, store = Store(engine: engine), cap = Cap(l.memory)
    store.resourceLimiter = cap; store.fuel = Fuel(remaining: l.steps); store.setEpochDeadline(ticksBeyondCurrent: 1)
    func cost() { s.cost.steps = l.steps - (store.fuel?.remaining ?? 0); s.cost.memory = cap.used }
    func no(_ k: PluginStop.Kind, _ w: String, _ trace: [String] = []) -> (Said, Data) { (s.kind, s.why, s.trace) = (k, w, trace); cost(); return (s, Data()) }
    do {
      // (what it knows by itself is enough: one memory of 32 bits, in one thread)
      let m = try parseWasm(bytes: wasm)
      if !m.imports.isEmpty { return no(.imports, "it asks for " + m.imports.prefix(4).map { name("\($0.module).\($0.name)") }.joined(separator: ", ") + ". A plugin imports nothing: it can only calculate") }
      // (a start function runs in here: the limits hold for it already)
      let i = try m.instantiate(store: store)
      guard let mem = i.exports[memory: "memory"], let alloc = i.exports[function: "alloc"], alloc.type == FunctionType(parameters: [.i32], results: [.i32]),
        let call = i.exports[function: "call"], call.type == FunctionType(parameters: [.i32, .i32], results: [.i64]) else { return no(.exports, "it has to export memory, alloc(i32) -> i32 and call(i32, i32) -> i64") }
      if a.look { cost(); return (s, Data()) }
      let p = try alloc([.i32(UInt32(input.count))])[0].i32
      // (WasmKit looks at every place a plugin names, and says no when it lies outside)
      do { try mem.withUnsafeMutableBufferPointer(offset: UInt(p), count: input.count) { $0.copyBytes(from: input) } } catch { return no(.answer, "alloc gave a place outside its memory") }
      let r = try call([.i32(p), .i32(UInt32(input.count))])[0].i64, at = UInt(r >> 32), n = Int(r & 0xffff_ffff), out: Data
      guard n <= l.answer else { return no(.answer, "its answer is \(n) bytes, more than \(l.answer >> 10) KB") }
      do { out = try mem.withUnsafeMutableBufferPointer(offset: at, count: n) { Data($0) } } catch { return no(.answer, "its answer lies outside its memory") }
      cost()
      return (s, out)
    } catch {
      let all = "\(error)".split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }, w = all.first ?? "?"
      if cap.refused { return no(.memory, "more than \(l.memory >> 20) MB of memory") }
      if let k = clock.why { return no(k, k == .time ? "more than \(l.time / 1000) s of work, in few and slow steps" : "the Mac was too busy") }
      if store.fuel?.remaining == 0 || w.contains("fuel") { return no(.steps, "more than \(l.steps / 1_000_000) million steps") }
      // (the first lines: which function it was in. The numbers beside them are places in this process)
      return no(.trap, w, all.dropFirst().prefix(5).map { l in let p = l.replacing(#/\(0x[0-9a-f]+\) /#, with: "").split(separator: ": ", maxSplits: 1); return p.count == 2 ? "\(name(String(p[0]))): \(name(String(p[1])))" : name(l) })
    }
  }
  /// A name of a function as compilers make them. Whoever makes the program chooses it, and an agent reads it: a sentence is none
  private static func name(_ s: String) -> String { String(String.UnicodeScalarView(s.unicodeScalars.filter { $0.isASCII && ($0.properties.isAlphabetic || $0.properties.numericType != nil || "_/.$~<>#:,-".unicodeScalars.contains($0)) }.prefix(60))) }
  /// for the check: what this process itself can still reach
  private static func reach(_ path: String) -> String {
    let f = open(path, O_RDONLY), file = f < 0 ? String(cString: strerror(errno)) : "open"
    var n = sockaddr_in()
    (n.sin_family, n.sin_port, n.sin_addr.s_addr) = (sa_family_t(AF_INET), UInt16(9).bigEndian, inet_addr("127.0.0.1"))
    let s = socket(AF_INET, SOCK_STREAM, 0), c = s < 0 ? -1 : withUnsafePointer(to: &n) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(s, $0, 16) } }, net = c < 0 ? String(cString: strerror(errno)) : "connected"
    var pid: pid_t = 0
    let r = posix_spawn(&pid, "/bin/echo", nil, nil, [nil], nil)
    // (what is open beside the two pipes and /dev/null, and what this look has opened itself)
    let more = (3..<256).filter { $0 != s && $0 != f && fcntl($0, F_GETFD) != -1 }.count
    return "file: \(file); network: \(net); program: \(r == 0 ? "started" : String(cString: strerror(r))); files it inherited: \(more); environment: \(ProcessInfo.processInfo.environment.count)"
  }
}

private final class Cap: ResourceLimiter, @unchecked Sendable {
  let most: Int
  private(set) var refused = false, used = 0
  init(_ m: Int) { most = m }
  func limitMemoryGrowth(to d: Int) throws -> Bool { if d > most { refused = true; return false }; used = d; return true }
  func limitTableGrowth(to d: Int) throws -> Bool { d <= 10_000 }
}

/// Looks every ten milliseconds, while a call runs, how much of a processor and of the memory it has taken. Steps alone do not stop everything: some are a thousand times as
/// slow as others, and none is counted while a program is read
private final class Clock: @unchecked Sendable {
  static var now: UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }
  static var cpu: UInt64 { clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) }
  private let lock = NSLock(), timer = DispatchSource.makeTimerSource(queue: .global(qos: .userInteractive))
  private var reason: PluginStop.Kind?
  /// nil: it was in time
  var why: PluginStop.Kind? { lock.withLock { reason } }
  init(_ l: PluginLimits, _ tick: EpochTicker) {
    let began = Self.now, used = Self.cpu
    timer.schedule(deadline: .now(), repeating: .milliseconds(10), leeway: .milliseconds(1))
    timer.setEventHandler { [self] in
      if Self.memory > PluginRunner.mostMemory { _exit(End.memory) }
      let cpu = Int((Self.cpu - used) / 1_000_000)
      guard cpu >= l.time || Int((Self.now - began) / 1_000_000) >= l.clock else { return }
      lock.withLock { if reason == nil { reason = cpu >= l.time ? .time : .busy } }
      tick.increment()
      // (WasmKit does not look at the clock while it reads a program)
      if cpu >= l.time + 500 { _exit(End.time) }
    }
    timer.resume()
  }
  func end() { timer.cancel() }
  /// as the system counts it for this process
  private static var memory: Int {
    var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let r = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
    return r == KERN_SUCCESS ? Int(i.phys_footprint) : 0
  }
}
