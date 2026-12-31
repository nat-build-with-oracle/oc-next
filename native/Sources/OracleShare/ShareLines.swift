import Foundation

/// A way straight from one device to the other. What makes one is the app's (OracleKit/Share/ShareDirect.swift: a WebRTC data channel out of WebKit)
@MainActor public protocol ShareStraight: ShareWay {
  var hears: ((Data) -> Void)? { get set }
  var opens: (() -> Void)? { get set }
  var gone: (() -> Void)? { get set }
  /// the description of this end, with the addresses in it. nil: there is no such way on this device
  func offer(_ stun: String?) async -> String?
  func answer(_ stun: String?, _ theirs: String) async -> String?
  func accept(_ theirs: String) async
}

/// Where two people meet, and over what they speak
@MainActor public enum ShareLines {
  /// The page of the link, and the two rooms of the server beside it (signal/signal.ts)
  public nonisolated static let home = "https://desk.buildwithoracle.com"
  /// The same, where whoever shares here runs a server of their own (signal/README.md). It goes along in the link; a check brings its own, too
  public static var site = ProcessInfo.processInfo.environment["OC_NEXT_SHARE"] ?? UserDefaults.standard.string(forKey: "shareSite") ?? home
  /// what is set here, as we write it. nil: it is no such address, and then nothing is shared: the usual server was not asked for
  public static var mine: String? { place(site.trimmingCharacters(in: .whitespaces).replacing(/\/+$/, with: "")) }
  /// Such an address as we write it: https, a host, a port if there is one, and nothing else. nil: it is none. It comes out of a stranger's link, and this app calls there: so it is put together anew out of the parts that were understood
  nonisolated static func place(_ s: String) -> String? {
    guard s.utf8.count <= 200, let c = URLComponents(string: s), let how = c.scheme?.lowercased(), let host = c.percentEncodedHost?.lowercased(), c.user == nil, c.password == nil, c.percentEncodedPath.isEmpty, c.query == nil, c.fragment == nil,
      host.wholeMatch(of: /[a-z0-9]([a-z0-9.\-]*[a-z0-9])?|\[[0-9a-f:]+\]/) != nil, c.port.map({ (1...65535).contains($0) }) ?? true else { return nil }
    // (without a seal of its own only on this very computer, for the checks)
    guard how == "https" || how == "http" && ["127.0.0.1", "localhost"].contains(host) else { return nil }
    return "\(how)://\(host)\(c.port.map { ":\($0)" } ?? "")"
  }
  /// only who has a host's key opens rooms where the server asks for one
  public static var key = ProcessInfo.processInfo.environment["OC_NEXT_SHARE_KEY"] ?? UserDefaults.standard.string(forKey: "shareKey")
  /// nil: everything goes over the server, sealed
  public static var straight: (() -> (any ShareStraight)?)?
  /// it tells a device under which address the world sees it, and hears nothing else
  static var stun: String? = ProcessInfo.processInfo.environment["OC_NEXT_STUN"].map { $0.isEmpty ? nil : $0 } ?? "stun:stun.cloudflare.com:3478"
  /// how long a second takes. In a check an hour goes by in a minute
  public static var pace = 1.0
  static func sleep(_ s: Double) async { try? await Task.sleep(for: .seconds(s * pace)) }
  /// a device, by a word made up for one share
  static func me() -> String { String(UUID().uuidString.lowercased().filter(\.isHexDigit)) }
}

/// The way over the server, and the door before it. It sees sealed pieces and nothing else
@MainActor final class ShareRelay: ShareWay {
  let isDirect = false
  /// (without cookies, a store or passwords: a server would know a device again by them from one share to the next. And it goes where the link says, and nowhere else from there)
  private static let session = { let c = URLSessionConfiguration.ephemeral; c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil; c.urlCredentialStorage = nil; return URLSession(configuration: c, delegate: Stays(), delegateQueue: nil) }()
  private final class Stays: NSObject, URLSessionTaskDelegate { func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest) async -> URLRequest? { nil } }
  private let task: URLSessionWebSocketTask
  private(set) var isGone = false
  private var lives: Task<Void, Never>?
  /// told: what the server itself says, "room", "came" or "went", which seat, and whether the other one is there. gone: once, with the number of its no: 404 nobody waits there, 409 full, 410 over, 0 the line is broken, or it is no server of ours
  var hears: ((Data) -> Void)?, told: ((_ t: String, _ n: Int, _ peer: Bool) -> Void)?, gone: ((_ status: Int) -> Void)?
  /// site: of the link that this is for, and never the one that is set here
  init(_ path: String, at site: String, isHost: Bool, me: String) {
    var words = ["oc-share.1", "me.\(me)"]
    if isHost, let k = ShareLines.key { words.append("key.\(k)") }
    task = Self.session.webSocketTask(with: URL(string: "\(site.replacing(/^http/, with: "ws"))\(path)?as=\(isHost ? "host" : "guest")")!, protocols: words)
    task.maximumMessageSize = 1 << 17
    task.resume(); listen()
    // A line on which nobody says anything is cut somewhere on the way; and one that is dead already says so only when it is spoken to
    lives = Task { [weak self] in
      while !Task.isCancelled {
        await ShareLines.sleep(25)
        guard let t = self?.task, !Task.isCancelled else { return }
        let late = Task { await ShareLines.sleep(10); if !Task.isCancelled { self?.ends(0) } }
        t.sendPing { if $0 == nil { late.cancel() } }
      }
    }
  }
  private func listen() {
    task.receive { r in Task { @MainActor [weak self] in
      guard let self, !isGone else { return }
      switch r {
      case .success(.data(let d)): hears?(d)
      case .success(.string(let s)): if let o = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any], let t = o["t"] as? String { told?(t, o["n"] as? Int ?? 0, o["peer"] as? Bool ?? true) }
      // (4004: its time is over, or whoever shared has ended it. A no counts only when it is our server's: something else may stand under that address, or before it)
      case .failure: return ends(task.closeCode.rawValue == 4004 ? 410 : (task.response as? HTTPURLResponse).flatMap { $0.statusCode >= 300 && $0.value(forHTTPHeaderField: "x-share") != nil ? $0.statusCode : nil } ?? 0)
      @unknown default: break
      }
      listen()
    } }
  }
  private func ends(_ status: Int) { guard !isGone else { return }; isGone = true; lives?.cancel(); task.cancel(with: .normalClosure, reason: nil); gone?(status) }
  func send(_ p: Data) { task.send(.data(p)) { _ in } }
  /// Is this the end of the room? Then the host closes it for good, and whoever comes later hears that it is over. Asked when it is closed: a piece that nobody can open closes a line, too, and ends nothing
  var endsRoom: () -> Bool = { false }
  func close() {
    guard !isGone else { return }
    isGone = true; lives?.cancel()
    // (what was sent before it goes out first; and a line that is dead does not hold it for ever)
    task.send(.string(endsRoom() ? "end" : "ping")) { [task] _ in task.cancel(with: .normalClosure, reason: nil) }
    Task { [task] in try? await Task.sleep(for: .seconds(3)); task.cancel(with: .normalClosure, reason: nil) }
  }
}
