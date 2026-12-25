import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// everything one can do with a chat: the same menu on a right click, behind a row's "…" and in the chat's header
struct RowMenu: View {
  let nav: Nav, chat: Chat
  @Environment(\.openWindow) private var openWindow
  private var store: OracleStore { nav.store }
  var body: some View {
    if let ask = chat.asks.first, case .approval(_, _, _, let whole) = ask.kind, whole {
      Button { store.answer(ask, in: chat.id, .allow) } label: { Label(L("อนุญาต", "Allow"), systemImage: "checkmark") }
      Divider()
    }
    Button { openWindow(id: "chat", value: chat.id) } label: { Label(L("เปิดในหน้าต่างใหม่", "Open in a new window"), systemImage: "macwindow") }
    if chat.kind == .oracle || chat.kind == .topic { Button { nav.newTopic(with: chat.id) } label: { Label(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") } }
    if chat.bot != nil { Button { nav.sheet = .newJob(chat.id) } label: { Label(L("มอบงานใหม่…", "New task…"), systemImage: "checklist") } }
    Divider()
    if chat.kind != .session { Button { store.toggle(pin: chat.id) } label: { Label(chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุด", "Pin"), systemImage: chat.pinned ? "pin.slash" : "pin") } }
    Button { store.toggle(mute: chat.id) } label: { Label(chat.muted ? L("เปิดการแจ้งเตือน", "Unmute") : L("ปิดการแจ้งเตือน", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") }
    if chat.last != nil, chat.last?.author != .me || chat.unread {
      Button { chat.unread ? store.markRead(chat.id) : store.markUnread(chat.id) } label: { Label(chat.unread ? L("อ่านแล้ว", "Mark as read") : L("ทำเป็นยังไม่อ่าน", "Mark as unread"), systemImage: chat.unread ? "checkmark.circle" : "circle.fill") }
    }
    Divider()
    if chat.kind == .topic { Button { nav.sheet = .rename(chat.id) } label: { Label(L("เปลี่ยนชื่อ…", "Rename…"), systemImage: "pencil") } }
    if chat.kind == .oracle || chat.kind == .bot { Button { nav.sheet = .look(chat.id) } label: { Label(L("รูปและสี…", "Picture and colour…"), systemImage: "paintpalette") } }
    if chat.session != nil, chat.kind != .group {
      if chat.state == .awake { Button { nav.sleep(chat.id) } label: { Label(L("ให้หลับ", "Let it sleep"), systemImage: "moon.zzz") } }
      if chat.state == .asleep || chat.state == .failed { Button { nav.wake(chat.id) } label: { Label(L("ปลุกให้ตื่นไว้", "Keep awake"), systemImage: "sunrise") } }
    }
    Button { nav.go(chat.id); nav.panel = .details } label: { Label(L("รายละเอียด", "Details"), systemImage: "info.circle") }
    if let cwd = chat.place?.cwd {
      Button { Mac.copy(cwd) } label: { Label(L("คัดลอกที่อยู่โฟลเดอร์", "Copy folder path"), systemImage: "folder") }
      Button { Mac.reveal(cwd) } label: { Label(L("เปิดใน Finder", "Show in Finder"), systemImage: "arrow.up.forward.app") }
    }
    if chat.kind == .topic || chat.kind == .group {
      Divider()
      Button { hide() } label: { Label(chat.kind == .topic ? L("ซ่อนเรื่องนี้", "Hide this topic") : L("ซ่อนกลุ่มนี้", "Hide this group"), systemImage: "eye.slash") }
    }
  }
  private func hide() { hideChat(nav, chat) }
}

/// the topic or group taken off the list a moment ago: the window offers it back
@MainActor @Observable final class JustHidden {
  static let shared = JustHidden()
  var chat: Chat?
}
/// off the list; the open one gives way to its oracle
@MainActor func hideChat(_ nav: Nav, _ chat: Chat) {
  let open = nav.chat == chat.id
  JustHidden.shared.chat = chat
  if open { nav.go(chat.parent ?? nav.store.recent.first { $0.id != chat.id }?.id) }
  nav.store.hide(chat.id)
}

/// "hidden · undo", for a while, over the text field. It covers nothing one needs and goes by itself
struct HiddenNote: View {
  let nav: Nav
  @State private var over = false
  var body: some View {
    if let c = JustHidden.shared.chat {
      HStack(spacing: 8) {
        Image(systemName: "eye.slash").font(.system(size: 12)).foregroundStyle(T.text3)
        Txt(L("ซ่อน “\(Say.name(c))” แล้ว", "“\(Say.name(c))” is hidden"), .preview, T.text).lineLimit(1)
        Button(L("เอากลับมา", "Undo")) { nav.store.unhide(c.id); JustHidden.shared.chat = nil; nav.go(c.id) }.buttonStyle(SoftButton(height: 24))
        IconButton(symbol: "xmark", words: L("ปิด", "Close"), size: 24) { JustHidden.shared.chat = nil }
      }
      .padding(.leading, 14).padding(.trailing, 6).frame(height: 40).frame(maxWidth: 420).fixedSize(horizontal: true, vertical: false).floats(20).onHover { over = $0 }
      .task(id: "\(c.id) \(over)") { guard !over else { return }; try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { JustHidden.shared.chat = nil } }
      .transition(.opacity)
    }
  }
}

/// the "…" that takes the place of the time while the pointer is over a row
struct RowMore: View {
  let nav: Nav, chat: Chat
  var size: CGFloat = 24
  @State private var over = false
  var body: some View {
    Menu { RowMenu(nav: nav, chat: chat) } label: {
      Image(systemName: "ellipsis").font(.system(size: 13, weight: .medium)).foregroundStyle(over ? T.text : T.text2).frame(width: size, height: size).background(Circle().fill(T.ink(over ? 0.1 : 0))).contentShape(Circle())
    }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).hand().onHover { over = $0 }.help(L("ทำอะไรได้อีก", "More")).accessibilityLabel(L("เพิ่มเติม: ", "More: ") + Say.name(chat))
  }
}
