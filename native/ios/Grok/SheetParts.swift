import OracleCore
import OracleKit
import SwiftUI

/// what scrolls in a sheet or in the column beside the chat: parts with air between them
struct SheetPage<C: View>: View {
  @ViewBuilder var content: C
  var body: some View {
    ScrollView { VStack(alignment: .leading, spacing: 32) { content }.padding(.horizontal, T.edge).padding(.top, 12).padding(.bottom, 32).readingWidth(640) }.scrollDismissesKeyboard(.interactively)
      // a page may end just where the sheet does: then the bar at the side tells for a moment that it goes on
      .scrollIndicatorsFlash(onAppear: true)
  }
}

/// a part: its word, then lines one under the other with a thin line between two of them. No box around it
struct SheetPart<C: View>: View {
  let title: String, count: Int
  let content: C
  init(_ title: String, count: Int = 0, @ViewBuilder content: () -> C) { self.title = title; self.count = count; self.content = content() }
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if !title.isEmpty { SectionWord(title, count: count) }
      Lines { content }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
struct Lines<C: View>: View {
  @ViewBuilder var content: C
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Group(subviews: content) { all in ForEach(all) { v in if v.id != all.first?.id { Hair() }; v } }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// one fact: its name at the left, what it is at the right
struct FactLine<V: View>: View {
  let name: String
  @ViewBuilder var value: V
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    // the name is short and stays whole; what it is gets the rest of the line
    Pair(spacing: 16) { Txt(name, .row, T.text).layoutPriority(1); value.frame(maxWidth: .infinity, alignment: reader.isAccessibilitySize ? .leading : .trailing) }.padding(.vertical, 8).frame(minHeight: 52)
  }
}

/// a line that does something: a sign and words
struct ActLine: View {
  let words: String, symbol: String, run: () -> Void
  init(_ words: String, _ symbol: String, run: @escaping () -> Void) { self.words = words; self.symbol = symbol; self.run = run }
  var body: some View {
    Button(action: run) { HStack(spacing: 12) { Sign(symbol, 17, T.text2).slot(28); Txt(words, .row, T.text); Spacer(minLength: 0) }.padding(.vertical, 8).frame(minHeight: 52) }.buttonStyle(RowPress())
  }
}

extension Chat {
  /// what it does, and that it leads its team, in one line
  @MainActor func work(_ words: String?) -> String? { let all = [leads ? L("หัวหน้า", "Lead") : nil, words].compactMap { $0 }.filter { !$0.isEmpty }; return all.isEmpty ? nil : all.joined(separator: " · ") }
}

/// a chat as a line in a sheet: face, name, a line about it, something small at the right
struct ChatLine<R: View>: View {
  let chat: Chat, words: String, color: Color, go: () -> Void
  let right: R
  init(_ chat: Chat, _ words: String, color: Color = T.text2, go: @escaping () -> Void, @ViewBuilder right: () -> R) { self.chat = chat; self.words = words; self.color = color; self.go = go; self.right = right() }
  var body: some View {
    Button(action: go) {
      HStack(spacing: 12) {
        RowFace(chat: chat, size: 36).frame(width: 40)
        VStack(alignment: .leading, spacing: 0) {
          Txt(Say.name(chat), .row.weight(.medium), T.text).few()
          if !words.isEmpty { Txt(words, .preview, color).few() }
        }
        Spacer(minLength: 4)
        right
      }.padding(.vertical, 8).frame(minHeight: 60)
    }.buttonStyle(RowPress()).accessibilityElement(children: .combine)
  }
}

/// a few choices side by side, one is on. Under each other where the words are very large
struct Choice<V: Hashable>: View {
  let options: [(V, String)]
  @Binding var value: V
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let layout = reader.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
    layout {
      ForEach(options, id: \.0) { v, words in
        Button { value = v } label: {
          Txt(words, .preview.weight(v == value ? .semibold : .regular), v == value ? T.text : T.text2).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 40).background(v == value ? T.selected : .clear, in: .rect(cornerRadius: 20, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(Dims()).accessibilityAddTraits(v == value ? .isSelected : [])
      }
    }.padding(2).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous))
  }
}

/// a field in a form. A name grows to a second line rather than run out at the side, so Return, which would make a line
/// there, is caught and means "done"
struct FormField: View {
  let hint: String
  @Binding var text: String
  /// what it is, for somebody who only hears it: the hint may be an example
  var name: String?
  /// room for a few sentences: here Return makes a line
  var tall = false
  var done: () -> Void = {}
  var body: some View {
    // a hint of the system's ends at the side of the field. This one wraps, and the field grows with it
    ZStack(alignment: .topLeading) {
      if text.isEmpty { Text(hint).foregroundStyle(T.text2).fixedSize(horizontal: false, vertical: true).allowsHitTesting(false).accessibilityHidden(true) }
      TextField("", text: $text, axis: .vertical).lineLimit(tall ? 3...8 : 1...3).submitLabel(tall ? .return : .done).accessibilityLabel(name ?? hint).accessibilityHint(name == nil ? "" : hint)
    }.fieldGround()
      .onChange(of: text) { old, now in
        guard !tall, now.contains(where: \.isNewline) else { return }
        text = now.split(whereSeparator: \.isNewline).joined(separator: " ")
        // one more letter is the key, more is something pasted
        if now.count == old.count + 1 { done() }
      }
  }
}

/// the one button of a form, as wide as the sheet and always over the keyboard; what went wrong stands on it
struct FormFoot: View {
  let words: String
  var problem: String?
  var busy = false, ready = true
  let run: () -> Void
  var body: some View {
    VStack(spacing: 8) {
      if let problem { HStack(alignment: .firstTextBaseline, spacing: 8) { Sign("exclamationmark.triangle", 14, T.danger); Txt(problem, .preview, T.danger).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine) }
      Button(action: run) { HStack(spacing: 8) { if busy { SpinArc(T.text2, width: 2).frame(width: 16, height: 16) }; Text(words) } }.buttonStyle(Capsuled(kind: .main, large: true, wide: true)).disabled(!ready || busy)
    }.padding(.horizontal, T.edge).readingWidth(640).padding(.vertical, 10)
  }
}
