import OracleCore
import OracleKit
import SwiftUI

/// the side panel with everything that waits for the person: questions first and answerable here, then what failed, who
/// works now, and answers nobody read yet
struct NeedsPanel: View {
  let nav: Nav
  @State private var all: Set<String> = []
  var body: some View {
    let q = NeedsQueue(nav.store)
    VStack(spacing: 0) {
      DetailsHead(title: L("รอคุณตอบ", "Waiting for you"), count: q.count, keys: "⇧⌘I") { nav.panel = nil }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if q.count > 0 {
            VStack(spacing: 8) {
              ForEach(q.asks) { AskCard(ask: $0.ask, chat: $0.chat, nav: nav, place: .panel) }
              // it waits, and what it asks could not be read: only its chat can tell
              if !q.silent.isEmpty { rows(q.silent, .waits) }
            }
          } else { calm }
          part(L("ตอบไม่สำเร็จ", "Could not answer"), "failed", q.failed, .failed)
          part(L("กำลังทำงาน", "Working now"), "working", q.working, .working)
          part(L("ยังไม่ได้อ่าน", "Not read yet"), "unread", q.unread, .unread)
        }.padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 20)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.side)
  }
  private var calm: some View {
    HStack(spacing: 10) {
      Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.success).frame(width: 32, height: 32).background(T.success.opacity(0.13), in: .circle).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) {
        Txt(L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), .cardTitle, T.text)
        Txt(L("คำถามจาก oracle จะมาอยู่ตรงนี้ ตอบได้เลย", "Questions from your oracles show up here."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }.padding(12).sheetCard(12)
  }
  private func rows(_ chats: [Chat], _ kind: NeedsLine.Kind) -> some View { DetailsRows(chats) { _, c in NeedsLine(chat: c, nav: nav, kind: kind) { nav.go(c.id) } } }
  @ViewBuilder private func part(_ title: String, _ id: String, _ chats: [Chat], _ kind: NeedsLine.Kind) -> some View {
    if !chats.isEmpty {
      let open = all.contains(id), cut = chats.count > 7 && !open
      VStack(alignment: .leading, spacing: 4) {
        DetailsLabel("\(title) \(chats.count)") { if chats.count > 7 { DetailsMore(open ? L("ย่อ", "Less") : L("ดูทั้งหมด", "Show all")) { if open { all.remove(id) } else { all.insert(id) } } } }
        rows(cut ? Array(chats.prefix(6)) : chats, kind)
      }
    }
  }
}

/// the same four groups for the panel and the menu bar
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
    func newest(_ a: Chat, _ b: Chat) -> Bool { (a.at ?? .distantPast, a.id) > (b.at ?? .distantPast, b.id) }
    let failed = s.chats.values.filter { $0.state == .failed && !$0.muted }.sorted(by: newest)
    self.failed = failed
    // who began last stands on top, and nobody changes place while working
    func since(_ c: Chat) -> Date { if case .working(_, let d) = c.state { return d }; return .distantPast }
    working = s.working.sorted { (since($0), $0.id) > (since($1), $1.id) }
    unread = s.unread.filter { c in !c.needsYou && !failed.contains { $0.id == c.id } }
  }
}

/// one chat in the panel or the menu bar: face, name, what is going on, and the clock
struct NeedsLine: View {
  enum Kind { case waits, failed, working, unread }
  let chat: Chat, nav: Nav, kind: Kind, open: () -> Void
  var body: some View {
    Button(action: open) {
      HStack(spacing: 10) {
        RowFace(chat: chat, size: 28, ground: T.sheet)
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 6) {
            Txt(Say.name(chat), .name, T.text).lineLimit(1)
            Spacer(minLength: 0)
            if case .working(_, let since) = chat.state { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text2) }
            else if kind != .failed { Txt(Say.time(chat.at), .time, T.text3).fixedSize() }
          }
          HStack(spacing: 6) {
            Txt(line, .preview, kind == .failed ? T.danger : kind == .waits ? T.needs : T.text2).lineLimit(1)
            if kind == .unread { Spacer(minLength: 0); Circle().fill(T.accent).frame(width: 8, height: 8).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
          }
        }
        // room for the repair button, which lies on top so that it is a button of its own
        if kind == .failed { fix.hidden() }
      }.padding(.horizontal, 12).padding(.vertical, 7).frame(minHeight: 50)
    }
    .buttonStyle(DetailsPress()).help(kind == .failed ? trouble.why : L("เปิดแชท \(Say.name(chat))", "Open \(Say.name(chat))"))
    .accessibilityLabel("\(Say.name(chat)) \(line)")
    .overlay(alignment: .trailing) { if kind == .failed { fix.padding(.trailing, 12) } }
  }
  private var trouble: Say.Trouble { Say.failure(Transcript.failure(from: chat.last?.text ?? ""), Say.name(chat)) }
  private var fix: some View { CardsFix(fix: trouble.fix, chat: chat, nav: nav, height: 24) }
  private var line: String { kind == .failed ? trouble.title : Say.line(chat).text }
}
