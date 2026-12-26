import OracleCore
import OracleKit
import SwiftUI

/// the side panel about the open chat: who it is, what happens now, and everything one can set
struct DetailsPanel: View {
  let nav: Nav
  @Environment(\.isOwnWindow) private var own
  var body: some View {
    VStack(spacing: 0) {
      SurfaceHead(title: L("รายละเอียด", "Details")) { IconButton(symbol: "xmark", words: L("ปิด  ⌘I", "Close  ⌘I"), size: 28) { nav.panel = nil } }
      if let c = nav.current {
        ScrollView {
          VStack(alignment: .leading, spacing: 18) {
            // the list says it too; here only when there is no list
            if nav.listHidden || own { HiddenUndo(nav: nav) }
            DetailsWho(nav: nav, chat: c)
            DetailsNow(nav: nav, chat: c)
            if c.kind == .group { DetailsMembers(nav: nav, group: c) } else { DetailsFacts(nav: nav, chat: c) }
            DetailsTopics(nav: nav, chat: c)
            DetailsJobs(nav: nav, chat: c)
          }
          .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 24).surfaceScrollers()
          // what is typed, open or loaded belongs to one chat
          .id(c.id)
        }
      } else {
        Txt(L("เลือกแชทก่อน", "Pick a chat first"), .row, T.text2).frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }.background(T.panel)
  }
}

/// face, name, what it does, and four things to do with the chat
struct DetailsWho: View {
  let nav: Nav, chat: Chat
  @Environment(\.openWindow) private var openWindow
  /// a topic looks like its oracle
  private var home: Chat? { chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View {
    VStack(spacing: 14) {
      VStack(spacing: 3) {
        SurfaceFace(chat: chat, size: 64, ground: T.panel).padding(.bottom, 9)
        Txt(Say.name(chat), .title, T.text).lineLimit(2).textSelection(.enabled)
        if let home {
          Button { nav.go(home.id) } label: { HStack(spacing: 4) { Txt(L("เรื่องกับ \(home.name)", "Topic with \(home.name)"), .row, T.link).lineLimit(1); Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.link) }.padding(.horizontal, 8).frame(minHeight: 24) }
            .buttonStyle(SurfacePress(radius: 8)).help(L("เปิดแชทหลัก", "Open its main chat"))
        } else if let a = line, !a.isEmpty { Txt(a, .row, T.text2).lineLimit(3) }
      }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
      HStack(spacing: 6) {
        if chat.kind != .session { tile("pin", L("ปักหมุด", "Pin"), on: chat.pinned, L("ให้อยู่บนสุดของรายชื่อ", "Keep it at the top of the list")) { nav.store.toggle(pin: chat.id) } }
        tile("bell.slash", L("ปิดเสียง", "Mute"), on: chat.muted, L("ไม่แจ้งเมื่อมีคำตอบใหม่", "No notice when an answer comes")) { nav.store.toggle(mute: chat.id) }
        switch chat.kind {
        case .oracle, .bot: tile("paintpalette", L("แก้หน้าตา", "Look"), L("รูป อีโมจิ และสี", "Picture, emoji and colour")) { nav.sheet = .look(chat.id) }
        case .topic: tile("pencil", L("เปลี่ยนชื่อ", "Rename"), L("เปลี่ยนชื่อเรื่องนี้", "Rename this topic")) { nav.sheet = .rename(chat.id) }
        default: EmptyView()
        }
        tile("macwindow", L("หน้าต่าง", "Window"), L("เปิดในหน้าต่างใหม่  ⇧⌘O", "Open in its own window  ⇧⌘O")) { openWindow(id: "chat", value: chat.id) }
      }
    }
  }
  private var line: String? {
    switch chat.kind {
    case .group: L("กลุ่ม \(chat.members.count) oracle", "Group of \(chat.members.count) oracles")
    case .session: L("รันอยู่บนเครื่องนี้", "Runs on this Mac")
    case .bot: [nav.store.teams.first { $0.id == chat.team }?.name, chat.about].compactMap { $0 }.joined(separator: " · ")
    default: chat.about
    }
  }
  private func tile(_ symbol: String, _ words: String, on: Bool = false, _ tip: String, _ action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 4) {
        Image(systemName: on ? symbol + ".fill" : symbol).font(.system(size: 15)).foregroundStyle(on ? T.text : T.text2).frame(height: 18)
        Txt(words, .small, on ? T.text : T.text2).lineLimit(1).minimumScaleFactor(0.85)
      }.padding(.horizontal, 2).frame(maxWidth: .infinity, minHeight: 54).background { if on { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.selected) } }
    }.buttonStyle(SurfacePress(radius: 12, rest: 0.05)).help(tip).accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// a topic or a group was just taken off the list: say so for a moment, with the way back
struct HiddenUndo: View {
  let nav: Nav
  var body: some View {
    let model = ListModel.shared
    if let c = model.hidden {
      HStack(spacing: 8) {
        Txt(L("ซ่อน “\(Say.name(c))” แล้ว", "“\(Say.name(c))” is hidden"), .small, T.text).lineLimit(1)
        Spacer(minLength: 4)
        Button(L("เลิกทำ", "Undo")) { model.unhide(nav) }.buttonStyle(Capsuled(kind: .bordered, height: 24))
      }.padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 36).raisedCard(10)
    }
  }
}
