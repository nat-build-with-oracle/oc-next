import OracleCore
import OracleKit
import SwiftUI

/// ⌘K: find a chat or do something, with a keyboard or a finger
struct PaletteView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(nav)) }
  var body: some View { FindList(nav: nav, title: L("ค้นหาและสั่งงาน", "Search and commands"), hint: L("ชื่อแชท หรือสิ่งที่อยากทำ", "A chat, or what to do"), model: model) }
}

/// a field and the lines it finds. On a real keyboard ↑ ↓ choose and Return takes.
struct FindList: View {
  let nav: Nav, title: String, hint: String
  @Bindable var model: PaletteModel
  @Environment(\.closes) private var close
  var body: some View {
    let sections = model.sections, chosen = ComposerFocus.hasKeys ? model.chosen : nil
    ScrollViewReader { reader in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          if sections.isEmpty, model.words.isEmpty { NobodyYet(nav: nav) }
          else if sections.isEmpty { Nothing("magnifyingglass", L("ไม่พบ “\(model.words)”", "Nothing for “\(model.words)”"), L("ลองชื่อ oracle เรื่อง หรือโฟลเดอร์", "Try an oracle, a topic or a folder")) }
          ForEach(sections) { s in
            Txt(s.title, .label.weight(.semibold), T.text2).padding(.horizontal, 16).padding(.top, 12).frame(minHeight: 44, alignment: .bottomLeading).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            ForEach(s.items) { it in FindLine(item: it, chosen: it.id == chosen).id(it.id) }
          }
        }.padding(.horizontal, 8).padding(.bottom, 24).readingWidth(640)
      }.onChange(of: chosen) { if let chosen { reader.scrollTo(chosen) } }
    }
    .background(T.side).scrollDismissesKeyboard(.immediately).scrollEdgeEffectStyle(.soft, for: .all)
    // no `safeAreaBar`: iOS 26 measures it while the sheet still moves, and when one page was closed for the next in the same moment
    // the list began half a screen down, and stayed there
    .safeAreaInset(edge: .top, spacing: 0) {
      HStack(spacing: 10) {
        Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true)
        KeyField(hint, text: $model.words, color: T.text, hint: T.text2, takesFocus: ComposerFocus.hasKeys, keys: model.key).frame(minHeight: 44)
        if !model.words.isEmpty { RoundButton("xmark", L("ลบคำค้น", "Clear"), size: 26) { model.words = "" }.padding(.trailing, -10) }
      }.padding(.horizontal, 16).paperCard(22).frame(maxWidth: 608).padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 8).frame(maxWidth: .infinity)
        .background { LinearGradient(stops: [.init(color: T.side, location: 0.8), .init(color: T.side.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: [.top, .horizontal]) }
    }
    .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    .toolbar { if let close { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark") { close() }.tint(T.text).mark(.close) } } }
  }
}

private struct FindLine: View {
  let item: PaletteItem, chosen: Bool
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    Button(action: item.run) {
      HStack(spacing: 14) {
        Group {
          if let c = Boot.shared.store.chat(item.id) { StateFace(chat: c, size: 40) }
          else if let f = item.face { FaceView(f, size: 40) }
          else { Image(systemName: item.symbol ?? "arrow.right").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text).frame(width: 40, height: 40).background(T.ink(0.07), in: .circle) }
        }.accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 0) {
          Txt(item.title, .body.weight(.medium), T.text).lineLimit(2)
          if !item.hint.isEmpty { Txt(item.hint, .preview, T.text2).lineLimit(reader.isAccessibilitySize ? 3 : 1) }
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        if let k = item.keys, ComposerFocus.hasKeys { Txt(k, .small, T.text2).accessibilityHidden(true) }
      }.padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
    }.buttonStyle(.row(on: chosen)).accessibilityElement(children: .combine).accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
  }
}
