import OracleCore
import OracleKit
import SwiftUI

/// The narrow column left of the list, where the window is wide: the teams on top, and at its foot what a phone has as tabs. Those
/// grow no further than the words of the system's own bars; held, they are shown large.
struct Rail: View {
  let nav: Nav
  var body: some View {
    let s = nav.store
    VStack(spacing: 0) {
      ScrollView { VStack(spacing: 6) { TeamTiles(nav: nav, side: 48) }.padding(.vertical, 6) }.scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
      Rectangle().fill(T.strongLine).frame(width: 32, height: 1).padding(.vertical, 8)
      place(L("รอคุณ", "Waiting"), "hand.raised.fill", count: s.needsYou.count, needs: true, on: nav.panel == .needs) { nav.toggle(.needs) }.mark(.needs)
      place(L("งาน", "Tasks"), "checklist", count: s.jobs.filter { $0.state == .doing }.count, on: nav.page == .tasks) { TaskPlace.shared.show(nil, nav) }.mark(.tasks)
      place(L("ตั้งค่า", "Settings"), "gearshape.fill", on: nav.page == .settings) { nav.page = .settings }.mark(.settings)
    }.frame(width: 76).padding(.bottom, 8)
  }
  private func place(_ words: String, _ symbol: String, count: Int = 0, needs: Bool = false, on: Bool, _ run: @escaping () -> Void) -> some View {
    Button(action: run) {
      VStack(spacing: 2) {
        Icon(symbol, 20, on ? T.text : T.text3).frame(minWidth: 40, minHeight: 28).overlay(alignment: .topTrailing) { if count > 0 { CountChip(count: count, needs: needs).offset(x: 6, y: -6) } }
        Txt(words, .tile, on ? T.text : T.text3).lineLimit(1).minimumScaleFactor(0.8)
      }.padding(.horizontal, 4).frame(width: 68).frame(minHeight: 60)
    }.buttonStyle(PressStyle(ground: on ? T.selected : .clear)).dynamicTypeSize(...DynamicTypeSize.xxLarge).accessibilityShowsLargeContentViewer { Label(words, systemImage: symbol) }.accessibilityElement(children: .ignore).accessibilityLabel(count > 0 ? "\(words), \(count)" : words).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
  }
}
