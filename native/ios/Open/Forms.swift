import OracleCore
import OracleKit
import SwiftUI

/// what every form has: a title, the way out, what went wrong, and one filled button at its foot, over the keyboard
struct FormFrame<Content: View>: View {
  let nav: Nav, title: String
  /// one line of what this is for
  var words: String?
  /// the filled button; nil: there is nothing to do here but close
  var main: String?
  var can = true, busy = false, problem: String?
  var action: () -> Void = {}
  @ViewBuilder var content: Content
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          if let words { Txt(words, .preview, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
          content
        }.page()
      }
      .scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize).background(T.page)
      // iOS brings the line with the cursor into sight: this much more, and the box around it is there too
      .safeAreaPadding(.bottom, 16)
      .safeAreaInset(edge: .bottom, spacing: 0) {
        VStack(spacing: 8) {
          if let problem { ProblemLine(words: problem) }
          if let main {
            Button(action: action) { HStack(spacing: 10) { if busy { SpinArc(T.text3, width: 2).frame(width: 16, height: 16) }; Text(main) } }
              .buttonStyle(SoftButton(kind: .primary, fills: true)).disabled(!can || busy).keyboardShortcut(.return)
          }
        }.padding(.horizontal, 16).padding(.vertical, 8).readingWidth(620).onPage(.bottom)
      }.scrollEdgeEffectHidden(true, for: .bottom)
      .navigationTitle(title).navigationBarTitleDisplayMode(.inline).closes { nav.closeForm() }
    }
  }
}

/// a field's name over the field
struct Labelled<Content: View>: View {
  let label: String
  var note: String?
  @ViewBuilder var content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline, spacing: 6) { Txt(label, .section, T.text).accessibilityAddTraits(.isHeader); if let note { Txt(note, .small, T.text3).lineLimit(2) } }.padding(.horizontal, 4)
      content
    }
  }
}

/// a topic's name: purrbot renames topics only
struct RenameForm: View {
  let nav: Nav, id: ChatID
  @State private var name: String
  @FocusState private var typing: Bool
  init(nav: Nav, id: ChatID) { self.nav = nav; self.id = id; _name = State(initialValue: nav.store.chat(id)?.name ?? "") }
  private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    if let c = nav.store.chat(id), c.kind == .topic {
      FormFrame(nav: nav, title: L("ชื่อเรื่อง", "Name of this topic"), words: RowWords.about(c, nav.store), main: L("บันทึก", "Save"), can: !clean.isEmpty, action: save) {
        TextField("", text: $name, prompt: Text(L("เช่น ค่าไฟเดือนธันวา", "For example: December bill")).foregroundStyle(T.text3))
          .font(.body).focused($typing).submitLabel(.done).onSubmit(save).accessibilityLabel(L("ชื่อเรื่อง", "Name of this topic")).modifier(FieldBox()).onAppear { typing = true }
      }.presentationDetents([.medium, .large])
    } else {
      FormFrame(nav: nav, title: L("เปลี่ยนชื่อไม่ได้", "This name cannot be changed"),
                words: L("เปลี่ยนได้เฉพาะชื่อเรื่อง ชื่อ oracle กับชื่อกลุ่มตั้งไว้ใน purrbot", "Only topics can be renamed here. Oracles and groups are named in purrbot.")) { EmptyView() }.presentationDetents([.medium])
    }
  }
  private func save() { guard !clean.isEmpty else { return }; nav.store.rename(id, to: clean); nav.closeForm() }
}
