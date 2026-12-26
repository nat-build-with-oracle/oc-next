import OracleCore
import OracleKit
import SwiftUI

/// what stands under an oracle or beside a small face: the open one is marked where list and chat stand side by side
private struct SmallRow<C: View>: View {
  let chat: Chat, nav: Nav
  @ViewBuilder var content: C
  var body: some View {
    let here = nav.isSplit && nav.chat == chat.id, inset: CGFloat = nav.isSplit ? 12 : T.rowEdge, radius: CGFloat = nav.isSplit ? 12 : 0
    Button { nav.words = ""; nav.go(chat.id) } label: { HStack(spacing: 12) { content }.padding(.horizontal, inset).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading) }
      .buttonStyle(RowPress(radius: radius)).background(here ? T.selected : .clear, in: .rect(cornerRadius: radius, style: .continuous))
      .contextMenu { RowMenu(chat: chat, nav: nav) }
      .accessibilityLabel(chat.spoken(nav.store)).accessibilityAddTraits(here ? .isSelected : []).padding(.horizontal, T.rowEdge - inset)
  }
}

/// a topic, under its oracle
struct TopicRow: View {
  let chat: Chat, nav: Nav
  var body: some View {
    SmallRow(chat: chat, nav: nav) {
      ZStack {
        if chat.state.isWorking { PulseDots(T.text, size: 9, count: 1) }
        else if chat.state == .failed { Sign("exclamationmark.circle.fill", 13, T.danger) }
        else { Sign("bubble.left", 13, T.text3) }
      }.frame(width: 48)
      Txt(Say.name(chat), .preview.weight(chat.unread ? .semibold : .regular), T.text).few()
      if chat.muted { Sign("bell.slash", 11, T.text2) }
      if chat.draft != nil { Sign("pencil", 13, T.text2) }
      Spacer(minLength: 4)
      if case .working(_, let since) = chat.state { Clock(since: since) }
      else if chat.unread, !chat.muted { Badge(count: chat.news) }
      else { Txt(Say.time(chat.at), .small, T.text2).monospacedDigit().fixedSize() }
    }
  }
}

/// the topics of an oracle that have nothing new, as one line that opens in place
struct MoreTopics: View {
  let count: Int, open: Bool, toggle: () -> Void
  var body: some View {
    Button(action: toggle) {
      HStack(spacing: 8) { Txt(open ? L("ย่อเรื่องเก่า", "Fewer topics") : L("อีก \(count) เรื่อง", "\(count) more topics"), .small, T.text3); Chevron(open: open); Spacer(minLength: 0) }
        .padding(.leading, T.rowEdge + 60).padding(.trailing, T.rowEdge).frame(minHeight: 44)
    }.buttonStyle(RowPress())
  }
}

/// a session somebody started in a terminal: nobody's chat yet
struct SessionRow: View {
  let chat: Chat, nav: Nav
  var body: some View {
    SmallRow(chat: chat, nav: nav) {
      RowFace(chat: chat, size: 32, fades: true).frame(width: 48)
      VStack(alignment: .leading, spacing: 0) {
        Txt(Say.name(chat), .preview.weight(.medium), T.text).few()
        Txt(chat.state.isWorking ? Say.line(chat).text : chat.place?.folder ?? Say.state(chat), .small, T.text2).few().truncationMode(.middle)
      }
      Spacer(minLength: 4)
      if case .working(_, let since) = chat.state { Clock(since: since) }
    }
  }
}
