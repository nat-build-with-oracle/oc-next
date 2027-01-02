import OracleCore
import OracleKit
import SwiftUI

/// where things stand in a row: the ticks of a computer and of its herdr sessions begin on one line
enum Lane {
  /// what lies in something else is moved in so far
  static func nest(_ narrow: Bool) -> CGFloat { narrow ? 12 : side + chevron }
  /// and there its own edge is so wide that its name begins where that of the computer does: after a sign of 28 instead of one of `sign` with 12 behind it
  static func edge(_ inset: CGFloat) -> CGFloat { inset == side + chevron ? side + chevron + sign + 12 - inset - chevron - 28 : side }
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
    let all = desk.rows(under: over || Boot.shared.nav.hovered == "page"), pins = desk.pinsAside ? [] : desk.pins, isList = desk.page.isList && desk.pile == nil
    GeometryReader { g in
      // whoever is looked at stands beside the page, not on it
      let ground = desk.under(g.size.width), isGone = desk.ground(g.size.width).isFull, width = g.size.width - ground.taken, narrow = width < 600, slim = width < 480 || g.size.height < 420
      VStack(spacing: 0) {
        top()
        if !pins.isEmpty, !(slim && Hand.hasTouch && desk.list == .canvas) { PinBar(desk: desk, pins: pins) }
        ScrollViewReader { to in
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              Color.clear.frame(height: 0).id("top")
              #if os(iOS)
              if desk.showsWait { WaitPage(desk: desk, high: max(300, g.size.height - 190)).transition(.opacity) }
              #endif
              if !desk.showsWait {
              // (both as wide as on every other page, also over a canvas or a board that takes the whole window: nothing of them moves when one goes there)
              VStack(alignment: .leading, spacing: 0) {
                Summary(desk: desk, machines: all, width: width).headText(desk.isPhone ? .xxLarge : .accessibility5).padding(.top, pins.isEmpty ? 0 : 12)
                // (on every page, because whoever forgot it is at something else; and over those at work: on a phone nobody would see it under them)
                ForEach(desk.sharesApart) { ShareStrip(desk: desk, sh: $0).background(T.well, in: .rect(cornerRadius: 18, style: .continuous)).padding(.horizontal, narrow ? 12 : 24).padding(.bottom, 16) }
                if desk.list != nil, desk.list != .canvas, desk.list?.isApp != true { Working(desk: desk, width: min(1100, width)).headText(desk.isPhone ? .xLarge : .accessibility5) }
                if isList { if desk.showsRooms { RoomsLine(desk: desk) }; SoundingLine(desk: desk); SmartLine(desk: desk) }
              }.frame(maxWidth: 1100).frame(maxWidth: .infinity)
              // (what the person has put there, on the first page alone. All of them live in Apps)
              if desk.isFirst, desk.pile == nil { PluginTiles(desk: desk, width: width) }
              if let p = desk.pile { UnreadPage(desk: desk, pile: p) }
              #if os(macOS)
              let lacks = isList ? Missing(all) : nil, rows = lacks == .herdr ? all.filter { !$0.isHere } : all
              if let lacks { MissingCard(what: lacks) }
              #else
              let rows = all
              #endif
              VStack(spacing: 0) { if isList, desk.list == .works { ForEach(desk.works) { WorkRow(desk: desk, w: $0) } } else if isList { if !rows.isEmpty { FoldKeys(desk: desk) }; ForEach(rows) { MachineRow(desk: desk, m: $0) } } }.headText(desk.isPhone ? .xLarge : .accessibility5).padding(.horizontal, narrow ? 8 : 24).onHover { over = $0 }
              if desk.list == .tasks { TasksPage(desk: desk) }
              if desk.list == .canvas { SlatePage(desk: desk, wide: min(1680, width), tall: max(360, g.size.height - (slim ? 170 : pins.isEmpty ? 276 : 340))) }
              if desk.list == .rooms { RoomsPage(desk: desk, width: min(1100, width)) }
              if desk.list == .voice { VoicePage(desk: desk, width: min(1100, width), tall: max(260, g.size.height - (slim ? 520 : 490) - (pins.isEmpty ? 0 : 64))) }
              if desk.list == .ranks { RanksPage(desk: desk) }
              if desk.page == .apps { AppsPage(desk: desk, width: min(1100, width)) }
              if case .pack(let id) = desk.page { PackPage(desk: desk, id: id, width: min(1100, width)).id(id) }
              if !all.isEmpty { foot(narrow) }
              }
            }.overlayPreferenceValue(FaceSpots.self) { Flight(desk: desk, spots: $0) }.frame(minWidth: 0, maxWidth: desk.list == .tasks && desk.pad.isBoard && !desk.pad.isSplit || desk.list == .canvas ? 1680 : 1100, alignment: .leading).frame(minWidth: 0, maxWidth: .infinity).thinScrollers()
              // (on a Mac it belongs to the page: what stands in a margin of AppKit's scroll view takes no click there, and that was every line at the foot of the window)
              #if os(macOS)
              .padding(.bottom, desk.covers(ground))
              #endif
          }
          #if os(iOS)
          .modifier(PullFind(desk: desk, isOff: desk.list == .canvas))
          .contentMargins(.bottom, desk.covers(ground), for: .scrollContent)
          #endif
          .onChange(of: desk.reach.board.looked, initial: true) { desk.reread(); desk.looksAtSlates() }.onChange(of: desk.reach.board.souls) { desk.seesWhoStops() }
          // (from one list to another it stays as deep as it was. What is about something else begins at its top; on a phone every page does: there the place on the last one says nothing)
          .onChange(of: desk.page) { was, now in if desk.fresh == nil, !was.isList || !now.isList || narrow && Hand.hasTouch { to.scrollTo("top", anchor: .top) }; if now != .apps { AppFind.one.close() } }
          // (the page does not move for a keyboard, and on a phone that one lies over the field)
          .onChange(of: desk.pad.isJotting) { if desk.pad.isJotting, narrow, Hand.hasTouch { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { to.scrollTo("jot", anchor: UnitPoint(x: 0.5, y: 0.03)) } } }
          .onChange(of: desk.isFirst, initial: true) { if desk.isFirst { desk.comesHome() } }
          .onChange(of: desk.pile == nil) { to.scrollTo("top", anchor: .top) }.onAppear { desk.watchesReading() }
          .onChange(of: desk.metered, initial: true) { _, now in PageMeter.shared.remembers = desk.remembers; PageMeter.shared.shows(now) }
          .onChange(of: desk.homes) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { to.scrollTo("top", anchor: .top) } }
          .onChange(of: desk.packs.filter(\.isPlaced).map(\.id), initial: true) { desk.settle() }
          // (one that was taken out or switched off meanwhile has no page any more)
          .onScrollGeometryChange(for: CGFloat.self) { min(max(0, $0.contentOffset.y + $0.contentInsets.top), max(0, $0.contentSize.height - $0.containerSize.height)) } action: { old, new in
            // (a few points one way or the other are no wish. Counted from where the finger turned: slowly drawn, a page goes by less than that at a time)
            if new < 40 { desk.dockTurn = new; if desk.dockAway { desk.dockAway = false } } else if desk.dockAway {
              desk.dockTurn = max(desk.dockTurn, new); if desk.dockTurn - new > 24 { desk.dockTurn = new; desk.dockAway = false }
            } else { desk.dockTurn = min(desk.dockTurn, new); if new - desk.dockTurn > 24, desk.hasDock { desk.dockTurn = new; desk.dockAway = true } }
          }
          .onChange(of: desk.page) { if desk.dockAway { desk.dockAway = false } }
          .onChange(of: desk.shelf.all) { desk.settle(); if case .pack(let id) = desk.page, !desk.shelf.all.isEmpty, desk.pack(id)?.page == nil { desk.show(.apps) } }
          // (what was activated or put back stands among the tiles on top. The button for it is far below)
          // (a moment later: its tile has only just come)
          .onChange(of: desk.shelf.lit) { if desk.page == .apps, let id = desk.shelf.lit { Task { try? await Task.sleep(for: .milliseconds(80)); withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.35)) { to.scrollTo("tile " + id, anchor: .center) } } } }
          .onChange(of: desk.fresh) { if let f = desk.fresh { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { to.scrollTo(f, anchor: .center) } } }
        }
      }.overlay { if desk.list == .tasks, desk.pad.isOver { BoardOver(desk: desk) } }.padding(.leading, ground.left + heal).padding(.trailing, ground.right).opacity(isGone ? 0 : 1).allowsHitTesting(!isGone).accessibilityHidden(isGone).moves(.spring(duration: 0.34, bounce: 0.06), "\(ground) \(isGone)")
        // (Seen on 31 Dec 2026: a card was drawn from the left to the right, and the page stood where it had been, half under it. An animation that was broken off leaves its last picture. So a
        // moment after every such way the page is laid once more, without one)
        .task(id: "\(ground)") { try? await Task.sleep(for: .seconds(0.6)); guard !Task.isCancelled else { return }; var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { heal = heal == 0 ? 0.02 : 0 } }
        .environment(\.isNarrow, narrow).environment(\.isSlim, slim).environment(\.isPhone, desk.isPhone).environment(\.isRoomy, width >= 900)
    }
  }
  private func foot(_ narrow: Bool) -> some View {
    let isList = desk.page.isList && desk.pile == nil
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
    let all = machines.flatMap(\.sessions), known = machines.contains { !$0.isAsking && (!$0.isLost || $0.accounts.contains(where: \.lacksHerdr)) }, lost = machines.count { ($0.isLost || $0.isQuiet) && !$0.accounts.contains(where: \.lacksHerdr) }, role = narrow ? Role.totalNarrow : .total
    let plan = BarPlan(desk.bar, moods: MoodLine.widths(all, lost, reader), width: width), inside = min(1100, width) - 2 * BarPlan.side(narrow), app: String? = if case .pack(let id) = desk.page { id } else { nil }, isApps = desk.page == .apps, isCanvas = desk.list == .canvas
    VStack(alignment: .leading, spacing: narrow ? 16 : 26) {
      if narrow, let app { AppSign(desk: desk, id: app).padding(.bottom, -8) }
      HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
        if desk.list == .tasks { TaskFigures(desk: desk) } else if isCanvas { SlateFigures(desk: desk) } else if desk.list == nil { PageFigures(desk: desk, room: inside - (narrow || app == nil ? 0 : AppSign.width(desk.pack(app!), app!) + 16)) } else {
        Everybody(desk: desk, count: all.count, computers: machines.count, isKnown: known, role: role)
        }
        Spacer(minLength: 8)
          // (it stands with the pins; where there are none, here. On a phone that is at home already there is no room for it)
        if desk.pinsAside || desk.pins.isEmpty, !desk.isPhone, !(width < 440 && desk.isFirst) { HomeButton(desk: desk, size: narrow ? 36 : 44).padding(.trailing, narrow ? -2 : 2).padding(.bottom, narrow ? 2 : 8) }
        if let app {
          // (without a number of its own its icon and name stand at the left already)
          if !narrow, desk.shelf.view(app, .page).map({ $0.parts?.head != nil }) ?? (desk.pack(app) != nil) { AppSign(desk: desk, id: app).padding(.bottom, 8) }
        } else if isCanvas { SlateAdd(desk: desk).padding(.bottom, narrow ? 2 : 8) }
        // (on a phone they stand beside the settings, and the words have the whole width)
        else if !desk.isPhone { PageDeeds(desk: desk, room: inside - Everybody.width(all.count, machines.count, narrow, reader) - (desk.pinsAside || desk.pins.isEmpty ? 62 : 0) - 10).padding(.bottom, narrow ? 2 : 8) }
      }.accessibilityElement(children: .contain)
      if narrow {
        if isCanvas { SlateFaces(desk: desk) } else if !isApps, !desk.isWaiting { MoodLine(desk: desk, all: all, lost: lost, isShort: app != nil) }
        if isApps, AppFind.one.isOpen { FindField(desk: desk) } else if !all.isEmpty { PackSwitch(desk: desk, plan: plan) }
      } else {
        // (in Apps the field stands where the moods are, on the page of canvases the faces, and as high: so the bar never goes up or down)
        let moods = MoodLine(desk: desk, all: all, lost: lost).opacity(isApps || isCanvas || desk.isWaiting ? 0 : 1).allowsHitTesting(!isApps && !isCanvas).accessibilityHidden(isApps || isCanvas).frame(width: plan.isBelow ? nil : max(0, plan.beside), alignment: .leading).frame(maxWidth: plan.isBelow ? .infinity : nil, alignment: .leading)
          .overlay(alignment: .leading) { if isApps { FindField(desk: desk).frame(maxWidth: 440) } else if isCanvas { SlateFaces(desk: desk).padding(.trailing, plan.isBelow ? 0 : 8) } }
        if plan.isBelow { moods; if !all.isEmpty { PackSwitch(desk: desk, plan: plan) } }
        else { HStack(alignment: .center, spacing: 0) { moods; Spacer(minLength: 0); if !all.isEmpty { PackSwitch(desk: desk, plan: plan) } } }
      }
    }.padding(.horizontal, BarPlan.side(narrow)).padding(.bottom, narrow ? 18 : 26)
  }
}
/// How many there are, and on how many computers. Pressed it is the megaphone for all of them, as a computer that is held is for its own
private struct Everybody: View {
  let desk: Desk, count: Int, computers: Int, isKnown: Bool, role: Role
  /// as wide as it likes to be
  static func width(_ count: Int, _ computers: Int, _ narrow: Bool, _ reader: DynamicTypeSize) -> CGFloat {
    CGFloat("\(count)".count) * (narrow ? 38 : 60) + 16 + max(Ruler.width(L("บน \(computers) เครื่อง", "on \(computers) computers"), .beside.scaled(reader)), Ruler.width("sessions", .beside.scaled(reader)) + 30)
  }
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let on = L("บน \(computers) เครื่อง", computers == 1 ? "on 1 computer" : "on \(computers) computers")
    Button { desk.callEverybody() } label: {
      HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
        Text(isKnown ? "\(count)" : "…").tracking(narrow ? -3 : -4).foregroundStyle(T.text).figures(role).contentTransition(.numericText()).moves(.easeOut(duration: 0.25), count)
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 7) {
            Txt(count == 1 ? "session" : L("session", "sessions"), .beside, T.text).lineLimit(1).minimumScaleFactor(0.7)
            if count > 0 { Image(systemName: "megaphone.fill").font(.system(size: narrow ? 13 : 15, weight: .medium)).foregroundStyle(T.text2) }
          }
          Txt(computers == 0 ? L("กำลังถาม", "asking") : on, .beside.weight(.regular), T.text2).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.bottom, narrow ? 2 : 8)
      }
    }.holdable().disabled(count == 0).hand().calls(desk).help(L("ส่งข้อความเดียวถึงทุกตัว ทุกเครื่อง", "One message to all of them, on every computer"))
      .accessibilityLabel("\(count) \(count == 1 ? "session" : "sessions") \(on)").accessibilityHint(L("ส่งข้อความเดียวถึงทุกตัว ทุกเครื่อง", "One message to all of them, on every computer"))
  }
}
/// find somebody, and open a new one; on the page of the apps the same for these
struct PageDeeds: View {
  let desk: Desk
  /// what is free beside the number
  var room: CGFloat = 0
  @Environment(\.isNarrow) private var narrow
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let known = desk.machines.contains { !$0.isAsking && !$0.isLost }, beside = desk.page.isList && desk.list != .rooms ? desk.beside : []
    // (with an open chat beside the page the words of the white button go before one of the round ones does)
    let words = L("เปิด session", "New session"), plan = Self.plan(beside.count, room: room, words: Ruler.width(words, Role.row.size, .semibold) + 54), isShort = narrow || !plan.hasWords
    HStack(spacing: 8) {
      if desk.page == .apps { if narrow { FindButton() }; NewApp(desk: desk) } else {
        ForEach(beside.prefix(plan.beside)) { PackBeside(desk: desk, p: $0) }
        if known { SeekButton(desk: desk) }
        if desk.list == .rooms { NewRoom(desk: desk) } else {
        Button { desk.start() } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !isShort { Text(words) } } }.buttonStyle(Pill(kind: .primary, height: 44)).help("⌘N").accessibilityLabel(L("เปิด session", "New session")).disabled(!known)
        }
      }
    }
  }
}
extension PageDeeds {
  /// How many of them fit beside the glass and the white button, and whether that one keeps its words
  nonisolated static func plan(_ n: Int, room: CGFloat, words: CGFloat) -> (beside: Int, hasWords: Bool) {
    guard n > 0 else { return (0, true) }
    if CGFloat(n + 1) * 52 + words <= room { return (n, true) }
    return (min(n, max(0, Int((room - 52 - 48) / 52))), false)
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
      .accessibilityElement().accessibilityLabel(Mood.allCases.filter { m in moods.contains(m) }.map { m in "\(moods.count { $0 == m }) \(m.words)" }.joined(separator: ", "))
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

/// all folded, every computer with its sessions; or everybody by name
private struct FoldKeys: View {
  let desk: Desk
  @Environment(\.isPhone) private var phone
  var body: some View {
    let now = desk.fold ?? desk.level
    HStack(spacing: 0) {
      Spacer(minLength: 0)
      HStack(spacing: 2) {
        key(.teams, "rectangle.compress.vertical", L("พับ", "Collapse"), now == .teams)
        key(.sessions, "rectangle.expand.vertical", L("กาง", "Expand"), now == .sessions)
      }.padding(3).background(T.ink(0.07), in: .capsule)
    }.padding(.horizontal, Lane.side).padding(.bottom, 10).padding(.top, 2)
  }
  private func key(_ to: Level, _ symbol: String, _ words: String, _ on: Bool) -> some View {
    Button { desk.folds(to) } label: {
      HStack(spacing: 6) { Image(systemName: symbol).font(.system(size: 12, weight: .semibold)); Text(words).font(Role.small.weight(.semibold).font) }
        .foregroundStyle(on ? T.text : T.text2).padding(.horizontal, 13).frame(height: phone ? 44 : Hand.level + 2).background(on ? T.ink(0.13) : .clear, in: .capsule).contentShape(Capsule())
    }.buttonStyle(.plain).hand().accessibilityAddTraits(on ? .isSelected : [])
  }
}

private struct MachineRow: View {
  let desk: Desk, m: Machine
  @Environment(\.isPhone) private var phone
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
          Plus(words: L("เปิด session บน \(m.id)", "New session on \(m.id)"), quiet: false) { desk.start(m, m.only) }.disabled(m.isLost || m.crews.isEmpty).padding(.leading, narrow ? 2 : 6).padding(.trailing, phone ? 10 : Lane.side)
        }.frame(height: narrow ? Hand.machine + 8 : Hand.machine).background(RoundedRectangle(cornerRadius: 14).fill(T.ink(over && !open ? 0.03 : 0)).padding(.vertical, 6))
          .swiped(desk, "machine:" + m.id, desk.deeds(m.sessions, m.id, call: { desk.call(m) }, start: m.isLost || m.crews.isEmpty ? nil : { desk.start(m, m.only) }))
      }
      if open {
        VStack(spacing: 0) { if let c = m.only { People(desk: desk, c: c).padding(.top, 4) } else { ForEach(m.busy) { CrewRow(desk: desk, m: m, c: $0, inset: Lane.nest(narrow)) } }; AsleepLine(desk: desk, key: m.id, all: asleep).padding(.horizontal, narrow ? 10 : Lane.side).padding(.vertical, 4) }.padding(.vertical, 6).background(T.well, in: .rect(cornerRadius: 16, style: .continuous))
          // (what belongs to a computer stands under its sign, and the names of both begin at one place. No line: the darker ground says it already. Nat, 31 Dec 2026)
          .padding(.leading, Lane.nest(narrow)).padding(.bottom, 14)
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
      VStack(alignment: .leading, spacing: 6) { if phone { called } else { HStack(alignment: .firstTextBaseline, spacing: 8) { Txt(m.id, .machine, T.text).lineLimit(1); aside } }; if m.isLost { why } else { Ticks(sessions: m.sessions, height: 18).opacity(dim) } }
      if !m.isLost { count.fixedSize().padding(.leading, 14) }
    }
  }
  /// On a phone the name stands whole, and how many teams it has only where there is room for that. What is wrong with it is always said
  @ViewBuilder private var called: some View {
    let name = Txt(m.id, .machine, T.text).lineLimit(1)
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline, spacing: 8) { name.fixedSize(); aside.fixedSize() }
      if m.troubles.isEmpty, !m.isQuiet, !m.isAsking { name.minimumScaleFactor(0.75) } else { VStack(alignment: .leading, spacing: 0) { name.minimumScaleFactor(0.75); aside } }
    }
  }
  /// a laptop, a Mac mini, a PC: found with the eye before the name is read
  private var sign: some View {
    Image(systemName: m.symbol).font(.system(size: Lane.sign * 0.44, weight: .regular)).foregroundStyle(m.isLost ? T.text3 : T.text).frame(width: Lane.sign, height: Lane.sign).background(T.ink(0.07), in: .rect(cornerRadius: 12, style: .continuous))
      // (a computer where somebody works at this moment has a light round it)
      .background { if !m.isLost, !m.isQuiet, m.sessions.contains(where: { Mood($0) == .works }) { Glow(T.works).allowsHitTesting(false) } }.opacity(m.isLost ? 0.6 : 1).accessibilityHidden(true)
  }
  @ViewBuilder private var aside: some View {
    // (folded, it says in which of its sessions somebody works. Who it is stands above, At work; unfolded each of them has a light of its own)
    if let at = atWork { HStack(spacing: 6) { Circle().fill(T.works).frame(width: 7, height: 7); Txt(at, .small.weight(.medium), T.worksText).lineLimit(1).truncationMode(.tail) }.accessibilityElement(children: .ignore).accessibilityLabel(L("กำลังทำใน \(at)", "At work in \(at)")) }
    else { Txt(about, .small, m.troubles.isEmpty ? T.text2 : T.danger).lineLimit(1) }
  }
  private var atWork: String? {
    guard !m.isLost, !m.isQuiet, !m.isAsking, m.troubles.isEmpty, m.only != nil || !desk.isOpen(m) else { return nil }
    let all = m.busy.filter { $0.sessions.contains { Mood($0) == .works } }.sorted { a, b in a.sessions.count { Mood($0) == .works } > b.sessions.count { Mood($0) == .works } }.map { c in let (name, user) = desk.called(c); return [name, user].compactMap { $0 }.joined(separator: " ") }
    return all.isEmpty ? nil : all.prefix(2).joined(separator: ", ") + (all.count > 2 ? " +\(all.count - 2)" : "")
  }
  private var dim: Double { m.isQuiet ? 0.4 : 1 }
  private var why: some View { Txt(Say.silence(m.troubles.first?.why ?? ""), .small, T.text2).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading) }
  private var count: some View { Txt(m.isAsking ? "…" : "\(m.sessions.count)", .count, T.text).monospacedDigit() }
  private var about: String {
    let n = m.busy.count, teams = m.only.map { c in let (name, user) = desk.called(c); return L("ทีม ", "team ") + [name, user].compactMap { $0 }.joined(separator: " ") } ?? L("\(n) ทีม", "\(n) teams")
    if m.isLost { return m.accounts.contains(where: \.lacksHerdr) ? L("ไม่มี herdr", "no herdr") : L("ติดต่อไม่ได้", "no answer") }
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
  @Environment(\.isPhone) private var phone
  /// so far its box is moved in: the ticks stand under those of the computer all the same
  var inset: CGFloat = 0
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let open = desk.isOpen(c), called = desk.called(c), works = !m.isQuiet && c.sessions.contains { Mood($0) == .works }
    VStack(spacing: 0) {
      Hover("crew:" + c.id) { over in
        HStack(spacing: 0) {
          Button { desk.turn(c.id) } label: {
            HStack(spacing: 0) {
              HStack(spacing: 0) {
                Chevron(open: open)
                Image(systemName: "person.2").font(.system(size: 13, weight: .medium)).foregroundStyle(works ? T.worksText : T.text2).frame(width: 28, alignment: .leading).background(alignment: .leading) { if works { Glow(T.works, corner: 8, reach: 9).frame(width: 27, height: 22).offset(x: -4).allowsHitTesting(false) } }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                  HStack(alignment: .firstTextBaseline, spacing: 6) { Txt(called.name, .crew, T.text).lineLimit(1).truncationMode(.middle); if let u = called.user { Txt(u, .small, T.text2).lineLimit(1).fixedSize() } }
                  // (on a phone beside each other neither of them had room)
                  if phone { Ticks(sessions: c.sessions, height: 10) }
                }
                Spacer(minLength: 8)
              }.frame(width: phone ? nil : (narrow ? 176 : Lane.names) + Lane.side - inset - Lane.edge(inset))
              if !phone { Ticks(sessions: c.sessions, height: narrow ? 14 : 18).overlay(alignment: .trailing) {
                if !open, !narrow { FacesBeside(desk: desk, c: c) }
              } }
              Txt("\(c.sessions.count)", .crewCount, T.text).monospacedDigit().frame(width: narrow ? 34 : Lane.count, alignment: .trailing)
            }.padding(.leading, Lane.edge(inset)).frame(maxHeight: .infinity).contentShape(Rectangle())
          }.holdable().hand().calls(desk, m, c).accessibilityLabel("\(called.name) \(called.user ?? ""), \(c.sessions.count) session").accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
          FreeMoon(desk: desk, all: c.sessions, title: L("\(desk.called(c).name) บน \(m.id)", "\(desk.called(c).name) on \(m.id)"))
          Plus(words: L("เปิด session ใน \(called.name) บน \(m.id)", "New session in \(called.name) on \(m.id)"), quiet: true) { desk.start(m, c) }.padding(.leading, narrow ? 2 : 6).padding(.trailing, phone ? 10 : Lane.side)
        }.frame(height: Hand.crew).background(T.ink(over ? 0.03 : 0))
          .swiped(desk, "crew:" + c.id, desk.deeds(c.sessions, L("\(desk.called(c).name) บน \(m.id)", "\(desk.called(c).name) on \(m.id)"), call: { desk.call(m, c) }, start: { desk.start(m, c) }))
      }
      if open { People(desk: desk, c: c) } else if works { AtItHere(desk: desk, all: c.sessions.filter { Mood($0) == .works }).padding(.leading, Lane.edge(inset) + Lane.chevron + 28).padding(.trailing, Lane.side).padding(.bottom, 10) }
    }
  }
}

/// Who works in a team that is folded: small faces under its name, and no word. One knows them by their picture, and a press opens the chat (Nat, 31 Dec 2026)
private struct AtItHere: View {
  let desk: Desk, all: [Session]
  private static let most = 9, size: CGFloat = Hand.hasTouch ? 30 : 26
  var body: some View {
    // (on a phone each has 4 points more round it for the finger, and stands where it stood)
    let more: CGFloat = desk.isPhone ? 4 : 0
    return HStack(spacing: (Hand.hasTouch ? 10 : 8) - 2 * more) {
      ForEach(all.prefix(Self.most)) { s in
        let name = desk.names[s.id] ?? s.soul
        Button { desk.look(s) } label: { FaceView(desk.face(s), size: Self.size).padding(3).overlay { Circle().strokeBorder(T.works, lineWidth: 2) }.padding(more).contentShape(Circle()) }
          .holdable().hand().holds(desk, s).help(name).accessibilityLabel(L("\(name) กำลังทำงาน", "\(name), working"))
      }
      if all.count > Self.most { Txt("+\(all.count - Self.most)", .small, T.text2).monospacedDigit() }
      Spacer(minLength: 0)
    }.padding(.leading, -more).padding(.vertical, -more)
  }
}

/// A work: on which computers and in which accounts it runs, and under it whoever is at work there or waits for the person. A click, or the button beneath them,
/// brings everybody
private struct WorkRow: View {
  let desk: Desk, w: Work
  @Environment(\.isPhone) private var phone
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
              VStack(alignment: .leading, spacing: 0) { Txt(w.name, .crew, T.text).lineLimit(1).truncationMode(.middle); Txt(about, .small, T.text2).lineLimit(1); if phone { Ticks(sessions: w.sessions, height: 10).padding(.top, 5) } }
              Spacer(minLength: 8)
            }.frame(width: phone ? nil : narrow ? 176 : Lane.names)
            if !phone { Ticks(sessions: w.sessions, height: narrow ? 18 : 26) }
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
    } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(T.text2).frame(width: phone ? 44 : Hand.level + 4, height: phone ? 44 : Hand.level + 4).contentShape(Rectangle()) }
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
      Tiles(least: Lane.tile + (isAll ? 60 : 0), gap: 8, isEven: false) {
        ForEach(isAll ? people.map { Kin(main: $0) } : Kin.of(people, desk.soul)) { k in
          VStack(alignment: .leading, spacing: 6) {
            Tile(desk: desk, s: k.main, name: names[k.main.id] ?? k.main.soul, at: isAll ? desk.at(k.main) : nil).id(isOwn ? k.main.id : c.id + " " + k.main.id)
            ForEach(k.works) { s in
              HStack(spacing: 0) {
                Elbow(isLast: s.id == k.works.last?.id).stroke(T.ink(0.24), lineWidth: 1.5).frame(width: 26).padding(.top, -6).accessibilityHidden(true)
                Tile(desk: desk, s: s, name: names[s.id] ?? s.soul, work: s.job(desk.me) ?? s.worktree).id(isOwn ? s.id : c.id + " " + s.id)
              }.fixedSize(horizontal: false, vertical: true)
            }
          }
        }
      }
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
        one("", L("ทั้งหมด", "All"), all, L("\(desk.called(c).name) ทั้งหมด \(hosts) เครื่อง", "\(desk.called(c).name) on all \(hosts) computers")) { ink in Text("\(hosts)").font(.system(size: Hand.host * 0.38, weight: .semibold)).monospacedDigit().foregroundStyle(ink) }
        ForEach(team) { t in one(t.id, desk.at(t), t.sessions, L("\(desk.called(c).name) บน \(desk.at(t))", "\(desk.called(c).name) on \(desk.at(t))")) { ink in Image(systemName: desk.symbol(of: t.host)).font(.system(size: Hand.host * 0.34)).foregroundStyle(ink) } }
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
  /// it stands under its oracle: what it is at there is its name then
  var work: String? = nil
  var body: some View {
    let mood = Mood(s), fresh = desk.fresh == s.id, looked = desk.isLooked(s), about = s.about(desk.me), heard = desk.heard(s), since = [.done, .free].contains(mood) && heard > 0 ? Resting.since(heard) : nil
    Hover("session:" + s.id) { over in
      Button { desk.look(s) } label: {
        HStack(spacing: 11) {
          FaceView(desk.face(s), size: work == nil ? Lane.face : (Lane.face * 0.78).rounded())
            // at work: a ring that turns. (The window server turns it, not this app)
            .overlay { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.35, seconds: 1.6).padding(-4) } }
            .overlay(alignment: .bottomTrailing) { if mood != .works { Circle().fill(mood.ink).frame(width: 9, height: 9).padding(2).background(fresh ? T.picked : T.tile, in: .circle).offset(x: 3, y: 3) } }
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) { Txt(work ?? name, .row, T.text).lineLimit(1).truncationMode(work == nil ? .middle : .tail); if desk.isPinned(s) { Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(T.text2).accessibilityLabel(L("ปักหมุดไว้", "Pinned")) }; if let e = desk.eyes[s.id] { EyeSign(eye: e) } }
            // (the colour says what it does: its words stand here only where there is nothing better to tell, or where somebody has to come)
            Txt(mood == .needs || about.isEmpty || work != nil ? mood.words + (work != nil && since != nil ? " · " + since! : "") : about, .small.weight(mood == .needs ? .semibold : .regular), mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1)
          }
          Spacer(minLength: 0)
          if let at { Txt(at, .small, T.text2).lineLimit(1).fixedSize() }
          else if work == nil, let since { Txt(since, .small, T.text3).monospacedDigit().lineLimit(1).fixedSize() }
        }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: Hand.tile, alignment: .leading).background(fresh ? T.picked : T.tile, in: .rect(cornerRadius: 13, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(T.ink(over ? 0.05 : 0)).strokeBorder(T.ink(looked ? 0.3 : 0), lineWidth: 1.5)).contentShape(.rect(cornerRadius: 13, style: .continuous))
      }.holdable().hand().holds(desk, s).help("\(s.place) · \(s.pane)\n\(s.title)\n\(s.cwd)").accessibilityLabel([name, mood.words, about, at ?? "", desk.eyes[s.id]?.words ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
    }
  }
}

/// An oracle in its own folder, and under it those of it that are at something in a worktree beside that folder, as they stand in herdr (Nat, 1 Jan 2027). A worktree whose oracle is not there stands by itself
struct Kin: Identifiable {
  let main: Session
  var works: [Session] = []
  var id: String { main.id }
  /// soul: whose it is. (A worktree that herdr made says only the name of the repository: the board knows whose)
  static func of(_ all: [Session], _ soul: (Session) -> String) -> [Kin] {
    var out: [Kin] = [], at: [String: Int] = [:]
    func key(_ s: Session) -> String { s.place + " " + soul(s) }
    for s in all where s.worktree == nil { if at[key(s)] == nil { at[key(s)] = out.count }; out.append(Kin(main: s)) }
    var alone: [Kin] = []
    for s in all where s.worktree != nil { if let i = at[key(s)] { out[i].works.append(s) } else { alone.append(Kin(main: s)) } }
    guard !alone.isEmpty else { return out }
    let order = Dictionary(all.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
    return (out + alone).sorted { order[$0.id]! < order[$1.id]! }
  }
}
/// the line from an oracle down to one of its worktrees
private struct Elbow: Shape {
  let isLast: Bool
  func path(in r: CGRect) -> Path {
    var p = Path(); let x = r.minX + 14, y = r.minY + (r.height + 6) / 2, c: CGFloat = 7
    p.move(to: CGPoint(x: x, y: r.minY)); p.addLine(to: CGPoint(x: x, y: y - c)); p.addQuadCurve(to: CGPoint(x: x + c, y: y), control: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: r.maxX - 3, y: y))
    if !isLast { p.move(to: CGPoint(x: x, y: y - c)); p.addLine(to: CGPoint(x: x, y: r.maxY)) }
    return p
  }
}

/// boxes of one width, as many beside each other as fit. All as high as the highest one; not isEven: each line of them by itself
struct Tiles: Layout {
  let least: CGFloat, gap: CGFloat
  var isEven = true
  private func columns(_ w: CGFloat) -> (Int, CGFloat) { let n = max(1, Int((w + gap) / (least + gap))); return (n, (w - CGFloat(n - 1) * gap) / CGFloat(n)) }
  private func lines(_ n: Int, _ one: CGFloat, _ all: Subviews) -> [CGFloat] {
    let high = all.map { $0.sizeThatFits(ProposedViewSize(width: one, height: nil)).height }
    let most = high.max() ?? 0
    return stride(from: 0, to: high.count, by: n).map { isEven ? most : high[$0..<min($0 + n, high.count)].max() ?? 0 }
  }
  func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = p.width ?? 600, (n, one) = columns(w), all = lines(n, one, subviews)
    return CGSize(width: w, height: all.reduce(0, +) + CGFloat(max(0, all.count - 1)) * gap)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let (n, one) = columns(b.width)
    var y = b.minY
    for (r, high) in lines(n, one, subviews).enumerated() {
      for i in r * n..<min((r + 1) * n, subviews.count) { subviews[i].place(at: CGPoint(x: b.minX + CGFloat(i % n) * (one + gap), y: y), proposal: ProposedViewSize(width: one, height: high)) }
      y += high + gap
    }
  }
}

#if os(iOS)
/// The page drawn down beyond its top, as elsewhere for something new: here nothing has to be fetched, so it finds an oracle (Finder.swift). Let go early, and nothing happens
private struct PullFind: ViewModifier {
  let desk: Desk, isOff: Bool
  @State private var down: CGFloat = 0
  @State private var isHeld = false
  private static let far: CGFloat = 96
  func body(content: Content) -> some View {
    let isIt = down >= Self.far
    content
      // (in steps of four points, and nothing at all while the page is not drawn down)
      .onScrollGeometryChange(for: CGFloat.self) { (max(0, -($0.contentOffset.y + $0.contentInsets.top)) / 4).rounded(.down) * 4 } action: { _, new in if isHeld || new < down { down = new } }
      .onScrollPhaseChange { was, now in
        if now == .interacting { isHeld = true } else if was == .interacting { isHeld = false; if down >= Self.far, !isOff { desk.seeks() } }
      }
      .overlay(alignment: .top) {
        if down > 12, !isOff {
          HStack(spacing: 9) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold))
            Text(isIt ? L("ปล่อยเพื่อค้นหา", "Let go to search") : L("ดึงลงเพื่อหา oracle", "Pull to find an oracle")).font(.system(size: 15, weight: .semibold)).fixedSize()
          }.foregroundStyle(isIt ? T.onText : T.text2).padding(.horizontal, 18).frame(height: 44).background(isIt ? T.text : T.ink(0.08), in: .capsule)
            .scaleEffect(0.8 + 0.2 * min(1, down / Self.far)).opacity(Double(min(1, down / 60))).offset(y: max(6, down / 2 - 22)).allowsHitTesting(false).accessibilityHidden(true)
        }
      }
      .sensoryFeedback(.impact(weight: .medium), trigger: isIt) { !$0 && $1 && isHeld }
  }
}
#endif
