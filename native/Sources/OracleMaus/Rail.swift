import OracleCore
import OracleKit
import SwiftUI

/// the teams, one round mark each: a click shows only that team
struct TeamRail: View {
  let nav: Nav
  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 52).dragsWindow()
      ScrollView(showsIndicators: false) {
        VStack(spacing: 6) {
          RailMark(nav: nav, team: nil)
          ForEach(nav.store.teams) { RailMark(nav: nav, team: $0) }
        }.padding(.vertical, 4).frame(maxWidth: .infinity)
      }
    }
  }
}

private struct RailMark: View {
  let nav: Nav, team: Team?
  var body: some View {
    let on = nav.team == team?.id
    let bots = team.map { nav.store.bots(of: $0.id) } ?? []
    let needs = bots.contains(where: \.needsYou), works = bots.contains { $0.state.isWorking }
    let colour = team.map { RGB(OracleStore.colour($0.id)) }
    let words = team.map { t in [t.name, L("\(t.bots.count) oracle", "\(t.bots.count) oracles"), needs ? L("รอคุณตอบ", "waiting for you") : works ? L("กำลังทำงาน", "working") : ""].filter { !$0.isEmpty }.joined(separator: " · ") } ?? L("ทุกทีม", "All teams")
    Button { nav.team = on ? nil : team?.id } label: {
      ZStack {
        Circle().fill(colour?.color ?? T.ink(0.08))
        if let team { Text(team.initials).font(.system(size: 14, weight: .semibold)).foregroundStyle(colour?.text.color ?? T.text) }
        else { Image(systemName: "square.grid.2x2.fill").font(.system(size: 13)).foregroundStyle(T.text2) }
      }
      .frame(width: 34, height: 34)
      .overlay { if on { Circle().strokeBorder(T.text, lineWidth: 2).padding(-4) } else if works, let colour { SpinArc(Color(light: colour.readable(on: RGB("#F2F1EE"), 3), dark: colour.readable(on: RGB("#0E0E0E"), 3)), width: 2, part: 0.6).padding(-4) } }
      .overlay(alignment: .topTrailing) { if needs { Circle().fill(T.needs).frame(width: 10, height: 10).overlay(Circle().strokeBorder(T.side, lineWidth: 1.5)).offset(x: 1, y: -1) } }
      .frame(width: 44, height: 44).contentShape(Circle())
    }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// the same choice as a menu at the top of the list, when the window has no room for the rail
struct TeamMenu: View {
  let nav: Nav
  var body: some View {
    let now = nav.store.teams.first { $0.id == nav.team }
    Group {
      HStack(spacing: 5) { Txt(now?.name ?? L("ทุกทีม", "All teams"), .name, T.text).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3) }
        .padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle())
    }.opensMenu(now?.name ?? L("ทุกทีม", "All teams"), L("เลือกทีม", "Choose a team")) {
      Toggle(L("ทุกทีม", "All teams"), isOn: Binding(get: { nav.team == nil }, set: { _ in nav.team = nil }))
      Divider()
      ForEach(nav.store.teams) { t in Toggle(t.name, isOn: Binding(get: { nav.team == t.id }, set: { nav.team = $0 ? t.id : nil })) }
    }
  }
}

extension Team {
  /// one or two letters that tell teams apart: "ทีมบ้าน" is บ้, "Research lab" is Rl
  var initials: String {
    var n = name.trimmingCharacters(in: .whitespaces)
    for p in ["ทีม", "Team "] where n.hasPrefix(p) && n.count > p.count { n = String(n.dropFirst(p.count)).trimmingCharacters(in: .whitespaces) }
    guard let a = n.first else { return "?" }
    // a vowel written before its consonant says nothing alone: เพ, not เ
    if "เแโใไ".contains(a) { return String(n.prefix(2)) }
    let parts = n.split(separator: " ")
    if !n.isThai, parts.count > 1, let b = parts[1].first, b.isLetter { return a.uppercased() + b.lowercased() }
    return n.isThai ? String(a) : n.prefix(2).prefix(1).uppercased() + n.dropFirst().prefix(1).lowercased()
  }
}
