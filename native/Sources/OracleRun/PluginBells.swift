import Foundation
import OracleCore

// Of whom the person wants to be reminded. A plugin only wishes for it, after a press; the list is ours, and so is the clock: a plugin does not run while nobody looks. It lies in
// plugins/bells.json, and every Oracle Desk that asks this Mac hears of it with its next look.

extension PluginHost {
  /// key: the place, as PluginEyes names it (one that begins a new chat there is still the same); soul: whose place that is; saw: it has been at work since
  public struct Bell: Codable, Equatable, Sendable { public var key: String, soul: String, chat: ChatID, remind: PluginRemind, saw = false, since: Int }
  static let mostBells = 40

  /// nil: not any more. One place has one bell
  func remind(_ o: PluginSight.Oracle, _ r: PluginRemind?) {
    let isAtWork = [.working, .waiting].contains(o.agent.state)
    set(bells.filter { $0.key != o.key }.suffix(Self.mostBells - 1) + (r.map { [Bell(key: o.key, soul: o.soul, chat: o.chat, remind: $0, saw: isAtWork, since: Int(Date.now.timeIntervalSince1970))] } ?? []))
  }
  /// The person has looked at it: what was due is over. (One that is set for later stays)
  func silence(_ chat: ChatID) {
    guard let soul = bells.first(where: { $0.chat == chat || $0.soul == chat })?.soul else { return }
    set(bells.filter { !($0.soul == soul && $0.remind.isDue) })
  }
  /// whose time has come, and who has finished. "When it has finished" of one that rests is the next time it has worked
  func ring(_ sight: PluginSight) {
    guard !bells.isEmpty else { return }
    let now = Int(Date.now.timeIntervalSince1970), of = Dictionary(sight.oracles.map { ($0.key, $0) }) { a, _ in a }
    set(bells.compactMap { b in
      var b = b
      // (a day after it was due nobody waits for it any more)
      if now - max(b.since, b.remind.at ?? b.since) > 86400 * (b.remind.at == nil ? 7 : 1) { return nil }
      if let o = of[b.key] {
        b.chat = o.chat
        if [.working, .waiting].contains(o.agent.state) { b.saw = true } else if b.saw, b.remind.at == nil { b.remind.isDue = true }
      }
      if let at = b.remind.at, at <= now { b.remind.isDue = true }
      return b
    })
  }
  private func set(_ new: [Bell]) {
    guard new != bells else { return }
    bells = new
    _ = next()
    if let d = try? JSONEncoder().encode(new) { write(d, bellFile) }
  }
  /// for whoever shows them
  var heardBells: [PluginBell]? { bells.isEmpty ? nil : bells.map { PluginBell(chat: $0.chat, soul: $0.soul, remind: $0.remind) } }
}
