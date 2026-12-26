import OracleCore
import OracleKit
import SwiftUI

/// the search as a tab of its own: finds every chat by its name, its work or its last words, and does what the menus do
struct SearchView: View {
  let nav: Nav
  @State private var model: PaletteModel
  /// the cursor is in its field
  @State private var isTyping = false
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(nav)) }
  var body: some View {
    @Bindable var model = model
    NavigationStack {
      FoundList(nav: nav, model: model).navigationTitle(L("ค้นหา", "Search")).navigationBarTitleDisplayMode(.large)
        .searchable(text: $model.words, isPresented: $isTyping, prompt: L("หาแชท หรือสิ่งที่อยากทำ", "A chat, or something to do"))
        // a tap on the tab does this by itself; ⌘K from inside a chat, where no tab bar is, does not
        .onChange(of: nav.palette, initial: true) { if nav.palette { isTyping = true } }
    }
  }
}

/// ⌘K where the search has no tab: the same list under a field, and the arrow keys move the chosen line
struct PaletteView: View {
  let nav: Nav, close: () -> Void
  @State private var model: PaletteModel
  init(nav: Nav, close: @escaping () -> Void) { self.nav = nav; self.close = close; _model = State(initialValue: PaletteModel(nav)) }
  var body: some View {
    @Bindable var model = model
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Icon("magnifyingglass", 18, T.text3)
        KeyField(L("หาแชท หรือพิมพ์สิ่งที่อยากทำ", "Find a chat, or type what you want to do"), text: $model.words, color: T.text, hint: T.text3, keys: model.key).frame(minHeight: 44)
        IconButton("xmark", L("ปิด", "Close"), size: 15, action: close).mark(.close)
      }.padding(.leading, 20).padding(.trailing, 8).padding(.vertical, 8)
      Rectangle().fill(T.ink(0.08)).frame(height: 1)
      FoundList(nav: nav, model: model, marks: ComposerFocus.hasKeys)
    }.background(T.page)
  }
}

/// what matches: chats that wait, other chats, and things to do, which stand beside the chats where there is room
private struct FoundList: View {
  let nav: Nav, model: PaletteModel
  /// the line that Return takes is marked: only where there are keys
  var marks = false
  var body: some View {
    let sections = model.sections, chosen = marks ? model.chosen : nil
    let chats = sections.filter { $0.items.contains { nav.store.chat($0.id) != nil } }, acts = sections.filter { s in !chats.contains { $0.id == s.id } }
    ScrollViewReader { to in
      ScrollView {
        TwoSides(hasBoth: !chats.isEmpty && !acts.isEmpty) { ForEach(chats) { part($0, chosen) } } second: { ForEach(acts) { part($0, chosen) } }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page).scrollDismissesKeyboard(.immediately)
      .overlay { if sections.isEmpty { Nothing(symbol: "magnifyingglass", title: L("ไม่พบ “\(model.words)”", "Nothing for “\(model.words)”"), words: L("ลองชื่อ oracle ชื่อเรื่อง หรือคำที่คุยกันล่าสุด", "Try an oracle's name, a topic, or the last words said")) } }
      .onChange(of: chosen) { if let chosen { to.scrollTo(chosen) } }
    }
  }
  private func part(_ s: PaletteSection, _ chosen: String?) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Head(title: s.title) {}
      ForEach(s.items) { i in row(i, on: i.id == chosen).padding(.horizontal, -4).id(i.id) }
    }
  }
  private func row(_ i: PaletteItem, on: Bool) -> some View {
    let chat = nav.store.chat(i.id), line = said(chat) ?? i.hint
    return Button { i.run() } label: {
      HStack(spacing: 12) {
        if let chat { BadgedFace(chat: chat, size: 40, ground: on ? T.selected : T.page) } else { Icon(i.symbol ?? "circle", 17, T.accentText).frame(width: 40, height: 40).background(T.ink(0.06), in: .rect(cornerRadius: 40 * Face.soft, style: .continuous)) }
        VStack(alignment: .leading, spacing: 0) {
          Txt(i.title, .body.weight(.medium), T.text).lines(1)
          if !line.isEmpty { Txt(line, .about, chat?.needsYou == true ? T.needsText : T.text3).lines(1) }
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 4)
        if ComposerFocus.hasKeys, let k = i.keys { Txt(k, .small, T.text3).fixedSize() }
      }.padding(.horizontal, 8).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
    }.buttonStyle(PressStyle(ground: on ? T.selected : .clear)).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
      .contextMenu { if let chat { RowMenu(nav: nav, chat: chat) } }
  }
  /// when neither the name nor its work has the word, it is in the last words: show them, or nobody knows why it is here
  private func said(_ c: Chat?) -> String? {
    let w = model.words.trimmingCharacters(in: .whitespaces)
    guard let c, !w.isEmpty, !c.needsYou, let l = c.last?.text, let at = l.range(of: w, options: .caseInsensitive), ![c.name, c.about ?? "", c.place?.folder ?? ""].contains(where: { $0.localizedCaseInsensitiveContains(w) }) else { return nil }
    let from = l.index(at.lowerBound, offsetBy: -16, limitedBy: l.startIndex) ?? l.startIndex
    return (from == l.startIndex ? "" : "… ") + Transcript.oneLine(String(l[from...]), 120)
  }
}
