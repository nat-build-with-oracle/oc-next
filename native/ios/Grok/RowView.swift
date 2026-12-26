import OracleCore
import OracleKit
import SwiftUI

extension Chat {
  /// an approval that shows all there is: it may be answered from a list
  var quickAsk: Ask? { if let a = asks.first, case .approval(_, _, _, true) = a.kind { return a }; return nil }
  /// "Solis / west side": a topic that does not stand under its oracle says whose it is
  @MainActor func title(_ store: OracleStore) -> String { kind == .topic ? [parent.flatMap { store.chat($0)?.name }, Say.name(self)].compactMap { $0 }.joined(separator: " / ") : Say.name(self) }
  /// who works there, asks and waits: in a topic the oracle one has it with, in a session of the terminal the one whose folder it runs in
  @MainActor func who(_ store: OracleStore) -> String { kind == .topic ? parent.flatMap { store.chat($0)?.name } ?? Say.name(self) : Say.speaker(self) }
  /// what a button or a notice calls it: a topic together with its oracle
  @MainActor func called(_ store: OracleStore) -> String { kind == .topic ? title(store) : Say.speaker(self) }
  /// a row read out: name, how it is, what was said, how many are new, and when
  @MainActor func spoken(_ store: OracleStore) -> String {
    let line = Say.line(self).text, state = Say.state(self)
    return [title(store), state, line == state ? "" : line, unread ? L("ใหม่ \(news)", "\(news) new") : "", muted ? L("ปิดเสียง", "muted") : "", Say.time(at)].filter { !$0.isEmpty }.joined(separator: ", ")
  }
}

/// one chat: face, name, one line that says how it is, and when it waits for you, the answer right here
struct RowView: View {
  let chat: Chat, place: ListPart.Kind, nav: Nav
  @Environment(\.dynamicTypeSize) private var reader
  @Environment(\.ground) private var ground
  private var here: Bool { nav.isSplit && nav.chat == chat.id }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { nav.words = ""; nav.go(chat.id) } label: {
        HStack(alignment: chat.needsYou || reader.isAccessibilitySize ? .top : .center, spacing: 12) {
          RowFace(chat: chat, fades: true).environment(\.ground, here ? T.selected : ground).padding(.top, chat.needsYou ? 2 : 0)
          VStack(alignment: .leading, spacing: 2) { head; RowLine(chat: chat, nav: nav); if reader.isAccessibilitySize { time } }
        }
        .padding(.horizontal, inset).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
      }
      .buttonStyle(RowPress(radius: radius)).accessibilityLabel(chat.spoken(nav.store)).accessibilityAddTraits(here ? .isSelected : [])
      if chat.needsYou { RowAnswer(chat: chat, nav: nav).padding(.leading, inset + 60).padding(.trailing, inset).padding(.top, -6).padding(.bottom, 10) }
    }
    .background(here ? T.selected : .clear, in: .rect(cornerRadius: radius, style: .continuous))
    .contextMenu { RowMenu(chat: chat, nav: nav) }
    .padding(.horizontal, T.rowEdge - inset)
  }
  /// beside the chat the open row is marked, so it stands 8 from the edges; the faces stay where they are
  private var inset: CGFloat { nav.isSplit ? 12 : T.rowEdge }
  private var radius: CGFloat { nav.isSplit ? 16 : 0 }
  /// nothing at all where nobody has written yet: an empty text has no line for the name to stand on, and pushes it up
  @ViewBuilder private var time: some View { let t = Say.time(chat.at); if !t.isEmpty { Txt(t, .small, T.text2).monospacedDigit().lineLimit(1).fixedSize() } }

  private var head: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Txt(chat.title(nav.store), .name.weight(chat.unread && !chat.muted ? .semibold : .medium), T.text).few()
      if chat.muted { Sign("bell.slash", 12, T.text2) }
      if chat.pinned, place != .pinned { Sign("pin.fill", 11, T.text2) }
      Spacer(minLength: 4)
      if chat.queued > 0 { HStack(spacing: 3) { Sign("paperplane", 11, T.text2); Txt("\(chat.queued)", .small, T.text2).monospacedDigit() }.accessibilityHidden(true) }
      if !reader.isAccessibilitySize { time }
    }
  }
}

/// the second line: what waits, what goes on and since when, what failed, a draft, or the last words
struct RowLine: View {
  let chat: Chat, nav: Nav
  var body: some View {
    let line = Say.line(chat), all = chat.quickAsk != nil
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      if line.tone == .draft { Sign("pencil", 13, T.text2) }
      if line.tone == .failed { Sign("exclamationmark.circle.fill", 13, T.danger) }
      // what may be allowed from here is shown to its last word
      Txt(chat.doing(nav) ?? (line.text.isEmpty ? " " : line.text), .preview, line.tone == .needs ? T.needs : line.tone == .failed ? T.danger : T.text2)
        .few(all ? nil : chat.needsYou ? 3 : 1).fixedSize(horizontal: false, vertical: all)
      Spacer(minLength: 2)
      if case .working(_, let since) = chat.state { Clock(since: since) }
      if chat.unread { if chat.muted { Txt("\(chat.news)", .small, T.text2).monospacedDigit() } else { Badge(count: chat.news) } }
    }
  }
}

/// the extra line of a row that waits: answer it here, or go and look
struct RowAnswer: View {
  let chat: Chat, nav: Nav
  @State private var allowed = 0
  var body: some View {
    let name = chat.called(nav.store)
    Keys {
      if let a = chat.quickAsk {
        Button(L("อนุญาต", "Allow")) { if nav.store.answer(a, in: chat.id, .allow) != nil { allowed += 1 } }.buttonStyle(Capsuled(kind: .needs)).disabled(!nav.store.connection.isOnline).mark(.allow)
          .accessibilityLabel(L("อนุญาตให้ \(name)", "Allow \(name)"))
        Button(L("เปิดดู", "Open")) { nav.go(chat.id) }.buttonStyle(Capsuled()).accessibilityLabel(L("เปิดแชทกับ \(name)", "Open the chat with \(name)"))
      } else {
        // a choice, or a request too long for a row: it is read in the chat first
        Button(chat.asks.first?.isApproval == true ? L("อ่านแล้วตอบ", "Read and answer") : L("เลือกคำตอบ", "Answer")) { nav.go(chat.id) }.buttonStyle(Capsuled(kind: .needs)).accessibilityLabel(L("ตอบ \(name)", "Answer \(name)"))
      }
      if chat.asks.count > 1 { Txt(L("อีก \(chat.asks.count - 1)", "\(chat.asks.count - 1) more"), .small, T.text2) }
    }.sensoryFeedback(.success, trigger: allowed)
  }
}
