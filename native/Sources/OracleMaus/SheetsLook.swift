import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// how an oracle looks: a picture, or an emoji on a colour. The face on top shows it before it is saved.
struct SheetsLook: View {
  let nav: Nav, chat: Chat
  @State private var face: Face
  /// a picture from a file: it is copied when one saves
  @State private var picture: URL?
  /// save means: no look of our own any more
  @State private var plain = false
  init(nav: Nav, chat: Chat) { self.nav = nav; self.chat = chat; _face = State(initialValue: chat.face) }
  private var shown: Face { var f = face; if let picture { f.image = picture }; return f }

  var body: some View {
    SheetShell(nav: nav, title: L("หน้าตาของ \(chat.name)", "How \(chat.name) looks"), main: L("บันทึก", "Save"), width: 480, act: save) {
      HStack(spacing: 16) {
        FaceView(shown, size: 88)
        VStack(alignment: .leading, spacing: 8) {
          Button { Mac.pickFiles(pictures: true) { if let u = $0.first { picture = u; plain = false } } } label: { Label(shown.image == nil ? L("เลือกรูป…", "Choose a picture…") : L("เปลี่ยนรูป…", "Another picture…"), systemImage: "photo") }.buttonStyle(Pill(height: 28)).help(L("ใช้รูปจากเครื่องนี้", "Use a picture from this Mac"))
          if plain || own { Button { reset() } label: { Label(L("กลับไปแบบเดิม", "Back to the original"), systemImage: "arrow.uturn.backward") }.buttonStyle(Pill(height: 28)).disabled(plain).help(L("ใช้หน้าตาที่มากับ oracle", "Use the look it came with")) }
        }
        Spacer(minLength: 0)
        // the same colour in the two places it is seen most
        VStack(alignment: .trailing, spacing: 8) {
          Txt(L("ข้อความคุณ", "Your words"), .body, T.text).padding(.horizontal, 12).padding(.vertical, 6).background(Tint.of(shown).bubble, in: .rect(cornerRadius: 14, style: .continuous))
          Text(L("อนุญาต", "Allow")).font(.system(size: 13, weight: .medium)).foregroundStyle(Tint.of(shown).onFill).padding(.horizontal, 12).frame(height: 28).background(Tint.of(shown).fill, in: .capsule)
        }.accessibilityHidden(true)
      }
      SheetPart(name: L("อีโมจิ", "Emoji"), hint: shown.image == nil ? nil : L("เลือกแล้วจะใช้แทนรูป", "takes the place of the picture")) {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 10), spacing: 4) {
          ForEach(Looks.emoji, id: \.self) { e in
            let on = shown.image == nil && face.emoji == e
            Button { use { $0.emoji = e } } label: { Text(e).font(.system(size: 20)).frame(maxWidth: .infinity, minHeight: 36).background(T.ink(on ? 0.12 : 0.04), in: .rect(cornerRadius: 8, style: .continuous)).overlay { if on { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.text, lineWidth: 1.5) } }.contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(e)
          }
        }
        SheetLine(nav: nav, hint: L("หรือพิมพ์อีโมจิอื่น", "Or type another emoji"), text: typed, act: save)
      }
      SheetPart(name: L("สี", "Colour"), hint: L("ใช้กับข้อความคุณและปุ่มในแชทนี้ด้วย", "also for your messages and the buttons in this chat")) {
        HStack(spacing: 0) {
          ForEach(Looks.colours, id: \.self) { c in
            let on = face.color.caseInsensitiveCompare(c) == .orderedSame
            Button { plain = false; face.color = c } label: { Circle().fill(RGB(c).color).frame(width: 28, height: 28).padding(4).overlay { if on { Circle().strokeBorder(T.text, lineWidth: 2) } }.frame(maxWidth: .infinity).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(c).accessibilityLabel(L("สี \(c)", "Colour \(c)")).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
      }
    }
  }
  /// an emoji takes the place of a picture; a colour goes with both
  private func use(_ change: (inout Face) -> Void) { plain = false; picture = nil; face.image = nil; change(&face) }
  /// one letter or emoji is enough: the last one typed counts
  private var typed: Binding<String> {
    Binding { shown.image == nil && !Looks.emoji.contains(face.emoji) ? face.emoji : "" } set: { s in if let c = s.trimmingCharacters(in: .whitespacesAndNewlines).last { use { $0.emoji = String(c) } } }
  }
  private var own: Bool { nav.store.files.state.faces[chat.id] != nil }
  /// what it looked like before anybody changed it: ask the store without the change, then put the change back
  private func reset() {
    let before = nav.store.files.state.faces[chat.id]
    nav.store.setFace(nil, for: chat.id)
    face = nav.store.chat(chat.id)?.face ?? face
    nav.store.setFace(before, for: chat.id)
    picture = nil
    plain = true
  }
  private func save() {
    if plain { nav.store.setFace(nil, for: chat.id) }
    else if let picture { nav.store.setFace(face, for: chat.id); nav.store.setPicture(picture, for: chat.id) }
    else if face != chat.face { nav.store.setFace(face, for: chat.id) }
    nav.sheet = nil
    nav.focus.take()
  }
}
