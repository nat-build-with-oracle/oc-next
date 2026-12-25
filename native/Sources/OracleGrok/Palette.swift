import OracleCore
import OracleKit
import SwiftUI

/// ⌘K: what waits, chats, and commands in one list
struct PaletteView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(nav)) }
  var body: some View {
    @Bindable var model = model
    VStack(spacing: 0) {
      HStack(spacing: 11) {
        Image(systemName: "magnifyingglass").font(.system(size: 15)).foregroundStyle(T.text2).accessibilityHidden(true)
        KeyField(L("ค้นหาแชท หรือสั่งงาน", "Search chats or commands"), text: $model.words, size: 16, color: T.text, hint: T.text3, keys: model.key)
        if !model.words.isEmpty { IconButton(symbol: "xmark.circle.fill", words: L("ล้าง", "Clear"), size: 24) { model.words = "" } }
      }.padding(.horizontal, 18).frame(height: 50)
      T.line.frame(height: 1)
      PaletteList(model: model, maxHeight: 380)
    }
    .frame(maxWidth: 640).surfaceFloat().padding(.horizontal, 24)
  }
}

/// the lines under a KeyField: sections, the chosen line follows the keys and the pointer, and the list goes along.
/// Used by ⌘K, by "whom to write to", and by the dialog that gives a task to somebody.
struct PaletteList: View {
  let model: PaletteModel
  var maxHeight: CGFloat
  /// what to try when nothing matches; nil = the words for chats
  var advice: String?
  /// what a right click on a line offers
  var menu: ((PaletteItem) -> AnyView)?
  @State private var pointer = Pointer()
  private static let row: CGFloat = 42, head: CGFloat = 30

  var body: some View {
    // asked once here: the model finds everything anew each time
    let sections = model.sections, chosen = model.chosen, first = sections.first?.items.first?.id
    if sections.isEmpty { nothing } else {
      let tall = sections.reduce(CGFloat(16)) { $0 + CGFloat($1.items.count) * Self.row + ($1.title.isEmpty ? 0 : Self.head) }
      ScrollViewReader { to in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(sections) { s in
              if !s.title.isEmpty { Txt(s.title, .section, T.text3).padding(.horizontal, 12).padding(.bottom, 5).frame(height: Self.head, alignment: .bottom).id("head " + s.title) }
              ForEach(s.items) { i in line(i, i.id == chosen).id(i.id) }
            }
          }.padding(8).surfaceScrollers()
        }
        .frame(height: min(tall, maxHeight))
        // the pointer never scrolls the list, only keys and new words do
        .onChange(of: chosen) { _, now in
          guard let now, now != pointer.at else { return }
          if now == first, let s = sections.first { to.scrollTo("head " + s.title, anchor: .top) } else { to.scrollTo(now) }
        }
      }
    }
  }

  private func line(_ i: PaletteItem, _ on: Bool) -> some View {
    Button(action: i.run) {
      HStack(spacing: 11) {
        if let c = Boot.shared.store.chat(i.id), c.kind == .group, c.members.count > 1 { PairFace(members: c.members, size: 26, ground: on ? T.selected : T.raised) } else if let f = i.face { FaceView(f, size: 26) } else if let s = i.symbol { Image(systemName: s).font(.system(size: 14)).foregroundStyle(on ? T.text : T.text2).frame(width: 26, height: 26).background(T.ink(0.07), in: .circle) }
        Txt(i.title, .preview.weight(.medium), T.text).lineLimit(1).layoutPriority(1)
        Txt(i.hint, .small, T.text2).lineLimit(1)
        Spacer(minLength: 8)
        if let k = i.keys { Txt(k, .small, T.text2).fixedSize() } else if on { Txt("↩", .small, T.text2).fixedSize() }
      }
      .padding(.horizontal, 10).frame(height: Self.row).contentShape(Rectangle())
      .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? T.selected : .clear))
    }
    .buttonStyle(.plain).hand().accessibilityAddTraits(on ? .isSelected : [])
    .onContinuousHover { if case .active = $0, pointer.moved { pointer.at = i.id; model.point(at: i.id) } }
    .contextMenu { if let menu { menu(i) } }
  }
  private var nothing: some View {
    VStack(spacing: 3) {
      Txt(L("ไม่พบ “\(model.words)”", "Nothing for “\(model.words)”"), .preview.weight(.medium), T.text).lineLimit(1)
      Txt(advice ?? L("ลองชื่อ oracle โฟลเดอร์ หรือคำในข้อความล่าสุด", "Try a name, a folder, or words of the last message"), .row, T.text2)
    }.multilineTextAlignment(.center).padding(.horizontal, 24).padding(.vertical, 32).frame(maxWidth: .infinity)
  }
}

/// lines that slide under a resting pointer must not take the choice away from the keys
@MainActor private final class Pointer {
  var at: String?
  private var last = NSEvent.mouseLocation
  var moved: Bool { let now = NSEvent.mouseLocation; defer { last = now }; return now != last }
}
