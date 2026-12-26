import OracleCore
import OracleKit
import SwiftUI

/// everything that waits for the person in one place, the longest wait first: answer it here, or open its chat. Under it
/// what else changed while one was away.
struct NeedsView: View {
  let nav: Nav
  var body: some View {
    let store = nav.store, waits = store.needsYou
    Sheeted(L("รอคุณตอบ", "Waiting for you"), close: { nav.panel = nil }) {
      SheetPage {
        if waits.isEmpty { nothing } else {
          VStack(alignment: .leading, spacing: 28) {
            ForEach(waits) { c in
              if c.id != waits.first?.id { Hair() }
              if c.asks.isEmpty {
                // it waits in its pane, but the pane did not say for what
                ChatLine(c, Say.state(c), color: T.needs) { nav.go(c.id) } right: { Sign("chevron.right", 12, T.text3) }
              }
              ForEach(c.asks) { AskCard(ask: $0, chat: c, nav: nav, away: true) }
            }
          }
        }
        rest(L("ตอบไม่ได้", "Could not answer"), store.chats.values.filter { $0.state == .failed }.sorted { ($0.at ?? .distantPast) > ($1.at ?? .distantPast) }, color: T.danger) { time($0) }
        rest(L("กำลังทำงาน", "Working now"), store.working.filter { !$0.needsYou }.sorted { since($0) < since($1) }) { c in Clock(since: since(c)) }
        rest(L("คำตอบใหม่", "New answers"), store.unread.filter { !$0.needsYou && $0.state != .failed && !$0.state.isWorking }) { Badge(count: $0.news) }
      }
    }
  }
  private var nothing: some View {
    Blank(L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), L("เมื่อ oracle ขออนุญาตหรือให้เลือก ตอบได้จากตรงนี้", "When an oracle asks for permission or a choice, you can answer it here")).frame(maxWidth: .infinity)
  }
  @ViewBuilder private func rest<R: View>(_ title: String, _ all: [Chat], color: Color = T.text2, @ViewBuilder _ right: @escaping (Chat) -> R) -> some View {
    if !all.isEmpty { SheetPart(title, count: all.count) { Fewer(all) { c in ChatLine(c, Say.line(c).text, color: color) { nav.go(c.id) } right: { right(c) } } } }
  }
  private func since(_ c: Chat) -> Date { if case .working(_, let s) = c.state { return s }; return .now }
  private func time(_ c: Chat) -> some View { Txt(Say.time(c.at), .small, T.text2).monospacedDigit().fixedSize() }
}

/// a long list shows its first few and opens in place
struct Fewer<V: Identifiable, R: View>: View {
  let all: [V], few: Int
  @ViewBuilder let row: (V) -> R
  @State private var open = false
  init(_ all: [V], few: Int = 6, @ViewBuilder row: @escaping (V) -> R) { self.all = all; self.few = few; self.row = row }
  var body: some View {
    // a line that hides only one row would save nothing
    let long = all.count > few + 1
    ForEach(long && !open ? Array(all.prefix(few)) : all) { row($0) }
    if long { ActLine(open ? L("ย่อ", "Show less") : L("ดูทั้งหมด \(all.count)", "Show all \(all.count)"), open ? "chevron.up" : "chevron.down") { withAnimation(Motion.isLess ? nil : .default) { open.toggle() } } }
  }
}
