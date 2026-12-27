import OracleCore
import OracleKit
import SwiftUI

/// who one talks to and where that is, and the few buttons of a chat. The empty part moves the window
struct ChatHeader: View {
  let nav: Nav, chat: Chat, c: Conversation, lead: CGFloat, showsList: Bool, width: CGFloat
  @State private var stopping = false
  var body: some View {
    let b = Here.board.body(chat.id), soul = Here.board.soul(of: chat.id)
    HStack(spacing: 8) {
      Color.clear.frame(width: lead, height: 1)
      if showsList { ShowList(nav: nav) }
      if let soul { FaceView(Here.face(soul), size: 32) } else { FaceView(chat.face, size: 32) }
      VStack(alignment: .leading, spacing: 0) {
        Txt(soul?.name ?? chat.about ?? Say.name(chat), .name.weight(.semibold), T.text).lineLimit(1)
        HStack(spacing: 5) {
          if let b { Txt(b.pane.isEmpty ? b.host : b.place, .small, T.text2).lineLimit(1).fixedSize() }
          if width > 620, let t = b?.title, !t.isEmpty { Txt("· " + t, .small, T.text2).lineLimit(1) }
          if b == nil { Txt(L("ไม่อยู่แล้ว", "Not there any more"), .small, T.danger) }
        }
      }
      Spacer(minLength: 8)
      if let b, b.status == "working" {
        Button(L("หยุด", "Stop")) { stopping = true; Task { do { try await Here.reach.interrupt(b.id) } catch { c.problem = error.localizedDescription }; stopping = false } }
          .buttonStyle(Pill(kind: .floating, height: 32)).disabled(stopping).help(L("กด Esc ในเทอร์มินัลของร่างนี้", "Presses Esc in the terminal of this body"))
      }
      RoundButton(symbol: "magnifyingglass", words: L("ค้นในแชทนี้ ⌘F", "Find in this chat ⌘F"), size: 32, on: nav.find != nil) { nav.find = nav.find == nil ? "" : nil }
      RoundButton(symbol: "sidebar.right", words: L("รายละเอียดและหน้าจอ ⌘I", "Details and its screen ⌘I"), size: 32, on: nav.panel == .details) { nav.toggle(.details) }
    }
    .padding(.horizontal, 14).frame(height: 52).background(Color.clear.dragsWindow())
  }
}
