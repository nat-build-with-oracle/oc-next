import OracleCore
import OracleKit
import SwiftUI

/// what a search finds: chats by name, work, folder or last words, and things to do
struct ListFound: View {
  let nav: Nav
  /// one was picked: the search is over
  let end: () -> Void
  var body: some View {
    let parts = nav.paletteSections(nav.words)
    List {
      ForEach(parts) { p in
        SectionWord(p.title).padding(.horizontal, T.rowEdge).padding(.top, 14).padding(.bottom, 2).frame(maxWidth: .infinity, alignment: .leading).asRow()
        ForEach(p.items) { i in FoundRow(item: i, nav: nav, words: nav.words) { end(); i.run() }.asRow() }
      }
    }
    .listStyle(.plain).scrollContentBackground(.hidden).environment(\.defaultMinListRowHeight, 1).scrollDismissesKeyboard(.immediately)
    .overlay { if parts.isEmpty { FoundNothing(words: nav.words) } }
  }
}

/// one line of a search: a chat with its face, or something to do with its sign. words: what was looked for. on: the one
/// that Return takes
struct FoundRow: View {
  let item: PaletteItem, nav: Nav, words: String
  var on = false
  let run: () -> Void
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let large = reader.isAccessibilitySize, chat = nav.store.chat(item.id), asks = chat.map { $0.needsYou && Say.line($0).text == item.hint } ?? false
    Button(action: run) {
      HStack(spacing: 12) {
        Group {
          if let chat { RowFace(chat: chat, size: 36) }
          else { Sign(item.symbol ?? "arrow.right", 17, T.text).frame(width: 36, height: 36).background(T.ink(0.07), in: .circle) }
        }.frame(width: 40)
        VStack(alignment: .leading, spacing: 0) {
          Txt(item.title, .row, T.text).few()
          if let hint = said(chat) ?? (item.hint.isEmpty ? nil : item.hint) { Txt(hint, .small, asks ? T.needs : T.text2).few() }
        }
        Spacer(minLength: 4)
        if let k = item.keys, ComposerFocus.hasKeys, !large { Txt(k, .small, T.text2).fixedSize().accessibilityHidden(true) }
      }.padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).background(on ? T.selected : .clear, in: .rect(cornerRadius: 16, style: .continuous))
    }.buttonStyle(RowPress(radius: 16)).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : []).padding(.horizontal, T.rowEdge - 12)
  }
  /// found by its last message: then the line shows those words, with a little of what stands before them
  private func said(_ chat: Chat?) -> String? {
    let w = words.trimmingCharacters(in: .whitespaces)
    guard !w.isEmpty, !item.title.localizedCaseInsensitiveContains(w), !item.hint.localizedCaseInsensitiveContains(w), let last = chat?.last else { return nil }
    let line = Transcript.oneLine(Transcript.plain(last.text), 400)
    guard let at = line.range(of: w, options: .caseInsensitive) else { return nil }
    let from = line.index(at.lowerBound, offsetBy: -18, limitedBy: line.startIndex) ?? line.startIndex
    return (from == line.startIndex ? "" : "… ") + line[from...]
  }
}
