import OracleKit
import SwiftUI

/// Everything on the page is made up: this says so for as long as it is, beside the settings, and leads to one's own Mac
struct DemoMark: View {
  /// a phone has no room for both
  var isShort = false
  var body: some View {
    Button { Boot.shared.leave() } label: {
      HStack(spacing: 7) {
        Image(systemName: "theatermasks").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2)
        Txt(L("ข้อมูลตัวอย่าง", "Made-up data"), .small, T.text2).lineLimit(1)
        if isShort { Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(T.accentText) } else { Txt(L("ต่อกับคอมของคุณ", "Connect your computer"), .small.weight(.semibold), T.accentText).lineLimit(1) }
      }.padding(.horizontal, 13).frame(height: 34).background(T.ink(0.07), in: .capsule).contentShape(Rectangle().inset(by: -5))
    }.buttonStyle(.plain).accessibilityLabel(L("ข้อมูลตัวอย่าง กดเพื่อต่อกับคอมของคุณ", "Made-up data. Press to connect your computer"))
  }
}
