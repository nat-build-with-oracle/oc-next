import OracleCore
import OracleKit
import SwiftUI

/// everything one can do with a chat: a long press on its row, its chip or its line in the details
struct RowMenu: View {
  let nav: Nav, chat: Chat
  @Environment(\.openWindow) private var openWindow
  @Environment(\.supportsMultipleWindows) private var hasWindows
  private var store: OracleStore { nav.store }
  var body: some View {
    Section {
      if chat.kind == .oracle || chat.kind == .topic { Button(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") { nav.newTopic(with: chat.id) } }
      if chat.bot != nil { Button(L("มอบงานใหม่…", "New task…"), systemImage: "checklist") { nav.sheet = .newJob(chat.id) } }
      if hasWindows { Button(L("เปิดในหน้าต่างใหม่", "Open in a new window"), systemImage: "macwindow.badge.plus") { openWindow(id: "chat", value: chat.id) } }
    }
    Section {
      if chat.kind != .session { Button(chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุด", "Pin"), systemImage: chat.pinned ? "pin.slash" : "pin") { store.toggle(pin: chat.id) } }
      Button(chat.muted ? L("เปิดการแจ้งเตือน", "Unmute") : L("ปิดการแจ้งเตือน", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") { store.toggle(mute: chat.id) }
      ReadButton(chat: chat, store: store)
    }
    Section {
      if chat.kind == .topic { Button(L("เปลี่ยนชื่อ…", "Rename…"), systemImage: "pencil") { nav.sheet = .rename(chat.id) } }
      if chat.kind == .oracle || chat.kind == .bot { Button(L("รูปและสี…", "Picture and colour…"), systemImage: "paintpalette") { nav.sheet = .look(chat.id) } }
      if chat.session != nil, chat.kind != .group {
        if chat.state == .awake { Button(L("ให้หลับ", "Let it sleep"), systemImage: "moon.zzz") { nav.sleep(chat.id) } }
        if chat.state == .asleep || chat.state == .failed { Button(L("ปลุกให้ตื่นไว้", "Keep awake"), systemImage: "sunrise") { nav.wake(chat.id) } }
      }
      if let cwd = chat.place?.cwd { Button(L("คัดลอกที่อยู่โฟลเดอร์", "Copy folder path"), systemImage: "folder") { Clip.copy(cwd) } }
      Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.go(chat.id); nav.panel = .details }
    }
    if chat.kind == .topic || chat.kind == .group {
      Section { Button(chat.kind == .topic ? L("ซ่อนเรื่องนี้", "Hide this topic") : L("ซ่อนกลุ่มนี้", "Hide this group"), systemImage: "eye.slash") { JustHidden.hide(chat, nav) } }
    }
  }
}

/// read or unread: in the menu and under a swipe
struct ReadButton: View {
  let chat: Chat, store: OracleStore
  var body: some View {
    if chat.last != nil, chat.last?.author != .me || chat.unread {
      Button(chat.unread ? L("อ่านแล้ว", "Mark as read") : L("ทำเป็นยังไม่อ่าน", "Mark as unread"), systemImage: chat.unread ? "checkmark.circle" : "message.badge") { chat.unread ? store.markRead(chat.id) : store.markUnread(chat.id) }
    }
  }
}

extension View {
  /// what a row answers to besides a tap: swipes for the quick things, a long press for all of them
  func rowDeeds(_ chat: Chat, _ nav: Nav) -> some View {
    let store = nav.store
    return self
      .swipeActions(edge: .leading) {
        ReadButton(chat: chat, store: store).tint(T.count)
        if chat.kind != .session { Button(chat.pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin"), systemImage: chat.pinned ? "pin.slash" : "pin") { store.toggle(pin: chat.id) }.tint(T.unread) }
      }
      .swipeActions(edge: .trailing) {
        if chat.kind == .topic || chat.kind == .group { Button(L("ซ่อน", "Hide"), systemImage: "eye.slash") { JustHidden.hide(chat, nav) }.tint(Color(light: "#5B606B", dark: "#4A4F5B")) }
        Button(chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") { store.toggle(mute: chat.id) }.tint(T.group.color)
      }
      .contextMenu { RowMenu(nav: nav, chat: chat) }
  }
}

/// the topic or group taken off the list a moment ago: it can be had back
@MainActor @Observable final class JustHidden {
  static let shared = JustHidden()
  var chat: Chat?
  /// off the list; an open topic gives way to its oracle, an open group to the list
  static func hide(_ chat: Chat, _ nav: Nav) {
    shared.chat = chat
    if nav.chat == chat.id { nav.go(chat.parent ?? nav.store.recent.first { $0.id != chat.id }?.id, inFront: chat.parent != nil && nav.isInChat); if chat.parent == nil { nav.isInChat = false } }
    nav.store.hide(chat.id)
  }
}

/// "hidden · undo", for a while, at the foot of the list and of the chat
struct HiddenNote: View {
  let nav: Nav
  var body: some View {
    if let c = JustHidden.shared.chat {
      HStack(spacing: 8) {
        Txt(L("ซ่อน “\(Say.name(c))” แล้ว", "“\(Say.name(c))” is hidden"), .preview, T.text).lineLimit(1).truncationMode(.middle)
        Spacer(minLength: 0)
        Button(L("เอากลับมา", "Undo")) { nav.store.unhide(c.id); JustHidden.shared.chat = nil }.buttonStyle(SoftButton(height: 36))
      }
      .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 2).card(R.field).shadow(color: .black.opacity(0.12), radius: 14, y: 4).padding(.horizontal, 12).frame(maxWidth: 480)
      .task(id: c.id) { try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { JustHidden.shared.chat = nil } }
      .transition(.opacity)
    }
  }
}
