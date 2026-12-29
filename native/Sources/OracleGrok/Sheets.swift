import OracleCore
import OracleKit
import SwiftUI

/// the dialogs: new group, new task, a chat's name, an oracle's look. Root darkens the window behind it.
struct SheetView: View {
  let nav: Nav, sheet: Nav.Sheet
  var body: some View {
    switch sheet {
    case .newGroup: SheetsGroup(nav: nav)
    case .newJob(let id): SheetsJob(nav: nav, from: id ?? nav.chat)
    case .rename(let id):
      // only a topic has a name of its own here; an oracle has a look instead
      if let c = nav.store.chat(id) { if c.kind == .topic { SheetsName(nav: nav, chat: c) } else { SheetsLook(nav: nav, chat: c) } }
    case .look(let id):
      if let c = nav.store.chat(id) { SheetsLook(nav: nav, chat: c.parent.flatMap { nav.store.chat($0) } ?? c) }
    case .branch, .close: EmptyView()
    }
  }
}

/// what every dialog shares: a title, the content, what went wrong, and two buttons
struct SheetsFrame<Content: View>: View {
  let nav: Nav, title: String, main: String
  var width: CGFloat = 480
  var problem: String?
  var busy = false, ready = true
  /// nil: there is nothing to do here but to close
  let run: (() -> Void)?
  @ViewBuilder var content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack { Txt(title, .title, T.text).lineLimit(1); Spacer(); IconButton(symbol: "xmark", words: L("ปิด  Esc", "Close  Esc"), size: 28) { nav.escape() } }.padding(.trailing, -6)
      content
      if let problem { HStack(alignment: .top, spacing: 8) { Image(systemName: "exclamationmark.triangle").font(.system(size: 12)).foregroundStyle(T.danger).frame(height: 20); Txt(problem, .row, T.danger).fixedSize(horizontal: false, vertical: true) } }
      HStack(spacing: 8) {
        Spacer()
        Button(run == nil ? L("ปิด", "Close") : L("ยกเลิก", "Cancel")) { nav.escape() }.buttonStyle(Capsuled(kind: .bordered)).keyboardShortcut(.cancelAction)
        if let run {
          Button(action: run) { HStack(spacing: 7) { if busy { SpinArc(T.onAccent).frame(width: 12, height: 12) }; Text(main) } }.buttonStyle(Capsuled(kind: .accent)).keyboardShortcut(.defaultAction).disabled(!ready || busy)
        }
      }
    }
    .padding(20).frame(width: width).surfaceFloat()
    // the pointer over the dialog is not over the window behind it
    .contentShape(Rectangle()).onTapGesture {}
  }
}

/// a small name over a field or a list
struct SheetsPart<Content: View>: View {
  let name: String
  @ViewBuilder var content: Content
  var body: some View { VStack(alignment: .leading, spacing: 6) { Txt(name, .small.weight(.medium), T.text2); content } }
}

/// things in a row that go on in the next line when the row is full
struct SheetsFlow: Layout {
  var gap: CGFloat = 6
  func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(subviews, p.width ?? .infinity).size }
  func placeSubviews(in b: CGRect, proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for (v, at) in zip(subviews, place(subviews, b.width).at) { v.place(at: CGPoint(x: b.minX + at.x, y: b.minY + at.y), proposal: ProposedViewSize(width: min(b.width, v.sizeThatFits(.unspecified).width), height: nil)) }
  }
  private func place(_ s: Subviews, _ width: CGFloat) -> (at: [CGPoint], size: CGSize) {
    var at: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, most: CGFloat = 0
    for v in s {
      let z = v.sizeThatFits(.unspecified)
      if x > 0, x + z.width > width { x = 0; y += line + gap; line = 0 }
      at.append(CGPoint(x: x, y: y))
      x += z.width + gap
      line = max(line, z.height)
      most = max(most, x - gap)
    }
    return (at, CGSize(width: min(most, width), height: y + line))
  }
}

/// a topic's name
struct SheetsName: View {
  let nav: Nav, chat: Chat
  @State private var name: String
  init(nav: Nav, chat: Chat) { self.nav = nav; self.chat = chat; _name = State(initialValue: chat.name) }
  private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    SheetsFrame(nav: nav, title: L("เปลี่ยนชื่อเรื่อง", "Rename topic"), main: L("บันทึก", "Save"), width: 420, ready: !clean.isEmpty, run: save) {
      SheetsPart(name: chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") } ?? L("ชื่อ", "Name")) {
        SurfaceField(height: 38) {
          KeyField(L("ชื่อเรื่อง", "Name of the topic"), text: $name, size: 14, color: T.text, hint: T.text3) { k in
            switch k { case .take: save(); return true; case .escape: return nav.escape(); default: return false }
          }
        }
      }
    }
  }
  private func save() { guard !clean.isEmpty else { return }; nav.store.rename(chat.id, to: clean); nav.escape() }
}
