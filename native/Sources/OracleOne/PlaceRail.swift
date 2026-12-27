import OracleCore
import OracleKit
import SwiftUI

/// the computers, one tile each: a click shows only who lives there
struct PlaceRail: View {
  let nav: Nav
  var body: some View {
    let hosts = PlaceHost.all()
    VStack(spacing: 0) {
      Color.clear.frame(height: 52).dragsWindow()
      ScrollView(showsIndicators: false) {
        VStack(spacing: 8) {
          PlaceTile(nav: nav, host: nil)
          ForEach(hosts) { PlaceTile(nav: nav, host: $0) }
        }.padding(.vertical, 4).frame(maxWidth: .infinity)
      }
    }
  }
}

/// a computer with all its accounts
@MainActor struct PlaceHost: Identifiable {
  let id: String
  let accounts: [AccountState]
  let bodies: [OracleCore.Body]
  var needs: Int { bodies.filter { $0.status == "blocked" }.count }
  var works: Bool { bodies.contains { $0.status == "working" } }
  /// no account there answers
  var lost: Bool { !accounts.isEmpty && accounts.allSatisfy { if case .failed = $0.answer { true } else { false } } }
  static func all() -> [PlaceHost] {
    let b = Here.board, bodies = Dictionary(grouping: b.souls.flatMap(\.bodies), by: \.host)
    var seen: Set<String> = []
    // this computer stands first (the board has it so), then the others by name
    let names = (b.accounts.map(\.host) + bodies.keys.sorted()).filter { !$0.isEmpty && seen.insert($0).inserted }
    return names.map { h in PlaceHost(id: h, accounts: b.accounts.filter { $0.host == h }, bodies: bodies[h] ?? []) }
  }
  var words: String {
    let who = accounts.map { a in
      if case .failed(let why) = a.answer { return L("\(a.user): ติดต่อไม่ได้ (\(why))", "\(a.user): no answer (\(why))") }
      return L("\(a.user): \(a.bodies) ร่าง", "\(a.user): \(a.bodies) bodies")
    }
    return ([id] + who).joined(separator: "\n")
  }
}

private struct PlaceTile: View {
  let nav: Nav, host: PlaceHost?
  @State private var over = false
  var body: some View {
    let on = nav.team == host?.id, words = host?.words ?? L("ทุกที่", "Every place")
    Button { nav.team = on ? nil : host?.id } label: {
      VStack(spacing: 3) {
        ZStack {
          RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? T.primary : T.ink(over ? 0.12 : 0.07))
          if let host { Text(host.id.prefix(2)).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(on ? T.onPrimary : T.text) }
          else { Image(systemName: "circle.hexagongrid.fill").font(.system(size: 15)).foregroundStyle(on ? T.onPrimary : T.text2) }
        }
        .frame(width: 40, height: 40).opacity(host?.lost == true ? 0.45 : 1)
        .overlay(alignment: .topTrailing) {
          if let host {
            if host.needs > 0 { CountBadge(host.needs, ground: T.needs).offset(x: 6, y: -6) }
            else if host.lost { Image(systemName: "wifi.slash").font(.system(size: 9, weight: .bold)).foregroundStyle(T.danger).frame(width: 18, height: 18).background(T.side, in: .circle).offset(x: 6, y: -6) }
            else if host.works { Circle().fill(T.accent).frame(width: 8, height: 8).padding(2).background(T.side, in: .circle).offset(x: 4, y: -4) }
          }
        }
        Text(host?.id ?? L("ทั้งหมด", "All")).font(.system(size: 11, weight: on ? .semibold : .regular)).foregroundStyle(on ? T.text : T.text2).lineLimit(1).frame(maxWidth: 58)
      }.frame(width: 62).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help(words).accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// the same choice at the top of the list, when the window has no room for the rail
struct PlaceMenu: View {
  let nav: Nav
  var body: some View {
    let now = nav.team ?? L("ทุกที่", "Every place")
    HStack(spacing: 5) { Txt(now, .name, T.text).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3) }
      .padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle()).opensMenu(now, L("เลือกเครื่อง", "Choose a computer")) {
        Toggle(L("ทุกที่", "Every place"), isOn: Binding(get: { nav.team == nil }, set: { _ in nav.team = nil }))
        Divider()
        ForEach(PlaceHost.all()) { h in Toggle(h.id, isOn: Binding(get: { nav.team == h.id }, set: { nav.team = $0 ? h.id : nil })) }
      }
  }
}

/// how a body is, as a small dot
struct BodyDot: View {
  let status: String
  var body: some View {
    let ink = switch status { case "blocked": T.needs; case "working": T.accent; case "asleep": T.ink(0.25); default: T.success }
    ZStack {
      if status == "working" { SpinArc(ink, width: 1.5, part: 0.7) } else { Circle().fill(ink).padding(1) }
    }.frame(width: 8, height: 8).accessibilityHidden(true)
  }
  static func words(_ status: String) -> String {
    switch status {
    case "blocked": L("รอคุณตอบ", "waiting for you")
    case "working": L("กำลังทำงาน", "working")
    case "asleep": L("หลับ", "asleep")
    default: L("ว่าง", "free")
    }
  }
}
