import Foundation
import OracleCore

/// The way to an oracle: what it does now, words into its terminal, and whether they are there. Everything through what OracleCore offers to any app
@MainActor final class Way {
  let reach: Reach
  private var since: [String: Double] = [:], limits: [String: (tag: String?, until: Double?)] = [:]
  init(_ reach: Reach) { self.reach = reach }

  /// The one that lives in this folder, on this Mac and in this account: the command it answers with is here and nowhere else
  func body(_ folder: String) -> Body? {
    let all = reach.board.souls.flatMap(\.bodies).filter { $0.account.isHere && $0.cwd == folder }
    return all.first { !$0.pane.isEmpty } ?? all.first { $0.slept != nil }
  }
  func doing(_ folder: String, now: Double) -> Doing {
    guard let b = body(folder) else { since[folder] = nil; return .away }
    if b.pane.isEmpty { since[folder] = nil; return .asleep }
    switch b.status {
    case "working": since[folder] = nil; return .works
    case "blocked": since[folder] = nil; return .asks
    case "idle", "done":
      if let t = limits[b.session]?.until, t > now { return .limit(until: t) }
      let t = since[folder] ?? now
      since[folder] = t
      return .free(since: t)
    default: since[folder] = nil; return .works
    }
  }
  /// it was given something: what was known of it before does not count any more
  func forgets(_ folder: String) { since[folder] = nil }
  /// Asks who is there and what they do now, and once: herdr tells nobody by itself
  func look() { reach.every = 60; reach.every = 4; reach.every = 60 }

  enum Seen { case there, not, unknown }
  /// does this piece stand in its conversation? Else on its screen: then it stands in the field, and nobody knows whether it goes
  func sees(_ piece: String, _ folder: String) async -> Seen {
    guard let b = body(folder), let t = try? await reach.transcript(b.id, etag: nil) else { return .unknown }
    let mark = Letter.mark(piece)
    if t.messages.contains(where: { m in m.role == "user" && m.blocks.contains { $0.text?.contains(mark) == true } }) { return .there }
    guard !b.pane.isEmpty else { return .not }
    guard let s = try? await reach.screen(b.id) else { return .unknown }
    return s.contains(mark) ? .unknown : .not
  }
  /// Is it at its usage limit? Claude Code writes that into the conversation itself. Read only when its transcript is another one than at the last look
  func reads(_ folder: String, now: Double) async {
    guard let b = body(folder), !b.pane.isEmpty else { return }
    let old = limits[b.session]
    guard let t = try? await reach.transcript(b.id, etag: old?.tag) else { return }
    let last = t.messages.last { $0.role == "assistant" || $0.role == "user" }, words = last?.model == "<synthetic>" ? last?.blocks.compactMap(\.text).joined(separator: " ") ?? "" : ""
    limits[b.session] = (t.etag, Self.limit(words, now: now))
  }
  /// "You've hit your limit · resets 6pm": until when. One that does not say so: half an hour, then it is tried
  static func limit(_ s: String, now: Double) -> Double? {
    guard s.range(of: "limit", options: .caseInsensitive) != nil, s.range(of: "hit|reached|exceeded", options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
    guard let m = s.firstMatch(of: /resets\s+(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)/.ignoresCase()), let h = Int(m.1), (1...12).contains(h) else { return now + 1800 }
    let hour = h % 12 + (m.3.lowercased() == "pm" ? 12 : 0), minute = m.2.flatMap { Int($0) } ?? 0
    return Calendar.current.nextDate(after: Date(timeIntervalSince1970: now), matching: DateComponents(hour: hour, minute: minute), matchingPolicy: .nextTime)?.timeIntervalSince1970 ?? now + 1800
  }
}
