import OracleCore
import OracleKit
import SwiftUI

/// an oracle's own look: a picture, or an emoji on a colour. The preview is what every list will show.
struct SheetsLook: View {
  let nav: Nav, chat: Chat
  @State private var emoji: String
  @State private var colour: String
  /// nil = no picture
  @State private var picture: URL?
  /// back to what purrbot says
  @State private var original = false
  @State private var over = false
  init(nav: Nav, chat: Chat) {
    self.nav = nav; self.chat = chat
    _emoji = State(initialValue: chat.face.emoji)
    _colour = State(initialValue: chat.face.color)
    _picture = State(initialValue: chat.face.image)
  }
  private var hasOwn: Bool { nav.store.files.state.faces[chat.id] != nil }

  var body: some View {
    SheetsFrame(nav: nav, title: L("หน้าตาของ \(Say.name(chat))", "Look of \(Say.name(chat))"), main: L("บันทึก", "Save"), width: 440, ready: original || picture != nil || !emoji.isEmpty, run: save) {
      HStack(spacing: 16) {
        FaceView(Face(emoji: emoji.isEmpty ? " " : emoji, color: colour, image: picture), size: 76)
          .overlay { if over { Circle().strokeBorder(T.accent, lineWidth: 2).padding(-4) } }
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 8) {
            Button(picture == nil ? L("เลือกรูป…", "Choose a picture…") : L("เปลี่ยนรูป…", "Another picture…")) { Mac.pickFiles(pictures: true) { if let u = $0.first { take(u) } } }.buttonStyle(Capsuled(kind: .bordered))
            if picture != nil { Button(L("เอารูปออก", "No picture")) { picture = nil; original = false }.buttonStyle(Capsuled(kind: .plain)) }
          }
          Txt(original ? L("จะกลับไปใช้หน้าตาเดิมจาก purrbot", "Goes back to its look in purrbot") : picture == nil ? L("ลากรูปมาวางตรงนี้ก็ได้", "Or drop a picture here") : L("ใช้รูปอยู่ เลือกอีโมจิหรือสีเพื่อใช้แทนรูป", "The picture is used. Pick an emoji or colour to use that instead."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }
      SheetsPart(name: L("อีโมจิ", "Emoji")) {
        VStack(alignment: .leading, spacing: 8) {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 10), spacing: 4) { ForEach(Looks.emoji, id: \.self) { e in pick(e) } }
          SurfaceField(height: 34) {
            KeyField(L("พิมพ์อีโมจิหรืออักษรอื่น", "Another emoji or letter"), text: Binding(get: { Looks.emoji.contains(emoji) ? "" : emoji }, set: type), size: 14, color: T.text, hint: T.text3) { k in
              switch k { case .take: save(); return true; case .escape: return nav.escape(); default: return false }
            }
          }
        }
      }
      SheetsPart(name: L("สี", "Colour")) {
        HStack(spacing: 0) { ForEach(colours, id: \.self) { c in swatch(c); if c != colours.last { Spacer(minLength: 0) } } }
      }
      if hasOwn { Button(L("กลับไปใช้ของเดิม", "Back to the original")) { original = true; picture = nil; back() }.buttonStyle(Capsuled(kind: .plain)).padding(.leading, -14).padding(.vertical, -6) }
    }.takesFiles(over: $over) { if let u = $0.first { take(u) } }
  }

  /// the oracle's own colour stays in the row, also when it is not one of ours
  private var colours: [String] { Looks.colours.contains { $0.caseInsensitiveCompare(chat.face.color) == .orderedSame } ? Looks.colours : [chat.face.color] + Looks.colours.dropLast(0) }
  private func take(_ u: URL) { if NSImage(contentsOf: u) != nil { picture = u; original = false } }
  /// one sign is enough: the last one typed
  private func type(_ s: String) { emoji = s.trimmingCharacters(in: .whitespaces).last.map(String.init) ?? ""; picture = nil; original = false }
  /// purrbot's own colour and emoji are not known here; show what the core says once the choice is gone
  private func back() { emoji = chat.face.emoji; colour = chat.face.color }
  private func pick(_ e: String) -> some View {
    let on = picture == nil && emoji == e && !original
    return Button { emoji = e; picture = nil; original = false } label: { Text(e).font(.system(size: 19)).frame(maxWidth: .infinity, minHeight: 34) }
      .buttonStyle(SurfacePress(radius: 9)).overlay { if on { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(T.accent, lineWidth: 2) } }.accessibilityLabel(e).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func swatch(_ c: String) -> some View {
    let on = picture == nil && colour.caseInsensitiveCompare(c) == .orderedSame && !original
    return Button { colour = c; picture = nil; original = false } label: { Circle().fill(RGB(c).color).frame(width: 24, height: 24).padding(4).overlay { if on { Circle().strokeBorder(T.accent, lineWidth: 2) } }.contentShape(Circle()) }
      .buttonStyle(.plain).hand().help(c).accessibilityLabel(L("สี \(c)", "Colour \(c)")).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func save() {
    if original { nav.store.setFace(nil, for: chat.id) } else if let picture {
      // a new file is copied into the app's folder; the picture that was there already stays as it is
      if picture != chat.face.image { nav.store.setPicture(picture, for: chat.id) }
    } else if !emoji.isEmpty { nav.store.setFace(Face(emoji: emoji, color: colour), for: chat.id) }
    nav.escape()
  }
}
