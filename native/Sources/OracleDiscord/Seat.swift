import Foundation

/// The place of one bot at the gateway: it names the bot's folder, gets the messages, and answers as the bot. The receipt goes back when `take` has written the message down, and not before
@MainActor final class Seat {
  struct Said: Sendable { var ok: Bool; var text: String }
  private let bot: Bot, door: () -> Gateway.Door?, take: (Mail) -> Bool
  private var ws: URLSessionWebSocketTask?, loop: Task<Void, Never>?, calls: [Int: CheckedContinuation<Said, Never>] = [:], n = 0
  private(set) var isThere = false
  var changed: () -> Void = {}
  init(_ bot: Bot, door: @escaping () -> Gateway.Door?, take: @escaping (Mail) -> Bool) { (self.bot, self.door, self.take) = (bot, door, take) }

  func open() {
    loop?.cancel()
    loop = Task { [weak self] in
      var tries = 0
      while !Task.isCancelled {
        guard let self else { return }
        if await self.sit() { tries = 0 }
        tries += 1
        try? await Task.sleep(for: .milliseconds(min(15_000, 150 << min(tries, 7))))
      }
    }
  }
  func close() { loop?.cancel(); loop = nil; ws?.cancel(with: .goingAway, reason: nil); left() }
  private func left() {
    ws = nil
    if isThere { isThere = false; changed() }
    let open = calls; calls = [:]
    for c in open.values { c.resume(returning: Said(ok: false, text: "the line to the gateway broke: look into Discord before you answer again")) }
  }
  private func request(_ d: Gateway.Door, _ scheme: String, _ path: String) -> URLRequest {
    var r = URLRequest(url: URL(string: "\(scheme)://127.0.0.1:\(d.port)\(path)")!)
    r.setValue("Bearer \(d.key)", forHTTPHeaderField: "Authorization")
    return r
  }
  /// as long as the line holds. true: it had a seat
  private func sit() async -> Bool {
    guard let d = door() else { return false }
    let s = URLSession.shared.webSocketTask(with: request(d, "ws", "/body"))
    ws = s; s.resume()
    defer { if ws === s { left() } }
    var had = false
    do {
      try await s.send(.string(Self.json(["t": "here", "folder": bot.folder, "pid": Int(getpid()), "ears": true])))
      while !Task.isCancelled {
        guard case .string(let w) = try await s.receive(), let m = try? JSONSerialization.jsonObject(with: Data(w.utf8)) as? [String: Any] else { continue }
        switch m["t"] as? String {
        case "you":
          guard m["bot"] as? String == bot.id else { return false }
          had = true; isThere = true; changed()
        case "message":
          guard let x = Self.mail(bot.id, m), take(x) else { continue }
          var r = request(d, "http", "/heard")
          r.httpMethod = "POST"; r.httpBody = Data(Self.json(["message_id": x.id, "pid": Int(getpid())]).utf8)
          // (one that gets lost does no harm: the message is given again, and lies in the buffer already)
          _ = try? await URLSession.shared.data(for: r)
        case "answer": if let k = m["n"] as? Int { calls.removeValue(forKey: k)?.resume(returning: Said(ok: m["ok"] as? Bool ?? false, text: m["text"] as? String ?? "")) }
        default: break
        }
      }
    } catch {}
    return had
  }
  static func mail(_ bot: String, _ m: [String: Any]) -> Mail? {
    guard let meta = m["meta"] as? [String: String], let id = meta["message_id"], let chat = meta["chat_id"] else { return nil }
    let now = Date.now.timeIntervalSince1970, files = meta["attachments"].map { "\n(files: \($0))" } ?? ""
    return Mail(bot: bot, id: id, chat: chat, text: (m["content"] as? String ?? "") + files, who: meta["user"] ?? "", room: meta["channel"] ?? "", at: now, moved: now)
  }
  /// a tool of the gateway, as its plugin would call it
  func call(_ name: String, _ args: [String: Any]) async -> Said {
    guard isThere, let s = ws else { return Said(ok: false, text: "the gateway is not there now: try again in a moment") }
    n += 1
    let k = n, words = Self.json(["t": "call", "n": k, "name": name, "args": args])
    return await withCheckedContinuation { c in
      calls[k] = c
      Task { do { try await s.send(.string(words)) } catch { self.calls.removeValue(forKey: k)?.resume(returning: Said(ok: false, text: "the line to the gateway broke")) } }
    }
  }
  private static func json(_ x: [String: Any]) -> String { String(decoding: (try? JSONSerialization.data(withJSONObject: x)) ?? Data(), as: UTF8.self) }
}
