import AppKit
import OracleKit

// Oracle One is how an iPad reaches everybody. On 31 Dec 2026 somebody ended it by mistake, and for twenty minutes nobody opened it again. So it writes down that it runs (one.alive: its number), and takes
// that away when a person quits it. launchd keeps a small process of the same program, `OracleOne keeper`, that sleeps until that number ends: is the note still there, it was no person, and the app is
// opened again. It looks at nothing meanwhile and costs nothing. (The job is put there by the script that installs the app: scripts/keeper.sh)
enum Keeper {
  static let word = "keeper", label = "com.buildwithoracle.ocnext.one.keeper"
  private static var note: URL { FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/oc-next/one.alive") }

  /// the app begins. Not in a check, which has a folder of its own
  @MainActor static func watchesOver() {
    guard Bundle.main.bundleIdentifier == "com.buildwithoracle.ocnext.one" else { return }
    try? Data("\(ProcessInfo.processInfo.processIdentifier)\n".utf8).write(to: note, options: .atomic)
    NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in if pid() == ProcessInfo.processInfo.processIdentifier { try? FileManager.default.removeItem(at: note) } }
    // (it has gone to rest when the app was quit last)
    let p = Process()
    (p.executableURL, p.arguments, p.standardError, p.standardOutput) = (URL(filePath: "/bin/launchctl"), ["kickstart", "gui/\(getuid())/\(label)"], FileHandle.nullDevice, FileHandle.nullDevice)
    try? p.run()
  }
  private static func pid() -> pid_t? { (try? String(contentsOf: note, encoding: .utf8)).flatMap { pid_t($0.trimmingCharacters(in: .whitespacesAndNewlines)) } }
  /// (numbers of processes come again: is it still our program?)
  private static func isOurs(_ p: pid_t) -> Bool {
    var b = [CChar](repeating: 0, count: 4096)
    return proc_pidpath(p, &b, UInt32(b.count)) > 0 && String(cString: b).hasSuffix("/OracleOne")
  }

  static func takeOver() { if CommandLine.arguments.dropFirst().first == word { main() } }
  /// ends with 0 when a person has quit the app: launchd lets it rest then. Ended by somebody else it is started again, and sees what has happened
  private static func main() -> Never {
    var opened: [Date] = []
    while true {
      guard let p = pid() else { exit(0) }
      if isOurs(p) {
        let ends = DispatchSemaphore(value: 0), s = DispatchSource.makeProcessSource(identifier: p, eventMask: .exit, queue: .global())
        s.setEventHandler { ends.signal() }
        s.resume()
        if isOurs(p) { ends.wait() }
        s.cancel()
      }
      // (a newer version may be on its way into its place, and says so by taking the note away)
      sleep(4)
      guard let now = pid() else { exit(0) }
      if now != p { continue }
      opened = opened.filter { $0.timeIntervalSinceNow > -600 } + [.now]
      // one that falls again and again is not helped by this
      guard opened.count <= 3 else { try? FileManager.default.removeItem(at: note); exit(0) }
      let o = Process()
      (o.executableURL, o.arguments) = (URL(filePath: "/usr/bin/open"), ["-g", Bundle.main.bundlePath])
      try? o.run(); o.waitUntilExit()
      for _ in 0..<40 { sleep(1); if let n = pid(), n != p { break } }
    }
  }
}
