import OracleCore
import OracleKit
import SwiftUI

/// Oracle Desk on an iPad: how many computers, how many sessions on each, what they do, and a new one on whichever computer. It asks the Oracle One
/// of a Mac, which is at every computer already. Its pages are the same files as on the Mac (Sources/OracleDesk)
@main struct OracleDeskApp: App {
  @UIApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("desk", places: true, chats: false) }
  var body: some Scene {
    WindowGroup { Doorway(.desk) { _ in Root() } }
      .commands {
        CommandGroup(replacing: .newItem) { Button(L("เปิด session…", "New session…")) { Root.shown?.start() }.keyboardShortcut("n") }
        CommandGroup(replacing: .toolbar) {
          ForEach(Array(Level.allCases.enumerated()), id: \.element) { i, l in Button(l.words) { Root.shown?.show(l) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)"))) }
        }
      }
  }
}

/// everything there is, or a new session over it
struct Root: View {
  /// the one the menu bar and a stage act on
  static weak var shown: Desk?
  @State private var desk = Desk(Boot.shared.reach!, remembers: !Boot.shared.isStage && !Boot.shared.isDemo)
  @State private var settings = false
  @Environment(\.scenePhase) private var phase
  var body: some View {
    let trouble = LineTrouble.now(Boot.shared.store)
    ZStack {
      Overview(desk: desk) { VStack(spacing: 0) { bar; if let trouble { Line(t: trouble) } } }.opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil).accessibilityHidden(desk.opener != nil)
        // (a keyboard makes the sidebar shorter, not the page)
        .ignoresSafeArea(.keyboard)
      if let o = desk.opener { NewSession(desk: desk, o: o).transition(.opacity) }
      Sides(desk: desk).opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil).ignoresSafeArea(.keyboard)
      Corner(desk: desk).opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil)
      Turner(desk: desk)
      Idea(desk: desk)
      if let h = desk.held { Moons(desk: desk, held: h).transition(.opacity) }
      ToldBar(desk: desk)
    }
    .coordinateSpace(.named(Desk.space)).moves(.easeOut(duration: 0.14), desk.held == nil)
    .onChange(of: phase, initial: true) { desk.isSeen = phase != .background }
    .moves(.easeOut(duration: 0.16), desk.opener == nil)
    .background(T.page.ignoresSafeArea())
    .sheet(isPresented: $settings) { SettingsView(desk: desk) }
    .onAppear { Self.shown = desk; Boot.shared.ownChat = { Self.shown?.shows($0) }; Boot.shared.ownStep = { [desk] n, v in if n == "settings" { settings = true; return true }; return await desk.step(n, v) } }
  }
  private var bar: some View {
    HStack(spacing: 4) { Spacer(minLength: 0); if desk.pinsAside, !desk.pins.isEmpty { PinSwitch(desk: desk) }; Button { settings = true } label: { Image(systemName: "gearshape").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text2).touchable() }.buttonStyle(.plain).mark(.settings).accessibilityLabel(L("ตั้งค่า", "Settings")) }
      .padding(.horizontal, 18).frame(height: 52)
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
    ConnectStyle(name: "Oracle Desk", about: L("กี่เครื่อง กี่ session และเปิดเพิ่มได้จากที่นี่", "How many computers, how many sessions, and one more from here"), tint: T.accent, ground: T.page, card: T.card, text: T.text, second: T.text2, steps: [
      L("เปิด Oracle One บน Mac ของคุณ", "Open Oracle One on your Mac"),
      L("เปิด Tailscale ทั้งสองเครื่อง บัญชีเดียวกัน", "Turn Tailscale on, here and there, with one account"),
      L("ใน Oracle One บน Mac เปิด ตั้งค่า > iPad แล้วสแกน QR", "In Oracle One on the Mac open Settings > iPad and scan the code"),
    ]) { HStack(alignment: .bottom, spacing: 9) { ForEach(Array([(46.0, T.works), (70, T.done), (56, T.done), (36, T.free)].enumerated()), id: \.offset) { RoundedRectangle(cornerRadius: 5).fill($0.element.1).frame(width: 16, height: $0.element.0) } }.frame(height: 84) }
  }
}
