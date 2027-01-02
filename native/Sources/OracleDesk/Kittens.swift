import OracleCore
import OracleKit
import SwiftUI

/// The kittens of a device (docs/plan-mascot.md). On a Mac they walk over all apps, and Oracle One has them; an iPad lets no app stand over the others, so here they walk at the foot of this one: behind its buttons, and not
/// while something lies over the page
struct KittenWalk: View {
  let desk: Desk
  @Environment(\.colorScheme) private var scheme
  private static let key = PluginShelf.Key(id: "mascot", place: .screen, size: nil)
  /// (on a Mac for a check alone, which says where the pictures lie)
  private static let isHere: Bool = {
    #if os(iOS)
    return true
    #else
    guard let f = Boot.shared.madeUp("mascot") else { return false }
    Kittens.folder = URL(fileURLWithPath: f)
    return true
    #endif
  }()
  private var isOn: Bool { Self.isHere && desk.opener == nil && desk.seats == nil && desk.shelf.all.contains { $0.id == Self.key.id && $0.state == .on } }
  var body: some View {
    if isOn {
      KittenYard(all, isDark: scheme == .dark) { id in
        guard let w = desk.shelf.view(Self.key.id, Self.key.place)?.who.first(where: { $0.id == id }), let s = desk.reach.board.body(w.chat) else { return }
        desk.look(s)
      }
      .frame(height: KittenYard.height).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea(edges: .bottom)
      .onAppear { desk.shelf.want(Self.key, true) }.onDisappear { desk.shelf.want(Self.key, false) }.accessibilityHidden(true)
    }
  }
  private var all: [KittenYard.One] {
    guard let seen = desk.shelf.view(Self.key.id, Self.key.place), let parts = seen.parts?.parts else { return [] }
    return parts.compactMap { p in
      guard case .mascot(let m) = p else { return nil }
      let w = m.agent.flatMap { a in seen.who.first { $0.id == a } }
      return KittenYard.One(id: m.agent ?? "", pose: m.pose, say: m.say, name: w?.name, colour: w.flatMap { desk.reach.board.soul(of: $0.chat) }?.face(desk.reach.board).color)
    }
  }
}
