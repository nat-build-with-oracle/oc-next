import OracleCore
import OracleKit
import OracleRun

/// What the kittens' oracles do now. The app itself knows it only of a chat that stands open, so here the last bit of each transcript is looked at: of those alone that have a kitten and work, one after the other,
/// every second look of the host (ten seconds). On made-up computers it is what the store says
@MainActor final class MascotEyes {
  private var task: Task<Void, Never>?, turn = 0
  func look(_ who: [PluginWho], working: Set<String>) {
    turn += 1
    guard let host = Plugins.host, task == nil, turn % 2 == 1 || Boot.shared.isStage else { return }
    let all = who.filter { working.contains($0.id) }.map(\.chat), reach = Here.reach
    task = Task { [weak self] in
      var new = host.glances.filter { all.contains($0.key) }
      for c in all {
        if Boot.shared.store.isDemo { if case .working(let d, _)? = Boot.shared.store.chats[c]?.state { new[c] = Glance(d) }; continue }
        // (nil: nothing new, and it goes on with what it did)
        if let b = Here.board.body(c), let g = await reach.glance(b.id) { new[c] = g }
      }
      if host.glances != new { host.glances = new }
      self?.task = nil
    }
  }
  func rest() { if let h = Plugins.host, !h.glances.isEmpty { h.glances = [:] } }
}
