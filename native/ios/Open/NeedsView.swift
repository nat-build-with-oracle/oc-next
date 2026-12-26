import OracleCore
import OracleKit
import SwiftUI

/// Everything one would otherwise look for in the list. What waits comes first, whole, and is answered right here; under it
/// what went wrong, who is at work, and the answers to read.
struct NeedsView: View {
  let nav: Nav
  var close: (() -> Void)?
  @State private var all = false
  var body: some View {
    let s = nav.store, waits = JustAnswered.shared.order(s.chats.values.filter { $0.needsYou || JustAnswered.shared.held[$0.id] != nil })
    let failed = s.recent.filter { $0.state == .failed && !$0.needsYou }
    let busy = s.working.filter { !$0.needsYou }.sorted { since($0) < since($1) }
    let news = s.unread.filter { !$0.needsYou && $0.state != .failed && !$0.state.isWorking }
    NavigationStack {
      ScrollView {
        let rest = !failed.isEmpty || !busy.isEmpty || !news.isEmpty
        TwoSides(hasBoth: rest) {
          if let t = LineTrouble.now(s) { TroubleCard(trouble: t) }
          if waits.isEmpty { Calm(rest: rest) } else { VStack(spacing: 12) { ForEach(waits) { WaitCard(nav: nav, chat: $0) } } }
        } second: {
          if !failed.isEmpty { Part(L("ตอบไม่สำเร็จ", "No answer"), count: failed.count) { ForEach(failed) { c in WhoRow(nav: nav, chat: c, line: Say.line(c).text, ink: T.dangerText) { When(chat: c) } } } }
          if !busy.isEmpty { Part(L("กำลังทำงาน", "Working now"), count: busy.count) { ForEach(busy) { c in WhoRow(nav: nav, chat: c, line: Say.line(c).text) { WorkClock(chat: c) } } } }
          if !news.isEmpty {
            Part(title: L("ตอบแล้ว ยังไม่ได้อ่าน", "Answers to read"), count: news.count) {
              ForEach(all ? news : Array(news.prefix(6))) { c in WhoRow(nav: nav, chat: c, line: Say.line(c).text, ink: T.text2) { When(chat: c) } }
              if news.count > 6 { DoRow(label: all ? L("ย่อ", "Show less") : L("ดูอีก \(news.count - 6)", "\(news.count - 6) more"), symbol: all ? "chevron.up" : "chevron.down") { all.toggle() } }
            } end: {
              if news.count > 1 { Button(L("อ่านแล้วทั้งหมด", "Mark all read")) { for c in news { s.markRead(c.id) } }.buttonStyle(SoftButton(kind: .plain, height: 36)) }
            }
          }
        }
      }
      .background(T.page).refreshable { await askAgain(s) }.scrollDismissesKeyboard(.interactively).readsRequests(s)
      .navigationTitle(L("รอคุณ", "Waiting")).navigationBarTitleDisplayMode(close == nil ? .large : .inline).closes(close)
    }
  }
  private func since(_ c: Chat) -> Date { if case .working(_, let d) = c.state { d } else { .now } }
}

private struct When: View {
  let chat: Chat
  var body: some View { Txt(Say.time(chat.at), .small, T.text3).monospacedDigit().fixedSize() }
}

/// dots, and how long already
struct WorkClock: View {
  let chat: Chat
  var body: some View {
    if case .working(_, let since) = chat.state { HStack(spacing: 7) { PulseDots(T.ink(of: chat.face, 3), size: 5, gap: 3, rise: 2, seconds: 0.9).frame(height: 7); Clock(since, .small, T.text3) } }
  }
}

/// a chat's request. Answered, it keeps its place for a moment and says so: the next card must not slide under the finger
private struct WaitCard: View {
  let nav: Nav, chat: Chat
  @State private var last: Ask?
  var body: some View {
    let held = JustAnswered.shared.held[chat.id], now = held == nil ? chat.asks.first : last
    VStack(alignment: .leading, spacing: 0) {
      if let now {
        AskCard(ask: now, chat: chat, nav: nav, isAway: true).id(now.id).opacity(held == nil ? 1 : 0).accessibilityHidden(held != nil).overlay {
          if let held { HeldNote(held: held, role: .title, size: 20).padding(.horizontal, 16).frame(maxWidth: .infinity, maxHeight: .infinity).card(line: held.ink.opacity(0.4)) }
        }
        if chat.asks.count > 1, held == nil { Txt(L("แล้วอีก \(chat.asks.count - 1) อย่างจาก \(Who.name(chat, nav.store))", "Then \(chat.asks.count - 1) more from \(Who.name(chat, nav.store))"), .small, T.text3).padding(.horizontal, 16).padding(.top, 6) }
      } else if chat.needsYou {
        // what it waits for can only be seen in its chat
        Box { WhoRow(nav: nav, chat: chat, line: Say.line(chat).text, ink: T.needsText) { Icon("chevron.right", 13, T.text3, .semibold) } }
      }
    }
    .onChange(of: held == nil ? chat.asks.first?.id : nil, initial: true) { if JustAnswered.shared.held[chat.id] == nil { last = chat.asks.first ?? last } }
    .moves(.easeOut(duration: 0.18), held)
  }
}

private struct Calm: View {
  /// something follows below
  let rest: Bool
  var body: some View {
    VStack(spacing: 4) {
      Sign(symbol: "checkmark", tint: T.success, ink: T.success, size: 64).padding(.bottom, 10)
      Txt(L("ไม่มีใครรอคุณ", "Nobody waits for you"), .empty, T.text)
      Txt(rest ? L("ที่เหลือไปต่อได้เอง", "The rest goes on by itself") : L("เมื่อ oracle ขออนุญาตหรือให้เลือก จะมาอยู่ตรงนี้", "When an oracle needs a yes or a choice, it shows here"), .preview, T.text3)
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.horizontal, 16).padding(.top, rest ? 20 : 88).padding(.bottom, 12)
  }
}
