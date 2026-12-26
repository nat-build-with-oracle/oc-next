import OracleCore
import OracleKit
import SwiftUI

/// A page over the chat, or the column beside it: words and cards on paper, one column, as wide as an eye can follow.
struct PaperPage<Content: View, Foot: View>: View {
  let title: String, content: Content, foot: Foot
  @Environment(\.closes) private var close
  /// the phone's home bar keeps the foot away from the edge; a sheet in the middle of an iPad has none
  @State private var hasHome = true
  init(_ title: String, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot = { EmptyView() }) { self.title = title; self.content = content(); self.foot = foot() }
  /// iOS 26 lets the words fade earlier over a bar: a field one types in stops above that
  private var fades: CGFloat { if #available(iOS 27, *) { 0 } else { 24 } }
  var body: some View {
    ScrollView { VStack(alignment: .leading, spacing: 24) { content }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 28).readingWidth(640) }
      .scrollDismissesKeyboard(.interactively).scrollEdgeEffectStyle(.soft, for: .all).contentMargins(.bottom, fades, for: .scrollContent)
      // under all of it, not only behind the words: the column beside a chat keeps the room of a keyboard that is long gone
      .containerBackground(T.side, for: .navigation)
      .safeAreaBar(edge: .bottom, spacing: 0) {
        // a page without a foot has no empty bar either. The room over it keeps a field one types in clear of the button
        Group(subviews: foot) { all in if !all.isEmpty { VStack(spacing: 0) { all }.frame(maxWidth: 608).padding(.horizontal, 16).padding(.top, 20).padding(.bottom, hasHome ? 8 : 16) } }
      }
      .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.bottom > 0 } action: { hasHome = $0 }
      .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
      .toolbar { if let close { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark") { close() }.tint(T.text).mark(.close) } } }
  }
}
/// what the x of a page does: a form goes back to what it was opened from, the column beside a chat closes, everything else
/// gives the chat back
struct Closer: Equatable {
  let nav: Nav, layer: Nav.Layer?
  static func == (a: Self, b: Self) -> Bool { a.nav === b.nav && a.layer == b.layer }
  @MainActor func callAsFunction() {
    switch layer {
    case nil: nav.panel = nil
    case .form: nav.closeForm()
    default: nav.closeLayers()
    }
  }
}
extension EnvironmentValues { @Entry var closes: Closer? }

/// rows that belong together, on one card, with a name over them and a word under them
struct PaperBlock<Content: View, Side: View>: View {
  let title: String?, note: String?, content: Content, side: Side
  init(_ title: String? = nil, note: String? = nil, @ViewBuilder content: () -> Content, @ViewBuilder side: () -> Side = { EmptyView() }) { self.title = title; self.note = note; self.content = content(); self.side = side() }
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let title { HStack(spacing: 8) { Txt(title, .label.weight(.semibold), T.text2).whole().accessibilityAddTraits(.isHeader); Spacer(minLength: 0); side }.padding(.horizontal, 16) }
      VStack(alignment: .leading, spacing: 0) {
        Group(subviews: content) { all in
          ForEach(all) { v in
            v
            if v.id != all.last?.id { Rectangle().fill(T.ink(0.08)).frame(height: 0.5).padding(.leading, 16).accessibilityHidden(true) }
          }
        }
      }.frame(maxWidth: .infinity, alignment: .leading).paperCard().clipShape(.rect(cornerRadius: T.corner, style: .continuous))
      if let note { Txt(note, .small, T.text2).whole().padding(.horizontal, 16) }
    }
  }
}

/// one row of a block: a name and what it is, side by side while both fit
struct PaperLine<Value: View>: View {
  let name: String, value: Value
  init(_ name: String, @ViewBuilder value: () -> Value) { self.name = name; self.value = value() }
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let words = Txt(name, .body, T.text).whole()
    Group {
      if reader.isAccessibilitySize { VStack(alignment: .leading, spacing: 4) { words; value } }
      else { HStack(spacing: 12) { words.layoutPriority(1); Spacer(minLength: 0); value } }
    }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
  }
}

/// a row one can press: something to do, or somewhere to go
struct PaperButton: View {
  let symbol: String, words: String
  var ink = T.text
  var goes = false
  let run: () -> Void
  init(_ symbol: String, _ words: String, ink: Color = T.text, goes: Bool = false, run: @escaping () -> Void) { self.symbol = symbol; self.words = words; self.ink = ink; self.goes = goes; self.run = run }
  var body: some View { Button(action: run) { PaperLabel(symbol: symbol, words: words, ink: ink, goes: goes) }.buttonStyle(Press(shape: Rectangle())) }
}
/// how such a row looks, also where the system makes the button (the photos)
struct PaperLabel: View {
  let symbol: String, words: String
  var ink = T.text
  var goes = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    HStack(spacing: 12) {
      // one width for every sign: the words under each other begin in one line
      Image(systemName: symbol).sign(17).foregroundStyle(ink).frame(width: reader.isAccessibilitySize ? 38 : 28).accessibilityHidden(true)
      Txt(words, .body, ink).whole().multilineTextAlignment(.leading)
      Spacer(minLength: 0)
      if goes { Chevron(open: false) }
    }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).contentShape(Rectangle())
  }
}

/// a quiet line where rows would be
struct PaperNote: View {
  let words: String
  init(_ words: String) { self.words = words }
  var body: some View { Txt(words, .preview, T.text2).whole().padding(16).frame(maxWidth: .infinity, alignment: .leading) }
}

/// the ground of a field to type into
extension View {
  func fieldGround() -> some View { padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading) }
}

/// the one button of a form, at its foot where the thumb is; what went wrong stands over it
struct FormFoot: View {
  let words: String, can: Bool
  var busy = false
  var problem: String?
  let run: () -> Void
  var body: some View {
    VStack(spacing: 8) {
      if let problem { HStack(alignment: .top, spacing: 8) { Image(systemName: "exclamationmark.triangle").font(.system(size: 15)); Txt(problem, .preview, T.danger).whole() }.foregroundStyle(T.danger).padding(14).frame(maxWidth: .infinity, alignment: .leading).paperCard(T.small, ring: T.danger.opacity(0.4)) }
      // (at work it stays filled, with the arc in it; a second tap does nothing)
      Button { if !busy { run() } } label: { HStack(spacing: 8) { if busy { SpinArc(T.onInk, width: 2).frame(width: 18, height: 18) }; Text(words) } }.buttonStyle(Pill(kind: .ink, wide: true)).disabled(!can)
        // off it is a thin grey, and what runs under it must not shine through
        .background(T.side, in: .capsule)
    }
  }
}
