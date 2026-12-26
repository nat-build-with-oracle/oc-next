import OracleCore
import OracleKit
import PhotosUI
import SwiftUI

/// An oracle's own look: a photo, or an emoji on a colour. The colour is also that of your bubbles with it.
struct LookForm: View {
  let nav: Nav, id: ChatID
  @State private var face: Face
  /// a picture somebody picked: copied only when saved
  @State private var file: URL?
  @State private var sign: String
  @State private var photo: PhotosPickerItem?
  @State private var over = false
  @FocusState private var typing: Bool
  /// the colour it has now comes first where it is none of the usual ones: one sees what is chosen
  private let colours: [String]
  init(nav: Nav, id: ChatID) {
    self.nav = nav; self.id = id
    let f = nav.store.chat(id)?.face ?? Face(emoji: "✦", color: Looks.colours[0]), c = f.color.uppercased()
    _face = State(initialValue: f); _sign = State(initialValue: f.emoji)
    colours = Looks.colours.contains(c) ? Looks.colours : [c] + Looks.colours
  }
  var body: some View {
    let name = nav.store.chat(id)?.name ?? "", pick = face.image == nil ? L("ใช้รูปถ่าย", "Use a photo") : L("เปลี่ยนรูป", "Change photo")
    FormFrame(nav: nav, title: L("รูปและสีของ \(name)", "Look of \(name)"), main: L("บันทึก", "Save"), action: save) {
      preview(name)
      ButtonRow {
        PhotosPicker(selection: $photo, matching: .images) { Text(pick) }.buttonStyle(SoftButton(height: 40))
        if face.image != nil { Button(L("ใช้อีโมจิแทน", "Use an emoji")) { face.image = nil; file = nil }.buttonStyle(SoftButton(height: 40)) }
      }
      Labelled(label: L("อีโมจิ", "Emoji"), note: L("หรือพิมพ์เอง", "or type your own")) {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 6)], spacing: 6) {
          let own = !Looks.emoji.contains(sign)
          TextField("", text: Binding(get: { own ? sign : "" }, set: put)).focused($typing).font(.system(size: 24)).multilineTextAlignment(.center).autocorrectionDisabled().frame(height: 48)
            .overlay { if !typing, !own || sign.isEmpty { Icon("keyboard", 18, T.text3).allowsHitTesting(false) } }
            .modifier(Cell(on: own && face.image == nil, isField: true)).accessibilityLabel(L("อีโมจิของคุณเอง", "An emoji of your own"))
          ForEach(Looks.emoji, id: \.self) { e in
            let on = face.image == nil && face.emoji == e
            Button { put(e) } label: { Text(e).font(.system(size: 24)).frame(maxWidth: .infinity, minHeight: 48).modifier(Cell(on: on)).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
      }
      Labelled(label: L("สี", "Colour"), note: L("เป็นสีข้อความของคุณในแชทนี้ด้วย", "your own messages here get it too")) {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], spacing: 8) {
          ForEach(Array(colours.enumerated()), id: \.element) { i, c in
            let on = face.color.uppercased() == c
            Button { face.color = c } label: {
              Circle().fill(RGB(c).color).frame(width: 40, height: 40).overlay { if on { Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(RGB(c).text.color) } }.padding(4).overlay(Circle().strokeBorder(on ? T.text : .clear, lineWidth: 2)).contentShape(Circle())
            }.buttonStyle(.plain).accessibilityLabel(L("สีที่ \(i + 1)", "Colour \(i + 1)")).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
      }
      Button(L("กลับเป็นแบบเดิมของ oracle", "Back to its original look")) { nav.store.setFace(nil, for: id); nav.closeForm() }.buttonStyle(SoftButton(kind: .plain, fills: true))
    }
    .takesFiles(over: $over) { if let u = $0.first, Pictures.image(u, max: 64) != nil { take(u) } }
    .onChange(of: photo) { Task { if let d = try? await photo?.loadTransferable(type: Data.self) { keep(d) } } }
  }
  /// how it will look: the face in the list, and your own bubble
  private func preview(_ name: String) -> some View {
    let c = RGB(face.color)
    return HStack(spacing: 14) {
      FaceView(face, size: 80, corner: Face.soft)
      VStack(alignment: .leading, spacing: 6) {
        Txt(L("สวัสดีครับ มีอะไรให้ช่วยไหม", "Hello, what can I do?"), .preview, T.text).padding(.horizontal, 12).padding(.vertical, 7).background(T.bubble, in: BubbleShape(mine: false, first: true, last: true))
        Txt(L("ข้อความของคุณ", "Your message"), .preview, c.text.color).padding(.horizontal, 12).padding(.vertical, 7).background(c.color, in: BubbleShape(mine: true, first: true, last: true)).frame(maxWidth: .infinity, alignment: .trailing)
      }
    }.padding(16).card(line: over ? c.color : T.strongLine, width: over ? 2 : 1).accessibilityElement(children: .ignore).accessibilityLabel(L("ตัวอย่างหน้าตาใหม่", "How it will look"))
  }
  /// the newest letter or emoji typed is the sign
  private func put(_ s: String) {
    guard let last = s.trimmingCharacters(in: .whitespaces).last else { sign = ""; return }
    sign = String(last); face.emoji = sign; face.image = nil; file = nil
  }
  private func take(_ u: URL) { file = u; face.image = u }
  private func keep(_ d: Data) {
    let to = FileManager.default.temporaryDirectory.appending(path: "face-\(UUID().uuidString).jpg")
    if (try? d.write(to: to)) != nil { take(to) }
  }
  private func save() {
    nav.store.setFace(file == nil ? face : Face(emoji: face.emoji, color: face.color), for: id)
    if let file { nav.store.setPicture(file, for: id) }
    nav.closeForm()
  }
}

/// the ground of one emoji: a ring around the chosen one, a line around the one to type into
private struct Cell: ViewModifier {
  let on: Bool
  var isField = false
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: R.box, style: .continuous)
    content.background(on ? T.selected : isField ? T.raised : .clear, in: shape).overlay { if on { shape.strokeBorder(T.text, lineWidth: 2) } else if isField { shape.strokeBorder(T.strongLine) } }
  }
}
