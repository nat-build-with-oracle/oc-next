import OracleCore
import OracleKit
import SwiftUI

/// everything one can do with a chat: the same menu on the right mouse button, behind "…" and behind the name in the chat
struct RowMenu: View {
  let nav: Nav, chat: Chat
  @Environment(\.openWindow) private var openWindow
  private var id: ChatID { chat.id }
  private var home: Chat? { chat.kind == .oracle ? chat : chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View {
    if let a = chat.asks.first, case .approval(_, _, _, true) = a.kind {
      Section(Say.ask(a)) {
        Button { nav.store.answer(a, in: id, .allow) } label: { Label(L("อนุญาต", "Allow"), systemImage: "checkmark") }
        Button { nav.store.answer(a, in: id, .deny(reason: nil)) } label: { Label(L("ไม่อนุญาต", "Deny"), systemImage: "xmark") }
      }
    }
    Button { openWindow(id: "chat", value: id) } label: { Label(L("เปิดในหน้าต่างใหม่", "Open in new window"), systemImage: "macwindow.badge.plus") }
    if let home { Button { nav.newTopic(with: home.id) } label: { Label(L("เรื่องใหม่กับ \(home.name)", "New topic with \(home.name)"), systemImage: "plus.bubble") } }
    if let worker = home ?? (chat.kind == .bot ? chat : nil), worker.bot != nil { Button { nav.sheet = .newJob(worker.id) } label: { Label(L("มอบงานใหม่…", "Give a new task…"), systemImage: "checklist") } }
    Divider()
    if chat.kind != .session {
      Button { nav.store.toggle(pin: id) } label: { Label(chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้บนสุด", "Pin to the top"), systemImage: chat.pinned ? "pin.slash" : "pin") }
      Button { nav.store.toggle(mute: id) } label: { Label(chat.muted ? L("เปิดเสียงเตือน", "Unmute") : L("ปิดเสียงเตือน", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") }
      if chat.unread { Button { nav.store.markRead(id) } label: { Label(L("ทำเป็นอ่านแล้ว", "Mark as read"), systemImage: "envelope.open") } }
      else if chat.last != nil { Button { nav.store.markUnread(id) } label: { Label(L("ทำเป็นยังไม่อ่าน", "Mark as unread"), systemImage: "envelope.badge") } }
      Divider()
    }
    if chat.kind == .topic { Button { nav.sheet = .rename(id) } label: { Label(L("เปลี่ยนชื่อ…", "Rename…"), systemImage: "pencil") } }
    if chat.kind == .oracle || chat.kind == .bot { Button { nav.sheet = .look(id) } label: { Label(L("รูปและสี…", "Picture and colour…"), systemImage: "paintpalette") } }
    if chat.session != nil, chat.kind != .group {
      if chat.state == .awake { Button { nav.sleep(id) } label: { Label(L("ให้หลับ", "Let it sleep"), systemImage: "moon.zzz") } }
      if chat.state == .asleep || chat.state == .failed { Button { nav.wake(id) } label: { Label(L("ปลุกให้ตื่นไว้", "Keep awake"), systemImage: "sunrise") } }
    }
    Button { nav.go(id); nav.panel = .details } label: { Label(L("รายละเอียด", "Details"), systemImage: "info.circle") }
    if let cwd = chat.place?.cwd, !cwd.isEmpty { Button { Mac.copy(cwd) } label: { Label(L("คัดลอกที่อยู่โฟลเดอร์", "Copy folder path"), systemImage: "folder") } }
    if chat.kind == .topic || chat.kind == .group {
      Divider()
      Button { ListUndo.shared.hide(chat, nav) } label: { Label(L("ซ่อนจากรายชื่อ", "Hide from the list"), systemImage: "eye.slash") }
    }
  }
}
