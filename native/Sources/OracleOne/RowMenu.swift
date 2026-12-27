import OracleCore
import OracleKit
import SwiftUI

/// what one can do with a body
struct RowMenu: View {
  let nav: Nav, chat: Chat
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    Button { openWindow(id: "chat", value: chat.id) } label: { Label(L("เปิดในหน้าต่างใหม่", "Open in new window"), systemImage: "macwindow.badge.plus") }
    Button { nav.go(chat.id); nav.panel = .details } label: { Label(L("รายละเอียด", "Details"), systemImage: "info.circle") }
    if let cwd = chat.place?.cwd, !cwd.isEmpty { Button { Mac.copy(cwd) } label: { Label(L("คัดลอกที่อยู่โฟลเดอร์", "Copy folder path"), systemImage: "folder") } }
  }
}
