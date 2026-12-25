import OracleCore
import OracleKit
import SwiftUI

/// what a row's button looks like: its ground says "open" and "under the pointer"
struct RowStyle: ButtonStyle {
  var on = false, over = false
  func makeBody(configuration c: Configuration) -> some View {
    c.label.background(on ? T.selected : over ? T.hover : .clear, in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
      .scaleEffect(c.isPressed ? 0.99 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed)
  }
}

enum RowWords {
  /// line 2: what it is for
  @MainActor static func about(_ c: Chat, _ store: OracleStore) -> String {
    switch c.kind {
    case .topic: return c.parent.flatMap { store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") } ?? ""
    case .group: return ([L("\(c.members.count) oracle", "\(c.members.count) oracles")] + c.members.prefix(4).map(\.name)).joined(separator: " · ")
    case .session: return c.place?.folder ?? ""
    default: return c.about ?? ""
    }
  }
}

/// a chat in the list: face, name and time, what it is for, and its last words or what it does now
struct ChatRow: View {
  let nav: Nav, chat: Chat
  /// in "waiting for you": it can be answered here
  var answers = false
  /// something else than opening it (search with "@")
  var tap: (() -> Void)?
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id
    Hover(chat.id) { over in
      Button { if let tap { tap() } else { nav.go(chat.id) } } label: { face(on, over) }
        .buttonStyle(RowStyle(on: on, over: over)).hand()
        .overlay(alignment: .topTrailing) { if over { RowMore(nav: nav, chat: chat).padding(.top, 5).padding(.trailing, 6) } }
        .overlay(alignment: .bottomLeading) { if answers { NeedButtons(nav: nav, chat: chat, open: on).padding(.leading, 60).padding(.bottom, 8) } }
    }
    .contextMenu { RowMenu(nav: nav, chat: chat) }
    .accessibilityElement(children: .contain)
  }

  private func face(_ on: Bool, _ over: Bool) -> some View {
    let quiet = on ? T.text2 : T.text3, about = RowWords.about(chat, nav.store)
    return HStack(alignment: .top, spacing: 8) {
      BadgedFace(chat: chat, size: 44, ground: on ? T.selected : over ? T.hover : T.side).padding(.top, answers ? 2 : 3)
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 4) {
          Txt(Say.name(chat), .name, T.text).lineLimit(1)
          if chat.muted { Image(systemName: "bell.slash").font(.system(size: 10)).foregroundStyle(quiet).help(L("ปิดการแจ้งเตือน", "Muted")) }
          Spacer(minLength: 4)
          Txt(Say.time(chat.at), .small, quiet).monospacedDigit().lineLimit(1).fixedSize().opacity(over ? 0 : 1)
        }
        if answers {
          Txt(chat.asks.first.map(Say.ask) ?? Say.state(chat), .preview, chat.needsYou ? T.needsText : quiet).lineLimit(3).fixedSize(horizontal: false, vertical: true)
          Color.clear.frame(height: 30)
        } else {
          if !about.isEmpty { Txt(about, .about, quiet).lineLimit(1) }
          RowLine(chat: chat, quiet: quiet)
        }
      }.frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
    }
    .padding(.horizontal, 8).padding(.vertical, answers ? 6 : 0).frame(minHeight: answers ? 84 : 66)
    .accessibilityElement(children: .combine)
  }
}

/// line 3: a running step with its clock, a request, an error, a draft, or the last words
struct RowLine: View {
  let chat: Chat, quiet: Color
  var role = Role.preview
  var body: some View {
    let l = Say.line(chat)
    HStack(spacing: 4) {
      if case .working(let d, let since) = chat.state {
        Txt(Say.doing(d), role, quiet).lineLimit(1)
        HStack(spacing: 4) { Text("·"); RunningClock(since: since) }.font(role.font).foregroundStyle(quiet).fixedSize()
      } else if chat.last == nil, l.tone == .plain {
        Txt(chat.state == .asleep ? L("หลับอยู่", "Asleep") : Say.state(chat), role, quiet).lineLimit(1)
      } else {
        let fresh = chat.unread && l.tone == .plain
        Txt(l.text, fresh ? role.weight(.medium) : role, l.tone == .needs || l.tone == .draft ? T.needsText : l.tone == .failed ? T.dangerText : fresh ? T.text : quiet).lineLimit(1)
      }
      if chat.queued > 0 {
        Spacer(minLength: 2)
        HStack(spacing: 2) { Image(systemName: "clock").font(.system(size: 10)); Text("\(chat.queued)").font(Role.small.font).monospacedDigit() }.foregroundStyle(quiet).fixedSize()
          .help(L("\(chat.queued) ข้อความรอส่ง", "\(chat.queued) waiting to go out")).accessibilityLabel(L("\(chat.queued) ข้อความรอส่ง", "\(chat.queued) waiting to go out"))
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// the row's own answer: Allow when the row shows all there is to allow, else the way to the card
private struct NeedButtons: View {
  let nav: Nav, chat: Chat, open: Bool
  var body: some View {
    HStack(spacing: 6) {
      if let ask = chat.asks.first {
        switch ask.kind {
        case .approval(_, _, _, let whole):
          if whole { Button(L("อนุญาต", "Allow")) { nav.store.answer(ask, in: chat.id, .allow) }.buttonStyle(SoftButton(kind: .primary, height: 24)).help(L("อนุญาตครั้งนี้", "Allow this once")) }
          if !open { Button(whole ? L("ดู", "View") : L("ดูก่อนตอบ", "Look first")) { nav.go(chat.id) }.buttonStyle(SoftButton(height: 24)) }
        case .menu: if !open { Button(L("เลือกคำตอบ", "Choose")) { nav.go(chat.id) }.buttonStyle(SoftButton(height: 24)) }
        }
        if open, !ask.isWhole { Txt(L("ตอบในแชทที่เปิดอยู่", "Answer in the open chat"), .small, T.text2) }
        if chat.asks.count > 1 { Txt(L("อีก \(chat.asks.count - 1) อย่าง", "\(chat.asks.count - 1) more"), .small, T.text3) }
      }
    }
  }
}
private extension Ask {
  /// a row shows all there is to allow
  var isWhole: Bool { if case .approval(_, _, _, true) = kind { true } else { false } }
}
