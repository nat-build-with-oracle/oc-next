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
  @State private var heal: CGFloat = 0
  var body: some View {
    let all = desk.rows(under: over), pins = desk.pinsAside ? [] : desk.pins, isList = desk.page.isList
    GeometryReader { g in
      // whoever is looked at stands beside the page, not on it
      let ground = desk.under(g.size.width), isGone = desk.ground(g.size.width).isFull, room = g.size.width - ground.taken, gut = desk.gutters(room), width = room - gut.left - gut.right, narrow = room < 600, slim = width < 480 || g.size.height < 420
      VStack(spacing: 0) {
        top()
        if !pins.isEmpty, !(slim && Hand.hasTouch && desk.list == .canvas) { PinBar(desk: desk, pins: pins) }
        ScrollViewReader { to in
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              Color.clear.frame(height: 0).id("top")
              // (both as wide as on every other page, also over a canvas or a board that takes the whole window: nothing of them moves when one goes there)
              VStack(alignment: .leading, spacing: 0) {
                Summary(desk: desk, machines: all, width: width).padding(.top, pins.isEmpty ? 0 : 12)
                if desk.list != nil, desk.list != .canvas { Working(desk: desk, width: min(1100, width)) }
                if desk.page.isList { SoundingLine(desk: desk); SmartLine(desk: desk) }
              }.frame(maxWidth: 1100).frame(maxWidth: .infinity)
              // (what the person has put there, on the first page alone. All of them live in Apps)
              if desk.isFirst { PluginTiles(desk: desk, width: width) }
              VStack(spacing: 0) { if desk.list == .works { ForEach(desk.works) { WorkRow(desk: desk, w: $0) } } else if isList { ForEach(all) { MachineRow(desk: desk, m: $0) } } }.padding(.horizontal, narrow ? 8 : 24).onHover { over = $0 }
              if desk.list == .tasks { TasksPage(desk: desk) }
              if desk.list == .canvas { SlatePage(desk: desk, wide: min(1680, width), tall: max(360, g.size.height - (slim ? 170 : pins.isEmpty ? 276 : 340))) }
              if desk.page == .apps { AppsPage(desk: desk, width: min(1100, width)) }
              if case .pack(let id) = desk.page { PackPage(desk: desk, id: id, width: min(1100, width)).id(id) }
              if !all.isEmpty { foot(narrow) }
            }.overlayPreferenceValue(FaceSpots.self) { Flight(desk: desk, spots: $0) }.frame(minWidth: 0, maxWidth: desk.list == .tasks && desk.pad.isBoard || desk.list == .canvas ? 1680 : 1100, alignment: .leading).frame(minWidth: 0, maxWidth: .infinity).thinScrollers()
              // (on a Mac it belongs to the page: what stands in a margin of AppKit's scroll view takes no click there, and that was every line at the foot of the window)
              #if os(macOS)
              .padding(.bottom, desk.covers(ground))
              #endif
          }
          #if os(iOS)
          .contentMargins(.bottom, desk.covers(ground), for: .scrollContent)
          #endif
          .onChange(of: desk.reach.board.looked, initial: true) { desk.reread(); desk.looksAtSlates() }.onChange(of: desk.reach.board.souls) { desk.seesWhoStops() }
          // (from one list to another it stays as deep as it was. What is about something else begins at its top; on a phone every page does: there the place on the last one says nothing)
          .onChange(of: desk.page) { was, now in if desk.fresh == nil, !was.isList || !now.isList || narrow && Hand.hasTouch { to.scrollTo("top", anchor: .top) }; if now != .apps { AppFind.one.close() } }
          // (the page does not move for a keyboard, and on a phone that one lies over the field)
          .onChange(of: desk.pad.isJotting) { if desk.pad.isJotting, narrow, Hand.hasTouch { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { to.scrollTo("jot", anchor: UnitPoint(x: 0.5, y: 0.03)) } } }
          .onChange(of: desk.isFirst, initial: true) { if desk.isFirst { desk.comesHome() } }
          .onChange(of: desk.homes) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { to.scrollTo("top", anchor: .top) } }
          .onChange(of: desk.packs.filter(\.isPlaced).map(\.id), initial: true) { desk.settle() }
          // (one that was taken out or switched off meanwhile has no page any more)
          .onChange(of: desk.shelf.all) { desk.settle(); if case .pack(let id) = desk.page, !desk.shelf.all.isEmpty, desk.pack(id)?.page == nil { desk.show(.apps) } }
          // (what was activated or put back stands among the tiles on top. The button for it is far below)
          // (a moment later: its tile has only just come)
          .onChange(of: desk.shelf.lit) { if desk.page == .apps, let id = desk.shelf.lit { Task { try? await Task.sleep(for: .milliseconds(80)); withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.35)) { to.scrollTo("tile " + id, anchor: .center) } } } }
          .onChange(of: desk.fresh) { if let f = desk.fresh { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { to.scrollTo(f, anchor: .center) } } }
        }
      }.overlay { if desk.list == .tasks, desk.pad.isOver { BoardOver(desk: desk) } }.padding(.leading, ground.left + gut.left + heal).padding(.trailing, ground.right + gut.right).opacity(isGone ? 0 : 1).allowsHitTesting(!isGone).accessibilityHidden(isGone).moves(.spring(duration: 0.34, bounce: 0.06), "\(ground) \(isGone) \(gut)")
        // (Seen on 31 Dec 2026: a card was drawn from the left to the right, and the page stood where it had been, half under it. An animation that was broken off leaves its last picture. So a
        // moment after every such way the page is laid once more, without one)
        .task(id: "\(ground) \(gut)") { try? await Task.sleep(for: .seconds(0.6)); guard !Task.isCancelled else { return }; var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { heal = heal == 0 ? 0.02 : 0 } }
        .environment(\.isNarrow, narrow).environment(\.isSlim, slim).environment(\.isRoomy, width >= 900)
    }
  }
  private func foot(_ narrow: Bool) -> some View {
    let isList = desk.page.isList
    return HStack { if isList { Txt(L("หนึ่งขีด = หนึ่ง session", "One tick = one session"), .small, T.text2) }; Spacer(minLength: 12); if let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, !v.isEmpty { Txt(v, .small, T.text2).textSelection(.enabled) }; if !narrow { Spacer(minLength: 12) }; if !narrow, isList { Txt(L("กดเครื่องหรือทีมเพื่อกาง กดค้างเพื่อส่งถึงทุกคน", Hand.hasTouch ? "Tap a computer or a team to open it, hold it to message everybody" : "Click a computer or a team to open it, hold it to message everybody"), .small, T.text2) } }
      .padding(.horizontal, narrow ? 24 : 40).padding(.top, 22).padding(.bottom, 26)
  }
}

/// the one number, what they all do, and the way to one more; and the bar. The same on every page: only the number is the page's own
private struct Summary: View {
  let desk: Desk, machines: [Machine], width: CGFloat
  @Environment(\.isNarrow) private var narrow
  @Environment(\.isSlim) private var slim
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    // (on a phone whose canvas it is stands in the bar over the page, and the button for the thumb goes to the other pages)
    if slim, Hand.hasTouch, desk.list == .canvas { SlateFaces(desk: desk).padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 14) } else { whole }
  }
  @ViewBuilder private var whole: some View {
    let all = machines.flatMap(\.sessions), known = machines.contains { !$0.isAsking && !$0.isLost }, lost = machines.count { $0.isLost || $0.isQuiet }, role = narrow ? Role.totalNarrow : .total
    let plan = BarPlan(desk.bar, moods: MoodLine.widths(all, lost, reader), width: width), inside = min(1100, width) - 2 * BarPlan.side(narrow), app: String? = if case .pack(let id) = desk.page { id } else { nil }, isApps = desk.page == .apps, isCanvas = desk.list == .canvas
    VStack(alignment: .leading, spacing: narrow ? 16 : 26) {
      if narrow, let app { AppSign(desk: desk, id: app).padding(.bottom, -8) }
      HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
        if desk.list == .tasks { TaskFigures(desk: desk) } else if isCanvas { SlateFigures(desk: desk) } else if desk.list == nil { PageFigures(desk: desk, room: inside - (narrow || app == nil ? 0 : AppSign.width(desk.pack(app!), app!) + 16)) } else {
        Text(known ? "\(all.count)" : "…").tracking(narrow ? -3 : -4).foregroundStyle(T.text).figures(role).contentTransition(.numericText()).moves(.easeOut(duration: 0.25), all.count)
        VStack(alignment: .leading, spacing: 0) {
          Txt(all.count == 1 ? "session" : L("session", "sessions"), .beside, T.text).lineLimit(1).minimumScaleFactor(0.7)
          Txt(machines.isEmpty ? L("กำลังถาม", "asking") : L("บน \(machines.count) เครื่อง", machines.count == 1 ? "on 1 computer" : "on \(machines.count) computers"), .beside.weight(.regular), T.text2).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.bottom, narrow ? 2 : 8)
        }
        Spacer(minLength: 8)
          // (it stands with the pins; where there are none, here. On a phone that is at home already there is no room for it)
        if desk.pinsAside || desk.pins.isEmpty, !(width < 440 && desk.isFirst) { HomeButton(desk: desk, size: narrow ? 36 : 44).padding(.trailing, narrow ? -2 : 2).padding(.bottom, narrow ? 2 : 8) }
        if let app {
          // (without a number of its own its icon and name stand at the left already)
          if !narrow, desk.shelf.view(app, .page).map({ $0.parts?.head != nil }) ?? (desk.pack(app) != nil) { AppSign(desk: desk, id: app).padding(.bottom, 8) }
        } else if isApps {
          HStack(spacing: 8) { if narrow { FindButton() }; NewApp(desk: desk) }.padding(.bottom, narrow ? 2 : 8)
        } else if isCanvas { SlateAdd(desk: desk).padding(.bottom, narrow ? 2 : 8) }
        else { HStack(spacing: 8) { if known { SeekButton(desk: desk) }; Button { desk.start() } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !narrow { Text(L("เปิด session", "New session")) } } }.buttonStyle(Pill(kind: .primary, height: 44)).help("⌘N").accessibilityLabel(L("เปิด session", "New session")).disabled(!known) }.padding(.bottom, narrow ? 2 : 8) }
      }.accessibilityElement(children: .contain)
      if narrow {
        if isCanvas { SlateFaces(desk: desk) } else if !isApps { MoodLine(all: all, lost: lost, isShort: app != nil) }
        if isApps, AppFind.one.isOpen { FindField(desk: desk) } else if !all.isEmpty { PackSwitch(desk: desk, plan: plan) }
      } else {
        // (in Apps the field stands where the moods are, on the page of canvases the faces, and as high: so the bar never goes up or down)
        let moods = MoodLine(all: all, lost: lost).opacity(isApps || isCanvas ? 0 : 1).accessibilityHidden(isApps || isCanvas).frame(width: plan.isBelow ? nil : max(0, plan.beside), alignment: .leading).frame(maxWidth: plan.isBelow ? .infinity : nil, alignment: .leading)
          .overlay(alignment: .leading) { if isApps { FindField(desk: desk).frame(maxWidth: 440) } else if isCanvas { SlateFaces(desk: desk).padding(.trailing, plan.isBelow ? 0 : 8) } }
        if plan.isBelow { moods; if !all.isEmpty { PackSwitch(desk: desk, plan: plan) } }
        else { HStack(alignment: .center, spacing: 0) { moods; Spacer(minLength: 0); if !all.isEmpty { PackSwitch(desk: desk, plan: plan) } } }
      }
    }.padding(.horizontal, BarPlan.side(narrow)).padding(.bottom, narrow ? 18 : 26)
  }
}
/// on a phone the field to find one by its name comes in the place of the bar, when it is asked for
private struct FindButton: View {
  var body: some View {
    if !AppFind.one.isOpen {
      Button { AppFind.one.isOpen = true; AppFind.one.wantsKeys = true } label: { Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold)).foregroundStyle(T.text).frame(width: 44, height: 44).background(T.ink(0.08), in: .circle).contentShape(Circle()) }
        .buttonStyle(.plain).hand().accessibilityLabel(L("หาแอป", "Find an app"))
    }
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
    }.frame(height: height)
    // (those at work stand together: one light behind them all)
    .background(alignment: .leading) {
      let n = moods.count { $0 == .works }, before = moods.count { $0 == .needs }
      if n > 0 { GeometryReader { g in let pitch = min(10, g.size.width / CGFloat(max(1, moods.count))); Glow(T.works).frame(width: max(2, CGFloat(n) * pitch - pitch * 0.3), height: height).offset(x: CGFloat(before) * pitch) }.allowsHitTesting(false) }
    }.accessibilityElement().accessibilityLabel(Mood.allCases.filter { m in moods.contains(m) }.map { m in "\(moods.count { $0 == m }) \(m.words)" }.joined(separator: ", "))
  }
}

/// who is in a folded team: a few faces, and how many more
struct Faces: View {
  let desk: Desk, sessions: [Session]
  var ground = T.well, most = Self.most
  static let most = 6
  var body: some View {
    let first = sessions.prefix(most), more = sessions.count - first.count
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
    // (the last line tells who sleeps in teams that are folded or have nobody else)
    let some = !m.busy.isEmpty || !m.asleep.isEmpty, open = desk.isOpen(m) && some, asleep = m.crews.filter { $0.sessions.isEmpty || !desk.isOpen($0) }.flatMap(\.asleep)
    VStack(spacing: 0) {
      Hover("machine:" + m.id) { over in
        HStack(spacing: 0) {
          Button { if some { desk.turn(m) } } label: { (narrow ? AnyView(tight(open)) : AnyView(wide(open))).padding(.leading, Lane.side).frame(maxHeight: .infinity).contentShape(Rectangle()) }
            .holdable().hand(some).calls(desk, m).accessibilityLabel("\(m.id), \(about), \(m.sessions.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          FreeMoon(desk: desk, all: m.sessions, title: m.id)
          Plus(words: L("เปิด session บน \(m.id)", "New session on \(m.id)"), quiet: false) { desk.start(m, m.only) }.disabled(m.isLost || m.crews.isEmpty).padding(.leading, narrow ? 2 : 6).padding(.trailing, Lane.side)
        }.frame(height: narrow ? Hand.machine + 8 : Hand.machine).background(RoundedRectangle(cornerRadius: 14).fill(T.ink(over && !open ? 0.03 : 0)).padding(.vertical, 6))
          .swiped(desk, "machine:" + m.id, desk.deeds(m.sessions, m.id, call: { desk.call(m) }, start: m.isLost || m.crews.isEmpty ? nil : { desk.start(m, m.only) }))
      }
      if open {
        VStack(spacing: 0) { if let c = m.only { People(desk: desk, c: c).padding(.top, 4) } else { ForEach(m.busy) { CrewRow(desk: desk, m: m, c: $0) } }; AsleepLine(desk: desk, key: m.id, all: asleep).padding(.horizontal, narrow ? 10 : Lane.side).padding(.vertical, 4) }.padding(.vertical, 6).background(T.well, in: .rect(cornerRadius: 16, style: .continuous)).padding(.bottom, 14)
      }
    }.overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
  }
  private func wide(_ open: Bool) -> some View {
    HStack(spacing: 0) {
      HStack(spacing: 0) { Chevron(open: open).opacity(m.busy.isEmpty && m.asleep.isEmpty ? 0 : 1); sign; VStack(alignment: .leading, spacing: 0) { Txt(m.id, .machine, T.text).lineLimit(1); aside }.padding(.leading, 12); Spacer(minLength: 8) }.frame(width: Lane.names)
      if m.isLost { why } else { Ticks(sessions: m.sessions, height: 26).overlay(alignment: .trailing) { if !open, let c = m.only { FacesBeside(desk: desk, c: c) } }.opacity(dim); count.frame(width: Lane.count, alignment: .trailing).opacity(dim) }
    }
  }
  private func tight(_ open: Bool) -> some View {
    HStack(spacing: 0) {
      Chevron(open: open).opacity(m.busy.isEmpty && m.asleep.isEmpty ? 0 : 1)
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
          FreeMoon(desk: desk, all: c.sessions, title: L("\(c.session) บน \(m.id)", "\(c.session) on \(m.id)"))
          Plus(words: L("เปิด session ใน \(called.name) บน \(m.id)", "New session in \(called.name) on \(m.id)"), quiet: true) { desk.start(m, c) }.padding(.leading, narrow ? 2 : 6).padding(.trailing, Lane.side)
        }.frame(height: Hand.crew).background(T.ink(over ? 0.03 : 0))
          .swiped(desk, "crew:" + c.id, desk.deeds(c.sessions, L("\(c.session) บน \(m.id)", "\(c.session) on \(m.id)"), call: { desk.call(m, c) }, start: { desk.start(m, c) }))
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
          .swiped(desk, "work:" + w.id, desk.deeds(w.sessions, w.name, call: { desk.call(w) }, start: nil))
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
          AsleepLine(desk: desk, key: w.id, all: w.asleep, at: true)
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
      AsleepLine(desk: desk, key: c.id, all: isAll ? team.flatMap(\.asleep) : (one ?? c).asleep, at: isAll)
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
          else if [.done, .free].contains(mood), case let h = desk.heard(s), h > 0 { Txt(Resting.since(h), .small, T.text3).monospacedDigit().lineLimit(1).fixedSize() }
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
