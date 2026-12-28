import OracleCore
import OracleKit
import SwiftUI

/// where things stand in a row: the marks of a computer, of its herdr sessions and what a session is about begin on one line
enum Lane {
  static let side: CGFloat = 16, step: CGFloat = 26, count: CGFloat = 64
  /// from the left edge of a row to the ticks
  #if os(iOS)
  static let names: CGFloat = 268
  #else
  static let names: CGFloat = 238
  #endif
}

/// Everything there is, on one page. top: what stands over it, beside the window's own buttons
struct Overview<Top: View>: View {
  let desk: Desk
  @ViewBuilder let top: () -> Top
  @State private var over = false
  var body: some View {
    let all = desk.rows(under: over)
    GeometryReader { g in
      let narrow = g.size.width < 600
      VStack(spacing: 0) {
        top()
        ScrollViewReader { to in
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              Summary(desk: desk, machines: all)
              VStack(spacing: 0) { ForEach(all) { MachineRow(desk: desk, m: $0) } }.padding(.horizontal, narrow ? 8 : 24).onHover { over = $0 }
              if !all.isEmpty { foot(narrow) }
            }.frame(maxWidth: 860).frame(maxWidth: .infinity).thinScrollers()
          }
          .onChange(of: desk.fresh) { if let f = desk.fresh { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { to.scrollTo(f, anchor: .center) } } }
        }
      }.environment(\.isNarrow, narrow)
    }
  }
  private func foot(_ narrow: Bool) -> some View {
    HStack { Txt(L("หนึ่งขีด = หนึ่ง session", "One tick = one session"), .small, T.text2); Spacer(minLength: 12); if !narrow { Txt(L("กดเครื่องหรือทีมเพื่อกาง", "Click a computer or a team to unfold it"), .small, T.text2) } }
      .padding(.horizontal, narrow ? 24 : 40).padding(.top, 22).padding(.bottom, 26)
  }
}

/// the one number, what they all do, and the way to one more
private struct Summary: View {
  let desk: Desk, machines: [Machine]
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let all = machines.flatMap(\.sessions), known = machines.contains { !$0.isAsking && !$0.isLost }, lost = machines.filter(\.isLost).count, role = narrow ? Role.totalNarrow : .total
    VStack(alignment: .leading, spacing: 26) {
      HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
        Text(known ? "\(all.count)" : "…").tracking(narrow ? -3 : -4).monospacedDigit().foregroundStyle(T.text).figures(role).contentTransition(.numericText()).moves(.easeOut(duration: 0.25), all.count)
        VStack(alignment: .leading, spacing: 0) {
          Txt(all.count == 1 ? "session" : L("session", "sessions"), .beside, T.text)
          Txt(machines.isEmpty ? L("กำลังถาม", "asking") : L("บน \(machines.count) เครื่อง", machines.count == 1 ? "on 1 computer" : "on \(machines.count) computers"), .beside.weight(.regular), T.text2).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.bottom, narrow ? 2 : 8)
        Spacer(minLength: 8)
        Button { desk.start() } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !narrow { Text(L("เปิด session", "New session")) } } }.buttonStyle(Pill(kind: .primary, height: 44)).help("⌘N").accessibilityLabel(L("เปิด session", "New session")).disabled(!known).padding(.bottom, narrow ? 2 : 8)
      }.accessibilityElement(children: .contain)
      FlowRow(spacing: narrow ? 18 : 26, line: 6) {
        ForEach([Mood.works, .done, .free, .needs], id: \.self) { m in
          let n = all.count(m), presses = m == .needs && n > 0
          HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(m.ink).frame(width: 8, height: 16)
            HStack(spacing: 5) { Txt("\(n)", .body.weight(.semibold), presses ? T.needsText : T.text); Txt(m.words, .body.weight(presses ? .semibold : .regular), presses ? T.needsText : T.text2) }
          }.fixedSize().accessibilityElement(children: .combine)
        }
        if lost > 0 { Txt(L("\(lost) เครื่องไม่ตอบ", lost == 1 ? "1 computer does not answer" : "\(lost) computers do not answer"), .body, T.danger).fixedSize() }
      }
    }.padding(.horizontal, narrow ? 24 : 40).padding(.bottom, 26)
  }
}

/// one tick for each session, the most pressing ones first
struct Ticks: View {
  let sessions: [Session], height: CGFloat
  var body: some View {
    let moods = sessions.map(Mood.init).sorted { $0.rawValue < $1.rawValue }
    Canvas { c, z in
      // ten points for each, and closer together when there are more than fit
      let pitch = min(10, z.width / CGFloat(max(1, moods.count))), w = max(1.5, pitch * 0.7)
      for (i, m) in moods.enumerated() { c.fill(Path(roundedRect: CGRect(x: CGFloat(i) * pitch, y: 0, width: w, height: z.height), cornerRadius: min(2, w / 2)), with: .color(m.ink)) }
    }.frame(height: height).accessibilityElement().accessibilityLabel(Mood.allCases.filter { m in moods.contains(m) }.map { m in "\(moods.count { $0 == m }) \(m.words)" }.joined(separator: ", "))
  }
}

private struct MachineRow: View {
  let desk: Desk, m: Machine
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let open = desk.isOpen(m.id) && !m.busy.isEmpty
    VStack(spacing: 0) {
      Hover("machine:" + m.id) { over in
        HStack(spacing: 0) {
          Button { if !m.busy.isEmpty { desk.fold(m.id) } } label: { (narrow ? AnyView(tight(open)) : AnyView(wide(open))).padding(.leading, Lane.side).frame(maxHeight: .infinity).contentShape(Rectangle()) }
            .buttonStyle(.plain).hand(!m.busy.isEmpty).accessibilityLabel("\(m.id), \(about), \(m.sessions.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          Plus(words: L("เปิด session บน \(m.id)", "New session on \(m.id)"), quiet: false) { desk.start(m) }.disabled(m.isLost || m.crews.isEmpty).padding(.leading, narrow ? 14 : 24).padding(.trailing, Lane.side)
        }.frame(height: narrow ? Hand.machine + 8 : Hand.machine).background(RoundedRectangle(cornerRadius: 14).fill(T.ink(over && !open ? 0.03 : 0)).padding(.vertical, 6))
      }
      if open {
        VStack(spacing: 0) { ForEach(m.busy) { CrewRow(desk: desk, m: m, c: $0) } }.padding(.vertical, 6).background(T.well, in: .rect(cornerRadius: 16, style: .continuous)).padding(.bottom, 14)
      }
    }.overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
  }
  private func wide(_ open: Bool) -> some View {
    HStack(spacing: 0) {
      HStack(spacing: 0) { Chevron(open: open).opacity(m.busy.isEmpty ? 0 : 1); name; Spacer(minLength: 8) }.frame(width: Lane.names)
      if m.isLost { why } else { Ticks(sessions: m.sessions, height: 26); count.frame(width: Lane.count, alignment: .trailing) }
    }
  }
  private func tight(_ open: Bool) -> some View {
    HStack(spacing: 0) {
      Chevron(open: open).opacity(m.busy.isEmpty ? 0 : 1)
      VStack(alignment: .leading, spacing: 6) { HStack(alignment: .firstTextBaseline, spacing: 8) { Txt(m.id, .machine, T.text).lineLimit(1); aside }; if m.isLost { why } else { Ticks(sessions: m.sessions, height: 18) } }
      if !m.isLost { count.fixedSize().padding(.leading, 14) }
    }
  }
  private var name: some View { VStack(alignment: .leading, spacing: 0) { Txt(m.id, .machine, T.text).lineLimit(1); aside } }
  private var aside: some View { Txt(about, .small, m.troubles.isEmpty ? T.text2 : T.danger).lineLimit(1) }
  private var why: some View { Txt(m.troubles.first?.why ?? "", .small, T.text2).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading) }
  private var count: some View { Txt(m.isAsking ? "…" : "\(m.sessions.count)", .count, T.text).monospacedDigit() }
  private var about: String {
    let n = m.busy.count, teams = L("\(n) ทีม", n == 1 ? "1 team" : "\(n) teams")
    if m.isLost { return L("ติดต่อไม่ได้", "no answer") }
    if m.isAsking { return L("กำลังถาม", "asking") }
    // one account of it is silent while another one answers
    if let t = m.troubles.first { return L("\(teams) · \(t.user) ไม่ตอบ", "\(teams) · \(t.user) is silent") }
    #if os(macOS)
    if m.isHere { return L("เครื่องนี้ · \(teams)", "this Mac · \(teams)") }
    #endif
    return teams
  }
}

private struct CrewRow: View {
  let desk: Desk, m: Machine, c: Crew
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let open = desk.isOpen(c.id), called = desk.called(c), names = desk.names
    VStack(spacing: 0) {
      Hover("crew:" + c.id) { over in
        HStack(spacing: 0) {
          Button { desk.fold(c.id) } label: {
            HStack(spacing: 0) {
              HStack(spacing: 0) {
                Chevron(open: open)
                HStack(alignment: .firstTextBaseline, spacing: 6) { Txt(called.name, .crew, T.text).lineLimit(1).truncationMode(.middle); if let u = called.user { Txt(u, .small, T.text2).lineLimit(1).fixedSize() } }
                Spacer(minLength: 8)
              }.frame(width: narrow ? 150 : Lane.names - Lane.step)
              Ticks(sessions: c.sessions, height: narrow ? 16 : 20)
              Txt("\(c.sessions.count)", .crewCount, T.text).monospacedDigit().frame(width: narrow ? 34 : Lane.count, alignment: .trailing)
            }.padding(.leading, narrow ? Lane.side : Lane.side + Lane.step).frame(maxHeight: .infinity).contentShape(Rectangle())
          }.buttonStyle(.plain).hand().accessibilityLabel("\(called.name) \(called.user ?? ""), \(c.sessions.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          Plus(words: L("เปิด session ใน \(called.name) บน \(m.id)", "New session in \(called.name) on \(m.id)"), quiet: true) { desk.start(m, c) }.padding(.leading, narrow ? 14 : 24).padding(.trailing, Lane.side)
        }.frame(height: Hand.crew).background(T.ink(over ? 0.03 : 0))
      }
      if open { VStack(spacing: 0) { ForEach(c.sessions) { SessionRow(desk: desk, s: $0, name: names[$0.id] ?? $0.soul).id($0.id) } }.padding(.bottom, 8) }
    }
  }
}

/// one session: whose it is, what it is about, what it does. A click opens its chat in Oracle One, where there is one that can be asked for it
private struct SessionRow: View {
  let desk: Desk, s: Session, name: String
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let mood = Mood(s), app = OneApp.shared.canOpen
    Hover("session:" + s.id) { over in
      Button { OneApp.shared.open(s.chat) } label: {
        HStack(spacing: 0) {
          HStack(spacing: 0) { Circle().fill(mood.ink).frame(width: 8, height: 8).frame(width: 18, alignment: .leading); Txt(name, .row, T.text).lineLimit(1).truncationMode(.middle); Spacer(minLength: 10) }.frame(width: narrow ? nil : Lane.names - Lane.step * 2)
          if !narrow { Txt(about, .small, T.text2).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading) }
          Txt(mood.words, .small.weight(mood == .needs ? .semibold : .regular), mood == .needs ? T.needsText : T.text2).lineLimit(1).fixedSize().padding(.leading, 12)
          if app { Txt(L("เปิดแชท", "Open chat"), .small.weight(.medium), T.accentText).fixedSize().padding(.leading, 18) }
        }.padding(.leading, narrow ? Lane.side + Lane.step : Lane.side + Lane.step * 2).padding(.trailing, Lane.side).frame(minHeight: Hand.row).contentShape(Rectangle())
          .background(RoundedRectangle(cornerRadius: 10).fill(desk.fresh == s.id ? T.picked : T.ink(over && app ? 0.05 : 0)).padding(.horizontal, 8))
      }.buttonStyle(.plain).hand(app).help("\(s.place) · \(s.pane)\n\(s.title)\n\(s.cwd)").accessibilityLabel([name, about, mood.words].filter { !$0.isEmpty }.joined(separator: ", "))
    }
  }
  /// what it does in a worktree, and what its terminal says. One Latin word is only a name once more; Thai is written without spaces
  private var about: String {
    let job = s.job(desk.me), title = (s.title.contains(" ") || s.title.isThai) && s.title != job ? s.title : nil
    return [job, title].compactMap { $0 }.joined(separator: " · ")
  }
}
