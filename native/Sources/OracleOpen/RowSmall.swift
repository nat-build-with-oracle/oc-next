import OracleCore
import OracleKit
import SwiftUI

/// a topic under its oracle, indented to the oracle's words. marker: whose it is, under the pinned faces
struct TopicRow: View {
  let nav: Nav, chat: Chat, marker: Bool
  var compact = false
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        if compact {
          // two short lines under the face say more than five letters and "…"
          VStack(spacing: 2) {
            Txt(Say.name(chat), chat.unread ? .headerSub.weight(.semibold) : .headerSub, on || chat.unread ? T.text : T.text2).lineLimit(2).multilineTextAlignment(.center)
            TopicMark(chat: chat)
          }.padding(.horizontal, 3).padding(.vertical, 5).frame(maxWidth: .infinity, minHeight: 28).contentShape(Rectangle())
        } else {
          HStack(spacing: 6) {
            if marker { FaceView(chat.face, size: 16, corner: Face.soft) } else { Image(systemName: "bubble.left").font(.system(size: 11)).foregroundStyle(T.text3) }
            Txt(Say.name(chat), chat.unread ? .preview.weight(.medium) : .preview, on || chat.unread ? T.text : T.text2).lineLimit(1)
            Spacer(minLength: 2)
            TopicMark(chat: chat).opacity(over ? 0 : 1)
          }.padding(.leading, marker ? 20 : 42).padding(.trailing, 10).frame(height: 28).contentShape(Rectangle())
        }
      }
      .buttonStyle(RowStyle(on: on, over: over)).hand()
      .overlay(alignment: .trailing) { if over, !compact { RowMore(nav: nav, chat: chat).padding(.trailing, 6) } }
    }
    .contextMenu { RowMenu(nav: nav, chat: chat) }.help(Say.name(chat) + "\n" + Say.line(chat).text)
  }
}
/// what a topic's row or tab says about itself: waits, works, failed, new
struct TopicMark: View {
  let chat: Chat
  var body: some View {
    if chat.needsYou { Image(systemName: "hand.raised.fill").font(.system(size: 11)).foregroundStyle(T.needsText).accessibilityLabel(L("รอคุณ", "waiting for you")) }
    else if chat.state.isWorking { PulseDots(T.text3, size: 4, gap: 2.5, rise: 2, seconds: 0.9).frame(height: 6).accessibilityLabel(Say.state(chat)) }
    else if chat.state == .failed { Image(systemName: "xmark.circle.fill").font(.system(size: 11)).foregroundStyle(T.dangerText).accessibilityLabel(Say.state(chat)) }
    else if chat.unread { Circle().fill(T.accent).frame(width: 7, height: 7).accessibilityLabel(L("ใหม่", "new")) }
  }
}

/// a session that runs on this Mac
struct FleetRow: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id, quiet = on ? T.text2 : T.text3
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        HStack(spacing: 10) {
          BadgedFace(chat: chat, size: 28, ground: on ? T.selected : over ? T.hover : T.side)
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) { Txt(Say.name(chat), .preview.weight(.semibold), T.text).lineLimit(1); Spacer(minLength: 4); Txt(Say.time(chat.at), .small, quiet).monospacedDigit().fixedSize().opacity(over ? 0 : 1) }
            if chat.state.isWorking || chat.needsYou { RowLine(chat: chat, quiet: quiet, role: .about) } else { Txt(chat.place?.folder ?? "", .about, quiet).lineLimit(1).truncationMode(.head) }
          }
        }.padding(.horizontal, 8).frame(minHeight: 46)
      }
      .buttonStyle(RowStyle(on: on, over: over)).hand()
      .overlay(alignment: .topTrailing) { if over { RowMore(nav: nav, chat: chat).padding(.trailing, 6) } }
    }
    .contextMenu { RowMenu(nav: nav, chat: chat) }
  }
}

/// a pinned oracle: a big face, one click away. Also every row of the narrow list (small)
struct PinTile: View {
  let nav: Nav, chat: Chat
  var small = false
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id, line = Say.line(chat)
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        VStack(spacing: 0) {
          BadgedFace(chat: chat, size: small ? 44 : 56, ground: on ? T.selected : over ? T.hover : T.side).padding(.bottom, small ? 0 : 5)
          if !small {
            Txt(Say.name(chat), .pinned, T.text).lineLimit(1).allowsTightening(true).minimumScaleFactor(0.85)
            Txt(under, .headerSub, on ? T.text2 : T.text3).lineLimit(1)
          }
        }
        .padding(.horizontal, 4).padding(.vertical, small ? 6 : 7).frame(maxWidth: .infinity, minHeight: small ? 58 : 84)
      }
      .buttonStyle(RowStyle(on: on, over: over)).hand()
    }
    .contextMenu { RowMenu(nav: nav, chat: chat) }
    .help([Say.name(chat), RowWords.about(chat, nav.store), line.text].filter { !$0.isEmpty }.joined(separator: "\n"))
    .accessibilityLabel([Say.name(chat), line.text].joined(separator: ", "))
  }
  private var under: String { chat.state.isWorking ? Say.state(chat) : chat.kind == .topic ? nav.store.chat(chat.parent ?? "")?.name ?? "" : chat.kind == .group ? L("กลุ่ม", "Group") : chat.about ?? "" }
}
