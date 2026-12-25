import OracleCore
import OracleKit
import SwiftUI

/// an oracle's own look: a picture from a file, or an emoji on a colour. The colour is also that of your bubbles with it.
struct LookSheet: View {
  let nav: Nav, id: ChatID
  @State private var face: Face
  /// a file somebody picked: copied only when saved
  @State private var file: URL?
  @State private var sign: String
  @State private var over = false
  init(nav: Nav, id: ChatID) {
    self.nav = nav; self.id = id
    let f = nav.store.chat(id)?.face ?? Face(emoji: "✦", color: Looks.colours[0])
    _face = State(initialValue: f); _sign = State(initialValue: f.emoji)
  }
  private var name: String { nav.store.chat(id)?.name ?? "" }

  var body: some View {
    Dialog(nav: nav, title: L("รูปและสีของ \(name)", "\(name)’s look"), main: L("บันทึก", "Save"), action: save) {
      preview
      HStack(spacing: 8) {
        Button(face.image == nil ? L("ใช้รูปจากไฟล์…", "Use a picture…") : L("เปลี่ยนรูป…", "Change picture…")) { Mac.pickFiles(pictures: true) { if let u = $0.first { take(u) } } }.buttonStyle(SoftButton())
        if face.image != nil { Button(L("ใช้อีโมจิแทน", "Use emoji")) { face.image = nil; file = nil }.buttonStyle(SoftButton(kind: .plain)) }
        Spacer(minLength: 0)
        Button(L("กลับเป็นแบบเดิม", "Original look")) { nav.store.setFace(nil, for: id); nav.sheet = nil }.buttonStyle(SoftButton(kind: .plain)).help(L("ใช้รูปและสีที่มากับ oracle", "Use the look the oracle came with"))
      }
      Labelled(label: L("อีโมจิ", "Emoji"), note: L("หรือพิมพ์เอง", "or type your own")) {
        HStack(alignment: .top, spacing: 10) {
          FieldBox(on: true) {
            KeyField("✦", text: Binding(get: { sign }, set: put), size: 18, color: T.text, hint: T.text3) { k in
              switch k { case .take: save(); return true; case .escape: nav.escape(); return true; default: return false }
            }.frame(width: 28, height: 52)
          }
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 24), spacing: 2), count: 10), spacing: 2) {
            ForEach(Looks.emoji, id: \.self) { e in
              let on = face.image == nil && face.emoji == e
              Button { sign = e; face.emoji = e; face.image = nil; file = nil } label: { Text(e).font(.system(size: 18)).frame(maxWidth: .infinity, minHeight: 32).background(on ? T.selected : .clear, in: .rect(cornerRadius: 8)).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityAddTraits(on ? .isSelected : [])
            }
          }
        }
      }
      Labelled(label: L("สี", "Colour"), note: L("ใช้กับข้อความของคุณในแชทนี้ด้วย", "also colours your messages in this chat")) {
        HStack(spacing: 0) {
          ForEach(Array(Looks.colours.enumerated()), id: \.element) { i, c in
            let on = face.color.uppercased() == c
            Button { face.color = c } label: {
              Circle().fill(RGB(c).color).frame(width: 24, height: 24).overlay { if on { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(RGB(c).text.color) } }
                .padding(3).overlay(Circle().strokeBorder(on ? T.text : .clear, lineWidth: 1.5)).contentShape(Circle())
            }.buttonStyle(.plain).hand().help(L("สีที่ \(i + 1)", "Colour \(i + 1)")).accessibilityLabel(L("สีที่ \(i + 1)", "Colour \(i + 1)")).accessibilityAddTraits(on ? .isSelected : [])
            if i < Looks.colours.count - 1 { Spacer(minLength: 0) }
          }
        }
      }
    }
    .takesFiles(over: $over) { if let u = $0.first, Pictures.image(u, max: 64) != nil { take(u) } }
  }

  /// how it will look: the face in the list, and your own bubble
  private var preview: some View {
    let c = RGB(face.color)
    return HStack(spacing: 14) {
      FaceView(face, size: 72, corner: Face.soft)
      VStack(alignment: .leading, spacing: 6) {
        Txt(name, .name, T.text).lineLimit(1)
        Txt(L("สวัสดีครับ มีอะไรให้ช่วยไหม", "Hello, what can I do?"), .preview, T.text).padding(.horizontal, 12).padding(.vertical, 6).background(T.bubble, in: .rect(cornerRadius: 16, style: .continuous))
        Txt(L("ข้อความของคุณ", "Your message"), .preview, c.text.color).padding(.horizontal, 12).padding(.vertical, 6).background(c.color, in: .rect(cornerRadius: 16, style: .continuous)).frame(maxWidth: .infinity, alignment: .trailing)
      }
    }.padding(14).background(T.page, in: .rect(cornerRadius: 14, style: .continuous))
      .overlay { if over { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(c.color.opacity(0.14)).strokeBorder(c.color, style: StrokeStyle(lineWidth: 2, dash: [6, 4])) } }
  }
  /// the newest letter or emoji typed is the sign
  private func put(_ s: String) {
    guard let last = s.trimmingCharacters(in: .whitespaces).last else { sign = ""; return }
    sign = String(last); face.emoji = sign; face.image = nil; file = nil
  }
  private func take(_ u: URL) { file = u; face.image = u }
  private func save() {
    nav.store.setFace(file == nil ? face : Face(emoji: face.emoji, color: face.color), for: id)
    if let file { nav.store.setPicture(file, for: id) }
    nav.sheet = nil
    nav.focus.take()
  }
}
