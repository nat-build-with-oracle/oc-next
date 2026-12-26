import OracleCore
import OracleKit
import SwiftUI

/// Everything that waits for the person, to answer one after the other: questions first, then what failed, who works now,
/// and answers nobody read yet.
struct NeedsView: View {
  let nav: Nav
  @State private var all: Set<String> = []
  var body: some View {
    let q = NeedsQueue(nav.store)
    PaperPage(L("รอคุณตอบ", "Waiting for you")) {
      if nav.panelIsLayer || !nav.saysTrouble, let t = LineTrouble.now(nav.store) { TroubleCard(trouble: t) }
      if q.count > 0 {
        VStack(spacing: 12) {
          ForEach(q.asks) { AskCard(ask: $0.ask, chat: $0.chat, nav: nav, place: .list).transition(.opacity.combined(with: .scale(scale: 0.96))) }
          // it waits, and what it asks could not be read: only its chat can tell
          ForEach(q.silent) { row($0) }
        }.animation(.snappy(duration: 0.3), value: q.asks.map(\.id))
      } else {
        VStack(spacing: 6) {
          Image(systemName: "checkmark").font(.system(size: 26, weight: .semibold)).foregroundStyle(T.success).frame(width: 72, height: 72).background(T.success.opacity(0.13), in: .circle).padding(.bottom, 8).accessibilityHidden(true)
          Txt(L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), .heading, T.text).whole().accessibilityAddTraits(.isHeader)
          Txt(L("คำถามจาก oracle จะมาอยู่ตรงนี้ ตอบได้เลย", "Questions from your oracles show up here, to answer right away."), .body, T.text2).whole()
        }.multilineTextAlignment(.center).padding(.vertical, 24).frame(maxWidth: .infinity)
      }
      part(L("ตอบไม่สำเร็จ", "Could not answer"), q.failed)
      part(L("กำลังทำงาน", "Working now"), q.working)
      part(L("ยังไม่ได้อ่าน", "Not read yet"), q.unread)
    }
  }
  @ViewBuilder private func part(_ title: String, _ chats: [Chat]) -> some View {
    if !chats.isEmpty {
      let few = 5, open = all.contains(title), cut = chats.count > few + 1 && !open
      VStack(alignment: .leading, spacing: 4) {
        Txt("\(title) \(chats.count)", .label.weight(.semibold), T.text2).padding(.horizontal, 16).accessibilityAddTraits(.isHeader)
        ForEach(cut ? Array(chats.prefix(few)) : chats) { row($0) }
        if cut { Button { withAnimation { _ = all.insert(title) } } label: { Txt(L("ดูทั้ง \(chats.count)", "Show all \(chats.count)"), .label, T.accentText).padding(.horizontal, 16).frame(minHeight: 44) }.buttonStyle(.row(T.inner)) }
      }
    }
  }
  private func row(_ c: Chat) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      RowView(nav: nav, chat: c).padding(.horizontal, -16)
      if c.state == .failed { FixButton(fix: Say.failure(Transcript.failure(from: c.last?.text ?? ""), "").fix, chat: c, nav: nav).padding(.leading, 72).padding(.bottom, 6) }
    }
  }
}

@MainActor struct NeedsQueue {
  struct One: Identifiable { let ask: Ask, chat: Chat; var id: String { ask.id } }
  /// the longest wait first
  let asks: [One]
  /// chats that wait, with nothing one could answer from here
  let silent: [Chat]
  let failed: [Chat], working: [Chat], unread: [Chat]
  var count: Int { asks.count + silent.count }
  init(_ s: OracleStore) {
    let waits = s.needsYou
    // one session can stand behind two chats: a question is asked once
    var seen: Set<String> = []
    asks = waits.flatMap { c in c.asks.map { One(ask: $0, chat: c) } }.sorted { ($0.ask.at, $0.id) < ($1.ask.at, $1.id) }.filter { seen.insert($0.id).inserted }
    silent = waits.filter(\.asks.isEmpty)
    let failed = s.chats.values.filter { $0.state == .failed && !$0.muted }.sorted(by: ListModel.newest)
    self.failed = failed
    // who began last stands on top, and nobody changes place while working
    func since(_ c: Chat) -> Date { if case .working(_, let d) = c.state { return d }; return .distantPast }
    working = s.working.sorted { (since($0), $0.id) > (since($1), $1.id) }
    unread = s.unread.filter { c in !c.needsYou && !failed.contains { $0.id == c.id } }
  }
}
