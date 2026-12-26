import OracleCore
import OracleKit
import SwiftUI

/// one line of the list, whatever it is
struct RowView: View {
  let nav: Nav, row: ListRow
  var body: some View {
    let on = nav.isSplit && nav.chat == row.chat.id
    switch row.shape {
    case .chat: ChatRow(nav: nav, chat: row.chat, on: on)
    case .needs: NeedRow(nav: nav, chat: row.chat, on: on)
    case .fleet: ChatRow(nav: nav, chat: row.chat, on: on, face: 44)
    case .topic(let marker): TopicRow(nav: nav, chat: row.chat, marker: marker, on: on)
    case .more(let n, let open): MoreRow(nav: nav, chat: row.chat, count: n, open: open)
    }
  }
}

/// face, name and time, what it is for, and its last words or what it does now
private struct ChatRow: View {
  let nav: Nav, chat: Chat, on: Bool
  var face: CGFloat = 56
  var body: some View {
    let about = RowWords.about(chat, nav.store)
    Button { nav.go(chat.id) } label: {
      HStack(alignment: .top, spacing: 12) {
        BadgedFace(chat: chat, size: face, ground: on ? T.selected : T.page).padding(.top, 2)
        VStack(alignment: .leading, spacing: 0) {
          RowHead(chat: chat)
          if !about.isEmpty { Txt(about, .about, T.text3).lines(1).truncationMode(chat.kind == .session ? .head : .tail) }
          RowLine(chat: chat)
        }
      }.padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(PressStyle(ground: on ? T.selected : .clear)).accessibilityLabel(RowWords.spoken(chat, nav.store)).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// name and time; with very large letters the time goes under the name
private struct RowHead: View {
  let chat: Chat
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let big = reader.isAccessibilitySize, all = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
    all {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Name(Say.name(chat))
        if chat.muted { Icon("bell.slash", 12, T.text3) }
      }
      if !big { Spacer(minLength: 4) }
      if chat.at != nil { Txt(Say.time(chat.at), .small, T.text3).monospacedDigit().lineLimit(1).fixedSize() }
    }
  }
}

/// line 3: a running step with its clock, a request, an error, a draft, or the last words
struct RowLine: View {
  let chat: Chat
  var role = Role.preview
  var body: some View {
    let l = Say.line(chat)
    HStack(alignment: .firstTextBaseline, spacing: 5) {
      if case .working(let d, let since) = chat.state, !chat.needsYou {
        Txt(Say.doing(d), role, T.text2).lines(1).truncationMode(.middle)
        Clock(since, role, T.text3)
      } else if chat.last == nil, l.tone == .plain {
        Txt(RowWords.state(chat), role, T.text3).lines(1)
      } else {
        let fresh = chat.unread && l.tone == .plain
        Txt(l.text, fresh ? role.weight(.semibold) : role, l.tone == .needs || l.tone == .draft ? T.needsText : l.tone == .failed ? T.dangerText : fresh ? T.text : T.text3).lines(1)
      }
      if chat.queued > 0 {
        Spacer(minLength: 2)
        HStack(spacing: 3) { Icon("clock", 12, T.text3); Txt("\(chat.queued)", .small, T.text3).monospacedDigit() }.fixedSize()
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// somebody waits: what for, and the answer right here when the row shows all there is to know
private struct NeedRow: View {
  let nav: Nav, chat: Chat, on: Bool
  var body: some View {
    let ask = chat.asks.first, held = JustAnswered.shared.held[chat.id]
    VStack(alignment: .leading, spacing: 0) {
      Button { nav.go(chat.id) } label: {
        HStack(alignment: .top, spacing: 12) {
          BadgedFace(chat: chat, size: 56, ground: T.raised).padding(.top, 2)
          VStack(alignment: .leading, spacing: 0) {
            RowHead(chat: chat)
            if chat.kind == .topic || chat.kind == .session { Txt(RowWords.about(chat, nav.store), .about, T.text3).lines(1) }
            Txt(ask.map(Say.ask) ?? Say.line(chat).text, .preview, ask == nil ? T.text3 : T.needsText).lineLimit(ask?.isWhole == true ? nil : 3).fixedSize(horizontal: false, vertical: true)
          }
        }.padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 2).frame(maxWidth: .infinity, alignment: .leading)
      }.buttonStyle(PressStyle()).accessibilityLabel(RowWords.spoken(chat, nav.store))
      Group {
        if let held { HeldNote(held: held, role: .preview.weight(.semibold), size: 17).frame(minHeight: 44).transition(.opacity) }
        else if let ask {
          if JustAnswered.shared.lost.contains(ask.id) { LostNote() }
          buttons(ask)
        }
      }.padding(.leading, 80).padding(.trailing, 12).padding(.bottom, 6)
    }
    .card(line: on ? T.needs : T.needs.opacity(0.45), width: on ? 2 : 1).padding(.vertical, 4)
    .moves(.snappy(duration: 0.2), held)
  }
  private func buttons(_ ask: Ask) -> some View {
    let who = Who.name(chat, nav.store)
    return ButtonRow {
      switch ask.kind {
      case .approval(_, _, _, let whole):
        if whole { Button(L("อนุญาต", "Allow")) { JustAnswered.shared.answer(ask, in: chat, .allow, nav.store) }.buttonStyle(SoftButton(kind: .primary, height: 36)).disabled(nav.store.isOffline).accessibilityLabel(L("อนุญาตให้ \(who)", "Allow \(who)")) }
        Button(whole ? L("ดู", "View") : L("ดูก่อนตอบ", "Look first")) { nav.go(chat.id) }.buttonStyle(SoftButton(height: 36)).accessibilityLabel(L("ดูคำขอของ \(who)", "View the request of \(who)"))
      case .menu: Button(L("เลือกคำตอบ", "Choose")) { nav.go(chat.id) }.buttonStyle(SoftButton(height: 36)).accessibilityLabel(L("เลือกคำตอบให้ \(who)", "Choose for \(who)"))
      }
      if chat.asks.count > 1 { Txt(L("อีก \(chat.asks.count - 1) อย่าง", "\(chat.asks.count - 1) more"), .small, T.text3) }
    }
  }
}

/// a topic under its oracle, indented to the oracle's words. marker: whose it is, under the pinned faces
private struct TopicRow: View {
  let nav: Nav, chat: Chat, marker: Bool, on: Bool
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let news = chat.needsYou || chat.unread && !chat.muted || chat.state.isWorking || chat.state == .failed, isBig = reader.isAccessibilitySize
    let when = Txt(Say.time(chat.at), .small, T.text3).monospacedDigit().fixedSize()
    Button { nav.go(chat.id) } label: {
      HStack(spacing: 10) {
        if marker { FaceView(chat.face, size: 26, corner: Face.soft) } else { Icon("bubble.left", 14, T.text3) }
        VStack(alignment: .leading, spacing: 0) {
          Txt(Say.name(chat), chat.unread ? .preview.weight(.semibold) : .preview, on || chat.unread ? T.text : T.text2).lines(1).multilineTextAlignment(.leading)
          if isBig, !news { when }
        }
        if chat.muted { Icon("bell.slash", 12, T.text3) }
        Spacer(minLength: 4)
        if news { TopicMark(chat: chat) } else if !isBig { when }
      }.padding(.leading, marker ? 27 : 80).padding(.trailing, 14).frame(minHeight: 44)
    }.buttonStyle(PressStyle(radius: R.box, ground: on ? T.selected : .clear)).accessibilityLabel(RowWords.spoken(chat, nav.store)).accessibilityAddTraits(on ? .isSelected : [])
  }
}

private struct MoreRow: View {
  let nav: Nav, chat: Chat, count: Int, open: Bool
  var body: some View {
    Button { nav.fold("topics:" + chat.id, count: 9) } label: {
      Txt(open ? L("ย่อหัวข้อ", "Fewer topics") : L("อีก \(count) หัวข้อ", "\(count) more topics"), .about.weight(.medium), T.accentText).padding(.leading, 80).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }.buttonStyle(PressStyle(radius: R.box))
  }
}

/// a pinned oracle: a big face, one tap away, and what it does under its name
struct PinTile: View {
  let nav: Nav, chat: Chat, size: CGFloat
  var body: some View {
    let on = nav.isSplit && nav.chat == chat.id
    // a menu, not a context menu: of several of those in one row of a list iOS opens the first, whichever face was held
    Menu { RowMenu(nav: nav, chat: chat) } label: {
      VStack(spacing: 0) {
        BadgedFace(chat: chat, size: size, ground: on ? T.selected : T.page).padding(.bottom, 7)
        Name(Say.name(chat), .preview.weight(.semibold))
        if case .working(_, let since) = chat.state, RunningClock.knows(since) { Clock(since, .small, T.text3) } else { Txt(under, .small, T.text3).lines(1) }
      }.multilineTextAlignment(.center).padding(.horizontal, 4).padding(.vertical, 8).frame(maxWidth: .infinity)
    } primaryAction: { nav.go(chat.id) }
    .menuStyle(.button).buttonStyle(PressStyle(ground: on ? T.selected : .clear))
    .accessibilityRepresentation { Button { nav.go(chat.id) } label: { Color.clear }.accessibilityLabel(RowWords.spoken(chat, nav.store)).contextMenu { RowMenu(nav: nav, chat: chat) }.accessibilityAddTraits(on ? .isSelected : []) }
  }
  private var under: String { chat.state == .failed ? Say.line(chat).text : chat.kind == .topic || chat.kind == .group ? RowWords.about(chat, nav.store) : chat.about ?? RowWords.state(chat) }
}
