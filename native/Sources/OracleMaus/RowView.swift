import OracleCore
import OracleKit
import SwiftUI

/// one chat in two calm lines: who, when, and what it says, does or needs. A simple request is allowed right here.
struct RowView: View {
  let nav: Nav, chat: Chat, width: CGFloat
  /// how many topics it has, and whether they are shown under it
  var topics = 0
  var open = false
  /// a search result: says whose topic it is
  var found = false
  var on = false
  var body: some View {
    let line = nav.line(chat), quick = quickAsk(line.text), ask = quick?.ask
    Hover(chat.id) { over in
      Button { nav.words = ""; nav.go(chat.id) } label: {
        HStack(spacing: 10) {
          RowFace(chat: chat, ground: on ? T.raised : T.side)
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
              Txt(Say.name(chat), .name.weight(chat.unread ? .semibold : .medium), T.text).lineLimit(1).layoutPriority(1)
              if found, chat.kind == .topic, let p = chat.about { Txt(p, .small, T.text2).lineLimit(1) }
              if chat.pinned { mark("pin.fill", L("ปักหมุดไว้", "Pinned")) }
              if chat.muted { mark("bell.slash.fill", L("ปิดเสียงไว้", "Muted")) }
              Spacer(minLength: 4)
              trailing(over: over, quick: ask != nil)
            }.frame(minHeight: 21)
            HStack(spacing: 6) { if let q = quick, q.short { Label(q.words, systemImage: q.symbol).labelStyle(TightLabel()).font(Role.preview.font).foregroundStyle(RowInk.needs).lineLimit(1) } else { second(line) }; Spacer(minLength: 0); if chat.queued > 0 { queued }; if chat.unread { unread } }.frame(minHeight: 20)
          }
        }.padding(.leading, 12).padding(.trailing, 10).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
      }
      .buttonStyle(RowStyle(on: on, over: over)).help(tip(line.text)).accessibilityLabel(spoken(line.text)).accessibilityAddTraits(on ? .isSelected : [])
      .overlay(alignment: .topTrailing) {
        if let ask { Button(L("อนุญาต", "Allow")) { nav.store.answer(ask, in: chat.id, .allow) }.buttonStyle(Pill(kind: .tint(Tint.of(chat.face)), height: 24)).help(L("อนุญาตครั้งนี้: \(line.text)", "Allow once: \(line.text)")).padding(.top, 5).padding(.trailing, 7) }
        else if over { MoreButton(nav: nav, chat: chat).padding(.top, 4).padding(.trailing, 6) }
      }
      .overlay(alignment: .leading) { if topics > 0 { chevron } }
      .contextMenu { RowMenu(nav: nav, chat: chat) }
    }
  }

  private struct Quick { var ask: Ask, words: String, symbol: String, short: Bool }
  /// the request that may be answered here: only when all of it can be read in the row, as a sentence or as the bare command
  private func quickAsk(_ words: String) -> Quick? {
    guard let a = chat.asks.first, chat.asks.count == 1, case .approval(let tool, let detail, _, true) = a.kind else { return nil }
    func fits(_ s: String, _ extra: CGFloat) -> Bool { (s as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: Role.preview.size)]).width + extra <= width - 16 - 22 - 46 }
    if fits(words, 0) { return Quick(ask: a, words: words, symbol: "", short: false) }
    // the bare command does not say who asks: enough for the chat itself, not for one of a group or for a task
    return !detail.isEmpty && a.from == nil && a.job == nil && fits(detail, 20) ? Quick(ask: a, words: detail, symbol: Say.tool(tool).symbol, short: true) : nil
  }
  @ViewBuilder private func trailing(over: Bool, quick: Bool) -> some View {
    if quick { Text(L("อนุญาต", "Allow")).font(.system(size: 12, weight: .medium)).padding(.horizontal, 9).fixedSize().hidden() }
    else if case .working(_, let since) = chat.state, !chat.needsYou { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text2).fixedSize().opacity(over ? 0 : 1) }
    else { Txt(Say.time(chat.at), .time, on ? T.text2 : T.text3).lineLimit(1).fixedSize().opacity(over ? 0 : 1).accessibilityHidden(true) }
  }
  @ViewBuilder private func second(_ line: (text: String, tone: Say.Tone)) -> some View {
    switch line.tone {
    // the open chat says the same beside it, at the same moment; the others change calmly
    case .working where on && !found: Txt(line.text, .preview, T.text2).lineLimit(1)
    case .working: CalmStep(words: line.text, role: .preview, color: T.text2)
    case .draft:
      let head = L("ร่าง: ", "Draft: ")
      HStack(spacing: 0) { Txt(head, .preview, T.accentText).fixedSize(); Txt(String(line.text.dropFirst(head.count)), .preview, T.text2).lineLimit(1) }
    default: Txt(line.text.isEmpty ? Say.state(chat) : line.text, .preview, RowInk.tone(line.tone)).lineLimit(1)
    }
  }
  private var unread: some View { chat.muted ? CountBadge(max(1, chat.news), ground: T.ink(0.12), ink: T.text2) : CountBadge(max(1, chat.news)) }
  private var queued: some View {
    HStack(spacing: 3) { Image(systemName: "clock").font(.system(size: 10, weight: .medium)); Text("\(chat.queued)").font(Role.small.font).monospacedDigit() }
      .foregroundStyle(T.text2).fixedSize().accessibilityLabel(L("รอส่ง \(chat.queued)", "\(chat.queued) waiting to go out"))
  }
  private func mark(_ symbol: String, _ words: String) -> some View { Image(systemName: symbol).font(.system(size: 9, weight: .medium)).foregroundStyle(T.text2).accessibilityLabel(words) }
  private var chevron: some View {
    let words = open ? L("ปิดเรื่องย่อย", "Hide topics") : L("ดู \(topics) เรื่อง", "Show \(topics) topics")
    return Button { nav.fold("topics:" + chat.id, count: topics) } label: { Chevron(open: open).frame(width: 24, height: 30).contentShape(Rectangle()) }
      .buttonStyle(.plain).hand().help(words).accessibilityLabel(words).offset(x: -10)
  }
  private func tip(_ line: String) -> String { [Say.name(chat), chat.about ?? "", chat.asks.isEmpty ? "" : line].filter { !$0.isEmpty }.joined(separator: "\n") }
  private func spoken(_ line: String) -> String { [Say.name(chat), chat.unread ? L("ยังไม่ได้อ่าน \(max(1, chat.news))", "\(max(1, chat.news)) unread") : "", chat.needsYou ? L("รอคุณตอบ", "waiting for you") : "", line].filter { !$0.isEmpty }.joined(separator: ", ") }
}

/// "…": the row's menu for people who do not think of the right mouse button
struct MoreButton: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let words = L("ทำอะไรกับแชทนี้", "More for this chat")
    Group {
      Image(systemName: "ellipsis").font(.system(size: 12, weight: .semibold)).foregroundStyle(T.text2).frame(width: 26, height: 24).background(T.ink(0.07), in: .capsule).contentShape(Capsule())
    }.fixedSize().opensMenu(words) { RowMenu(nav: nav, chat: chat) }
  }
}
