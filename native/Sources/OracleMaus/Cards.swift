import OracleCore
import OracleKit
import SwiftUI

/// a request that waits for the person: allow a tool, or pick from a menu. The same card in the chat, in the side panel
/// and in the menu bar, so the same question always looks and works the same.
struct AskCard: View {
  enum Place { case chat, panel, menuBar }
  let ask: Ask, chat: Chat, nav: Nav
  var place = Place.chat
  var body: some View {
    Group {
      switch ask.kind {
      case .approval(let tool, _, _, _): CardsApproval(ask: ask, tool: tool, chat: chat, nav: nav, place: place)
      case .menu(let question, let options): CardsMenu(ask: ask, question: question, options: options, chat: chat, nav: nav, place: place)
      }
    }
    .id(ask.id)
    .frame(maxWidth: place == .chat ? (ask.isApproval ? 680 : 560) : .infinity, alignment: .leading)
    .accessibilityElement(children: .contain)
  }
}

/// what every card shares: who asks, the room around it, and the answer going out
struct CardsShell<Content: View>: View {
  let title: String, symbol: String, ask: Ask, chat: Chat, nav: Nav, place: AskCard.Place
  @ViewBuilder let content: Content
  @Environment(\.openWindow) private var openWindow
  private var small: Bool { place != .chat }
  var body: some View {
    VStack(alignment: .leading, spacing: small ? 10 : 12) {
      if small {
        // the way to the chat: the words of the head are the button
        Button { MenuBarDoor.open(nav, chat.id, from: place, openWindow) } label: { head.contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().help(L("เปิดแชท \(Say.name(chat))", "Open \(Say.name(chat))"))
      } else { head }
      content
      if case .offline = nav.store.connection { Txt(L("ต่อ purrbot ไม่ได้ ตอบได้เมื่อกลับมาออนไลน์", "Not connected to purrbot. Answer when it is back."), .small, T.needs).fixedSize(horizontal: false, vertical: true) }
      else if small, let p = nav.store.conversation(chat.id).problem { Txt(Say.problem(p), .small, T.danger).fixedSize(horizontal: false, vertical: true) }
    }
    .padding(small ? 12 : 16).frame(maxWidth: .infinity, alignment: .leading)
    .sheetCard(small ? 12 : 18)
    // in the chat it is the one thing that waits: a ring all around says so
    .overlay { if !small { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.needs.opacity(0.45), lineWidth: 1) } }
  }
  private var head: some View {
    HStack(alignment: .top, spacing: 10) {
      if small { FaceView(chat.face, size: 28) }
      else { Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(T.needs).frame(width: 32, height: 32).background(T.needs.opacity(0.13), in: .circle).accessibilityHidden(true) }
      VStack(alignment: .leading, spacing: 1) {
        Txt(title, small ? Role.speaker : Role(15, .semibold, line: 21, thai: 24), T.text).fixedSize(horizontal: false, vertical: true)
        CardsMeta(ask: ask, chat: chat, small: small)
      }
      Spacer(minLength: 0)
      if small { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text3).padding(.top, 5) }
    }
  }
}

/// where it happens, and how long it waits. A menu has no true start time (it is seen on a screen), so it shows none.
private struct CardsMeta: View {
  let ask: Ask, chat: Chat, small: Bool
  /// a narrow card has room for the last part of the folder only
  private var folder: String? { chat.place.map { small ? ($0.folder as NSString).lastPathComponent : $0.folder } }
  var body: some View {
    TimelineView(.periodic(from: ask.at, by: 30)) { t in
      let parts = [folder, ask.isApproval ? L("รอมา \(Say.took(max(1, t.date.timeIntervalSince(ask.at))))", "waiting \(Say.took(max(1, t.date.timeIntervalSince(ask.at))))") : nil]
      Txt(parts.compactMap { $0 }.joined(separator: " · "), .small, T.text2).lineLimit(1).truncationMode(.middle)
    }
  }
}

/// a tool that wants to run
private struct CardsApproval: View {
  let ask: Ask, tool: String, chat: Chat, nav: Nav, place: AskCard.Place
  @State private var denying = false
  @State private var reason = ""
  /// a long request was opened to its end
  @State private var whole = false
  private var seen: Bool { whole || !CardsWhat.isLong(ask.parts, small: place != .chat) }
  private var height: CGFloat { place == .chat ? 36 : 28 }
  /// the shortcuts answer the open chat's first question only
  private var hasKeys: Bool { nav.chat == chat.id && chat.asks.first?.id == ask.id }
  private var off: Bool { if case .offline = nav.store.connection { return true }; return false }
  private func say(_ a: AskAnswer) { nav.store.answer(ask, in: chat.id, a); if place == .chat { nav.focus.take() } }
  /// nothing is allowed half read: until a long request is open, the button and the keys open it
  private func permit(_ a: AskAnswer) { if seen { say(a) } else { whole = true } }
  private func keys(_ k: String) -> String { hasKeys ? " \(k)" : "" }

  var body: some View {
    CardsShell(title: Say.askTitle(tool, Say.name(chat)), symbol: Say.tool(tool).symbol, ask: ask, chat: chat, nav: nav, place: place) {
      CardsWhat(parts: ask.parts, folder: chat.place?.cwd, small: place != .chat, whole: $whole)
      if denying { why } else { ViewThatFits(in: .horizontal) { row(long: true, height); row(long: false, height); row(long: false, 24); stacked }.background { if hasKeys, place == .chat, nav.sheet == nil, !nav.palette { shortcuts } } }
    }
  }
  /// the menu bar has these too, but its items stay grey when the question comes later, and in a chat's own window they
  /// would answer the main window's chat. Here they always answer the card one looks at.
  private var shortcuts: some View {
    Group {
      Button("") { permit(.allow) }.keyboardShortcut(.return)
      Button("") { permit(.allowAlways) }.keyboardShortcut(.return, modifiers: [.command, .shift])
      Button("") { say(.deny(reason: nil)) }.keyboardShortcut("d", modifiers: [.command, .shift])
    }.disabled(off).opacity(0).accessibilityHidden(true)
  }
  private func deny(_ height: CGFloat) -> some View {
    Button(L("ไม่อนุญาต", "Deny")) { denying = true }.buttonStyle(Pill(kind: .danger, height: height)).disabled(off)
      .help(L("ไม่ให้ทำ และบอกเหตุผลได้", "Say no, with a reason if you like") + (hasKeys ? L(" · ⇧⌘D ไม่อนุญาตทันที", " · ⇧⌘D says no at once") : ""))
  }
  private func always(_ long: Bool, _ height: CGFloat) -> some View {
    Button(long ? L("อนุญาตตลอดแชทนี้", "Allow for this chat") : L("อนุญาตทั้งแชท", "Allow in chat")) { permit(.allowAlways) }.buttonStyle(Pill(kind: .quiet, height: height)).disabled(off || !seen)
      .help(L("ให้ทำ และไม่ถามเรื่อง \(Say.toolName(tool)) อีกในแชทนี้", "Do it, and stop asking about \(Say.toolName(tool)) in this chat") + keys("⇧⌘↩"))
      .accessibilityLabel(L("อนุญาตตลอดแชทนี้", "Allow for this chat"))
  }
  private func allow(_ height: CGFloat) -> some View {
    Button(seen ? L("อนุญาต", "Allow") : L("ดูทั้งหมดก่อน", "Read it all first")) { permit(.allow) }.buttonStyle(Pill(kind: .tint(.of(chat.face)), height: height)).disabled(off)
      .help((seen ? L("ให้ทำครั้งนี้", "Do it this once") : L("เปิดดูจนจบ แล้วค่อยอนุญาต", "Open it to the end, then allow")) + keys("⌘↩"))
  }
  private func row(long: Bool, _ h: CGFloat) -> some View { let gap: CGFloat = place == .chat ? 8 : 6; return HStack(spacing: gap) { deny(h); Spacer(minLength: gap).padding(.horizontal, -gap); always(long, h); allow(h) } }
  private var stacked: some View { VStack(alignment: .trailing, spacing: 8) { always(true, height); HStack(spacing: 8) { deny(height); Spacer(minLength: 0); allow(height) } } }

  private var why: some View {
    VStack(alignment: .leading, spacing: 8) {
      SheetField(height: height) {
        KeyField(L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)"), text: $reason, size: place == .chat ? 14 : 13, color: T.text, hint: T.text3) { k in
          switch k { case .take: send(); return true; case .escape: back(); return true; default: return false }
        }
      }
      HStack(spacing: 8) {
        Spacer(minLength: 0)
        Button(L("กลับ", "Back")) { back() }.buttonStyle(Pill(kind: .quiet, height: height)).help(L("ยังไม่ตอบ Esc", "Do not answer yet Esc"))
        Button(L("ไม่อนุญาต", "Deny")) { send() }.buttonStyle(Pill(kind: .danger, height: height)).help(L("ส่งคำตอบ ↩", "Send this answer ↩"))
      }
    }
  }
  private func back() { denying = false; reason = ""; if place == .chat { nav.focus.take() } }
  private func send() { let r = reason.trimmingCharacters(in: .whitespacesAndNewlines); say(.deny(reason: r.isEmpty ? nil : r)) }
}
