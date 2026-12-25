import OracleCore
import OracleKit
import SwiftUI

/// what the menu bar item opens: requests first and answerable right here, then who works, then new answers
struct MenuBarPanel: View {
  let nav: Nav
  @State private var tall: CGFloat = 200
  @Environment(\.openWindow) private var openWindow
  private func show(_ id: ChatID? = nil) { if let id { nav.go(id) }; openWindow(id: "main"); Boot.showMain() }
  var body: some View {
    let waits = nav.store.needsYou
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          if waits.isEmpty { quiet } else {
            VStack(alignment: .leading, spacing: 4) { SurfaceTitle(L("รอคุณตอบ", "Waiting for you"), count: waits.count); NeedsCards(nav: nav, waits: waits, place: .menuBar) }
          }
          NeedsRest(nav: nav, few: 4) { show($0) }
        }.padding(12).surfaceScrollers().onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
      }.frame(height: min(tall, 600))
      T.line.frame(height: 1)
      HStack(spacing: 4) {
        Button { show() } label: { HStack(spacing: 8) { Image(systemName: "bubble.left.and.bubble.right").font(.system(size: 13)).foregroundStyle(T.text2); Txt(L("เปิด Oracle Grok", "Open Oracle Grok"), .button, T.text) }.padding(.horizontal, 8).frame(minHeight: 30) }.buttonStyle(SurfacePress(radius: 8))
        Spacer(minLength: 4)
        SettingsLink { icon("gearshape") }.buttonStyle(SurfacePress(radius: 8)).help(L("ตั้งค่า  ⌘,", "Settings  ⌘,")).accessibilityLabel(L("ตั้งค่า", "Settings"))
        Button { NSApp.terminate(nil) } label: { icon("power") }.buttonStyle(SurfacePress(radius: 8)).help(L("ออกจากแอป  ⌘Q", "Quit  ⌘Q")).accessibilityLabel(L("ออกจากแอป", "Quit"))
      }.padding(.horizontal, 8).padding(.vertical, 7)
    }.frame(width: 340).background(T.page)
  }
  private func icon(_ s: String) -> some View { Image(systemName: s).font(.system(size: 14)).foregroundStyle(T.text2).frame(width: 30, height: 30) }
  /// one calm line, or why nothing can be known
  private var quiet: some View {
    let offline = if case .offline = nav.store.connection { true } else { false }
    return HStack(spacing: 10) {
      Image(systemName: offline ? "wifi.slash" : "checkmark.circle").font(.system(size: 17, weight: .light)).foregroundStyle(offline ? T.danger : T.text2).frame(width: 28)
      Txt(offline ? L("ต่อ purrbot ไม่ได้ กำลังลองใหม่", "No connection to purrbot, trying again") : L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), .button, T.text).lineLimit(2)
      Spacer(minLength: 4)
      if offline { Button(L("ลองเลย", "Try now")) { nav.store.reconnect() }.buttonStyle(Capsuled(kind: .bordered, height: 24)) }
    }.padding(.horizontal, 8).frame(minHeight: 40)
  }
}
