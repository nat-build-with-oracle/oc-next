import OracleCore
import OracleKit
import SwiftUI

/// ⌘K: everything by its name, from the keyboard
struct PaletteView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(nav)) }

  var body: some View {
    @Bindable var model = model
    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Image(systemName: "magnifyingglass").font(.system(size: 16)).foregroundStyle(T.text3).accessibilityHidden(true)
        KeyField(L("หาแชท หรือพิมพ์สิ่งที่อยากทำ", "Find a chat, or type what you want to do"), text: $model.words, size: 16, color: T.text, hint: T.text3, keys: model.key).frame(minHeight: 26)
        if !model.words.isEmpty { IconButton(symbol: "xmark.circle.fill", words: L("ล้างคำค้น  Esc", "Clear  Esc"), size: 24) { model.words = "" } }
      }.padding(.horizontal, 18).frame(height: 52)
      Rectangle().fill(T.ink(0.08)).frame(height: 1)
      PickList(model: model, nav: nav, nothing: L("ลองชื่อ oracle หรือชื่อเรื่อง", "Try an oracle's name, or a topic")).frame(maxHeight: min(420, PickList.height(model.sections)))
      Rectangle().fill(T.ink(0.08)).frame(height: 1)
      HStack(spacing: 14) { key("↑↓", L("เลื่อน", "Move")); key("↩", L("เปิด", "Open")); key("esc", L("ปิด", "Close")); Spacer(minLength: 0) }.padding(.horizontal, 16).frame(minHeight: 36)
    }
    .frame(maxWidth: 600)
    .floats(24).padding(.bottom, 16)
  }
  private func key(_ k: String, _ words: String) -> some View { HStack(spacing: 5) { KeyCap(k); Txt(words, .small, T.text2) } }
}
