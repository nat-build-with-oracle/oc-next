import OracleCore
import OracleKit
import SwiftUI

// Apps in the Dock, before the faces: the person puts them there, from the menu of an app, and takes them out the same way (Nat, 31 Dec 2026). A press opens the page of the app; a hold brings its menu.
// Where the window is too narrow for all of them the last ones have to wait: the faces and the two ends keep their places

extension Desk {
  var dockApps: [Pack] { let all = packs; return (places.docked ?? []).compactMap { id in all.first { $0.id == id && $0.isPlaced && $0.page != nil } } }
  func keepInDock(_ id: String, _ on: Bool) {
    withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.12)) { places.docked = (places.docked ?? []).filter { $0 != id } + (on ? [id] : []) }
  }
}

struct DockApps: View {
  let desk: Desk, all: [Pack], plan: DockPlan
  static let cell: CGFloat = Hand.hasTouch ? 58 : 48, icon: CGFloat = Hand.hasTouch ? 46 : 38
  /// with the line behind them
  static func wide(_ n: Int) -> CGFloat { n == 0 ? 0 : CGFloat(n) * cell + DockPlan.line }
  var body: some View {
    HStack(spacing: 0) {
      ForEach(all) { p in
        let on = desk.page == p.page
        Button { if let to = p.page { desk.show(to) } } label: {
          PackIcon(p.symbol, p.colour, size: plan.isPhone ? plan.face : Self.icon, badge: p.badge, isNew: false, ground: T.bar)
            // (the one that is open has a dot under it, as in the Dock of the Mac)
            .frame(width: plan.isPhone ? plan.cell : Self.cell, height: plan.high).overlay(alignment: .bottom) { if on { Circle().fill(T.text2).frame(width: 5, height: 5).padding(.bottom, 6) } }.contentShape(Rectangle())
        }.buttonStyle(.plain).hand().contextMenu { PackMenu(desk: desk, id: p.id) }.help(p.name).accessibilityLabel("\(p.name), Dock").accessibilityAddTraits(on ? .isSelected : [])
      }
    }
  }
}
