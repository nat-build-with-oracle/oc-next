import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// ⌘K: find a chat or do something, with the keyboard or the pointer
struct PaletteView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(nav)) }
  var body: some View {
    VStack(spacing: 0) {
      PaletteField(L("ค้นหาแชท หรือสั่งงาน", "Find a chat, or a command"), model: model)
      Rectangle().fill(T.ink(0.08)).frame(height: 0.5)
      PaletteList(model: model, most: 420)
    }
    .frame(maxWidth: 560).clipShape(.rect(cornerRadius: 14, style: .continuous)).sheetFloats().padding(.horizontal, 24).padding(.bottom, 24)
    // ⌘Return takes the chosen line too. Else it would reach the menu bar and allow a request behind this list.
    .background { Button("") { _ = model.key(.take) }.keyboardShortcut(.return).opacity(0).accessibilityHidden(true) }
    .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
  }
}

/// the search line over such a list
struct PaletteField: View {
  let hint: String
  @Bindable var model: PaletteModel
  init(_ hint: String, model: PaletteModel) { self.hint = hint; self.model = model }
  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .medium)).foregroundStyle(T.text3).accessibilityHidden(true)
      KeyField(hint, text: $model.words, size: 15, color: T.text, hint: T.text3, keys: model.key)
      if model.words.isEmpty { Keycap("esc") } else { RoundButton(symbol: "xmark.circle.fill", words: L("ลบคำค้น Esc", "Clear Esc"), size: 24) { model.words = "" } }
    }.padding(.horizontal, 16).frame(height: 48).fieldRim()
  }
}

/// sections of lines; the chosen one follows the keys and the pointer
struct PaletteList: View {
  let model: PaletteModel
  /// how tall it may get before it scrolls
  var most: CGFloat = .infinity
  @State private var tall: CGFloat = 200
  /// the pointer chose the line: then the list stays where it is, else it would run away under the hand
  @State private var pointer = false
  /// rows that slide under a resting pointer choose nothing
  @State private var hand = NSPoint.zero
  var body: some View {
    let sections = model.sections, chosen = model.chosen
    ScrollViewReader { reader in
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if sections.isEmpty {
            VStack(spacing: 4) {
              Txt(L("ไม่พบ “\(model.words)”", "Nothing for “\(model.words)”"), .cardTitle, T.text).lineLimit(1)
              Txt(L("ลองชื่อ oracle เรื่อง หรือโฟลเดอร์", "Try an oracle, a topic or a folder"), .body, T.text2)
            }.frame(maxWidth: .infinity).padding(.vertical, 32)
          }
          ForEach(sections) { s in
            Txt(s.title, .time, T.text2).padding(.leading, 10).padding(.top, s.id == sections.first?.id ? 4 : 12).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            ForEach(s.items) { it in
              Button(action: it.run) { PaletteRow(item: it, chosen: it.id == chosen) }.buttonStyle(.plain).hand().id(it.id)
                .onContinuousHover { if case .active = $0 { point(it.id, chosen) } }
                .accessibilityLabel([it.title, it.hint].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(it.id == chosen ? .isSelected : [])
            }
          }
        }.padding(8).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
      }
      .frame(maxHeight: most == .infinity ? .infinity : min(tall, most)).scrollBounceBehavior(.basedOnSize)
      .onChange(of: chosen) { if let chosen, !pointer { reader.scrollTo(chosen) }; pointer = false }
    }
  }
  private func point(_ id: String, _ chosen: String?) {
    let now = NSEvent.mouseLocation
    guard now != hand else { return }
    hand = now
    if id != chosen { pointer = true; model.point(at: id) }
  }
}

private struct PaletteRow: View {
  let item: PaletteItem, chosen: Bool
  var body: some View {
    HStack(spacing: 10) {
      // a group is several faces, not the face of its first member
      if let c = Boot.shared.store.chat(item.id), c.kind == .group { GroupFaces(members: c.members, size: 24, ground: T.sheet) }
      else if let f = item.face { FaceView(f, size: 24) }
      else { Image(systemName: item.symbol ?? "arrow.right").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2).frame(width: 24, height: 24).background(T.ink(0.06), in: .circle) }
      Txt(item.title, .name, T.text).lineLimit(1).layoutPriority(1)
      if !item.hint.isEmpty { Txt(item.hint, .body, T.text2).lineLimit(1) }
      Spacer(minLength: 0)
      if let k = item.keys { Keycap(k) }
      if chosen { Image(systemName: "return").font(.system(size: 11, weight: .medium)).foregroundStyle(T.text2) }
    }.padding(.horizontal, 10).frame(minHeight: 36).background(T.ink(chosen ? 0.09 : 0), in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
  }
}
