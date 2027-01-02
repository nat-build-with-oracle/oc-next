import OracleKit
import SwiftUI

// The way home: the icon of the app, first in the line of the pins, or beside the search where nobody is pinned (Front.swift, Overview.swift), on every page. A press brings the first page, from its top, with those at work unfolded.

extension Desk {
  /// Whatever lies over the page goes. Cards beside it stay; where they have taken the whole window they become faces at the sides
  func goesHome() {
    opener?.leave()
    menu.close()
    (seek, asksSleep, slate.near, pad.hasIdea, pile, aside) = (nil, nil, nil, false, nil, nil)
    if ground(width).isFull { if let w = filled { fills(w) }; if ground(width).isFull { horn = nil; for w in opened { fold(w) } } }
    if !isFirst { if level == chosen { back() } else { show(chosen) } }
    comesHome()
    homes += 1
  }
}

struct HomeButton: View {
  let desk: Desk, size: CGFloat
  @State private var over = false
  var body: some View {
    let signs = Signs.shared, words = L("หน้าแรก", "Home"), shape = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
    Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.goesHome() } } label: {
      Group {
        if let p = signs.picture(signs.now) {
          #if os(macOS)
          // (that picture has an edge round it, as in the Dock)
          p.resizable().interpolation(.high).scaleEffect(1.2)
          #else
          p.resizable().interpolation(.high).clipShape(shape).overlay(shape.strokeBorder(T.ink(0.14), lineWidth: 0.5))
          #endif
        } else { Image(systemName: "house.fill").font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(T.text).frame(width: size, height: size).background(T.ink(0.1), in: shape) }
      }.frame(width: size, height: size).scaleEffect(over ? 1.08 : 1).animation(.easeOut(duration: 0.12), value: over).contentShape(Rectangle().inset(by: -5))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.keyboardShortcut("h", modifiers: [.command, .shift]).help(words + " ⇧⌘H").accessibilityLabel(words)
  }
}
