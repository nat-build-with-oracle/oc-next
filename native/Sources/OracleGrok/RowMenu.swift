import OracleCore
import OracleKit
import SwiftUI

/// everything one can do with a chat: the right click on its row, the three dots of the row and of the chat's header
struct RowMenu: View {
  let chat: Chat, nav: Nav
  /// in the header: the oracle's topics come first
  var header = false
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let store = nav.store, home = chat.kind == .topic ? chat.parent.flatMap { store.chat($0) } ?? chat : chat
    if header, home.kind == .oracle {
      let topics = store.topics(of: home.id)
      if !topics.isEmpty {
        Section(L("เรื่องกับ \(home.name)", "Topics with \(home.name)")) {
          Button { nav.go(home.id) } label: { Label(L("แชทหลัก", "Main chat"), systemImage: chat.id == home.id ? "checkmark" : "bubble.left.and.bubble.right") }
          ForEach(topics.prefix(12)) { t in Button { nav.go(t.id) } label: { Label(Say.name(t), systemImage: chat.id == t.id ? "checkmark" : "bubble.left") } }
        }
      }
    }
    Section {
      Button { openWindow(id: "chat", value: chat.id) } label: { Label(L("เปิดในหน้าต่างใหม่", "Open in its own window"), systemImage: "macwindow.badge.plus") }
      if home.kind == .oracle { Button { nav.newTopic(with: home.id) } label: { Label(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") } }
      if home.bot != nil { Button { nav.sheet = .newJob(home.id) } label: { Label(L("มอบงานใหม่…", "New task…"), systemImage: "checklist") } }
    }
    Section {
      // a session's row goes with its session: a pin would keep nothing
      if chat.kind != .session { Button { store.toggle(pin: chat.id) } label: { Label(chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุด", "Pin"), systemImage: chat.pinned ? "pin.slash" : "pin") } }
      if !header, chat.pinned, let i = store.files.state.pinned.firstIndex(of: chat.id) {
        if i > 0 { Button { ListModel.shared.move(pin: chat.id, by: -1, store) } label: { Label(L("เลื่อนขึ้น", "Move up"), systemImage: "arrow.up") } }
        if i < store.files.state.pinned.count - 1 { Button { ListModel.shared.move(pin: chat.id, by: 1, store) } label: { Label(L("เลื่อนลง", "Move down"), systemImage: "arrow.down") } }
      }
      Button { store.toggle(mute: chat.id) } label: { Label(chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") }
      if chat.unread { Button { store.markRead(chat.id) } label: { Label(L("อ่านแล้ว", "Mark as read"), systemImage: "envelope.open") } }
      else if let l = chat.last, l.author != .me { Button { store.markUnread(chat.id) } label: { Label(L("ยังไม่ได้อ่าน", "Mark as unread"), systemImage: "envelope.badge") } }
    }
    Section {
      if chat.kind == .topic { Button { nav.sheet = .rename(chat.id) } label: { Label(L("เปลี่ยนชื่อ…", "Rename…"), systemImage: "pencil") } }
      if home.kind == .oracle || home.kind == .bot { Button { nav.sheet = .look(home.id) } label: { Label(L("รูปและสี…", "Picture and colour…"), systemImage: "paintpalette") } }
      if chat.session != nil, chat.kind != .group {
        switch chat.state {
        case .asleep, .failed: Button { nav.wake(chat.id) } label: { Label(L("ให้ตื่นไว้", "Keep awake"), systemImage: "sunrise") }
        case .awake: Button { nav.sleep(chat.id) } label: { Label(L("ให้หลับ", "Let sleep"), systemImage: "moon.zzz") }
        default: EmptyView()
        }
      }
    }
    Section {
      Button { nav.go(chat.id); nav.panel = .details } label: { Label(L("รายละเอียด", "Details"), systemImage: "sidebar.right") }
      if let p = chat.place { Button { Mac.copy(p.cwd) } label: { Label(L("คัดลอกโฟลเดอร์", "Copy folder"), systemImage: "folder") } }
    }
    if chat.kind == .topic || chat.kind == .group {
      Section { Button(role: .destructive) { ListModel.shared.hide(chat, nav) } label: { Label(L("ซ่อนจากรายชื่อ", "Hide from the list"), systemImage: "eye.slash") } }
    }
  }
}
