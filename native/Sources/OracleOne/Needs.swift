import OracleCore
import OracleKit
import SwiftUI

/// the four groups of the menu bar: questions first, then what failed, who works now, and answers nobody read yet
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

/// one chat in the menu bar: face, name, place, what is going on, and the clock
struct NeedsLine: View {
  enum Kind { case waits, failed, working, unread }
  let chat: Chat, nav: Nav, kind: Kind, open: () -> Void
  var body: some View {
    Button(action: open) {
      HStack(spacing: 10) {
        RowPicture(face: Here.face(chat), size: 28, needs: chat.needsYou, works: chat.state.isWorking, asleep: chat.state == .asleep, ground: T.sheet)
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 6) {
            Txt(Here.name(chat), .name, T.text).lineLimit(1).layoutPriority(1)
            if let place = Here.spot(chat.id) { Txt(place, .small, T.text2).lineLimit(1) }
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
    .buttonStyle(DetailsPress()).help(kind == .failed ? trouble.why : L("เปิดแชท \(Here.name(chat))", "Open \(Here.name(chat))"))
    .accessibilityLabel("\(Here.name(chat)) \(line)")
    .overlay(alignment: .trailing) { if kind == .failed { fix.padding(.trailing, 12) } }
  }
  private var trouble: Say.Trouble { Say.failure(Transcript.failure(from: chat.last?.text ?? ""), Here.name(chat)) }
  private var fix: some View { CardsFix(fix: trouble.fix, chat: chat, nav: nav, height: 24) }
  private var line: String { kind == .failed ? trouble.title : Say.line(chat).text }
}
