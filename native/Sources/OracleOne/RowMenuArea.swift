import OracleKit
import SwiftUI

extension View {
  /// makes this whole shape open a menu. The menu lies over it as one flat area: put into a Menu's own label, words and
  /// symbols become parts of their own, and a click on the words opens nothing.
  func opensMenu<Items: View>(_ words: String, _ tip: String? = nil, @ViewBuilder _ items: @escaping () -> Items) -> some View {
    accessibilityHidden(true).overlay {
      Menu { items() } label: { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle()) }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).hand().help(tip ?? words).accessibilityLabel(words)
    }
  }
}
