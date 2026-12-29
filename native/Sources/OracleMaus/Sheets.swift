import OracleCore
import OracleKit
import SwiftUI

/// the dialogs: new group, new task, a chat's name, an oracle's look. Root darkens the window behind it.
struct SheetView: View {
  let nav: Nav, sheet: Nav.Sheet
  var body: some View {
    Group {
      switch sheet {
      case .newGroup: SheetsGroup(nav: nav)
      case .newJob(let c): SheetsJob(nav: nav, chat: c)
      case .rename(let id): SheetsRename(nav: nav, id: id)
      case .look(let id): if let c = nav.store.chat(id) { SheetsLook(nav: nav, chat: c) }
      case .branch, .close: EmptyView()
      }
    }.id(sheet).padding(24)
  }
}

/// what every dialog has: a title, its content, what went wrong, and two buttons
struct SheetShell<Content: View>: View {
  let nav: Nav, title: String, main: String
  var why: String?
  var width: CGFloat = 460
  var can = true
  var busy = false
  var problem: String?
  let act: () -> Void
  @ViewBuilder let content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 2) {
        Txt(title, .section, T.text).lineLimit(1).accessibilityAddTraits(.isHeader)
        if let why { Txt(why, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
      }
      content
      if let problem { Label { Txt(problem, .body, T.danger).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(T.danger) }.padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).background(T.danger.opacity(0.08), in: .rect(cornerRadius: 8, style: .continuous)) }
      HStack(spacing: 8) {
        Spacer(minLength: 0)
        Button(L("ยกเลิก", "Cancel")) { nav.sheet = nil; nav.focus.take() }.buttonStyle(Pill()).keyboardShortcut(.cancelAction).help(L("ปิด Esc", "Close Esc"))
        Button { if can { act() } } label: { HStack(spacing: 6) { if busy { SpinArc(T.onPrimary, width: 2).frame(width: 14, height: 14) }; Text(main) } }.buttonStyle(Pill(kind: .primary)).disabled(!can).help("\(main) ↩")
      }
    }
    .padding(20).frame(maxWidth: width).sheetFloats()
    // ⌘Return belongs to the dialog while it is open. Without this it would reach the menu bar and allow a request behind it.
    .background { Button("") { if can { act() } }.keyboardShortcut(.return).opacity(0).accessibilityHidden(true) }
    .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
  }
}

extension View {
  /// a dialog over the window. The shadow belongs to its ground alone: on the whole it would fall on the fields inside, too.
  func sheetFloats() -> some View {
    let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
    return background { shape.fill(T.sheet).shadow(color: .black.opacity(0.18), radius: 24, y: 10) }.overlay(shape.strokeBorder(T.ink(0.14), lineWidth: 0.5).allowsHitTesting(false))
  }
}

/// the ground of a text field. Its words come from KeyField.
struct SheetField<Content: View>: View {
  var height: CGFloat = 36
  /// the content brings its own margins
  var plain = false
  @ViewBuilder let content: Content
  var body: some View {
    content.padding(.horizontal, plain ? 0 : 12).frame(minHeight: height).frame(maxWidth: .infinity).fieldRim()
      .background(T.page, in: .rect(cornerRadius: 8, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.ink(0.22), lineWidth: 1))
  }
}

/// a name over a field
struct SheetPart<Content: View>: View {
  let name: String
  var hint: String?
  @ViewBuilder let content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) { Txt(name, Role(13, .medium, line: 18, thai: 20), T.text); if let hint { Txt(hint, .small, T.text2) } }
      content
    }
  }
}

/// a one-line field in a dialog: Return does the main thing, Esc closes
struct SheetLine: View {
  let nav: Nav, hint: String
  @Binding var text: String
  var takesFocus = true
  let act: () -> Void
  var body: some View {
    SheetField {
      KeyField(hint, text: $text, size: 14, color: T.text, hint: T.text3, takesFocus: takesFocus) { k in
        switch k { case .take: act(); return true; case .escape: nav.escape(); nav.focus.take(); return true; default: return false }
      }
    }
  }
}

private struct SheetsRename: View {
  let nav: Nav, id: ChatID
  @State private var name = ""
  private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    let c = nav.store.chat(id)
    if let c, c.kind == .topic {
      SheetShell(nav: nav, title: L("เปลี่ยนชื่อเรื่อง", "Rename this topic"), main: L("บันทึก", "Save"), why: c.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") }, width: 420, can: !clean.isEmpty, act: save) {
        SheetLine(nav: nav, hint: L("ชื่อเรื่อง", "Name"), text: $name, act: save)
      }.onAppear { name = c.name }
    } else {
      // only topics have a name of their own; the others take theirs from purrbot
      SheetShell(nav: nav, title: L("เปลี่ยนชื่อไม่ได้", "This name is fixed"), main: L("เรื่องใหม่", "New topic"), why: L("ชื่อของ \(c.map(Say.name) ?? "") มาจาก purrbot ตั้งชื่อเองได้เฉพาะเรื่องที่แยกออกมา", "The name of \(c.map(Say.name) ?? "") comes from purrbot. Only topics have a name you choose."), width: 420, act: { nav.sheet = nil; nav.newTopic(with: id) }) { EmptyView() }
    }
  }
  private func save() { guard !clean.isEmpty else { return }; nav.store.rename(id, to: clean); nav.sheet = nil; nav.focus.take() }
}
