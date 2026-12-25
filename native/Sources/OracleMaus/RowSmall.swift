import OracleCore
import OracleKit
import SwiftUI

/// a topic under its oracle: one line, further in
struct TopicRow: View {
  let nav: Nav, chat: Chat
  /// under the pinned faces no row says whose topic it is: then a small face does
  var face = false
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id, line = nav.line(chat)
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        HStack(spacing: 6) {
          let title = Txt(Say.name(chat), .body.weight(chat.unread || on ? .medium : .regular), T.text)
          if line.tone == .plain || line.tone == .draft { title.lineLimit(1) } else {
            // the whole step when there is room, else one short word: never half a word
            ViewThatFits(in: .horizontal) {
              HStack(spacing: 6) { title.fixedSize(); Txt(line.text, .small, RowInk.tone(line.tone)).fixedSize() }
              HStack(spacing: 6) { title.lineLimit(1); short(line.tone) }
            }
          }
          Spacer(minLength: 4)
          if case .working(_, let since) = chat.state, !chat.needsYou { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text2).fixedSize() }
          if chat.unread { CountBadge(max(1, chat.news)) }
          if over { Color.clear.frame(width: 24, height: 1) }
        }.padding(.leading, 58).padding(.trailing, 10).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
      }.buttonStyle(RowStyle(on: on, over: over, radius: 9)).accessibilityAddTraits(on ? .isSelected : [])
      .overlay(alignment: .leading) { if face { FaceView(chat.face, size: 18).opacity(0.85).padding(.leading, 21).allowsHitTesting(false).accessibilityHidden(true) } }
      .overlay(alignment: .trailing) { if over { MoreButton(nav: nav, chat: chat).padding(.trailing, 6) } }
      .help(line.tone == .plain ? Say.name(chat) : "\(Say.name(chat))\n\(line.text)")
      .contextMenu { RowMenu(nav: nav, chat: chat) }
    }
  }
  @ViewBuilder private func short(_ t: Say.Tone) -> some View {
    switch t {
    case .needs: Txt(L("รอคุณ", "Waiting"), .small, RowInk.needs).fixedSize()
    case .failed: Txt(L("ตอบไม่ได้", "No answer"), .small, RowInk.danger).fixedSize()
    default: SpinArc(Tint.of(chat.face).name).frame(width: 11, height: 11)
    }
  }
}

/// an agent that runs on this Mac and is nobody's chat yet
struct FleetRow: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        HStack(spacing: 9) {
          RowFace(chat: chat, size: 20, ground: on ? T.raised : T.side).frame(width: 24)
          Txt(Say.name(chat), .body, T.text).lineLimit(1).layoutPriority(1)
          Spacer(minLength: 4)
          if chat.needsYou { Txt(L("รอคุณ", "Waiting"), .small, RowInk.needs).fixedSize() }
          else if case .working(_, let since) = chat.state { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text2).fixedSize() }
          else { Txt((chat.place?.folder as NSString?)?.lastPathComponent ?? "", .small, on ? T.text2 : T.text3).lineLimit(1) }
          if over { Color.clear.frame(width: 24, height: 1) }
        }.padding(.leading, 18).padding(.trailing, 10).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
      }.buttonStyle(RowStyle(on: on, over: over, radius: 9)).accessibilityAddTraits(on ? .isSelected : [])
      .overlay(alignment: .trailing) { if over { MoreButton(nav: nav, chat: chat).padding(.trailing, 6) } }
      .help([Say.name(chat), chat.place?.folder ?? "", nav.line(chat).text].filter { !$0.isEmpty }.joined(separator: "\n"))
      .contextMenu { RowMenu(nav: nav, chat: chat) }
    }
  }
}

/// a face alone, when the list is a narrow column
struct RowIcon: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let on = nav.page == .chat && nav.current.map { ($0.kind == .topic ? $0.parent : nil) ?? $0.id } == chat.id
    let words = [Say.name(chat), nav.line(chat).text].filter { !$0.isEmpty }.joined(separator: "\n")
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        RowFace(chat: chat, ground: on ? T.raised : T.side)
          .overlay(alignment: .topTrailing) { if chat.unread { CountBadge(max(1, chat.news)).offset(x: 6, y: -5) } }
          .frame(maxWidth: .infinity, minHeight: 50)
      }.buttonStyle(RowStyle(on: on, over: over)).help(words).accessibilityLabel(words).contextMenu { RowMenu(nav: nav, chat: chat) }
    }
  }
}
