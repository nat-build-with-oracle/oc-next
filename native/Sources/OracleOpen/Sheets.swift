import OracleCore
import OracleKit
import SwiftUI

/// the dialogs: new group, new task, a chat's name, an oracle's look. Root darkens the window behind it.
struct SheetView: View {
  let nav: Nav, sheet: Nav.Sheet
  var body: some View {
    Group {
      switch sheet {
      case .newGroup: GroupSheet(nav: nav)
      case .newJob(let chat): JobSheet(nav: nav, from: chat)
      case .rename(let id): RenameSheet(nav: nav, id: id)
      case .look(let id): LookSheet(nav: nav, id: id)
      case .branch, .close: EmptyView()
      }
    }.id(sheet)
  }
}

/// what every dialog has: a title, a way out, what went wrong, and one filled button that Return presses too
struct Dialog<Content: View>: View {
  let nav: Nav, title: String
  var words: String?
  /// the filled button; nil = there is nothing to do here but close
  var main: String?
  var can = true
  var busy = false
  var problem: String?
  var action: () -> Void = {}
  @ViewBuilder var content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Txt(title, .empty, T.text).lineLimit(2).accessibilityAddTraits(.isHeader)
          if let words { Txt(words, .preview, T.text2).fixedSize(horizontal: false, vertical: true) }
        }
        Spacer(minLength: 0)
        IconButton(symbol: "xmark", words: L("ปิด  Esc", "Close  Esc")) { nav.escape() }.padding(.top, -2).padding(.trailing, -6)
      }
      content
      if let problem { HStack(alignment: .top, spacing: 8) { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 13)).foregroundStyle(T.danger).padding(.top, 2); Txt(problem, .preview, T.dangerText).fixedSize(horizontal: false, vertical: true) }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(T.danger.opacity(0.1), in: .rect(cornerRadius: 10, style: .continuous)) }
      HStack(spacing: 8) {
        Spacer(minLength: 0)
        // also catches Esc when the cursor is in no field
        Button(main == nil ? L("ปิด", "Close") : L("ยกเลิก", "Cancel")) { nav.escape() }.buttonStyle(SoftButton()).keyboardShortcut(.cancelAction).help("Esc")
        if let main {
          Button(action: action) { HStack(spacing: 7) { if busy { SpinArc(T.onPrimary).frame(width: 12, height: 12) }; Text(main) } }.buttonStyle(SoftButton(kind: .primary)).disabled(!can || busy).help("↩")
        }
      }
    }
    .padding(20).frame(maxWidth: 440).floats(24)
    .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
  }
}

/// a field's name over the field
struct Labelled<Content: View>: View {
  let label: String
  var note: String?
  @ViewBuilder var content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(spacing: 6) { Txt(label, Role.small.weight(.medium), T.text2); if let note { Txt(note, .small, T.text3) } }
      content
    }
  }
}

/// a topic's name
private struct RenameSheet: View {
  let nav: Nav, id: ChatID
  @State private var name: String
  init(nav: Nav, id: ChatID) { self.nav = nav; self.id = id; _name = State(initialValue: nav.store.chat(id)?.name ?? "") }
  private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    let c = nav.store.chat(id)
    if c?.kind == .topic {
      Dialog(nav: nav, title: L("ชื่อเรื่อง", "Name of this topic"), words: c?.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องที่คุยกับ \($0)", "A topic with \($0)") }, main: L("บันทึก", "Save"), can: !clean.isEmpty, action: save) {
        FieldBox(on: true) {
          KeyField(L("เช่น ค่าไฟเดือนธันวา", "For example: December bill"), text: $name, size: 15, color: T.text, hint: T.text3) { k in
            switch k { case .take: save(); return true; case .escape: nav.escape(); return true; default: return false }
          }.frame(minHeight: 24)
        }
      }
    } else {
      // purrbot renames topics only
      Dialog(nav: nav, title: L("เปลี่ยนชื่อไม่ได้", "This name cannot be changed"), words: L("เปลี่ยนได้เฉพาะชื่อเรื่อง ชื่อ oracle กับชื่อกลุ่มตั้งไว้ใน purrbot", "Only topics can be renamed here. Oracles and groups are named in purrbot.")) { EmptyView() }
    }
  }
  private func save() { guard !clean.isEmpty else { return }; nav.store.rename(id, to: clean); nav.sheet = nil; nav.focus.take() }
}
