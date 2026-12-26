import OracleCore
import OracleKit
import PhotosUI
import SwiftUI

/// an oracle's own look: a picture, or an emoji on a colour. The large face is what every list will show.
struct LookForm: View {
  let nav: Nav, chat: Chat
  @State private var emoji: String
  @State private var colour: String
  /// nil = no picture
  @State private var picture: URL?
  /// back to what purrbot says
  @State private var original = false
  @State private var photos = false
  @State private var chosen: PhotosPickerItem?
  @State private var over = false
  init(nav: Nav, chat: Chat) {
    self.nav = nav; self.chat = chat
    _emoji = State(initialValue: chat.face.emoji)
    _colour = State(initialValue: chat.face.color)
    _picture = State(initialValue: chat.face.image)
  }
  private var hasOwn: Bool { nav.store.files.state.faces[chat.id] != nil }

  var body: some View {
    Sheeted(L("หน้าตาของ \(Say.name(chat))", "Look of \(Say.name(chat))"), close: { nav.closeForm() }) {
      SheetPage {
        VStack(spacing: 12) {
          FaceView(Face(emoji: emoji.isEmpty ? " " : emoji, color: colour, image: picture), size: 104).overlay { if over { Circle().strokeBorder(T.accent, lineWidth: 2).padding(-6) } }
          Keys(alignment: .center) {
            Button(picture == nil ? L("เลือกรูป", "Choose a picture") : L("เปลี่ยนรูป", "Another picture")) { photos = true }.buttonStyle(Capsuled())
            if picture != nil { Button(L("เอารูปออก", "No picture")) { picture = nil; original = false }.buttonStyle(Capsuled(kind: .bare)) }
          }
          if original { Txt(L("จะกลับไปใช้หน้าตาเดิมจาก purrbot", "Goes back to its look in purrbot"), .small, T.text2) }
        }.frame(maxWidth: .infinity)
        VStack(alignment: .leading, spacing: 8) {
          SectionWord(L("สี", "Colour"))
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 4)], spacing: 4) { ForEach(colours, id: \.self) { swatch($0) } }
        }
        VStack(alignment: .leading, spacing: 8) {
          SectionWord(L("อีโมจิ", "Emoji"))
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 4)], spacing: 4) { ForEach(Looks.emoji, id: \.self) { pick($0) } }
          FormField(hint: L("พิมพ์อีโมจิหรืออักษรอื่น", "Another emoji or letter"), text: Binding(get: { Looks.emoji.contains(emoji) ? "" : emoji }, set: type)).padding(.top, 4)
        }
        if hasOwn, !original { ActLine(L("กลับไปใช้ของเดิม", "Back to the original"), "arrow.uturn.backward") { original = true; picture = nil; emoji = chat.face.emoji; colour = chat.face.color } }
      }
      .foot { FormFoot(words: L("บันทึก", "Save"), ready: original || picture != nil || !emoji.isEmpty, run: save) }
      .takesFiles(over: $over) { if let u = $0.first { take(u) } }
    }
    .photosPicker(isPresented: $photos, selection: $chosen, matching: .images, preferredItemEncoding: .compatible)
    .onChange(of: chosen) { _, item in
      guard let item else { return }
      chosen = nil
      Task {
        guard let d = try? await item.loadTransferable(type: Data.self) else { return }
        let to = FileManager.default.temporaryDirectory.appending(path: "look-\(UUID().uuidString).jpg")
        if (try? d.write(to: to)) != nil { take(to) }
      }
    }
  }

  /// the oracle's own colour stays in the row, also when it is not one of ours
  private var colours: [String] { Looks.colours.contains { $0.caseInsensitiveCompare(chat.face.color) == .orderedSame } ? Looks.colours : [chat.face.color] + Looks.colours }
  private func take(_ u: URL) { if UIImage(contentsOfFile: u.path) != nil { picture = u; original = false } }
  /// one sign is enough: the last one typed
  private func type(_ s: String) { emoji = s.trimmingCharacters(in: .whitespaces).last.map(String.init) ?? ""; picture = nil; original = false }
  private func pick(_ e: String) -> some View {
    let on = picture == nil && emoji == e && !original
    return Button { emoji = e; picture = nil; original = false } label: { Text(e).font(.system(size: 26)).frame(maxWidth: .infinity, minHeight: 52).background(on ? T.selected : .clear, in: .rect(cornerRadius: 16, style: .continuous)) }
      .buttonStyle(RowPress(radius: 16)).accessibilityLabel(e).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func swatch(_ c: String) -> some View {
    let on = picture == nil && colour.caseInsensitiveCompare(c) == .orderedSame && !original
    return Button { colour = c; picture = nil; original = false } label: { Circle().fill(RGB(c).color).frame(width: 34, height: 34).padding(5).overlay { if on { Circle().strokeBorder(T.text, lineWidth: 2) } }.frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle()) }
      .buttonStyle(Dims()).accessibilityLabel(said(c)).accessibilityAddTraits(on ? .isSelected : [])
  }
  /// a colour for somebody who does not see it
  private func said(_ c: String) -> String {
    var hue: CGFloat = 0, strong: CGFloat = 0
    UIColor(RGB(c).color).getHue(&hue, saturation: &strong, brightness: nil, alpha: nil)
    if strong < 0.2 { return L("สีเทา", "Grey") }
    return switch hue * 360 {
    case 12..<38: L("สีส้ม", "Orange")
    case 38..<65: L("สีเหลือง", "Yellow")
    case 65..<160: L("สีเขียว", "Green")
    case 160..<190: L("สีเขียวน้ำทะเล", "Teal")
    case 190..<220: L("สีฟ้า", "Light blue")
    case 220..<250: L("สีน้ำเงิน", "Blue")
    case 250..<290: L("สีม่วง", "Purple")
    case 290..<345: L("สีชมพู", "Pink")
    default: L("สีแดง", "Red")
    }
  }
  private func save() {
    if original { nav.store.setFace(nil, for: chat.id) } else if let picture {
      // a new file is copied into the app's folder; the picture that was there already stays as it is
      if picture != chat.face.image { nav.store.setPicture(picture, for: chat.id) }
    } else if !emoji.isEmpty { nav.store.setFace(Face(emoji: emoji, color: colour), for: chat.id) }
    nav.closeForm()
  }
}
