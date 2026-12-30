import OracleCore
import OracleKit
import SwiftUI

// The button for the left thumb, held: every page comes up as an icon above it, over the page that steps back; one goes there with the finger down and lets go, or lets go and taps
// (docs/design-lab.md, "The thumb").

/// what is up while it is held. stays: the finger is gone again, and one of them is chosen with a tap
struct Thumbed: Equatable { var over: String?, stays = false, hasMoved = false, from: CGPoint? }

struct ThumbGrid: View {
  let desk: Desk, thumbed: Thumbed, spots: ThumbSpots, size: CGSize, choose: (String) -> Void
  #if os(macOS)
  static let icon: CGFloat = 56, cell: CGFloat = 92, high: CGFloat = 96
  #else
  static let icon: CGFloat = 60, cell: CGFloat = 104, high: CGFloat = 108
  #endif
  /// every page there is on this device, in the order of the bar, and all apps; and on a device the settings, whose wheel stands at the top, where no thumb gets to on a large phone
  static func all(_ desk: Desk) -> [(id: String, pack: Pack?)] { desk.packs.filter { $0.isPlaced && $0.page != nil }.map { ($0.id, $0) } + [("apps", nil)] + (Hand.hasTouch ? [(settings, nil)] : []) }
  static let settings = "settings"
  static func name(_ id: String) -> String { id == settings ? L("ตั้งค่า", "Settings") : L("แอปทั้งหมด", "All apps") }
  @ViewBuilder static func sign(_ id: String, _ p: Pack?, _ size: CGFloat, on ground: Color = T.page) -> some View {
    if let p { PackIcon(p.symbol, p.colour, size: size, badge: size < 44 ? 0 : p.badge, isNew: size >= 44 && p.isNew, ground: ground) } else if id == settings { PackIcon("gearshape.fill", .slate, size: size) } else { PackIcon(all: size) }
  }
  var body: some View {
    let all = Self.all(desk), space = Desk.space, cell = min(Self.cell, (size.width - 24 - 24) / 4), rows = max(2, Int((size.height - 40) / Self.high)), columns = max(4, (all.count + rows - 1) / rows)
    LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 0), count: min(columns, all.count)), alignment: .leading, spacing: 0) {
      ForEach(all, id: \.id) { x in
        let on = thumbed.over == x.id, name = x.pack?.name ?? Self.name(x.id)
        Button { choose(x.id) } label: {
          VStack(spacing: 7) {
            Self.sign(x.id, x.pack, Self.icon, on: T.float).scaleEffect(on ? 1.16 : 1)
            // (under a finger nobody can read: there it stands above the icon)
            Txt(name, .small, T.text).lineLimit(1).opacity(on ? 0 : 1)
          }.padding(.top, 6).frame(width: cell, height: Self.high, alignment: .top).overlay(alignment: .top) { if on { Txt(name, .row.weight(.semibold), T.onText).fixedSize().padding(.horizontal, 13).frame(height: 30).background(T.text, in: .capsule).shadow(color: .black.opacity(0.3), radius: 8, y: 3).offset(y: -30) } }.contentShape(Rectangle())
        }.buttonStyle(.plain).hand().zIndex(on ? 1 : 0).onHover { if thumbed.stays { spots.hover($0 ? x.id : nil) } }
          .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { spots.at[x.id] = $0 }
          .accessibilityLabel(name).accessibilityAddTraits(desk.page.id == x.id ? .isSelected : [])
      }
    }.fixedSize().padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 2).background { RoundedRectangle(cornerRadius: 28, style: .continuous).fill(T.float).shadow(color: .black.opacity(0.3), radius: 24, y: 8) }.overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(T.ink(0.14), lineWidth: 1))
      .animation(Motion.isLess ? nil : .easeOut(duration: 0.12), value: thumbed.over).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
  }
}
/// where they stand in the window, for a finger that is down already
@MainActor final class ThumbSpots {
  var at: [String: CGRect] = [:], hover: (String?) -> Void = { _ in }
  /// for a picture (`thumb`, or `thumb=ID` with a finger over that one): there is no finger on a stage
  static var show: (String) -> Void = { _ in }
  func under(_ p: CGPoint) -> String? { at.first { $0.value.insetBy(dx: 2, dy: 2).contains(p) }?.key }
}
