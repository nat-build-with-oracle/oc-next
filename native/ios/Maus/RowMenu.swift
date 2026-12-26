import OracleCore
import OracleKit
import SwiftUI

/// everything one can do with a chat without opening it: held down in the list, or behind the name in the chat
struct RowMenu: View {
  let nav: Nav, chat: Chat
  @Environment(\.openWindow) private var openWindow
  @Environment(\.supportsMultipleWindows) private var windows
  private var id: ChatID { chat.id }
  private var home: Chat? { chat.kind == .oracle ? chat : chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View { Group { lines }.tint(T.text) }
  @ViewBuilder private var lines: some View {
    Section {
      if let home { Button(L("เรื่องใหม่กับ \(home.name)", "New topic with \(home.name)"), systemImage: "plus.bubble") { nav.newTopic(with: home.id) } }
      if let worker = home ?? (chat.kind == .bot ? chat : nil), worker.bot != nil { Button(L("มอบงานใหม่…", "Give a new task…"), systemImage: "checklist") { nav.sheet = .newJob(worker.id) } }
      if windows { Button(L("เปิดในหน้าต่างใหม่", "Open in new window"), systemImage: "macwindow.badge.plus") { openWindow(id: "chat", value: id) } }
    }
    if chat.kind != .session {
      Section {
        Button(chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้บนสุด", "Pin to the top"), systemImage: chat.pinned ? "pin.slash" : "pin") { withAnimation { nav.store.toggle(pin: id) } }
        // the faces keep their places; the one that belongs first is put there with this
        if chat.pinned, nav.store.files.state.pinned.first != id { Button(L("ย้ายไปไว้อันแรก", "Move to the front"), systemImage: "arrow.left.to.line") { withAnimation { nav.store.files.update { $0.pinned = [id] + $0.pinned.filter { $0 != id } } } } }
        Button(chat.muted ? L("เปิดเสียงเตือน", "Unmute") : L("ปิดเสียงเตือน", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") { nav.store.toggle(mute: id) }
        if chat.unread { Button(L("ทำเป็นอ่านแล้ว", "Mark as read"), systemImage: "envelope.open") { nav.store.markRead(id) } }
        else if chat.last != nil { Button(L("ทำเป็นยังไม่อ่าน", "Mark as unread"), systemImage: "envelope.badge") { nav.store.markUnread(id) } }
      }
    }
    Section {
      if chat.kind == .topic { Button(L("เปลี่ยนชื่อ…", "Rename…"), systemImage: "pencil") { nav.sheet = .rename(id) } }
      if chat.kind == .oracle || chat.kind == .bot { Button(L("รูปและสี…", "Picture and colour…"), systemImage: "paintpalette") { nav.sheet = .look(id) } }
      if chat.session != nil, chat.kind != .group {
        if chat.state == .awake { Button(L("ให้หลับ", "Let it sleep"), systemImage: "moon.zzz") { nav.sleep(id) } }
        if chat.state == .asleep || chat.state == .failed { Button(L("ปลุกให้ตื่นไว้", "Keep awake"), systemImage: "sunrise") { nav.wake(id) } }
      }
      Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.go(id); nav.panel = .details }
    }
    if chat.kind == .topic || chat.kind == .group {
      Button(L("ซ่อนจากรายชื่อ", "Hide from the list"), systemImage: "eye.slash") { withAnimation { ListUndo.shared.hide(chat, nav) } }
    }
  }
}

extension View {
  /// what a row does when it is held or swiped
  func chatActions(_ nav: Nav, _ chat: Chat) -> some View {
    contextMenu { RowMenu(nav: nav, chat: chat) }
      .swipeActions(edge: .leading, allowsFullSwipe: true) {
        if chat.kind != .session, chat.last != nil {
          Button(chat.unread ? L("อ่านแล้ว", "Read") : L("ยังไม่อ่าน", "Unread"), systemImage: chat.unread ? "envelope.open" : "envelope.badge") { if chat.unread { nav.store.markRead(chat.id) } else { nav.store.markUnread(chat.id) } }.tint(T.swipeRead)
        }
      }
      .swipeActions(edge: .trailing, allowsFullSwipe: false) {
        if chat.kind != .session {
          if chat.kind == .topic || chat.kind == .group { Button(L("ซ่อน", "Hide"), systemImage: "eye.slash") { withAnimation { ListUndo.shared.hide(chat, nav) } }.tint(T.swipeHide) }
          Button(chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") { nav.store.toggle(mute: chat.id) }.tint(T.swipeMute)
          Button(chat.pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin"), systemImage: chat.pinned ? "pin.slash" : "pin") { withAnimation { nav.store.toggle(pin: chat.id) } }.tint(T.swipePin)
        }
      }
  }
}
