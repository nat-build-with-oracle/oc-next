import Foundation
import OracleCore

// A plugin in the menu of an oracle (place `oracle`). It is asked only while that menu is open, and told only about the one whose menu it is.

extension PluginHost {
  /// so long the menu waits for the words at the right of its lines. Whoever takes longer has a line without one
  private static let patience = 0.6
  /// The world of a plugin in the menu of this one: beside what it was granted, that one alone. nil: nobody we know has this chat
  private func menuWorld(_ id: String, _ of: ChatID, _ lang: String, _ sight: PluginSight) -> (world: PluginWorld, who: [String: PluginWho], key: String)? {
    guard let o = sight.oracles.first(where: { $0.chat == of }) else { return nil }
    var (w, who) = world(id, lang, sight), a = o.agent
    // (it goes on being the same one, wherever it works: what is kept for it is kept by oracle and not by place)
    a.id = own(id, "o", o.soul)
    w.oracle = PluginOracle(a, team: o.team, about: o.about, made: plugins[id].map { $0.now.by == o.soul || $0.fed?.by == o.soul } ?? false)
    w.remind = bells.first { $0.key == o.key }?.remind
    if live[id]?.seat.granted.contains(.oracle) == true { who[a.id] = PluginWho(id: a.id, chat: of, name: a.name, computer: a.computer) }
    return (w, who, o.key)
  }
  private func seen(_ id: String, _ of: ChatID, lang: String, isRow: Bool, _ sight: PluginSight) async throws -> PluginSeen {
    let l = try one(id)
    guard let (w, who, _) = menuWorld(id, of, lang, sight) else { throw PluginRefused("nobody here has this chat") }
    var s = PluginSeen(rev: l.rev)
    do {
      let a = try await run(id, l) { try $0.view(.oracle, w, isRow: isRow) }
      s.parts = a.view
      s.who = a.names(of: Array(who.keys)).sorted().compactMap { who[$0] }
    } catch let e as PluginStop {
      if live[id] !== l, !e.counts { _ = try one(id) }
      s.stopped = e.kind
    }
    return s
  }
  /// The lines of one menu, all at once; or what opens there. One that stands in it because this oracle made or feeds it is asked for its tile, as a round one shows it
  func menu(_ q: PluginAsk, _ of: ChatID, lang: String, atDoor: Bool) async -> PluginLooked {
    @MainActor final class Box { var views: [PluginLooked.View] = [], n = 0 }
    let box = Box(), wants = (q.wants ?? []).prefix(Self.most), sight = outside.sight(), from = Date.now
    for w in wants {
      Task { @MainActor in
        let s: PluginSeen? = if w.place == .oracle { try? await self.seen(w.id, of, lang: lang, isRow: w.open != true, sight) } else { try? await self.view(w.id, w.place, size: w.size, lang: lang, calm: q.calm == true, sight) }
        if var s { s.guest = nil; box.views.append(PluginLooked.View(w, sum: s.sum, seen: s)) }
        box.n += 1
      }
    }
    // (what somebody has opened is waited for as long as a view may take)
    let most = wants.contains { $0.open == true } ? 6 : Self.patience
    while box.n < wants.count, -from.timeIntervalSinceNow < most { try? await Task.sleep(for: .milliseconds(4)) }
    return PluginLooked(views: box.views)
  }
  /// a press there: what it wants kept for this one, and when the person shall be reminded of it
  func press(_ id: String, _ of: ChatID, _ press: String, _ value: String, lang: String) async -> PluginPressed {
    let sight = outside.sight()
    do {
      let l = try one(id), by = "plugin:\(id)"
      guard let (w, _, key) = menuWorld(id, of, lang, sight), let o = sight.oracles.first(where: { $0.key == key }) else { throw PluginRefused("nobody here has this chat") }
      let a = try await run(id, l) { try $0.press(.oracle, press, value, w) }
      told(id, nil, badge: a.badge)
      var out = PluginPressed(notDone: a.notDone)
      if let r = a.remind { remind(o, r) }
      for n in a.notes {
        if outside.notes(by) < Self.notesAnHour { out.written.append(outside.note(n, by)) } else { out.notDone.append(.object(["wish": .string("note"), "why": .string("more than \(Self.notesAnHour) in an hour")])) }
      }
      out.seen = try? await seen(id, of, lang: lang, isRow: false, sight)
      out.bells = heardBells ?? []
      return out
    } catch let e as PluginStop {
      return PluginPressed(error: e.description, seen: PluginSeen(rev: live[id]?.rev ?? 0, stopped: e.kind))
    } catch {
      return PluginPressed(error: "\(error)", seen: try? await seen(id, of, lang: lang, isRow: false, sight))
    }
  }
}
