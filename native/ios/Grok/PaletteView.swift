import OracleCore
import OracleKit
import SwiftUI

/// Lines to pick from, with the words to search them at the bottom, where the text field of a chat is. New chat, ⌘K and
/// "who does it" are this one thing. The field takes the keyboard at once only when it is a real one: on a phone one sees
/// the whole list first.
struct PickList: View {
  let model: PaletteModel, nav: Nav, hint: String
  @Environment(\.dynamicTypeSize) private var reader
  /// what to try when nothing matches
  var advice = L("ลองชื่อ oracle โฟลเดอร์ หรือคำในข้อความล่าสุด", "Try a name, a folder, or words of the last message")
  var body: some View {
    @Bindable var model = model
    let parts = model.sections, chosen = ComposerFocus.hasKeys ? model.chosen : nil
    ScrollViewReader { to in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          ForEach(parts) { p in
            if !p.title.isEmpty { SectionWord(p.title).padding(.horizontal, T.edge).padding(.top, 20).padding(.bottom, 2) }
            ForEach(p.items) { i in FoundRow(item: i, nav: nav, words: model.words, on: i.id == chosen, run: i.run).id(i.id) }
          }
        }.readingWidth(640).padding(.bottom, 12)
      }
      .scrollDismissesKeyboard(.interactively)
      .onChange(of: chosen) { _, now in if let now { to.scrollTo(now) } }
    }
    .overlay { if parts.isEmpty { if model.words.isEmpty { Nobody(store: nav.store) } else { FoundNothing(words: model.words, advice: advice) } } }
    .foot {
      HStack(spacing: 8) {
        Sign("magnifyingglass", 17, T.text2)
        KeyField(reader.isAccessibilitySize ? L("ค้นหา", "Search") : hint, text: $model.words, color: T.text, hint: T.text2, takesFocus: ComposerFocus.hasKeys, keys: model.key).frame(minHeight: 44)
        if !model.words.isEmpty { IconKey("xmark.circle.fill", L("ล้าง", "Clear")) { model.words = "" } }
      }.padding(.leading, 20).padding(.trailing, 5).frame(minHeight: 54).background(T.field, in: .rect(cornerRadius: 27, style: .continuous)).padding(.horizontal, 12).readingWidth(640 + 24).padding(.vertical, 8)
    }
  }
}

struct FoundNothing: View {
  let words: String
  var advice = L("ลองชื่อ oracle โฟลเดอร์ หรือคำในข้อความล่าสุด", "Try a name, a folder, or words of the last message")
  var body: some View {
    Blank(L("ไม่พบ “\(words)”", "Nothing for “\(words)”"), advice)
  }
}

/// ⌘K: what waits, chats, and commands in one list
struct PaletteView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(nav)) }
  var body: some View {
    Sheeted(L("ค้นหาและสั่งงาน", "Search and do"), close: { nav.closeLayers() }) { PickList(model: model, nav: nav, hint: L("ค้นหาแชท หรือสั่งงาน", "Search chats or commands")) }
  }
}
