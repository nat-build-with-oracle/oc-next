import OracleCore
import OracleKit
import SwiftUI

/// The pinned ones: large faces, always in the same place, one tap away. Three side by side on a phone, four where they
/// fit or make full rows; with very large words two.
struct PinGrid: View {
  let nav: Nav, chats: [Chat]
  @State private var width: CGFloat = 370
  @Environment(\.dynamicTypeSize) private var reader
  private var columns: Int {
    if reader.isAccessibilitySize { return 2 }
    // rows that come out even look calmer: four pins stand in one row, six in two
    return width >= 440 || chats.count == 4 || chats.count == 7 || chats.count == 8 ? 4 : 3
  }
  var body: some View {
    let n = columns, each = width / CGFloat(n), face: CGFloat = each >= 100 ? 72 : each >= 84 ? 64 : 56
    // a plain grid: a lazy one guesses its height first, and the list of iOS 26 then never finds rest
    Grid(alignment: .top, horizontalSpacing: 0, verticalSpacing: 4) {
      ForEach(Array(stride(from: 0, to: chats.count, by: n)), id: \.self) { from in
        GridRow {
          ForEach(chats[from..<min(from + n, chats.count)]) { Pin(nav: nav, chat: $0, size: face, name: each >= 100 ? .label : .small) }
          ForEach(min(from + n, chats.count)..<(from + n), id: \.self) { _ in Color.clear.gridCellUnsizedAxes(.vertical).accessibilityHidden(true) }
        }
      }
    }
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    .padding(.horizontal, 8)
  }
}

private struct Pin: View {
  let nav: Nav, chat: Chat, size: CGFloat, name: Role
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let on = nav.isOpen(chat.id)
    // Held, it opens its menu. Not a context menu: of several of those in one row of a list iOS opens the first, whichever
    // face the finger is on.
    Menu { RowMenu(nav: nav, chat: chat) } label: {
      VStack(spacing: 0) {
        StateFace(chat: chat, size: size, ground: on ? T.raised : T.side).padding(.bottom, 10)
          .overlay(alignment: .topTrailing) { if chat.unread { CountBadge(n: max(1, chat.news), ground: chat.muted ? T.text2 : T.accentText).padding(2).background(on ? T.raised : T.side, in: .capsule).offset(x: 8, y: -6) } }
        Txt(Say.name(chat), name.weight(.semibold), T.text).lineLimit(reader.isAccessibilitySize ? 2 : 1)
        state
      }.multilineTextAlignment(.center).padding(.horizontal, 2).padding(.top, 14).padding(.bottom, 8).frame(maxWidth: .infinity)
    } primaryAction: { nav.go(chat.id) }
    .menuStyle(.button).buttonStyle(.row(on: on))
    .accessibilityRepresentation {
      Button(Spoken.row(chat, nav.line(chat).text)) { nav.go(chat.id) }.accessibilityAddTraits(on ? .isSelected : []).accessibilityActions { RowMenu(nav: nav, chat: chat) }
    }
  }
  /// one short word or time: enough to know whether to go there
  @ViewBuilder private var state: some View {
    if chat.needsYou { Txt(L("รอคุณตอบ", "Waiting"), .small.weight(.medium), T.needs).lineLimit(1) }
    else if case .working(_, let since) = chat.state {
      // under way since before this app came: nobody knows for how long
      if RunningClock.knows(since) { RunningClock(since: since).role(.small).foregroundStyle(T.text2).frame(minHeight: Role.small.line) } else { Txt(L("กำลังทำ", "Working"), .small, T.text2).lineLimit(1) }
    }
    else if chat.state == .failed { Txt(L("ตอบไม่ได้", "No answer"), .small.weight(.medium), T.danger).lineLimit(1) }
    else if chat.draft != nil { Txt(L("ร่างไว้", "Draft"), .small, T.accentText).lineLimit(1) }
    else { Txt(Say.time(chat.at), .small, T.text2).lineLimit(1) }
  }
}
