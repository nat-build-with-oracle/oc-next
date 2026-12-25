import OracleCore
import OracleKit
import SwiftUI

// Pieces the side panels, the pages and the menu bar share.

/// a panel's first row: its name and the way out. Its empty part moves the window.
struct DetailsHead: View {
  let title: String
  var count = 0
  let keys: String, close: () -> Void
  var body: some View {
    HStack(spacing: 8) {
      Txt(title, .section, T.text).lineLimit(1)
      if count > 0 { CountBadge(count, ground: T.needs) }
      Spacer(minLength: 0)
      RoundButton(symbol: "xmark", words: L("ปิด Esc หรือ \(keys)", "Close Esc or \(keys)"), size: 28, action: close)
    }.padding(.leading, 16).padding(.trailing, 12).frame(height: 52).dragsWindow()
  }
}

/// the words over a group of rows, with room for one button
struct DetailsLabel<Side: View>: View {
  let title: String, side: Side
  init(_ title: String, @ViewBuilder side: () -> Side = { EmptyView() }) { self.title = title; self.side = side() }
  var body: some View { HStack(spacing: 6) { Txt(title, .body, T.text2).accessibilityAddTraits(.isHeader); Spacer(minLength: 0); side }.padding(.leading, 12).padding(.trailing, 4).frame(minHeight: 28) }
}

/// rows that belong together, in one rounded box. Every second one is a little darker, so no lines are needed.
struct DetailsRows<Item, Row: View>: View {
  let items: [Item], ground: Color, row: (Int, Item) -> Row
  init(_ items: [Item], ground: Color = T.sheet, @ViewBuilder row: @escaping (Int, Item) -> Row) { self.items = items; self.ground = ground; self.row = row }
  var body: some View {
    VStack(spacing: 0) { ForEach(Array(items.enumerated()), id: \.offset) { i, it in row(i, it).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(i % 2 == 1 ? 0.03 : 0)) } }
      .background(ground).clipShape(.rect(cornerRadius: 12, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.ink(0.08), lineWidth: 0.5).allowsHitTesting(false))
  }
}

/// a row one can press: a light fill under the pointer
struct DetailsPress: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool
    @State private var over = false
    var body: some View { label.contentShape(Rectangle()).background(T.ink(pressed ? 0.09 : over ? 0.06 : 0)).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over) }
  }
}

/// a button inside a row or under a list: words that look like something to press
struct DetailsMore: View {
  let words: String, action: () -> Void
  init(_ words: String, action: @escaping () -> Void) { self.words = words; self.action = action }
  var body: some View { Button(words, action: action).buttonStyle(Pill(kind: .quiet, height: 24)) }
}

/// nothing here: one line, and at most one thing to do
struct DetailsEmpty<Side: View>: View {
  let symbol: String, title: String, why: String, side: Side
  init(_ symbol: String, _ title: String, _ why: String, @ViewBuilder side: () -> Side = { EmptyView() }) { self.symbol = symbol; self.title = title; self.why = why; self.side = side() }
  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: symbol).font(.system(size: 22, weight: .regular)).foregroundStyle(T.text3).frame(width: 52, height: 52).background(T.ink(0.05), in: .circle).padding(.bottom, 4).accessibilityHidden(true)
      Txt(title, Role(15, .semibold, line: 21, thai: 24), T.text)
      Txt(why, .body, T.text2).fixedSize(horizontal: false, vertical: true)
      side.padding(.top, 10)
    }.multilineTextAlignment(.center).frame(maxWidth: 320).padding(24)
  }
}
