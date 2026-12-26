import OracleCore
import OracleKit
import SwiftUI

/// one chat of the list: face, name, when, and what it says, does or needs. What nobody has read yet is told in two lines,
/// what was read in one.
struct RowView: View {
  let nav: Nav, chat: Chat
  /// a search result: says whose topic it is
  var found = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let on = nav.isOpen(chat.id), line = nav.line(chat)
    Button { nav.go(chat.id) } label: {
      HStack(alignment: .center, spacing: 14) {
        StateFace(chat: chat, ground: on ? T.raised : T.side)
        VStack(alignment: .leading, spacing: 1) {
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Txt(Say.name(chat), .name, T.text).lineLimit(reader.isAccessibilitySize ? 3 : 1).layoutPriority(1)
            if chat.muted { mark("bell.slash.fill") }
            if chat.pinned, chat.kind != .oracle { mark("pin.fill") }
            if !reader.isAccessibilitySize, hasTime { Spacer(minLength: 8); time }
          }
          if found, chat.kind == .topic, let p = chat.about { Txt(L("เรื่องกับ \(p)", "Topic with \(p)"), .small, T.text2).lineLimit(1) }
          HStack(alignment: .top, spacing: 8) {
            second(line)
            Spacer(minLength: 0)
            if chat.queued > 0 { queued }
            if chat.unread { CountBadge(n: max(1, chat.news), ground: chat.muted ? T.ink(0.14) : T.accentText, ink: chat.muted ? T.text : T.onInk) }
          }
          if reader.isAccessibilitySize, hasTime { time }
        }
      }.padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
    }
    .buttonStyle(.row(on: on)).padding(.horizontal, 8)
    .accessibilityElement(children: .ignore).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton).accessibilityLabel(Spoken.row(chat, line.text))
    .chatActions(nav, chat)
  }
  /// one that never spoke has no time, and its name the whole line
  private var hasTime: Bool { chat.at != nil || chat.state.isWorking }
  @ViewBuilder private var time: some View {
    if case .working(_, let since) = chat.state, !chat.needsYou { RunningClock(since: since).role(.small).foregroundStyle(T.text2).fixedSize() }
    else { Txt(Say.time(chat.at), .small, T.text2).fixedSize() }
  }
  @ViewBuilder private func second(_ line: (text: String, tone: Say.Tone)) -> some View {
    let lines = reader.isAccessibilitySize ? 3 : !found && (chat.unread || chat.needsYou) ? 2 : 1
    switch line.tone {
    case .working: CalmStep(words: line.text, role: .preview, color: T.text2).lineLimit(lines)
    case .needs: Txt(line.text, .preview, T.needs).lineLimit(lines)
    case .failed: Txt(line.text, .preview, T.danger).lineLimit(lines)
    case .draft:
      // the kit puts the word in front; it is what one looks for
      let head = L("ร่าง: ", "Draft: ")
      Text("\(Text(head).foregroundStyle(T.accentText))\(Text(String(line.text.dropFirst(head.count))).foregroundStyle(T.text2))").role(.preview).lineLimit(lines)
    case .plain: Txt(line.text.isEmpty ? Say.state(chat) : line.text, .preview, chat.unread ? T.text : T.text2).lineLimit(lines)
    }
  }
  private var queued: some View {
    HStack(spacing: 3) { Image(systemName: "clock"); Text("\(chat.queued)").monospacedDigit() }.role(.small).foregroundStyle(T.text2).fixedSize().padding(.top, 1)
  }
  private func mark(_ symbol: String) -> some View { Image(systemName: symbol).font(.system(size: 11, weight: .medium)).foregroundStyle(T.text2) }
}

/// a topic under its oracle: one line, further in. Under the pinned faces a small face says whose it is.
struct TopicRow: View {
  let nav: Nav, chat: Chat
  var face = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let on = nav.isOpen(chat.id), line = nav.line(chat)
    Button { nav.go(chat.id) } label: {
      HStack(spacing: 10) {
        if face { StateFace(chat: chat, size: 28, ground: on ? T.raised : T.side).frame(width: 52) }
        VStack(alignment: .leading, spacing: 0) {
          Txt(Say.name(chat), Role.preview.weight(chat.unread ? .semibold : .regular), T.text).lineLimit(reader.isAccessibilitySize ? 3 : 1)
          switch line.tone {
          case .needs: Txt(line.text, .small, T.needs).lineLimit(2)
          case .failed: Txt(line.text, .small, T.danger).lineLimit(1)
          case .working: CalmStep(words: line.text, role: .small, color: T.text2).lineLimit(1)
          default: EmptyView()
          }
        }
        Spacer(minLength: 4)
        if chat.unread { CountBadge(n: max(1, chat.news)) }
        if case .working(_, let since) = chat.state, !chat.needsYou { RunningClock(since: since).role(.small).foregroundStyle(T.text2).fixedSize() }
        else { Txt(Say.time(chat.at), .small, T.text2).fixedSize() }
      }.padding(.leading, face ? 14 : 80).padding(.trailing, 12).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
    .buttonStyle(.row(T.small, on: on)).padding(.horizontal, 8)
    .accessibilityElement(children: .ignore).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    .accessibilityLabel(Spoken.row(chat, line.tone == .plain ? L("เรื่องกับ \(chat.about ?? "")", "topic with \(chat.about ?? "")") : line.text))
    .chatActions(nav, chat)
  }
}

/// a row as one sentence
@MainActor enum Spoken {
  static func row(_ c: Chat, _ line: String) -> String {
    let state: String? = c.needsYou ? L("รอคุณตอบ", "waiting for you") : c.state.isWorking ? L("กำลังทำงาน", "working") : c.state == .asleep ? L("หลับอยู่", "asleep") : c.state == .awake ? L("ตื่นอยู่", "awake") : nil
    return [Say.name(c), c.unread ? L("ใหม่ \(max(1, c.news)) ข้อความ", "\(max(1, c.news)) new") : nil, state, line, c.queued > 0 ? L("รอส่ง \(c.queued)", "\(c.queued) waiting to go out") : nil,
      c.muted ? L("ปิดเสียงไว้", "muted") : nil, c.state.isWorking ? nil : Say.time(c.at)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
  }
}
