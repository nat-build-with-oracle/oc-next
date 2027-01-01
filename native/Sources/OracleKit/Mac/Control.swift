#if os(macOS)
import Foundation

/// The way in for a program on this Mac: a socket in the app's own folder, which only this account can open; nothing of it is reachable from another computer. One line goes in,
/// one line comes out. Oracle Desk has one for the command `desk` (desk.sock), and Oracle One one for plugins (one.sock)
public final class Control: @unchecked Sendable {
  private let fd: Int32, most: Int, answer: @Sendable (Data) async -> Data
  /// nil: another copy of the app has it. most: what somebody could mean, in bytes
  public init?(_ path: String, most: Int = 4_000_000, answer: @escaping @Sendable (Data) async -> Data) {
    if let other = Self.line(to: path) { close(other); return nil }
    unlink(path)
    let s = socket(AF_UNIX, SOCK_STREAM, 0)
    // from its first moment for this account only
    let was = umask(0o177)
    defer { umask(was) }
    guard s >= 0, Self.with(path, { bind(s, $0, $1) }) == 0, listen(s, 16) == 0 else { if s >= 0 { close(s) }; return nil }
    (fd, self.most, self.answer) = (s, most, answer)
    Thread.detachNewThread { [self] in while true { let c = accept(fd, nil, nil); if c < 0 { if errno == EINTR { continue }; return }; Thread.detachNewThread { self.serve(c) } } }
  }
  /// On a thread of its own from the question to the answer: whoever asks and does not read holds up nobody else, and is given up after five seconds
  private func serve(_ c: Int32) {
    let d = Self.read(c, most: most) ?? Data(), done = DispatchSemaphore(value: 0), said = Said()
    Task { said.all = await answer(d); done.signal() }
    done.wait()
    Self.write(c, said.all, within: 5)
    close(c)
  }
  /// (one thread writes it and another reads it afterwards)
  private final class Said: @unchecked Sendable { var all = Data() }
  // ── both ends ──
  private static func with(_ path: String, _ go: (UnsafePointer<sockaddr>, socklen_t) -> Int32) -> Int32 {
    var a = sockaddr_un()
    a.sun_family = sa_family_t(AF_UNIX)
    guard path.utf8.count < MemoryLayout.size(ofValue: a.sun_path) else { errno = ENAMETOOLONG; return -1 }
    withUnsafeMutableBytes(of: &a.sun_path) { $0.copyBytes(from: path.utf8) }
    return withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { go($0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
  }
  public static func line(to path: String) -> Int32? { let s = socket(AF_UNIX, SOCK_STREAM, 0); guard s >= 0 else { return nil }; if with(path, { connect(s, $0, $1) }) == 0 { return s }; close(s); return nil }
  /// up to the end of the line, and no more than somebody could mean
  public static func read(_ c: Int32, most: Int = 4_000_000, within s: Int = 60) -> Data? {
    var d = Data(), part = [UInt8](repeating: 0, count: 65536), wait = timeval(tv_sec: s, tv_usec: 0)
    setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
    while d.count < most { let n = Darwin.read(c, &part, part.count); if n <= 0 { break }; d.append(contentsOf: part[0..<n]); if part[n - 1] == 10 { break } }
    return d.isEmpty ? nil : d
  }
  /// within: seconds for all of it
  public static func write(_ c: Int32, _ d: Data, within s: Int = 60) {
    signal(SIGPIPE, SIG_IGN)
    var wait = timeval(tv_sec: s, tv_usec: 0)
    setsockopt(c, SOL_SOCKET, SO_SNDTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
    let end = Date.now + Double(s)
    (d + Data([10])).withUnsafeBytes { b in var at = 0; while at < b.count, Date.now < end { let n = Darwin.write(c, b.baseAddress! + at, b.count - at); if n <= 0 { return }; at += n } }
  }
  /// one question to the app behind this socket. nil: it is not open. within: seconds until the answer
  public static func ask(_ path: String, _ d: Data, within s: Int = 60) -> Data? {
    guard let c = line(to: path) else { return nil }
    defer { close(c) }
    write(c, d)
    return read(c, most: 8_000_000, within: s) ?? Data(#"{"error":"no answer"}"#.utf8)
  }
}
#endif
