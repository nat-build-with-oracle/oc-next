import Foundation
import os

/// runs a script in an account and gives back what it printed. The real one is a process; a demo and a test have their own
public protocol Shell: Sendable {
  /// feed: what the last command of the script reads from its standard input, a file on its way
  func run(_ script: String, in account: Account, wait: Double, feed: Data?) async throws -> Data
}
extension Shell {
  func run(_ script: String, in account: Account, wait: Double) async throws -> Data { try await run(script, in: account, wait: wait, feed: nil) }
}

#if os(macOS)
/// bash here, or bash behind ssh. The script goes in by standard input, so no shell on the way reads its quotes
public final class RealShell: Shell {
  private let sockets: String
  public init() {
    // one ssh connection for each computer, kept for ten minutes: a look at it then takes milliseconds. The path has to be short
    let f = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/oc-next/ssh")
    try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    sockets = f.path
  }
  /// sshd lets ten share a connection, and Oracle One and Oracle Desk share theirs: so each has four at once and no more, and the rest wait. The look at
  /// who is there does not wait with them: it tells whether that computer answers at all
  private actor Gate {
    private var free = 4, waiting: [CheckedContinuation<Void, Never>] = []
    func enter() async { if free > 0 { free -= 1 } else { await withCheckedContinuation { waiting.append($0) } } }
    func leave() { if waiting.isEmpty { free += 1 } else { waiting.removeFirst().resume() } }
  }
  private let gates = OSAllocatedUnfairLock(initialState: [Account: Gate]())
  public func run(_ script: String, in account: Account, wait: Double, feed: Data?) async throws -> Data {
    guard account.isSafe else { throw PurrError(status: 400, message: "bad address") }
    if account.isHere || Scripts.isLook(script) { let d = try await go(script, in: account, wait: wait, feed: feed); if !account.isHere { Traffic.shared.counts(1, d.count + script.utf8.count) }; return d }
    let gate = gates.withLock { all in all[account] ?? { let g = Gate(); all[account] = g; return g }() }
    await gate.enter()
    do {
      try Task.checkCancellation()
      let d = try await go(script, in: account, wait: wait, feed: feed)
      Traffic.shared.counts(1, d.count + script.utf8.count + (feed?.count ?? 0))
      await gate.leave()
      return d
    } catch { await gate.leave(); throw error }
  }
  private func go(_ script: String, in account: Account, wait: Double, feed: Data?) async throws -> Data {
    let p = Process()
    if account.isHere {
      p.executableURL = URL(fileURLWithPath: "/bin/bash")
      p.arguments = ["-s"]
    } else {
      p.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
      p.arguments = ["-T", "-C", "-o", "BatchMode=yes", "-o", "ConnectTimeout=6", "-o", "ServerAliveInterval=10", "-o", "ServerAliveCountMax=2",
        "-o", "ControlMaster=auto", "-o", "ControlPersist=600", "-o", "ControlPath=\(sockets)/%C"] + (account.port.map { ["-p", String($0)] } ?? []) + ["--", account.address, "/bin/bash", "-s"]
    }
    let put = Pipe(), out = Pipe(), err = Pipe()
    (p.standardInput, p.standardOutput, p.standardError) = (put, out, err)
    // an account that was started from a herdr pane would else speak to that pane's session
    p.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("HERDR_") }
    return try await withCheckedThrowingContinuation { c in
      DispatchQueue.global(qos: .userInitiated).async {
        do { try p.run() } catch { return c.resume(throwing: PurrError.noConnection) }
        let late = DispatchWorkItem { [weak p] in if p?.isRunning == true { p?.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + wait, execute: late)
        signal(SIGPIPE, SIG_IGN)
        // (bash takes a script from a pipe letter by letter, never more than the command it runs: what follows is there for that)
        // (what is fed goes in pieces, straight from where it lies: a film is not held in memory twice)
        try? put.fileHandleForWriting.write(contentsOf: Data(script.utf8))
        if let feed { var at = 0; while at < feed.count { let to = min(feed.count, at + 4 << 20); do { try put.fileHandleForWriting.write(contentsOf: feed[feed.startIndex + at ..< feed.startIndex + to]) } catch { break }; at = to } }
        try? put.fileHandleForWriting.close()
        // both at once: a full pipe that nobody empties would hold the other one up
        nonisolated(unsafe) var said = Data()
        let read = DispatchGroup()
        read.enter()
        // the connection that stays open behind this one holds its error output: what matters stands there by now
        DispatchQueue.global().async { said = err.fileHandleForReading.availableData; read.leave() }
        let d = (try? out.fileHandleForReading.readToEnd()) ?? Data()
        p.waitUntilExit()
        late.cancel()
        guard p.terminationStatus == 0 else {
          _ = read.wait(timeout: .now() + 0.3)
          let words = String(decoding: said, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
          return c.resume(throwing: PurrError(status: p.terminationReason == .uncaughtSignal ? 504 : p.terminationStatus == 255 ? 503 : Int(p.terminationStatus), message: words.isEmpty ? "no answer" : words.split(separator: "\n").last.map(String.init) ?? words))
        }
        c.resume(returning: d)
      }
    }
  }
}

/// for a check: a terminal's screen out of a file, as it is read
public func showsQuestion(_ file: String) -> Bool { (try? String(contentsOfFile: file, encoding: .utf8)).map { Reading.showsQuestion($0, whose(file).field) } ?? false }
public func readsScreen(_ file: String) -> String { (try? String(contentsOfFile: file, encoding: .utf8)).map { Reading.told(Reading.menu($0, whose(file).field)) } ?? "MENU no file" }
/// (that stands in front of its name: "codex-", "omp-")
private func whose(_ file: String) -> AgentKind { AgentKind.all.first { (file as NSString).lastPathComponent.hasPrefix($0.id + "-") } ?? .claude }
/// for a check: what the script that every computer gets reads of a conversation of this account, a message in each line
public func readsHere(_ session: String) async throws -> [String] {
  let d = try await RealShell().run(Scripts.transcript(session, had: nil), in: Account(""), wait: 20)
  return Transcript.messages(try Reading.transcript(d, had: nil)?.messages ?? []).map { m in
    "\(m.author): " + (m.steps.map { "\($0.kind) \($0.tool ?? "") \($0.detail ?? $0.text ?? "")".replacingOccurrences(of: "  ", with: " ") } + [m.text]).joined(separator: " · ").replacingOccurrences(of: "\n", with: " ")
  }
}
#endif
