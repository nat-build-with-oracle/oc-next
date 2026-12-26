import OracleCore
import OracleKit
import SwiftUI

/// the teams, side by side on top of the list: a tap shows only one of them, a second tap everyone again. Who waits (orange)
/// and what is new (blue) stands at the corner of its tile
struct TeamStrip: View {
  let nav: Nav
  var body: some View {
    ScrollViewReader { reader in
      ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: 4) { TeamTiles(nav: nav, side: 56) }.padding(.horizontal, 12).padding(.top, 6)
      }.scrollIndicators(.never).softEnds(12)
        .onChange(of: nav.team, initial: true) { if let t = nav.team { withAnimation { reader.scrollTo(t) } } }
    }.accessibilityElement(children: .contain).accessibilityLabel(L("ทีม", "Teams"))
  }
}

/// everyone, each team, and what runs on the computer: the same tiles in the strip and in the rail
struct TeamTiles: View {
  let nav: Nav, side: CGFloat
  var body: some View {
    let s = nav.store, fleet = s.fleet
    TeamTile(label: L("ทั้งหมด", "All"), symbol: "square.grid.2x2.fill", side: side, on: nav.team == nil, needs: s.needsYou.count) { nav.team = nil }
    ForEach(s.teams.filter { !$0.bots.isEmpty }) { t in
      let mine = Scope.chats(of: t, s)
      TeamTile(label: t.name, faces: t.bots.prefix(4).compactMap { s.chat($0)?.face }, side: side, on: nav.team == t.id, needs: mine.filter(\.needsYou).count, unread: mine.contains { $0.unread && !$0.muted }) { Scope.pick(t.id, nav) }.id(t.id)
    }
    if !fleet.isEmpty { TeamTile(label: "Fleet", symbol: "terminal", side: side, on: nav.team == Scope.fleet, needs: fleet.filter(\.needsYou).count) { Scope.pick(Scope.fleet, nav) }.id(Scope.fleet) }
  }
}

/// one tile: who is in it, not two letters of its name (short Thai cuts make other words)
struct TeamTile: View {
  let label: String
  var symbol: String?, faces: [Face] = []
  let side: CGFloat
  var on = false, needs = 0, unread = false
  let action: () -> Void
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: side * Face.soft, style: .continuous)
    Button(action: action) {
      VStack(spacing: 5) {
        ZStack {
          shape.fill(on ? T.selected : T.raised)
          if let symbol { Image(systemName: symbol).font(.system(size: side * 0.38, weight: .medium)).foregroundStyle(on ? T.text : T.text3) } else { FaceGrid(faces: faces, size: side) }
        }
        .frame(width: side, height: side).overlay { shape.strokeBorder(on ? T.text : T.strongLine, lineWidth: on ? 2 : 1) }
        .overlay(alignment: .topTrailing) {
          if needs > 0 { CountChip(count: needs, needs: true).ring(T.page).offset(x: 7, y: -6) }
          else if unread { Circle().fill(T.accent).frame(width: 11, height: 11).ring(T.page).offset(x: 3, y: -3) }
        }
        Txt(label, on ? .tile.weight(.semibold) : .tile, on ? T.text : T.text3).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: reader.isAccessibilitySize && side > 50 ? side * 2.5 : side + 20).fixedSize(horizontal: reader.isAccessibilitySize && side > 50, vertical: false)
      }.padding(.top, 6).frame(minWidth: side + 20)
    }
    .buttonStyle(PressStyle())
    .accessibilityElement(children: .ignore).accessibilityLabel([label, needs > 0 ? L("\(needs) รอคุณ", "\(needs) waiting for you") : unread ? L("มีข้อความใหม่", "new messages") : ""].filter { !$0.isEmpty }.joined(separator: ", "))
    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
  }
}
