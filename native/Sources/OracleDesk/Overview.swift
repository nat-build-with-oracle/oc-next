import OracleCore
import OracleKit
import SwiftUI

/// where things stand in a row: the ticks of a computer and of its herdr sessions begin on one line
enum Lane {
  static let side: CGFloat = 16, chevron: CGFloat = 24, count: CGFloat = 64
  #if os(iOS)
  /// from the left edge of a row to the ticks; the sign of a computer; a session
  static let names: CGFloat = 272, sign: CGFloat = 50, tile: CGFloat = 212, face: CGFloat = 36
  #else
  static let names: CGFloat = 240, sign: CGFloat = 44, tile: CGFloat = 200, face: CGFloat = 32
  #endif
}

/// Everything there is, on one page. top: what stands over it, beside the window's own buttons
struct Overview<Top: View>: View {
  let desk: Desk
  @ViewBuilder let top: () -> Top
  @State private var over = false
  var body: some View {
    let all = desk.rows(under: over), busy = desk.busy, recent = desk.recent(besides: busy), pins = desk.pinsAside ? [] : desk.pins
    GeometryReader { g in
      // whoever is looked at stands beside the page, not on it
      let aside = desk.aside(g.size.width), width = g.size.width - aside, narrow = width < 600
      VStack(spacing: 0) {
        top()
        if !pins.isEmpty { PinBar(desk: desk, pins: pins) }
        ScrollViewReader { to in
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              Summary(desk: desk, machines: all).padding(.top, pins.isEmpty ? 0 : 12)
              if !busy.isEmpty || !recent.isEmpty { Working(desk: desk, all: busy, before: recent) }
              VStack(spacing: 0) { if desk.level == .works { ForEach(desk.works) { WorkRow(desk: desk, w: $0) } } else if desk.level != .tasks { ForEach(all) { MachineRow(desk: desk, m: $0) } } }.padding(.horizontal, narrow ? 8 : 24).onHover { over = $0 }
              if desk.level == .tasks { TasksPage(desk: desk) }
              if !all.isEmpty { foot(narrow) }
            }.frame(maxWidth: desk.level == .tasks && desk.pad.isBoard ? 1680 : 1100).frame(maxWidth: .infinity).thinScrollers()
          }
          .contentMargins(.bottom, desk.covers(aside), for: .scrollContent)
          .onChange(of: desk.reach.board.looked) { desk.reread() }.onChange(of: desk.reach.board.souls) { desk.seesWhoStops() }
          .onChange(of: desk.fresh) { if let f = desk.fresh { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { to.scrollTo(f, anchor: .center) } } }
        }
      }.overlay { if desk.level == .tasks, desk.pad.isOver { BoardOver(desk: desk) } }.padding(desk.front == .left ? .leading : .trailing, aside).moves(.spring(duration: 0.34, bounce: 0.06), "\(aside) \(desk.front)")
        .environment(\.isNarrow, narrow).environment(\.isRoomy, width >= 900)
    }
  }
  private func foot(_ narrow: Bool) -> some View {
    HStack { if desk.level != .tasks { Txt(L("หนึ่งขีด = หนึ่ง session", "One tick = one session"), .small, T.text2) }; Spacer(minLength: 12); if let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, !v.isEmpty { Txt(v, .small, T.text2).textSelection(.enabled) }; if !narrow { Spacer(minLength: 12) }; if !narrow, desk.level != .tasks { Txt(L("กดเครื่องหรือทีมเพื่อกาง กดค้างเพื่อส่งถึงทุกคน", "Click a computer or a team to open it, hold it to message everybody"), .small, T.text2) } }
      .padding(.horizontal, narrow ? 24 : 40).padding(.top, 22).padding(.bottom, 26)
  }
}

/// the one number, what they all do, and the way to one more
private struct Summary: View {
  let desk: Desk, machines: [Machine]
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let all = machines.flatMap(\.sessions), known = machines.contains { !$0.isAsking && !$0.isLost }, lost = machines.count { $0.isLost || $0.isQuiet }, role = narrow ? Role.totalNarrow : .total
    VStack(alignment: .leading, spacing: 26) {
      HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
        if desk.level == .tasks { TaskFigures(desk: desk) } else {
        Text(known ? "\(all.count)" : "…").tracking(narrow ? -3 : -4).monospacedDigit().foregroundStyle(T.text).figures(role).contentTransition(.numericText()).moves(.easeOut(duration: 0.25), all.count)
        VStack(alignment: .leading, spacing: 0) {
          Txt(all.count == 1 ? "session" : L("session", "sessions"), .beside, T.text)
          Txt(machines.isEmpty ? L("กำลังถาม", "asking") : L("บน \(machines.count) เครื่อง", machines.count == 1 ? "on 1 computer" : "on \(machines.count) computers"), .beside.weight(.regular), T.text2).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.bottom, narrow ? 2 : 8)
        }
        Spacer(minLength: 8)
        Button { desk.start() } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !narrow { Text(L("เปิด session", "New session")) } } }.buttonStyle(Pill(kind: .primary, height: 44)).help("⌘N").accessibilityLabel(L("เปิด session", "New session")).disabled(!known).padding(.bottom, narrow ? 2 : 8)
      }.accessibilityElement(children: .contain)
      HStack(alignment: .center, spacing: 12) { FlowRow(spacing: narrow ? 18 : 26, line: 6) {
        ForEach([Mood.works, .done, .free, .needs], id: \.self) { m in
          let n = all.count(m), presses = m == .needs && n > 0
          HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(m.ink).frame(width: 8, height: 16)
            HStack(spacing: 5) { Txt("\(n)", .body.weight(.semibold), presses ? T.needsText : T.text); Txt(m.words, .body.weight(presses ? .semibold : .regular), presses ? T.needsText : T.text2) }
          }.fixedSize().accessibilityElement(children: .combine)
        }
        if lost > 0 { Txt(L("\(lost) เครื่องไม่ตอบ", lost == 1 ? "1 computer does not answer" : "\(lost) computers do not answer"), .body, T.danger).fixedSize() }
      }; if !all.isEmpty { Levels(desk: desk) } }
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

/// how far all of it is unfolded: the computers alone, their teams, or everybody
private struct Levels: View {
  let desk: Desk
  @Environment(\.isRoomy) private var roomy
  var body: some View {
    // with their words where there is room for them
    row(roomy).fixedSize()
  }
  private func row(_ words: Bool) -> some View {
    HStack(spacing: 2) {
      ForEach(Level.allCases, id: \.self) { l in
        let on = desk.level == l, asks = l == .tasks ? desk.notesForMe : 0
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.show(l) } } label: {
          HStack(spacing: 6) { Image(systemName: l.symbol).font(.system(size: 12.5, weight: .medium)); if words { Text(l.words).font(.system(size: Role.small.size, weight: .medium)).lineLimit(1).fixedSize() }; if asks > 0 { Text("\(asks)").font(.system(size: Role.small.size, weight: .bold)).monospacedDigit().foregroundStyle(T.needsText) } }
            .foregroundStyle(on ? T.text : T.text2).padding(.horizontal, words ? 11 : 10).frame(height: Hand.level).background { if on { Capsule().fill(T.chosen).shadow(color: .black.opacity(0.14), radius: 1, y: 1) } }.contentShape(Rectangle().inset(by: -5))
        }.buttonStyle(.plain).hand().help(l == .tasks ? L("สิ่งที่ต้องทำ และ issue ที่เปิดอยู่", "What there is to do, and the open issues") : l == .works ? L("แยกตามงาน ข้ามทุกเครื่อง", "By what one works on, across all computers") : L("กางถึงระดับ\(l.words)", "Unfold as far as \(l.words.lowercased())")).accessibilityLabel(asks > 0 ? L("\(l.words) รอคุณ \(asks)", "\(l.words), \(asks) waiting for you") : l.words).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.padding(2).background(T.ink(0.07), in: .capsule)
  }
}

/// who is in a folded team: a few faces, and how many more
struct Faces: View {
  let desk: Desk, sessions: [Session]
  var ground = T.well
  static let most = 6
  var body: some View {
    let first = sessions.prefix(Self.most), more = sessions.count - first.count
    HStack(spacing: 6) {
      HStack(spacing: -7) { ForEach(first) { s in FaceView(desk.face(s), size: Hand.tiny).padding(1.5).background(ground, in: .circle) } }
      if more > 0 { Txt("+\(more)", .small, T.text2).monospacedDigit().fixedSize() }
    }.accessibilityHidden(true)
  }
  static func width(_ n: Int) -> CGFloat { CGFloat(min(n, most)) * (Hand.tiny - 4) + (n > most ? 34 : 4) }
}

private struct MachineRow: View {
  let desk: Desk, m: Machine
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let open = desk.isOpen(m) && !m.busy.isEmpty
    VStack(spacing: 0) {
      Hover("machine:" + m.id) { over in
        HStack(spacing: 0) {
          Button { if !m.busy.isEmpty { desk.turn(m) } } label: { (narrow ? AnyView(tight(open)) : AnyView(wide(open))).padding(.leading, Lane.side).frame(maxHeight: .infinity).contentShape(Rectangle()) }
            .holdable().hand(!m.busy.isEmpty).calls(desk, m).accessibilityLabel("\(m.id), \(about), \(m.sessions.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          Plus(words: L("เปิด session บน \(m.id)", "New session on \(m.id)"), quiet: false) { desk.start(m, m.only) }.disabled(m.isLost || m.crews.isEmpty).padding(.leading, narrow ? 14 : 24).padding(.trailing, Lane.side)
        }.frame(height: narrow ? Hand.machine + 8 : Hand.machine).background(RoundedRectangle(cornerRadius: 14).fill(T.ink(over && !open ? 0.03 : 0)).padding(.vertical, 6))
      }
      if open {
        VStack(spacing: 0) { if let c = m.only { People(desk: desk, c: c).padding(.top, 4) } else { ForEach(m.busy) { CrewRow(desk: desk, m: m, c: $0) } } }.padding(.vertical, 6).background(T.well, in: .rect(cornerRadius: 16, style: .continuous)).padding(.bottom, 14)
      }
    }.overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
  }
  private func wide(_ open: Bool) -> some View {
    HStack(spacing: 0) {
      HStack(spacing: 0) { Chevron(open: open).opacity(m.busy.isEmpty ? 0 : 1); sign; VStack(alignment: .leading, spacing: 0) { Txt(m.id, .machine, T.text).lineLimit(1); aside }.padding(.leading, 12); Spacer(minLength: 8) }.frame(width: Lane.names)
      if m.isLost { why } else { Ticks(sessions: m.sessions, height: 26).overlay(alignment: .trailing) { if !open, let c = m.only { FacesBeside(desk: desk, c: c) } }.opacity(dim); count.frame(width: Lane.count, alignment: .trailing).opacity(dim) }
    }
  }
  private func tight(_ open: Bool) -> some View {
    HStack(spacing: 0) {
      Chevron(open: open).opacity(m.busy.isEmpty ? 0 : 1)
      sign.padding(.trailing, 12)
      VStack(alignment: .leading, spacing: 6) { HStack(alignment: .firstTextBaseline, spacing: 8) { Txt(m.id, .machine, T.text).lineLimit(1); aside }; if m.isLost { why } else { Ticks(sessions: m.sessions, height: 18).opacity(dim) } }
      if !m.isLost { count.fixedSize().padding(.leading, 14) }
    }
  }
  /// a laptop, a Mac mini, a PC: found with the eye before the name is read
  private var sign: some View {
    Image(systemName: m.symbol).font(.system(size: Lane.sign * 0.44, weight: .regular)).foregroundStyle(m.isLost ? T.text3 : T.text).frame(width: Lane.sign, height: Lane.sign).background(T.ink(0.07), in: .rect(cornerRadius: 12, style: .continuous)).opacity(m.isLost ? 0.6 : 1).accessibilityHidden(true)
  }
  private var aside: some View { Txt(about, .small, m.troubles.isEmpty ? T.text2 : T.danger).lineLimit(1) }
  private var dim: Double { m.isQuiet ? 0.4 : 1 }
  private var why: some View { Txt(Say.silence(m.troubles.first?.why ?? ""), .small, T.text2).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading) }
  private var count: some View { Txt(m.isAsking ? "…" : "\(m.sessions.count)", .count, T.text).monospacedDigit() }
  private var about: String {
    let n = m.busy.count, teams = m.only.map { c in let (name, user) = desk.called(c); return L("ทีม ", "team ") + [name, user].compactMap { $0 }.joined(separator: " ") } ?? L("\(n) ทีม", "\(n) teams")
    if m.isLost { return L("ติดต่อไม่ได้", "no answer") }
    if m.isQuiet, let q = m.accounts.lazy.compactMap(Say.quiet).first { return q }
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
    let open = desk.isOpen(c), called = desk.called(c)
    VStack(spacing: 0) {
      Hover("crew:" + c.id) { over in
        HStack(spacing: 0) {
          Button { desk.turn(c.id) } label: {
            HStack(spacing: 0) {
              HStack(spacing: 0) {
                Chevron(open: open)
                Image(systemName: "person.2").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2).frame(width: 28, alignment: .leading).accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: 6) { Txt(called.name, .crew, T.text).lineLimit(1).truncationMode(.middle); if let u = called.user { Txt(u, .small, T.text2).lineLimit(1).fixedSize() } }
                Spacer(minLength: 8)
              }.frame(width: narrow ? 176 : Lane.names)
              Ticks(sessions: c.sessions, height: narrow ? 14 : 18).overlay(alignment: .trailing) {
                if !open, !narrow { FacesBeside(desk: desk, c: c) }
              }
              Txt("\(c.sessions.count)", .crewCount, T.text).monospacedDigit().frame(width: narrow ? 34 : Lane.count, alignment: .trailing)
            }.padding(.leading, Lane.side).frame(maxHeight: .infinity).contentShape(Rectangle())
          }.holdable().hand().calls(desk, m, c).accessibilityLabel("\(called.name) \(called.user ?? ""), \(c.sessions.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          Plus(words: L("เปิด session ใน \(called.name) บน \(m.id)", "New session in \(called.name) on \(m.id)"), quiet: true) { desk.start(m, c) }.padding(.leading, narrow ? 14 : 24).padding(.trailing, Lane.side)
        }.frame(height: Hand.crew).background(T.ink(over ? 0.03 : 0))
      }
      if open { People(desk: desk, c: c) }
    }
  }
}

/// A work: on which computers and in which accounts it runs, and under it whoever is at work there or waits for the person. A click, or the button beneath them,
/// brings everybody
private struct WorkRow: View {
  let desk: Desk, w: Work
  @Environment(\.isNarrow) private var narrow
  @State private var asks = false
  @State private var typed = ""
  var body: some View {
    let open = desk.isOpen(w), n = w.hosts.count, active = w.sessions.filter { [.needs, .works].contains(Mood($0)) }, rest = w.all.count - active.count, about = w.hosts.joined(separator: ", ") + " · " + w.users.joined(separator: ", ")
    VStack(spacing: 0) {
      Hover(w.id) { over in
        HStack(spacing: 0) {
        Button { desk.turn(w.id) } label: {
          HStack(spacing: 0) {
            HStack(spacing: 0) {
              Chevron(open: open)
              VStack(alignment: .leading, spacing: 0) { Txt(w.name, .crew, T.text).lineLimit(1).truncationMode(.middle); Txt(about, .small, T.text2).lineLimit(1) }
              Spacer(minLength: 8)
            }.frame(width: narrow ? 176 : Lane.names)
            Ticks(sessions: w.sessions, height: narrow ? 18 : 26)
            if !narrow { Txt(L("\(n) เครื่อง", n == 1 ? "1 computer" : "\(n) computers"), .small, T.text2).fixedSize().padding(.leading, 12) }
            Txt("\(w.all.count)", .count, T.text).monospacedDigit().frame(width: narrow ? 48 : Lane.count, alignment: .trailing)
          }.padding(.leading, Lane.side).frame(maxHeight: .infinity).contentShape(Rectangle())
        }.holdable().hand().calls(desk, w).accessibilityLabel("\(w.name), \(about), \(w.all.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          more.padding(.leading, narrow ? 6 : 16).padding(.trailing, narrow ? 4 : Lane.side)
        }.frame(height: Hand.machine).background(RoundedRectangle(cornerRadius: 14).fill(T.ink(over && !open ? 0.03 : 0)).padding(.vertical, 6))
      }
      .alert(L("ตั้งชื่องาน", "Name this work"), isPresented: $asks) {
        TextField(w.name, text: $typed); Button(L("ตกลง", "OK")) { desk.name(w, typed) }; Button(L("ยกเลิก", "Cancel"), role: .cancel) {}
      } message: { Text(L("ถ้าใช้ชื่อเดียวกับงานอื่น สองงานจะรวมเป็นแถวเดียว", "With the name of another work the two become one row.")) }
      if !open, !active.isEmpty {
        let names = desk.names
        VStack(alignment: .leading, spacing: 10) {
          // (wider than the others: they say where, too)
          Tiles(least: Lane.tile + 60, gap: 8) { ForEach(active) { Tile(desk: desk, s: $0, name: names[$0.id] ?? $0.soul, at: desk.at($0)).id($0.id) } }
          if rest > 0 { turner(L("โชว์อีก \(rest)", "Show \(rest) more")) }
        }.padding(.horizontal, narrow ? 10 : Lane.side).padding(.vertical, 12).background(T.well, in: .rect(cornerRadius: 16, style: .continuous)).padding(.bottom, 14)
      }
      if open {
        let names = desk.names, places = w.places(desk)
        VStack(alignment: .leading, spacing: 12) {
          ForEach(places, id: \.sessions[0].place) { p in
            let folded = places.count > 1 && desk.isFolded(w, p.sessions[0])
            VStack(alignment: .leading, spacing: 8) {
              // the computer before its team. (In one place only: the row above has said where)
              if places.count > 1 {
                Button { desk.turn(Desk.fold(w, p.sessions[0])) } label: {
                  HStack(spacing: 7) {
                    Chevron(open: !folded)
                    Image(systemName: desk.symbol(of: p.sessions[0])).font(.system(size: 13)).foregroundStyle(T.text2).frame(width: 20).accessibilityHidden(true)
                    Txt(p.at, .row, T.text).lineLimit(1).fixedSize()
                    Txt(p.team, .row.weight(.regular), T.text2).lineLimit(1); Txt("\(p.sessions.count)", .small, T.text2).monospacedDigit()
                    Ticks(sessions: p.sessions, height: 10).frame(maxWidth: 160)
                    Spacer(minLength: 0)
                  }.frame(minHeight: Hand.level + 4).contentShape(Rectangle())
                }.holdable().hand().accessibilityLabel("\(p.at) \(p.team), \(p.sessions.count) session").accessibilityValue(folded ? "" : L("กางอยู่", "unfolded")).accessibilityAddTraits(.isHeader)
              }
              if !folded { Tiles(least: Lane.tile, gap: 8) { ForEach(p.sessions) { Tile(desk: desk, s: $0, name: names[$0.id] ?? $0.soul).id($0.id) } } }
            }
          }
          if !active.isEmpty, rest > 0 { turner(L("เฉพาะที่ทำงานอยู่", "Only those at work")) }
        }.padding(.horizontal, narrow ? 10 : Lane.side).padding(.vertical, 12).background(T.well, in: .rect(cornerRadius: 16, style: .continuous)).padding(.bottom, 14)
      }
    }.overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
  }
  private func turner(_ words: String) -> some View {
    Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.turn(w.id) } } label: { Text(words) }
      .buttonStyle(Pill(kind: .quiet, height: Hand.level + 6)).accessibilityLabel("\(words), \(w.name)")
  }
  /// a name of one's own, one row with another work, or apart again
  private var more: some View {
    let others = desk.works.filter { $0.id != w.id && !$0.owners.contains("") }
    return Menu {
      Button { typed = w.name; asks = true } label: { Label(L("ตั้งชื่อ…", "Name…"), systemImage: "pencil") }
      if !others.isEmpty { Menu { ForEach(others) { o in Button(o.name) { desk.name(w, o.name) } } } label: { Label(L("รวมเข้ากับ", "Join to"), systemImage: "arrow.triangle.merge") } }
      if w.isNamed { Button { desk.name(w, nil) } label: { Label(w.owners.count > 1 ? L("แยกออกเหมือนเดิม", "Take apart") : L("ใช้ชื่อเดิม", "Its own name again"), systemImage: "arrow.uturn.backward") } }
    } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(T.text2).frame(width: Hand.level + 4, height: Hand.level + 4).contentShape(Rectangle()) }
      .menuIndicator(.hidden).buttonStyle(.plain).fixedSize().accessibilityLabel(L("ชื่อและการรวมของ \(w.name)", "Name or join \(w.name)")).opacity(w.owners.contains("") ? 0 : 1).disabled(w.owners.contains(""))
  }
}

/// Everybody in a team, each in a box. Where the same team runs on other computers, too, those stand above them, and one looks at one of them or at all
private struct People: View {
  let desk: Desk, c: Crew
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    // (unfolded as far as everybody the page has all of them anyway)
    let names = desk.names, team = desk.level == .sessions ? [] : desk.team(of: c), side = desk.side(of: c), one = team.first { $0.id == side }, isAll = side.isEmpty && !team.isEmpty
    let people = isAll ? team.flatMap(\.sessions).sorted(names: names) : (one ?? c).sessions, isOwn = !isAll && (one ?? c).id == c.id
    VStack(alignment: .leading, spacing: 14) {
      if !team.isEmpty { Computers(desk: desk, c: c, team: team, side: isAll ? "" : (one ?? c).id) }
      if let one, one.sessions.isEmpty {
        HStack(spacing: 12) {
          Txt(L("ยังไม่มีใครใน \(one.session) บน \(desk.at(one))", "Nobody is in \(one.session) on \(desk.at(one)) yet"), .body, T.text2).lineLimit(1)
          Button(L("เปิด session", "New session")) { if let m = desk.machines.first(where: { $0.id == one.host }) { desk.start(m, one) } }.buttonStyle(Pill(kind: .quiet, height: Hand.level + 6))
        }.frame(minHeight: Hand.tile)
      }
      // (somebody may stand under two rows then: only one of them can be scrolled to)
      Tiles(least: Lane.tile + (isAll ? 60 : 0), gap: 8) { ForEach(people) { s in Tile(desk: desk, s: s, name: names[s.id] ?? s.soul, at: isAll ? desk.at(s) : nil).id(isOwn ? s.id : c.id + " " + s.id) } }
    }.padding(.horizontal, narrow ? 10 : Lane.side).padding(.top, team.isEmpty ? 0 : 6).padding(.bottom, 10)
  }
}
/// The computers a team runs on, round like the places of an oracle, each with a ring in the colour of what presses most there, and how many are in it. First all of them:
/// the number in that one is how many computers there are
private struct Computers: View {
  let desk: Desk, c: Crew, team: [Crew], side: String
  var body: some View {
    let hosts = Set(team.map(\.host)).count, all = team.flatMap(\.sessions)
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: 4) {
        one("", L("ทั้งหมด", "All"), all, L("\(c.session) ทั้งหมด \(hosts) เครื่อง", "\(c.session) on all \(hosts) computers")) { ink in Text("\(hosts)").font(.system(size: Hand.host * 0.38, weight: .semibold)).monospacedDigit().foregroundStyle(ink) }
        ForEach(team) { t in one(t.id, desk.at(t), t.sessions, L("\(c.session) บน \(desk.at(t))", "\(c.session) on \(desk.at(t))")) { ink in Image(systemName: desk.symbol(of: t.host)).font(.system(size: Hand.host * 0.34)).foregroundStyle(ink) } }
      }.thinScrollers()
    }.scrollIndicators(.hidden).padding(.leading, -(Hand.host * 0.28)).fixedSize(horizontal: false, vertical: true)
  }
  private func one(_ id: String, _ name: String, _ who: [Session], _ words: String, _ sign: (Color) -> some View) -> some View {
    let on = side == id, mood = who.map(Mood.init).min { $0.rawValue < $1.rawValue }
    return Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.look(at: id, of: c) } } label: {
      VStack(spacing: 5) {
        Circle().fill(on ? AnyShapeStyle(T.text) : AnyShapeStyle(LinearGradient(colors: [T.moonTop, T.moonLow], startPoint: .top, endPoint: .bottom))).frame(width: Hand.host, height: Hand.host)
          .overlay { sign(on ? T.onText : T.text) }
          .overlay { if let mood { Circle().strokeBorder(mood.ink, lineWidth: 2.5); if mood == .works { SpinArc(mood.ink, width: 2.5, part: 0.6, seconds: 1.8) } } }
        HStack(spacing: 4) { Txt(name, .small.weight(on ? .bold : .medium), T.text).lineLimit(1); Txt("\(who.count)", .small, T.text2).monospacedDigit() }
      }.frame(minWidth: Hand.host * 1.56).opacity(who.isEmpty && !on ? 0.5 : 1).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(words).accessibilityLabel("\(words), \(who.count) session").accessibilityAddTraits(on ? .isSelected : [])
  }
}
/// some of those who are in a folded team, at the end of its ticks, where there is room for them
private struct FacesBeside: View {
  let desk: Desk, c: Crew
  var body: some View {
    GeometryReader { g in if g.size.width > CGFloat(c.sessions.count) * 10 + Faces.width(c.sessions.count) + 12 { Faces(desk: desk, sessions: c.sessions).frame(width: g.size.width, height: g.size.height, alignment: .trailing) } }
  }
}

/// One session: whose it is, what it does and what it is about; at: where, if nothing above it says so. A click brings it to the corner, to be read; held, it shows all
/// its places
private struct Tile: View {
  let desk: Desk, s: Session, name: String
  var at: String? = nil
  var body: some View {
    let mood = Mood(s), fresh = desk.fresh == s.id, looked = desk.isLooked(s), about = s.about(desk.me)
    Hover("session:" + s.id) { over in
      Button { desk.look(s) } label: {
        HStack(spacing: 11) {
          FaceView(desk.face(s), size: Lane.face)
            // at work: a ring that turns. (The window server turns it, not this app)
            .overlay { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.35, seconds: 1.6).padding(-4) } }
            .overlay(alignment: .bottomTrailing) { if mood != .works { Circle().fill(mood.ink).frame(width: 9, height: 9).padding(2).background(fresh ? T.picked : T.tile, in: .circle).offset(x: 3, y: 3) } }
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) { Txt(name, .row, T.text).lineLimit(1).truncationMode(.middle); if desk.isPinned(s) { Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(T.text2).accessibilityLabel(L("ปักหมุดไว้", "Pinned")) } }
            // (the colour says what it does: its words stand here only where there is nothing better to tell, or where somebody has to come)
            Txt(mood == .needs || about.isEmpty ? mood.words : about, .small.weight(mood == .needs ? .semibold : .regular), mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1)
          }
          Spacer(minLength: 0)
          if let at { Txt(at, .small, T.text2).lineLimit(1).fixedSize() }
        }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: Hand.tile, alignment: .leading).background(fresh ? T.picked : T.tile, in: .rect(cornerRadius: 13, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(T.ink(over ? 0.05 : 0)).strokeBorder(T.ink(looked ? 0.3 : 0), lineWidth: 1.5)).contentShape(.rect(cornerRadius: 13, style: .continuous))
      }.holdable().hand().holds(desk, s).help("\(s.place) · \(s.pane)\n\(s.title)\n\(s.cwd)").accessibilityLabel([name, mood.words, about, at ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
    }
  }
}

/// boxes of one width, as many beside each other as fit
struct Tiles: Layout {
  let least: CGFloat, gap: CGFloat
  private func columns(_ w: CGFloat) -> (Int, CGFloat) { let n = max(1, Int((w + gap) / (least + gap))); return (n, (w - CGFloat(n - 1) * gap) / CGFloat(n)) }
  func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = p.width ?? 600, (n, one) = columns(w), high = subviews.map { $0.sizeThatFits(ProposedViewSize(width: one, height: nil)).height }.max() ?? 0, lines = (subviews.count + n - 1) / n
    return CGSize(width: w, height: CGFloat(lines) * high + CGFloat(max(0, lines - 1)) * gap)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let (n, one) = columns(b.width), lines = max(1, (subviews.count + n - 1) / n), high = (b.height - CGFloat(lines - 1) * gap) / CGFloat(lines)
    for (i, s) in subviews.enumerated() { s.place(at: CGPoint(x: b.minX + CGFloat(i % n) * (one + gap), y: b.minY + CGFloat(i / n) * (high + gap)), proposal: ProposedViewSize(width: one, height: high)) }
  }
}
