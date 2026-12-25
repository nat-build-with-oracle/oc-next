import OracleCore
import OracleKit
import SwiftUI

/// ⇧⌘I: everything one would otherwise look for in the list. What waits comes first and is answered right here.
struct NeedsPanel: View {
  let nav: Nav
  @State private var steady = Steady()
  @State private var over = false
  @State private var allWork = false
  @State private var allNews = false

  var body: some View {
    let store = nav.store, waits = store.needsYou
    let failed = store.recent.filter { $0.state == .failed && !$0.needsYou }
    let busy = store.working.filter { !$0.needsYou }.sorted { Self.since($0) < Self.since($1) }
    let news = store.unread.filter { !$0.needsYou && $0.state != .failed && !$0.state.isWorking }
    VStack(spacing: 0) {
      PageHeader(title: L("รอคุณอยู่", "Waiting for you"), count: waits.count) { IconButton(symbol: "xmark", words: L("ปิดแผงนี้  ⇧⌘I", "Close this panel  ⇧⌘I")) { nav.panel = nil } }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if waits.isEmpty { calm(quiet: failed.isEmpty && busy.isEmpty && news.isEmpty) }
          VStack(spacing: 10) {
            // rows do not change places under the pointer
            ForEach(steady.order(waits, still: over)) { c in
              if c.asks.isEmpty { Facts { WhoRow(nav: nav, chat: c, line: Say.line(c).text, ink: T.needsText) { Image(systemName: "hand.raised.fill").font(.system(size: 12)).foregroundStyle(T.needsText) } } }
              ForEach(c.asks) { AskCard(ask: $0, chat: c, nav: nav, place: .panel) }
            }
          }.onHover { over = $0 }
          if !failed.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
              FactsHead(title: L("ตอบไม่สำเร็จ", "No answer"), count: failed.count)
              Facts { ForEach(failed) { c in WhoRow(nav: nav, chat: c, line: Say.line(c).text, ink: T.dangerText) { Txt(Say.time(c.at), .small, T.text3).fixedSize() } } }
            }
          }
          if !busy.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
              FactsHead(title: L("กำลังทำงาน", "Working now"), count: busy.count)
              Facts {
                ForEach(busy.prefix(allWork ? busy.count : 6)) { c in WhoRow(nav: nav, chat: c, line: Say.line(c).text) { WorkClock(chat: c) } }
                if busy.count > 6 { more(busy.count - 6, $allWork) }
              }
            }
          }
          if !news.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
              FactsHead(title: L("ตอบแล้ว ยังไม่ได้อ่าน", "Answers to read"), count: news.count) { if news.count > 1 { Button(L("อ่านแล้วทั้งหมด", "Mark all read")) { for c in news { store.markRead(c.id) } }.buttonStyle(SoftButton(kind: .plain, height: 24)) } }
              Facts {
                ForEach(news.prefix(allNews ? news.count : 6)) { c in WhoRow(nav: nav, chat: c, line: Say.line(c).text, ink: T.text2) { Txt(Say.time(c.at), .small, T.text3).fixedSize() } }
                if news.count > 6 { more(news.count - 6, $allNews) }
              }
            }
          }
        }.padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 20)
      }.scrollIndicators(.never) // a mouse's wide scroller would push the content aside
    }
  }
  static func since(_ c: Chat) -> Date { if case .working(_, let d) = c.state { return d }; return .now }
  private func more(_ n: Int, _ open: Binding<Bool>) -> some View { FactButton(label: open.wrappedValue ? L("ย่อ", "Show less") : L("อีก \(n)", "\(n) more"), symbol: open.wrappedValue ? "chevron.up" : "chevron.down") { open.wrappedValue.toggle() } }
  private func calm(quiet: Bool) -> some View {
    VStack(spacing: 6) {
      Image(systemName: "checkmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(T.success).frame(width: 48, height: 48).background(T.success.opacity(0.14), in: .rect(cornerRadius: 48 * Face.soft, style: .continuous))
      Txt(L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), .cardTitle, T.text).padding(.top, 4)
      Txt(quiet ? L("เมื่อ oracle ขออนุญาตหรือให้เลือก จะมาอยู่ตรงนี้", "When an oracle needs a yes or a choice, it shows here") : L("ที่เหลือไปได้เอง", "The rest goes on by itself"), .preview, T.text3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }.frame(maxWidth: .infinity).padding(.top, quiet ? 60 : 16).padding(.bottom, 8).padding(.horizontal, 12)
  }
}

/// dots and how long already
struct WorkClock: View {
  let chat: Chat
  var body: some View {
    if case .working(_, let since) = chat.state { HStack(spacing: 6) { BusyDots(face: chat.face); RunningClock(since: since).font(.system(size: 12)).foregroundStyle(T.text2).fixedSize() } }
  }
}
