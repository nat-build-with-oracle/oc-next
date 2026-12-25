import Foundation

/// A test run that dies says why in its own output and ends there. Without this macOS puts "quit unexpectedly" over whatever
/// the person at this computer is doing, and that box takes the keyboard with it. Only for runs that were started with
/// arguments; in real use a crash is reported as always.
enum LastWords {
  /// also written down, for a run whose output nobody sees (a UI test): tmp/last-words.txt in the app's own folder
  nonisolated(unsafe) private static var path: UnsafeMutablePointer<CChar>?
  nonisolated(unsafe) private static let places = UnsafeMutablePointer<UnsafeMutableRawPointer?>.allocate(capacity: 64)

  static func listen() {
    path = strdup(NSTemporaryDirectory() + "last-words.txt")
    if let path { unlink(path) }
    NSSetUncaughtExceptionHandler { e in
      let words = "STAGE crashed: \(e.name.rawValue): \(e.reason ?? "no reason given")\n" + e.callStackSymbols.prefix(24).map { "  \($0)\n" }.joined()
      let d = Array(words.utf8)
      _ = write(1, d, d.count)
      let f = LastWords.file()
      if f >= 0 { _ = write(f, d, d.count) }
      _exit(70)
    }
    // a stack that ran over leaves no room to say so: the words are said on a stack of their own
    var own = stack_t(ss_sp: malloc(1 << 17), ss_size: 1 << 17, ss_flags: 0)
    sigaltstack(&own, nil)
    for s in [SIGABRT, SIGTRAP, SIGSEGV, SIGBUS, SIGILL, SIGFPE] {
      var a = sigaction(__sigaction_u: __sigaction_u(__sa_handler: { LastWords.died($0) }), sa_mask: 0, sa_flags: SA_ONSTACK)
      sigaction(s, &a, nil)
    }
  }
  private static func file() -> Int32 { path.map { open($0, O_WRONLY | O_CREAT | O_TRUNC, 0o644) } ?? -1 }
  /// in a signal nothing may be asked of the memory: only calls that need none
  private static func died(_ signal: Int32) {
    // and whatever goes wrong in here, the run ends
    Darwin.signal(SIGALRM, SIG_DFL)
    alarm(3)
    let count = backtrace(places, 64), f = file()
    say(1, signal, count)
    if f >= 0 { say(f, signal, count) }
    _exit(128 + signal)
  }
  private static func say(_ to: Int32, _ signal: Int32, _ count: Int32) {
    let what: StaticString = switch signal {
    case SIGABRT: "STAGE crashed: abort\n"
    case SIGTRAP: "STAGE crashed: Swift stopped it (its reason is the \"Fatal error\" above, when it gave one)\n"
    case SIGSEGV, SIGBUS: "STAGE crashed: memory it may not touch, or calls without an end\n"
    default: "STAGE crashed: a signal\n"
    }
    _ = write(to, what.utf8Start, what.utf8CodeUnitCount)
    // the start of it tells where; the rest is the system's
    backtrace_symbols_fd(places, min(count, 24), to)
  }
}
