import OracleCore
import OracleKit
import SwiftUI

/// what the menu bar item opens: requests first and answerable here, then who works, then new answers
struct MenuBarPanel: View {
  let nav: Nav
  @State private var tall: CGFloat = 100
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    let q = NeedsQueue(nav.store)
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          offline
          if q.count > 0 {
            VStack(alignment: .leading, spacing: 6) {
              HStack(spacing: 8) { Txt(L("รอคุณตอบ", "Waiting for you"), .cardTitle, T.text); CountBadge(q.count, ground: T.needs) }.padding(.leading, 4)
              ForEach(q.asks.prefix(4)) { AskCard(ask: $0.ask, chat: $0.chat, nav: nav, place: .menuBar) }
              if !q.silent.isEmpty { rows(q.silent, .waits, 3) }
              if q.asks.count > 4 { more(q.asks.count - 4) { nav.panel = .needs; show(nil) } }
            }
          }
          part(L("กำลังทำงาน", "Working now"), q.working, .working, 5)
          part(L("ยังไม่ได้อ่าน", "Not read yet"), q.unread, .unread, 4)
          if q.count == 0, q.working.isEmpty, q.unread.isEmpty { DetailsEmpty("checkmark", L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), nav.store.chats.isEmpty ? L("ยังไม่มี oracle ใน purrbot", "purrbot has no oracles yet") : L("ทุก oracle ว่างอยู่", "All your oracles are idle")).frame(maxWidth: .infinity) }
        }.padding(12).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
      }.frame(height: min(tall, 440)).scrollBounceBehavior(.basedOnSize)
      Rectangle().fill(T.edge).frame(height: 0.5)
      foot
    }.frame(width: 340).background(T.side)
  }

  @ViewBuilder private var offline: some View {
    if case .offline = nav.store.connection {
      HStack(spacing: 8) {
        Image(systemName: "wifi.slash").foregroundStyle(T.needs)
        Txt(L("ต่อ purrbot ไม่ได้", "Not connected to purrbot"), .body, T.text)
        Spacer(minLength: 0)
        DetailsMore(L("ลองเลย", "Try now")) { nav.store.reconnect() }
      }.padding(.horizontal, 12).padding(.vertical, 8).background(T.needs.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
    }
  }
  @ViewBuilder private func part(_ title: String, _ chats: [Chat], _ kind: NeedsLine.Kind, _ most: Int) -> some View {
    if !chats.isEmpty {
      VStack(alignment: .leading, spacing: 2) {
        DetailsLabel("\(title) \(chats.count)")
        rows(chats, kind, most)
        if chats.count > most { more(chats.count - most) { nav.panel = .needs; show(nil) } }
      }
    }
  }
  private func rows(_ chats: [Chat], _ kind: NeedsLine.Kind, _ most: Int) -> some View { DetailsRows(Array(chats.prefix(most))) { _, c in NeedsLine(chat: c, nav: nav, kind: kind) { show(c.id) } } }
  private func more(_ n: Int, _ then: @escaping () -> Void) -> some View { HStack { Spacer(); DetailsMore(L("อีก \(n) ดูในแอป", "\(n) more in the app"), action: then); Spacer() }.padding(.top, 6) }

  private var foot: some View {
    HStack(spacing: 4) {
      Button(L("เปิดแอป", "Open the app")) { show(nil) }.buttonStyle(Pill(kind: .primary, height: 28)).help(L("แสดงหน้าต่างหลัก", "Shows the main window"))
      Spacer(minLength: 0)
      RoundButton(symbol: "gearshape", words: L("ตั้งค่า ⌘,", "Settings ⌘,"), size: 28) { close(); NSApp.activate(); openSettings() }
      RoundButton(symbol: "power", words: L("ออกจากแอป ⌘Q", "Quit ⌘Q"), size: 28) { NSApp.terminate(nil) }
    }.padding(.horizontal, 12).frame(height: 48)
  }
  private func show(_ id: ChatID?) { close(); MenuBarDoor.show(nav, id, openWindow) }
  /// in a picture this panel sits in the main window: dismiss would close that
  private func close() { if !Boot.shared.isStage { dismiss() } }
}

/// from the menu bar into the app
@MainActor enum MenuBarDoor {
  static func show(_ nav: Nav, _ id: ChatID?, _ openWindow: OpenWindowAction) {
    if let id { nav.go(id) }
    guard !Boot.shared.isStage else { return }
    // a closed window has to be made again before it can come to the front
    openWindow(id: "main")
    Boot.showMain()
  }
  /// a card's head: in a panel it opens the chat beside it, in the menu bar the app comes along
  static func open(_ nav: Nav, _ id: ChatID, from place: AskCard.Place, _ openWindow: OpenWindowAction) { if place == .menuBar { show(nav, id, openWindow) } else { nav.go(id) } }
}
