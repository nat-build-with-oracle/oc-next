import Foundation

/// The place of one bot at the gateway: it names the bot's folder, gets the messages, and answers as the bot. The receipt goes back when `take` has written the message down, and not before
@MainActor final class Seat {
  /// isIn: the gateway has it in its book. What becomes of it from there on is the gateway's work, and nobody has to say it again
  struct Said: Sendable { var ok: Bool; var text: String; var isIn = false }
  private let bot: Bot, door: () -> Gateway.Door?, take: (Mail) -> Bool
  private var ws: URLSessionWebSocketTask?, loop: Task<Void, Never>?, calls: [Int: CheckedContinuation<Said, Never>] = [:], went: Set<Int> = [], n = 0
  private(set) var isThere = false
  var changed: () -> Void = {}
  init(_ bot: Bot, door: @escaping () -> Gateway.Door?, take: @escaping (Mail) -> Bool) { (self.bot, self.door, self.take) = (bot, door, take) }

  /// as long as the gateway runs. When it ends nobody knocks any more, until it is up again and the office says so
  func open() {
    loop?.cancel()
    loop = Task { [weak self] in
      var tries = 0
      while !Task.isCancelled {
        guard let self, self.door() != nil else { return }
        if await self.sit() { tries = 0 }
        tries += 1
        try? await Task.sleep(for: .milliseconds(min(60_000, 150 << min(tries, 9))))
      }
    }
  }
  func close() { loop?.cancel(); loop = nil; ws?.cancel(with: .goingAway, reason: nil); left() }
  private func left() {
    ws = nil
    if isThere { isThere = false; changed() }
    let open = calls, gone = went
    (calls, went) = ([:], [])
    for (k, c) in open {
      // (it writes an answer down before it does anything else)
      c.resume(returning: gone.contains(k) ? Said(ok: true, text: "It was passed on, and the line broke at that moment. It is most likely on its way: look into Discord, and do not send it again before that", isIn: true)
        : Said(ok: false, text: "the line to the gateway broke. Nothing was sent: try again in a moment"))
    }
  }
  /// (a quiet line is not a dead one: the usual session would end it after a minute in which nobody wrote)
  private static let line: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 7 * 86_400; return URLSession(configuration: c) }()
  private func request(_ d: Gateway.Door, _ scheme: String, _ path: String) -> URLRequest {
    var r = URLRequest(url: URL(string: "\(scheme)://127.0.0.1:\(d.port)\(path)")!)
    r.setValue("Bearer \(d.key)", forHTTPHeaderField: "Authorization")
    r.timeoutInterval = scheme == "ws" ? 7 * 86_400 : 20
    return r
  }
  /// as long as the line holds. true: it had a seat
  private func sit() async -> Bool {
    guard let d = door() else { return false }
    guard let life = Life() else { return false }
    let s = Self.line.webSocketTask(with: request(d, "ws", "/body"))
    s.maximumMessageSize = 8_000_000
    ws = s; s.resume()
    defer { life.end(); s.cancel(with: .goingAway, reason: nil); if ws === s { left() } }
    var had = false
    do {
      try await s.send(.string(Self.json(["t": "here", "folder": bot.folder, "pid": life.pid, "ears": true])))
      while !Task.isCancelled {
        guard case .string(let w) = try await s.receive(), let m = try? JSONSerialization.jsonObject(with: Data(w.utf8)) as? [String: Any] else { continue }
        switch m["t"] as? String {
        case "you":
          guard m["bot"] as? String == bot.id else { return false }
          had = true; isThere = true; changed()
        case "message":
          guard let x = Self.mail(bot.id, m) else { continue }
          // (it could not be written down. The line ends with that, and the gateway gives it again)
          guard take(x) else { return false }
          var r = request(d, "http", "/heard")
          r.httpMethod = "POST"; r.httpBody = Data(Self.json(["message_id": x.id, "pid": life.pid]).utf8)
          // (one that gets lost does no harm: the message is given again, and lies in the buffer already)
          _ = try? await URLSession.shared.data(for: r)
        case "answer": if let k = m["n"] as? Int { ends(k, Said(ok: m["ok"] as? Bool ?? false, text: m["text"] as? String ?? "")) }
        default: break
        }
      }
    } catch {}
    return had
  }
  static func mail(_ bot: String, _ m: [String: Any]) -> Mail? {
    guard let meta = m["meta"] as? [String: String], let id = meta["message_id"], let chat = meta["chat_id"] else { return nil }
    let now = Date.now.timeIntervalSince1970, files = meta["attachments"].map { Letter.files + $0 + ")" } ?? ""
    return Mail(bot: bot, id: id, chat: chat, text: (m["content"] as? String ?? "") + files, who: meta["user"] ?? "", room: meta["channel"] ?? "", at: now, moved: now)
  }
  private func ends(_ k: Int, _ s: Said) { went.remove(k); calls.removeValue(forKey: k)?.resume(returning: s) }
  /// a tool of the gateway, as its plugin would call it. While Discord is away an answer stands in the gateway's line, and nobody waits for that here (within: seconds)
  func call(_ name: String, _ args: [String: Any], within: Double = 40, late: Said = Said(ok: true, text: "Discord does not answer now. It is written down and goes out as soon as it does; do not send it again", isIn: true)) async -> Said {
    guard isThere, let s = ws else { return Said(ok: false, text: "the gateway is not there now. Nothing was sent: try again in a moment") }
    n += 1
    let k = n, words = Self.json(["t": "call", "n": k, "name": name, "args": args])
    return await withCheckedContinuation { c in
      calls[k] = c
      Task {
        do { try await s.send(.string(words)) } catch { return self.ends(k, Said(ok: false, text: "the line to the gateway broke. Nothing was sent: try again in a moment")) }
        if self.calls[k] != nil { self.went.insert(k) }
        try? await Task.sleep(for: .seconds(within))
        self.ends(k, late)
      }
    }
  }
  private static func json(_ x: [String: Any]) -> String { String(decoding: (try? JSONSerialization.data(withJSONObject: x)) ?? Data(), as: UTF8.self) }
}

/// A life for one line. The gateway takes a message back only when the process has ended that it was given to; this app lives for days, and what was on its way when a line broke would lie there as
/// long. So each line names a small process that does nothing, and ends with it, also when the app is killed: its input is gone then
private final class Life {
  private let process = Process(), pipe = Pipe()
  var pid: Int { Int(process.processIdentifier) }
  init?() {
    (process.executableURL, process.arguments, process.environment) = (URL(fileURLWithPath: "/bin/cat"), [], [:])
    (process.standardInput, process.standardOutput, process.standardError) = (pipe, FileHandle.nullDevice, FileHandle.nullDevice)
    do { try process.run() } catch { return nil }
  }
  func end() { try? pipe.fileHandleForWriting.close(); if process.isRunning { process.terminate() } }
}
