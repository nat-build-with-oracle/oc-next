import OracleCore
import OracleKit
import SwiftUI

extension OracleStore {
  /// no line to the computer: what needs one is grey, so that nothing only seems to work
  var isOff: Bool { if case .offline = connection { return true }; return false }
}
extension Nav {
  /// the text field of the chat beside the list says already that the line is broken
  var saysTrouble: Bool { isSplit && chat != nil && find == nil }
}

/// no line to the computer: what it is, and the one thing that helps
struct TroubleCard: View {
  let trouble: LineTrouble
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let sign = Image(systemName: trouble.symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(T.needs).frame(width: 40, height: 40).background(T.needs.opacity(0.14), in: .circle).accessibilityHidden(true)
    let words = Txt(trouble.words, .preview, T.text).whole(), button = Button(trouble.button, action: trouble.run).buttonStyle(Pill())
    Group {
      if reader.isAccessibilitySize { VStack(alignment: .leading, spacing: 12) { sign; words; button }.frame(maxWidth: .infinity, alignment: .leading) }
      else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 12) { sign; words.frame(idealWidth: 160, maxWidth: .infinity, alignment: .leading); button.fixedSize() }
          // in a list beside a chat the words would stand in five short lines
          HStack(alignment: .top, spacing: 12) { sign; VStack(alignment: .leading, spacing: 10) { words; button }.frame(maxWidth: .infinity, alignment: .leading) }
        }
      }
    }.padding(12).paperCard(ring: T.needs.opacity(0.35)).accessibilityElement(children: .contain)
  }
}

/// nothing here: a sign, one line, and at most one thing to do
struct Nothing<Side: View>: View {
  let symbol: String, title: String, why: String, side: Side
  init(_ symbol: String, _ title: String, _ why: String, @ViewBuilder side: () -> Side = { EmptyView() }) { self.symbol = symbol; self.title = title; self.why = why; self.side = side() }
  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: symbol).font(.system(size: 28, weight: .regular)).foregroundStyle(T.text2).frame(width: 72, height: 72).background(T.ink(0.06), in: .circle).padding(.bottom, 8).accessibilityHidden(true)
      Txt(title, .heading, T.text).whole().accessibilityAddTraits(.isHeader)
      Txt(why, .body, T.text2).whole()
      side.padding(.top, 14)
    }.multilineTextAlignment(.center).frame(maxWidth: 380).padding(28).frame(maxWidth: .infinity)
  }
}
