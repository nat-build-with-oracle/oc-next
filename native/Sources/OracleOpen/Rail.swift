import OracleCore
import OracleKit
import SwiftUI

/// what the list shows: everyone, one team, or what runs on this Mac (Nav has one name for it, so Fleet borrows one)
enum Scope {
  static let fleet = "~fleet"
  @MainActor static func title(_ nav: Nav) -> String {
    switch nav.team {
    case nil: L("ทั้งหมด", "All")
    case fleet: "Fleet"
    case let id: nav.store.teams.first { $0.id == id }?.name ?? L("ทั้งหมด", "All")
    }
  }
  @MainActor static func pick(_ id: String?, _ nav: Nav) { nav.team = id; nav.words = ""; nav.listHidden = false; if nav.page != .chat { nav.page = .chat } }
}

/// the far left column: everyone, the teams, and at its foot Fleet, tasks and settings
struct Rail: View {
  let nav: Nav
  var body: some View {
    let s = nav.store, teams = s.teams.filter { !$0.bots.isEmpty }, chats = Array(s.chats.values)
    let onList = nav.page == .chat || nav.page == .new
    VStack(spacing: 0) {
      Color.clear.frame(height: 38).dragsWindow()
      ScrollView {
        VStack(spacing: 4) {
          RailTile(label: L("ทั้งหมด", "All"), hint: L("ทุก oracle", "Every oracle"), symbol: "square.grid.2x2.fill", on: onList && nav.team == nil, needs: s.needsYou.count, unread: !s.unread.isEmpty) { Scope.pick(nil, nav) }
          ForEach(teams) { t in
            let mine = chats.filter { t.bots.contains($0.id) || ($0.kind == .group && $0.team == t.id) }
            RailTile(label: t.name, hint: t.name, faces: t.bots.prefix(4).compactMap { s.chat($0)?.face }, on: onList && nav.team == t.id, needs: mine.filter(\.needsYou).count, unread: mine.contains { $0.unread && !$0.muted }) { Scope.pick(t.id, nav) }
          }
        }.frame(width: 72).padding(.top, 5).padding(.bottom, 8)
      }.scrollIndicators(.never) // a scroller would push the tiles aside; the cut tile at the foot says there is more
      VStack(spacing: 4) {
        let fleet = s.fleet
        if !fleet.isEmpty { RailTile(label: "Fleet", hint: L("กำลังรันบนเครื่องนี้ \(fleet.count) ตัว", "\(fleet.count) running on this Mac"), symbol: "terminal", on: onList && nav.team == Scope.fleet, needs: fleet.filter(\.needsYou).count) { Scope.pick(Scope.fleet, nav) } }
        RailTile(label: L("งาน", "Tasks"), hint: L("งานทั้งหมด  ⇧⌘K", "Tasks  ⇧⌘K"), symbol: "checklist", on: nav.page == .tasks) { nav.page = nav.page == .tasks ? .chat : .tasks }
        SettingsLink { RailArt(label: L("ตั้งค่า", "Settings"), symbol: "gearshape", on: nav.page == .settings) }.buttonStyle(RailPress()).hand().help(L("ตั้งค่า  ⌘,", "Settings  ⌘,"))
      }.padding(.top, 8).padding(.bottom, 12).background(T.side)
    }
    .frame(maxHeight: .infinity).background(T.side)
    .overlay(alignment: .trailing) { Rectangle().fill(T.line).frame(width: 1).padding(.top, 38) }
  }
}

private struct RailPress: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.96 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed) }
}

/// one tile, with what waits (orange) or is new (a dot) at its corner
private struct RailTile: View {
  let label: String, hint: String
  var symbol: String?, faces: [Face] = []
  var on = false, needs = 0, unread = false
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      RailArt(label: label, symbol: symbol, faces: faces, on: on).overlay(alignment: .topTrailing) {
        if needs > 0 { CountChip(count: needs, needs: true).overlay(Capsule().strokeBorder(T.side, lineWidth: 2).padding(-2)).offset(x: -6, y: -3) }
        else if unread { Circle().fill(T.accent).frame(width: 8, height: 8).padding(2).background(T.side, in: .circle).offset(x: -8, y: -1) }
      }
    }
    .buttonStyle(RailPress()).hand().help(hint)
    .accessibilityLabel([label, needs > 0 ? L("\(needs) รอคุณ", "\(needs) waiting for you") : unread ? L("มีข้อความใหม่", "new messages") : ""].filter { !$0.isEmpty }.joined(separator: ", "))
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

private struct RailArt: View {
  let label: String
  var symbol: String?
  /// a team: who is in it. Not two letters of its name: short Thai cuts make other words ("ทีมบ้าน" would say "mad")
  var faces: [Face] = []
  var on = false
  @State private var over = false
  /// a symbol alone needs less height than four faces
  private var art: CGFloat { faces.isEmpty ? 34 : 40 }
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
    VStack(spacing: 2) {
      ZStack {
        shape.fill(on ? T.selected : over ? T.hover : faces.isEmpty ? .clear : T.raised)
        if let symbol { Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(on || over ? T.text : T.text3) }
        if !faces.isEmpty { FaceGrid(faces: faces, size: 40) }
      }
      .frame(width: 40, height: art).overlay { if on { shape.strokeBorder(T.text, lineWidth: 1.5) } else if !faces.isEmpty { shape.strokeBorder(T.strongLine) } }
      Text(label).font(.system(size: 11, weight: on ? .semibold : .regular)).foregroundStyle(on ? T.text : T.text3).lineLimit(1).frame(width: 64, height: 17)
    }
    .frame(width: 72, height: art + 20).contentShape(Rectangle()).onHover { over = $0 }
  }
}

/// the rail's tiles as a menu, when the window is too narrow for a rail
struct ScopeMenu: View {
  let nav: Nav
  @Environment(\.openSettings) private var openSettings
  var body: some View {
    Menu {
      item(L("ทั้งหมด", "All"), nil)
      ForEach(nav.store.teams.filter { !$0.bots.isEmpty }) { item($0.name, $0.id) }
      if !nav.store.fleet.isEmpty { item("Fleet", Scope.fleet) }
      Divider()
      Button { nav.page = .tasks } label: { Label(L("งาน", "Tasks"), systemImage: "checklist") }
      Button { openSettings() } label: { Label(L("ตั้งค่า…", "Settings…"), systemImage: "gearshape") }
    } label: {
      HStack(spacing: 3) { Txt(Scope.title(nav), .about.weight(.medium), T.text).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3) }
        .padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 26).background(T.hover, in: .rect(cornerRadius: 8)).contentShape(Rectangle())
    }
    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).hand().help(L("เลือกทีม งาน และตั้งค่า", "Teams, tasks and settings")).accessibilityLabel(L("เลือกทีม: ", "Team: ") + Scope.title(nav))
  }
  private func item(_ name: String, _ id: String?) -> some View { Toggle(name, isOn: Binding(get: { nav.team == id }, set: { _ in Scope.pick(id, nav) })) }
}
