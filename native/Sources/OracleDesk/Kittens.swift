import OracleCore
import OracleKit
import SwiftUI

/// The kittens of a device (docs/plan-mascot.md). On a Mac they walk over all apps, and Oracle One has them; an iPad lets no app stand over the others, so here they walk about on the page of this one: before everything but a
/// question that wants a yes, also before an open chat (Nat, 2 Jan 2027: "มันต้องอยู่บนสุด"). One that is in the way is put somewhere else with the finger
struct KittenWalk: View {
  let desk: Desk
  @Environment(\.colorScheme) private var scheme
  private static let key = PluginShelf.Key(id: "mascot", place: .screen, size: nil)
  /// (on a Mac for a check alone, which says where the pictures lie)
  static let isHere: Bool = {
    #if os(iOS)
    return true
    #else
    guard let f = Boot.shared.madeUp("mascot") else { return false }
    Kittens.folder = URL(fileURLWithPath: f)
    return true
    #endif
  }()
  /// put away on this device: its app is on at the Mac all the same, and until 2 Jan 2027 they went on walking here (Nat: "uninstalled but cat remains")
  private var isAway: Bool { desk.places.placed[Self.key.id] == false }
  private var isOn: Bool { Self.isHere && !isAway && desk.shelf.all.contains { $0.id == Self.key.id && $0.state == .on } }
  /// switched off in Apps, and not only out of reach
  private var isOff: Bool { isAway || desk.shelf.all.contains { $0.id == Self.key.id && $0.state != .on } }
  var body: some View {
    ZStack { walk }.onChange(of: isOff, initial: true) { if Self.isHere, isOff { Kittens.allBack() } }
  }
  @ViewBuilder private var walk: some View {
    if isOn {
      KittenYard(all, isDark: scheme == .dark) { id in
        guard let w = desk.shelf.view(Self.key.id, Self.key.place)?.who.first(where: { $0.id == id }), let s = desk.reach.board.body(w.chat) else { return }
        desk.look(s)
      }
      .ignoresSafeArea(edges: .bottom).ignoresSafeArea(.keyboard)
      .onAppear { desk.shelf.want(Self.key, true) }.onDisappear { desk.shelf.want(Self.key, false) }.accessibilityHidden(true)
    }
  }
  /// The chat of its oracle stands open: it climbs up to the corner of that card and works there, between the buttons and the line of its places (Nat, 2 Jan 2027)
  private func perch(_ chat: ChatID) -> CGPoint? {
    guard let id = desk.reach.board.soul(of: chat)?.id, desk.width > 0, let c = desk.cards.first(where: { $0.session.map { desk.soul($0) } == id }) else { return nil }
    let right = desk.ground(desk.width).isOver || desk.ground(desk.width).isFull || c.edge == .right
    return CGPoint(x: right ? desk.width - Hand.inset - 52 : Hand.inset + Hand.bar - 52, y: Hand.barArt - 72)
  }
  private var all: [KittenYard.One] {
    guard let seen = desk.shelf.view(Self.key.id, Self.key.place), let parts = seen.parts?.parts else { return [] }
    return parts.compactMap { p in
      guard case .mascot(let m) = p else { return nil }
      let w = m.agent.flatMap { a in seen.who.first { $0.id == a } }
      return KittenYard.One(id: m.agent ?? "", pose: m.pose, say: m.say, name: w?.name, colour: w.flatMap { desk.reach.board.soul(of: $0.chat) }?.face(desk.reach.board).color, does: m.pose == .works ? w?.glance.map(Say.glance) : nil, kind: w?.glance?.doing.kind, perch: w.flatMap { perch($0.chat) })
    }
  }
}
