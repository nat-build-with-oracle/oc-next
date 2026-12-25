import OracleCore
import OracleKit
import SwiftUI

/// behind the sign in the menu bar: answer what waits without opening the app, see who works, open what is new
struct MenuBarPanel: View {
  let nav: Nav
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let store = nav.store, waits = store.needsYou
    let busy = store.working.filter { !$0.needsYou }.sorted { NeedsPanel.since($0) < NeedsPanel.since($1) }
    let news = store.unread.filter { !$0.needsYou && !$0.state.isWorking }
    VStack(spacing: 0) {
      HugScroll(max: 480) {
        VStack(alignment: .leading, spacing: 14) {
          if !store.connection.isOnline { offline }
          if !waits.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
              HStack(spacing: 6) { Txt(L("รอคุณอยู่", "Waiting for you"), .cardTitle, T.text); CountChip(count: waits.count, needs: true) }.padding(.horizontal, 4)
              ForEach(waits) { c in
                if c.asks.isEmpty { Facts { row(c, T.needsText) { EmptyView() } } }
                ForEach(c.asks) { AskCard(ask: $0, chat: c, nav: nav, place: .menuBar) }
              }
            }
          } else {
            HStack(spacing: 10) {
              Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.success).frame(width: 32, height: 32).background(T.success.opacity(0.14), in: .rect(cornerRadius: 32 * Face.soft, style: .continuous))
              VStack(alignment: .leading, spacing: 0) {
                Txt(L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), .cardTitle, T.text)
                Txt(busy.isEmpty ? L("ไม่มีใครทำงานอยู่ตอนนี้", "Nobody is working right now") : L("กำลังทำงานอยู่ \(busy.count) แชท", "\(busy.count) at work"), .small, T.text3)
              }
            }.padding(.horizontal, 4).padding(.top, 2)
          }
          if !busy.isEmpty { list(L("กำลังทำงาน", "Working now"), busy) { row($0, T.text3) { WorkClock(chat: $0) } } }
          if !news.isEmpty { list(L("ตอบแล้ว ยังไม่ได้อ่าน", "Answers to read"), news) { row($0, $0.state == .failed ? T.dangerText : T.text2) { Txt(Say.time($0.at), .small, T.text3).fixedSize() } } }
        }.padding(12)
      }
      HStack(spacing: 4) {
        Button(L("เปิดแอป", "Open the app"), action: show).buttonStyle(SoftButton(kind: waits.isEmpty ? .primary : .soft, height: 28))
        Spacer(minLength: 0)
        SettingsLink { Image(systemName: "gearshape").font(.system(size: 14)).foregroundStyle(T.text3).frame(width: 28, height: 28).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("ตั้งค่า", "Settings")).accessibilityLabel(L("ตั้งค่า", "Settings"))
          .simultaneousGesture(TapGesture().onEnded { NSApp.activate() })
        IconButton(symbol: "power", words: L("ปิดแอปทั้งหมด  ⌘Q", "Quit the app  ⌘Q")) { NSApp.terminate(nil) }
      }.padding(.horizontal, 12).padding(.vertical, 8).background(T.ink(0.04))
    }.frame(width: 340).background(T.page)
  }

  /// also when the window was closed
  private func show() { openWindow(id: "main"); Boot.showMain() }
  private func row<E: View>(_ c: Chat, _ ink: Color, @ViewBuilder _ end: @escaping (Chat) -> E) -> some View { WhoRow(nav: nav, chat: c, line: Say.line(c).text, ink: ink, action: { nav.go(c.id); show() }) { end(c) } }
  private func row(_ c: Chat, _ ink: Color, @ViewBuilder _ end: () -> EmptyView) -> some View { row(c, ink) { (_: Chat) in EmptyView() } }
  /// at most four of a kind: the rest is in the app
  private func list<R: View>(_ title: String, _ chats: [Chat], @ViewBuilder _ row: @escaping (Chat) -> R) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      FactsHead(title: title, count: chats.count)
      Facts {
        ForEach(chats.prefix(4)) { row($0) }
        if chats.count > 4 { FactButton(label: L("อีก \(chats.count - 4) ในแอป", "\(chats.count - 4) more in the app"), symbol: "ellipsis") { nav.panel = .needs; show() } }
      }
    }
  }
  private var offline: some View {
    HStack(spacing: 8) {
      Image(systemName: "wifi.slash").font(.system(size: 13)).foregroundStyle(T.dangerText)
      Txt(nav.store.connection == .connecting ? L("กำลังต่อกับ purrbot", "Connecting to purrbot") : L("ออฟไลน์ กำลังต่อใหม่ให้เอง", "Offline, reconnecting by itself"), .preview, T.text2).lineLimit(1)
      Spacer(minLength: 0)
      if nav.store.connection != .connecting { Button(L("ต่อเลย", "Now")) { nav.store.reconnect() }.buttonStyle(SoftButton(height: 24)) }
    }.padding(.leading, 12).padding(.trailing, 8).frame(minHeight: 40).background(T.ink(0.05), in: .rect(cornerRadius: 12, style: .continuous))
  }
}
