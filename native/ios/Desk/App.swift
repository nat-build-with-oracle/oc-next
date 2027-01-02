import OracleCore
import OracleKit
import SwiftUI

/// Oracle Desk on an iPad: how many computers, how many sessions on each, what they do, and a new one on whichever computer. It asks the Oracle One
/// of a Mac, which is at every computer already. Its pages are the same files as on the Mac (Sources/OracleDesk)
@main struct OracleDeskApp: App {
  @UIApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("desk", places: true, chats: false); Boot.shared.ownStep = { await ShareSteps.step($0, $1) } }
  var body: some Scene {
    // (a friend's chat needs no Mac of one's own: it lies over the first screen, too)
    WindowGroup { Doorway(.desk) { _ in Root() }.under(visit: Boot.shared.isOpen) }
      .commands {
        CommandGroup(replacing: .newItem) { if !Solo.isOn { Button(L("เปิด session…", "New session…")) { Visits.shared.stepsAside(); Root.shown?.start() }.keyboardShortcut("n"); Button(L("หา oracle…", "Find an Oracle…")) { Visits.shared.stepsAside(); if let d = Root.shown { if d.seek == nil { d.seeks() } else { d.seek = nil } } }.keyboardShortcut("k") } }
        CommandGroup(replacing: .toolbar) {
          if !Solo.isOn, let d = Root.shown { PageKeys(desk: d) }
        }
      }
  }
}

/// everything there is, or a new session over it
struct Root: View {
  /// the one the menu bar and a stage act on
  static weak var shown: Desk?
  @State private var desk = Desk(Boot.shared.reach!, remembers: !Boot.shared.isStage && !Boot.shared.isDemo)
  @Environment(\.scenePhase) private var phase
  @Environment(\.horizontalSizeClass) private var room
  var body: some View {
    let trouble = LineTrouble.now(Boot.shared.store)
    ZStack {
      if Solo.isOn { SoloPad(desk: desk, trouble: trouble) } else {
      Overview(desk: desk) { VStack(spacing: 0) { Bar(desk: desk); if let trouble, !desk.showsWait { Line(t: trouble) } } }.opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil).accessibilityHidden(desk.opener != nil)
        // (a keyboard makes the sidebar shorter, not the page)
        .ignoresSafeArea(.keyboard)
      if let o = desk.opener { NewSession(desk: desk, o: o).transition(.opacity) }
      Sides(desk: desk).opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil).ignoresSafeArea(.keyboard)
      Corner(desk: desk).opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil)
      Dock(desk: desk)
      EdgePull(desk: desk).allowsHitTesting(false)
      Idea(desk: desk)
      SlateCamera(desk: desk)
      Turner(desk: desk)
      SlateOver(desk: desk)
      if let t = desk.seats { RoomPage(desk: desk, t: t).id(t.key).transition(.opacity) }
      if let s = desk.seek { Finder(desk: desk, seek: s).transition(.opacity) }
      if let m = desk.many { if m.isFull { BucketPage(desk: desk, m: m).transition(.opacity) } else { ManySheet(desk: desk, m: m).transition(.opacity) } }
      if let p = desk.plan { RoomMaker(desk: desk, p: p).transition(.opacity) }
      MenuLayer(desk: desk)
      Zones(desk: desk).ignoresSafeArea(.keyboard)
      KittenWalk(desk: desk)
      SleepAlert(desk: desk)
      SproutCard(desk: desk)
      AgentCard(desk: desk)
      YesCard(desk: desk)
      ToldBar(desk: desk)
      }
    }
    .defersSystemGestures(on: .horizontal)
    .environment(\.slateFetcher, desk.slate.fetcher)
    // (the page measures itself; what lies over it, a new session and the field for an idea, did not know that a phone is narrow)
    .environment(\.isNarrow, room == .compact).environment(\.isPhone, desk.isPhone).coordinateSpace(.named(Desk.space)).moves(.easeOut(duration: 0.12), desk.seek == nil).moves(.easeOut(duration: 0.12), desk.many == nil).moves(.easeOut(duration: 0.18), desk.seats?.key)
    .onChange(of: phase, initial: true) { desk.isSeen = phase != .background; if desk.isSeen { Task { await desk.shelf.look() } }; if phase == .active { desk.takesHanded() } }
    // (the Mac says with its news that something of the plugins is another one; then, and once a minute, they are asked for)
    .onChange(of: desk.reach.board.plugins) { if desk.isSeen { Task { await desk.shelf.look() } } }.task { await desk.followShelf() }
    .moves(.easeOut(duration: 0.16), desk.opener == nil)
    .background(T.page.ignoresSafeArea())
    // (the settings are a sheet, and lie over everything)
    .onChange(of: Visits.shared.isShown) { if Visits.shared.isShown { desk.showsSettings = false } }
    .sheet(isPresented: Bindable(desk).showsSettings) { SettingsView(desk: desk) }
    .onAppear { Self.shown = desk; Boot.shared.ownChat = { Self.shown?.shows($0) }; Boot.shared.ownWork = { Self.shown?.isSending == true }; Boot.shared.ownHanded = { Self.shown?.takesHanded() }; Boot.shared.ownStep = { [desk] n, v in if n == "settings" { desk.showsSettings = true; return true }; if n == "thumb" { ThumbSpots.show(v); return true }; if await ShareSteps.step(n, v) { return true }; return await desk.step(n, v) } }
  }
}

/// The app of one oracle (SoloRoot.swift): its card is the window. That the Mac cannot be reached stands over it, for there is no page beside it
private struct SoloPad: View {
  let desk: Desk, trouble: LineTrouble?
  var body: some View {
    ZStack {
      SoloGround(desk: desk).ignoresSafeArea(.keyboard)
      if desk.corner.session == nil { Button { desk.showsSettings = true } label: { Image(systemName: "gearshape").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text2).touchable() }.buttonStyle(.plain).accessibilityLabel(L("ตั้งค่า", "Settings")).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing) }
      SoloSplit(desk) { Corner(desk: desk) }
      Idea(desk: desk)
      SlateCamera(desk: desk)
      SlateOver(desk: desk)
      MenuLayer(desk: desk)
      SleepAlert(desk: desk)
      SproutCard(desk: desk)
      YesCard(desk: desk)
      ToldBar(desk: desk)
    }
    .safeAreaInset(edge: .top, spacing: 0) { if let trouble { Line(t: trouble).padding(.top, 10) } }
    .onChange(of: desk.reach.board.looked, initial: true) { desk.keepsOwn() }.onChange(of: desk.reach.board.souls) { desk.keepsOwn() }
    .modifier(TellsWidget(desk: desk))
    .task { try? await Task.sleep(for: .seconds(6)); desk.keepsOwn(patient: false) }
  }
}

/// what stands over the page at the right; and on a phone whose canvas one looks at, because there is no room for a line of its own
private struct Bar: View {
  let desk: Desk
  @Environment(\.isSlim) private var slim
  @Environment(\.horizontalSizeClass) private var size
  var body: some View {
    let isCanvas = slim && desk.list == .canvas, isApp = if case .pack = desk.page { true } else { false }
    HStack(spacing: 4) {
      if isCanvas { SlateFigures(desk: desk) } else if Boot.shared.isDemo, !Boot.shared.isStage { DemoMark(isShort: desk.isPhone) }
      Spacer(minLength: 0)
      if desk.pinsAside, !desk.pins.isEmpty, !isCanvas { PinSwitch(desk: desk) }
      // (a phone: this line was empty but for the settings, and the words of the page were cut for want of room)
      if desk.isPhone, !isCanvas, !isApp, !desk.showsWait { PageDeeds(desk: desk) }
      // (which build this is, at a glance; on a phone there is no room, and it stands in the settings. Not in a film)
      if !desk.isPhone, !isCanvas, !Boot.shared.isStage, let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, !v.isEmpty { Txt(v, .small, T.text2).monospacedDigit().lineLimit(1).fixedSize().textSelection(.enabled).accessibilityLabel(L("เวอร์ชัน \(v)", "Version \(v)")) }
      Button { desk.showsSettings = true } label: { Image(systemName: "gearshape").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text2).touchable() }.buttonStyle(.plain).mark(.settings).accessibilityLabel(L("ตั้งค่า", "Settings"))
    }.padding(.leading, slim ? 16 : 18).padding(.trailing, slim ? 8 : 18).frame(height: isCanvas ? 60 : desk.isPhone ? 52 : size == .compact ? 40 : 52)
  }
}

/// the Mac cannot be reached: the numbers are the last ones it told, and this says so
private struct Line: View {
  let t: LineTrouble
  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: t.symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(T.needsText)
      Txt(t.words, .body, T.text).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 8)
      Button(t.button, action: t.run).buttonStyle(Pill(height: 36))
    }.padding(.horizontal, 16).padding(.vertical, 10).background(T.card, in: .rect(cornerRadius: 14, style: .continuous)).frame(maxWidth: 780).padding(.horizontal, 24).padding(.bottom, 14)
  }
}

extension ConnectStyle {
  @MainActor static var desk: ConnectStyle {
    var s = ConnectStyle(name: Solo.name ?? StoreEdition.desk, about: Solo.isOn ? L("แชทและงานของ oracle ตัวเดียว ทุกเครื่องที่มันอยู่", "One oracle: its chat and its work, on every computer it is on") : L("กี่เครื่อง กี่ session และเปิดเพิ่มได้จากที่นี่", "How many computers, how many sessions, and one more from here"), tint: T.accent, ground: T.page, card: T.card, text: T.text, second: T.text2, steps: [
      L("เปิด Oracle One บน Mac ของคุณ", "Open Oracle One on your Mac"),
      L("เปิด Tailscale ทั้งสองเครื่อง บัญชีเดียวกัน", "Turn Tailscale on, here and there, with one account"),
      L("ใน Oracle One บน Mac เปิด ตั้งค่า > iPad แล้วสแกน QR", "In Oracle One on the Mac open Settings > iPad and scan the code"),
    ]) { HStack(alignment: .bottom, spacing: 9) { ForEach(Array([(46.0, T.works), (70, T.done), (56, T.done), (36, T.free)].enumerated()), id: \.offset) { RoundedRectangle(cornerRadius: 5).fill($0.element.1).frame(width: 16, height: $0.element.0) } }.frame(height: 84) }
    // (not in the App Store's one: no stranger's invitation can be opened before the meeting place is open to everybody)
    s.asksFriend = !StoreEdition.isOn
    return s
  }
}
