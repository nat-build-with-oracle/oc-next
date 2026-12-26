import OracleCore
import OracleKit
import SwiftUI

/// everything one can do with a chat: a long press on its row
struct RowMenu: View {
  let chat: Chat, nav: Nav
  @Environment(\.supportsMultipleWindows) private var hasWindows
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let store = nav.store, home = chat.kind == .topic ? chat.parent.flatMap { store.chat($0) } ?? chat : chat
    Section {
      // a session's row goes with its session: a pin would keep nothing
      if chat.kind != .session { Button(chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุด", "Pin"), systemImage: chat.pinned ? "pin.slash" : "pin") { store.toggle(pin: chat.id) } }
      let pins = ListPlan.pins(store)
      if let i = pins.firstIndex(of: chat.id) {
        if i > 0 { Button(L("เลื่อนขึ้น", "Move up"), systemImage: "arrow.up") { ListPlan.move(pin: chat.id, past: pins[i - 1], store) } }
        if i < pins.count - 1 { Button(L("เลื่อนลง", "Move down"), systemImage: "arrow.down") { ListPlan.move(pin: chat.id, past: pins[i + 1], store) } }
      }
      Button(chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), systemImage: chat.muted ? "bell" : "bell.slash") { store.toggle(mute: chat.id) }
      if chat.unread { Button(L("อ่านแล้ว", "Mark as read"), systemImage: "envelope.open") { store.markRead(chat.id) } }
      else if let l = chat.last, l.author != .me { Button(L("ยังไม่ได้อ่าน", "Mark as unread"), systemImage: "envelope.badge") { store.markUnread(chat.id) } }
    }
    Section {
      if home.kind == .oracle { Button(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") { nav.newTopic(with: home.id) } }
      if home.bot != nil { Button(L("มอบงานใหม่", "New task"), systemImage: "checklist") { nav.sheet = .newJob(home.id) } }
      if chat.kind == .topic { Button(L("เปลี่ยนชื่อ", "Rename"), systemImage: "pencil") { nav.sheet = .rename(chat.id) } }
      if home.kind == .oracle || home.kind == .bot { Button(L("รูปและสี", "Picture and colour"), systemImage: "paintpalette") { nav.sheet = .look(home.id) } }
      if chat.session != nil, chat.kind != .group {
        switch chat.state {
        case .asleep, .failed: Button(L("ให้ตื่นไว้", "Keep awake"), systemImage: "sunrise") { nav.wake(chat.id) }
        case .awake: Button(L("ให้หลับ", "Let sleep"), systemImage: "moon.zzz") { nav.sleep(chat.id) }
        default: EmptyView()
        }
      }
    }
    if hasWindows { Button(L("เปิดในหน้าต่างใหม่", "Open in new window"), systemImage: "macwindow.badge.plus") { openWindow(id: "chat", value: chat.id) } }
    if chat.kind == .topic || chat.kind == .group { Section { Button(L("ซ่อนจากรายชื่อ", "Hide from the list"), systemImage: "eye.slash", role: .destructive) { Hidden.shared.hide(chat, nav) } } }
  }
}

extension View {
  /// to the right: read or not. To the left: pin, mute, and for a topic or a group: hide
  func rowSwipes(_ c: Chat, _ nav: Nav) -> some View {
    swipeActions(edge: .leading, allowsFullSwipe: true) {
      if c.unread { Button(L("อ่านแล้ว", "Read"), systemImage: "envelope.open") { nav.store.markRead(c.id) }.tint(T.swipe) }
      else if let l = c.last, l.author != .me { Button(L("ยังไม่อ่าน", "Unread"), systemImage: "envelope.badge") { nav.store.markUnread(c.id) }.tint(T.swipe) }
    }
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      if c.kind != .session { Button(c.pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin"), systemImage: c.pinned ? "pin.slash" : "pin") { nav.store.toggle(pin: c.id) }.tint(T.swipe) }
      Button(c.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), systemImage: c.muted ? "bell" : "bell.slash") { nav.store.toggle(mute: c.id) }.tint(T.swipe)
      if c.kind == .topic || c.kind == .group { Button(L("ซ่อน", "Hide"), systemImage: "eye.slash") { Hidden.shared.hide(c, nav) }.tint(T.swipe) }
    }
  }
}
