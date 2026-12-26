import OracleCore
import OracleKit
import SwiftUI

/// another name for a topic. The others have theirs from purrbot: that is said, and a topic is offered instead.
struct RenameForm: View {
  let nav: Nav, id: ChatID
  @State private var name = ""
  private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var body: some View {
    let c = nav.store.chat(id), can = c?.kind == .topic
    PaperPage(can ? L("เปลี่ยนชื่อเรื่อง", "Rename this topic") : L("เปลี่ยนชื่อไม่ได้", "This name is fixed")) {
      if can {
        PaperBlock(c?.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") }) {
          WordsField(L("ชื่อเรื่อง", "Name"), text: $name, takesFocus: true).submitLabel(.done).onSubmit(save).fieldGround()
        }
      } else { Txt(L("ชื่อของ \(c.map(Say.name) ?? "") มาจาก purrbot ตั้งชื่อเองได้เฉพาะเรื่องที่แยกออกมา", "The name of \(c.map(Say.name) ?? "") comes from purrbot. Only topics have a name you choose."), .body, T.text2).whole().padding(.horizontal, 16) }
    } foot: {
      if can { FormFoot(words: L("บันทึก", "Save"), can: !clean.isEmpty, run: save) } else { FormFoot(words: L("เรื่องใหม่", "New topic"), can: true) { nav.sheet = nil; nav.newTopic(with: id) } }
    }.onAppear { name = c?.name ?? "" }
  }
  private func save() { guard !clean.isEmpty else { return }; nav.store.rename(id, to: clean); nav.closeForm() }
}
