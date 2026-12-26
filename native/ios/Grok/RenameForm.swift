import OracleCore
import OracleKit
import SwiftUI

/// a topic's name
struct RenameForm: View {
  let nav: Nav, chat: Chat
  @State private var name: String
  @FocusState private var typing: Bool
  init(nav: Nav, chat: Chat) { self.nav = nav; self.chat = chat; _name = State(initialValue: chat.name) }
  private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    Sheeted(L("เปลี่ยนชื่อเรื่อง", "Rename topic"), close: { nav.closeForm() }) {
      SheetPage {
        VStack(alignment: .leading, spacing: 8) {
          SectionWord(chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") } ?? L("ชื่อ", "Name"))
          FormField(hint: L("ชื่อเรื่อง", "Name of the topic"), text: $name, done: save).focused($typing)
        }
      }.foot { FormFoot(words: L("บันทึก", "Save"), ready: !clean.isEmpty && clean != chat.name, run: save) }
    }
    // one name to type wants no page around it, where a sheet stands in the middle of a wide screen
    .presentationDetents(nav.isSplit ? [.height(340)] : [.medium, .large]).onAppear { typing = true }
  }
  private func save() { guard !clean.isEmpty else { return }; nav.store.rename(chat.id, to: clean); nav.closeForm() }
}
