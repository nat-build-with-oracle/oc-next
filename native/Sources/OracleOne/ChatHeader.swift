import OracleCore
import OracleKit
import SwiftUI

/// who one talks to and where that is; the messages or the terminal; and the rest in one menu. The empty part moves the window
struct ChatHeader: View {
  let nav: Nav, chat: Chat, lead: CGFloat, showsList: Bool
  static let height: CGFloat = 60
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings
  var body: some View {
    let b = Here.board.body(chat.id), soul = Here.board.soul(of: chat.id)
    HStack(spacing: 10) {
      if showsList { ShowList(nav: nav).padding(.leading, lead) }
      // always there, and not only when Desk opened this chat
      if nav.cameFrom != nil || Sister.desk.canOpen {
        let words = nav.cameFrom == nil ? L("ไปที่ Oracle Desk", "Go to Oracle Desk") : L("กลับไปที่ Oracle Desk", "Back to Oracle Desk")
        Button { if let back = nav.cameFrom { nav.cameFrom = nil; Mac.open(back) } else { Sister.desk.open() } } label: { HStack(spacing: 4) { Image(systemName: "chevron.left").font(.system(size: 11, weight: .bold)); Text("Desk") } }
          .buttonStyle(Pill(height: 28)).help(words).accessibilityLabel(words)
      }
      FaceView(Here.face(chat), size: 32).padding(4).overlay {
        // as in Oracle Desk: it turns while the oracle works, and stands still in orange while it waits for the person
        if chat.needsYou { Circle().strokeBorder(T.needsDot, lineWidth: 2) } else if case .working = chat.state { Comet(T.working, width: 2.5) }
      }
      VStack(alignment: .leading, spacing: 1) {
        Txt(soul?.name ?? Here.name(chat), Role(15, .semibold, line: 20, thai: 22), T.text).lineLimit(1)
        HStack(spacing: 7) {
          if nav.page == .all, let soul { Txt(L("ทั้งหมด \(Everywhere.places(soul, nav).count) ที่", "All \(Everywhere.places(soul, nav).count) places"), .small.weight(.medium), T.text2).lineLimit(1) }
          else if let b, let soul { place(b, soul); Txt(state(b), .small, chat.needsYou ? T.needs : T.text2).lineLimit(1) } else { Txt(L("ไม่อยู่แล้ว", "Not there any more"), .small, T.danger) }
        }
      }
      Spacer(minLength: 4)
      if b?.pane.isEmpty == false { views }
      if let b { more(b) }
      RoundButton(symbol: "sidebar.right", words: L("รายละเอียดและหน้าจอ ⌘I", "Details and its terminal ⌘I"), size: 30, on: nav.panel == .details) { nav.toggle(.details) }
    }
    .padding(.leading, 16).padding(.trailing, 10).frame(height: Self.height).background(T.page.dragsWindow())
    .overlay(alignment: .bottom) { Rectangle().fill(T.ink(0.1)).frame(height: 0.5) }
  }
  /// the place under the name. An oracle with more chats: a click shows them all
  @ViewBuilder private func place(_ b: OracleCore.Body, _ soul: Soul) -> some View {
    let words = [Here.home(b), Here.job(b) ?? (["default", ""].contains(b.hsession) ? nil : b.hsession)].compactMap { $0 }.joined(separator: " · ")
    if soul.bodies.count > 1 {
      Hover("place") { over in
        Button { nav.about = soul.id; nav.page = .places } label: {
          HStack(spacing: 4) { Txt(words, .small.weight(.medium), T.text).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(T.text2) }
            .padding(.leading, 8).padding(.trailing, 7).frame(height: 20).background(T.ink(over ? 0.11 : 0.06), in: .capsule).contentShape(Capsule())
        }.buttonStyle(.plain).hand().help(L("\(b.place)\nดูทั้ง \(soul.bodies.count) แชทของ \(soul.name)", "\(b.place)\nAll \(soul.bodies.count) chats of \(soul.name)")).accessibilityLabel(L("อยู่ที่ \(words) ดูทั้ง \(soul.bodies.count) แชท", "At \(words), all \(soul.bodies.count) chats"))
      }
    } else { Txt(words, .small.weight(.medium), T.text2).lineLimit(1).help(b.place) }
  }
  private func state(_ b: OracleCore.Body) -> String { if case .working(let d, _) = chat.state, !chat.needsYou { return d.kind == .tool ? Say.tool(d.tool).now : Say.doing(d) }; return BodyState.words(chat.needsYou ? "blocked" : b.status) }

  /// two looks at the same chat
  private var views: some View {
    HStack(spacing: 0) {
      half(L("แชท", "Chat"), nav.page != .screen, L("ข้อความ ⇧⌘I", "The messages ⇧⌘I")) { nav.page = .chat }
      half(L("หน้าจอ", "Screen"), nav.page == .screen, L("หน้าจอเทอร์มินัลของแชทนี้ ⇧⌘I", "This chat's terminal ⇧⌘I")) { nav.page = .screen }
    }.padding(2).background(T.ink(0.07), in: .rect(cornerRadius: 9, style: .continuous)).fixedSize()
  }
  private func half(_ words: String, _ on: Bool, _ tip: String, _ then: @escaping () -> Void) -> some View {
    Button(action: then) {
      Text(words).font(.system(size: 13, weight: on ? .semibold : .medium)).foregroundStyle(on ? T.text : T.text2).padding(.horizontal, 11).frame(height: 26)
        .background { if on { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(T.segment).shadow(color: .black.opacity(0.12), radius: 1, y: 1) } }.contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(tip).accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func more(_ b: OracleCore.Body) -> some View {
    Hover("more") { over in
      Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold)).foregroundStyle(T.text2).frame(width: 30, height: 30).background(T.ink(over ? 0.07 : 0), in: .circle).contentShape(Circle())
        .opensMenu(L("เพิ่มเติม", "More")) {
          Button { nav.page = .chat; nav.find = nav.find ?? "" } label: { Label(L("ค้นในแชทนี้", "Find in this chat"), systemImage: "magnifyingglass") }
          if Sister.desk.canOpen, !b.pane.isEmpty { Button { Sister.desk.open(chat.id) } label: { Label(L("ดูใน Oracle Desk", "Show in Oracle Desk"), systemImage: Sister.deskSymbol) } }
          RowMenu(nav: nav, body_: b)
          if Casts.shared.last != nil { Button { nav.about = Casts.page; nav.page = .places } label: { Label(L("คำตอบของข้อความที่ส่งหลายแชท", "Answers to the message for several"), systemImage: "bubble.left.and.bubble.right") } }
          if Here.reach.canRest(b.id) {
            let up = !b.pane.isEmpty
            Button { Task { do { if up { try await Here.reach.sleep(b.id) } else { try await Here.reach.wake(b.id) } } catch { nav.conversation?.problem = error.localizedDescription } } } label: { Label(up ? L("ให้หลับ", "Let it sleep") : L("ปลุก", "Wake it"), systemImage: up ? "moon.zzz" : "sunrise") }.disabled(b.status == "working")
          }
          Divider()
          Button { openSettings() } label: { Label(L("ตั้งค่า…", "Settings…"), systemImage: "gearshape") }
        }
    }
  }
}
