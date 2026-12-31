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
  /// The page of the link, and the two rooms of the server beside it (signal/signal.ts). A check brings its own
  public static var site = ProcessInfo.processInfo.environment["OC_NEXT_SHARE"] ?? UserDefaults.standard.string(forKey: "shareSite") ?? "https://desk.buildwithoracle.com"
  /// only who has a host's key opens rooms where the server asks for one
  public static var key = ProcessInfo.processInfo.environment["OC_NEXT_SHARE_KEY"] ?? UserDefaults.standard.string(forKey: "shareKey")
  /// nil: everything goes over the server, sealed
  public static var straight: (() -> (any ShareStraight)?)?
  /// it tells a device under which address the world sees it, and hears nothing else
  static var stun: String? = ProcessInfo.processInfo.environment["OC_NEXT_STUN"].map { $0.isEmpty ? nil : $0 } ?? "stun:stun.cloudflare.com:3478"
  static var rooms: String { site.replacing(/^http/, with: "ws") }
  /// a device, by a word made up for one share
  static func me() -> String { String(UUID().uuidString.lowercased().filter(\.isHexDigit)) }
}

/// The way over the server, and the door before it. It sees sealed pieces and nothing else
@MainActor final class ShareRelay: ShareWay {
  let isDirect = false
  private let task: URLSessionWebSocketTask
  private var isGone = false, lives: Task<Void, Never>?
  /// told: what the server itself says, "room" (1: the other side is there, too), "came" or "went", and which seat. gone: once, with the number of its no: 404 nobody waits there, 409 full, 410 over, 0 the line is broken
  var hears: ((Data) -> Void)?, told: ((_ t: String, _ n: Int) -> Void)?, gone: ((_ status: Int) -> Void)?
  init(_ path: String, isHost: Bool, me: String) {
    var words = ["oc-share.1", "me.\(me)"]
    if isHost, let k = ShareLines.key { words.append("key.\(k)") }
    task = URLSession.shared.webSocketTask(with: URL(string: "\(ShareLines.rooms)\(path)?as=\(isHost ? "host" : "guest")")!, protocols: words)
    task.maximumMessageSize = 1 << 17
    task.resume(); listen()
    // A line on which nobody says anything is cut somewhere on the way; and one that is dead already says so only when it is spoken to
    lives = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(25))
        guard let t = self?.task, !Task.isCancelled else { return }
        let late = Task { try? await Task.sleep(for: .seconds(12)); if !Task.isCancelled { self?.ends(0) } }
        t.sendPing { if $0 == nil { late.cancel() } }
      }
    }
  }
  private func listen() {
    task.receive { r in Task { @MainActor [weak self] in
      guard let self, !isGone else { return }
      switch r {
      case .success(.data(let d)): hears?(d)
      case .success(.string(let s)): if let o = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any], let t = o["t"] as? String { told?(t, o["n"] as? Int ?? (o["peer"] as? Bool == true ? 1 : 0)) }
      // (4004: its time is over, or whoever shared has ended it)
      case .failure: return ends(task.closeCode.rawValue == 4004 ? 410 : (task.response as? HTTPURLResponse).map(\.statusCode).flatMap { $0 >= 300 ? $0 : nil } ?? 0)
      @unknown default: break
      }
      listen()
    } }
  }
  private func ends(_ status: Int) { guard !isGone else { return }; isGone = true; lives?.cancel(); task.cancel(with: .normalClosure, reason: nil); gone?(status) }
  func send(_ p: Data) { task.send(.data(p)) { _ in } }
  /// The host's end of a room: it closes it for good, and whoever comes later hears that it is over
  var endsRoom = false
  func close() {
    guard !isGone else { return }
    isGone = true; lives?.cancel()
    guard endsRoom else { return task.cancel(with: .normalClosure, reason: nil) }
    // (what was sent before it goes out first)
    task.send(.string("end")) { [task] _ in task.cancel(with: .normalClosure, reason: nil) }
  }
}
