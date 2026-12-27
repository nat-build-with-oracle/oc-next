import OracleCore
import OracleKit
import SwiftUI

extension View {
  /// a dialog over the window. The shadow belongs to its ground alone: on the whole it would fall on the fields inside, too.
  func sheetFloats() -> some View {
    let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
    return background { shape.fill(T.sheet).shadow(color: .black.opacity(0.18), radius: 24, y: 10) }.overlay(shape.strokeBorder(T.ink(0.14), lineWidth: 0.5).allowsHitTesting(false))
  }
}

/// the ground of a text field. Its words come from KeyField.
struct SheetField<Content: View>: View {
  var height: CGFloat = 36
  /// the content brings its own margins
  var plain = false
  @ViewBuilder let content: Content
  var body: some View {
    content.padding(.horizontal, plain ? 0 : 12).frame(minHeight: height).frame(maxWidth: .infinity).fieldRim()
      .background(T.page, in: .rect(cornerRadius: 8, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.ink(0.22), lineWidth: 1))
  }
}
