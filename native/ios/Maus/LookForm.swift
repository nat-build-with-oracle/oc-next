import OracleCore
import OracleKit
import PhotosUI
import SwiftUI

/// How an oracle looks: a picture, or an emoji on a colour. The face on top, your bubble and the button beside it show it
/// before it is saved.
struct LookForm: View {
  let nav: Nav, chat: Chat
  @State private var face: Face
  /// a picture from the photos: it is copied when one saves
  @State private var picture: URL?
  /// save means: no look of our own any more
  @State private var plain = false
  @State private var picked: PhotosPickerItem?
  init(nav: Nav, chat: Chat) { self.nav = nav; self.chat = chat; _face = State(initialValue: chat.face) }
  private var shown: Face { var f = face; if let picture { f.image = picture }; return f }

  var body: some View {
    let choose = shown.image == nil ? L("เลือกรูป", "Choose a picture") : L("เปลี่ยนรูป", "Another picture")
    PaperPage(L("หน้าตาของ \(chat.name)", "How \(chat.name) looks")) {
      VStack(spacing: 14) {
        FaceView(shown, size: 112)
        Bubble(ground: Tint.of(shown).bubble, mine: true, first: true, last: true) { Txt(L("ข้อความของคุณในแชทนี้", "Your words in this chat"), .body, T.text) }.accessibilityHidden(true)
      }.padding(.vertical, 20).frame(maxWidth: .infinity).background(T.page).paperCard().clipShape(.rect(cornerRadius: T.corner, style: .continuous))
      PaperBlock {
        PhotosPicker(selection: $picked, matching: .images) { PaperLabel(symbol: "photo", words: choose) }.buttonStyle(Press(shape: Rectangle()))
        if plain || nav.store.files.state.faces[chat.id] != nil { PaperButton("arrow.uturn.backward", L("กลับไปแบบเดิม", "Back to the original")) { reset() }.disabled(plain) }
      }
      PaperBlock(L("สี", "Colour"), note: L("ใช้กับข้อความคุณและปุ่มในแชทนี้ด้วย", "Your messages and the buttons in this chat take it too")) {
        Fives {
          ForEach(Looks.colours, id: \.self) { c in
            // (read out it is "dark yellow", in the language of the device)
            let on = face.color.caseInsensitiveCompare(c) == .orderedSame, name = UIColor(RGB(c).color).accessibilityName
            Button { plain = false; face.color = c } label: { Circle().fill(RGB(c).color).frame(width: 36, height: 36).padding(5).overlay { if on { Circle().strokeBorder(T.text, lineWidth: 2.5) } }.touchable(48) }.buttonStyle(.plain).accessibilityLabel(L("สี \(name)", "Colour \(name)")).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
      }
      PaperBlock(L("อีโมจิ", "Emoji"), note: shown.image == nil ? nil : L("เลือกแล้วจะใช้แทนรูป", "It takes the place of the picture")) {
        Fives {
          ForEach(Looks.emoji, id: \.self) { e in
            let on = shown.image == nil && face.emoji == e
            Button { use { $0.emoji = e } } label: { Text(e).font(.system(size: 28)).frame(maxWidth: .infinity, minHeight: 48).background(on ? T.ink(0.1) : .clear, in: .rect(cornerRadius: T.inner, style: .continuous)).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(e).accessibilityAddTraits(on ? .isSelected : [])
          }
        }
        WordsField(L("หรือพิมพ์อีโมจิอื่น", "Or type another emoji"), text: typed).submitLabel(.done).fieldGround()
      }
    } foot: { FormFoot(words: L("บันทึก", "Save"), can: true, run: save) }
      .onChange(of: picked) { if let p = picked { picked = nil; Task { await take(p) } } }
  }
  /// a face is small: a square of 512 is plenty, also for a picture out of a camera
  private func take(_ p: PhotosPickerItem) async {
    guard let d = try? await p.loadTransferable(type: Data.self), let i = UIImage(data: d) else { return }
    let side = min(i.size.width, i.size.height), k = min(1, 512 / max(1, side)), f = UIGraphicsImageRendererFormat()
    f.scale = 1
    let square = UIGraphicsImageRenderer(size: CGSize(width: side * k, height: side * k), format: f).image { _ in i.draw(in: CGRect(x: (side - i.size.width) / 2 * k, y: (side - i.size.height) / 2 * k, width: i.size.width * k, height: i.size.height * k)) }
    let to = FileManager.default.temporaryDirectory.appending(path: "face-\(UUID().uuidString).png")
    if let png = square.pngData(), (try? png.write(to: to)) != nil { picture = to; plain = false }
  }
  /// an emoji takes the place of a picture; a colour goes with both
  private func use(_ change: (inout Face) -> Void) { plain = false; picture = nil; face.image = nil; change(&face) }
  /// one letter or emoji is enough: the last one typed counts
  private var typed: Binding<String> {
    Binding { shown.image == nil && !Looks.emoji.contains(face.emoji) ? face.emoji : "" } set: { s in if let c = s.trimmingCharacters(in: .whitespacesAndNewlines).last { use { $0.emoji = String(c) } } }
  }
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
    nav.closeForm()
  }
}

/// ten colours and twenty signs: five side by side come out even, ten where there is room
private struct Fives<Content: View>: View {
  @ViewBuilder let content: Content
  @State private var isWide = false
  var body: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: isWide ? 10 : 5), spacing: 4) { content }.padding(12).onGeometryChange(for: Bool.self) { $0.size.width >= 560 } action: { isWide = $0 }
  }
}
