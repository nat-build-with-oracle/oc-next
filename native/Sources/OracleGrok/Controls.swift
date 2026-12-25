import OracleCore
import OracleKit
import SwiftUI

/// the one button with words: a capsule. 30 high, 24 in rows.
struct Capsuled: ButtonStyle {
  /// needs: the solid orange "Allow". accent: the main button of a dialog. bordered, plain: the others. danger: words in red
  enum Kind { case needs, accent, bordered, plain, danger }
  var kind = Kind.bordered
  var height: CGFloat = 30
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, height: height) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, height: CGFloat
    @State private var over = false
    @Environment(\.isEnabled) private var on
    var body: some View {
      // a filled button that cannot be pressed yet is grey and still readable, not a pale ghost of its colour
      let filled = kind == .needs || kind == .accent
      let (ground, ink): (Color, Color) = switch kind {
      case _ where filled && !on: (T.ink(0.1), T.text2)
      case .needs: (T.needs, T.onNeeds)
      case .accent: (T.accent, T.onAccent)
      case .bordered, .plain: (.clear, T.text)
      case .danger: (.clear, T.danger)
      }
      label.font(.system(size: height >= 30 ? 13 : 12, weight: .medium)).lineLimit(1).fixedSize().foregroundStyle(ink)
        .padding(.horizontal, height >= 30 ? 14 : 10).frame(height: height).background(ground, in: .capsule).overlay(Capsule().fill(T.ink(over && on ? 0.09 : 0)))
        .overlay { if kind == .bordered || kind == .danger { Capsule().strokeBorder(T.strongLine, lineWidth: 1) } }
        .opacity(on ? (pressed ? 0.75 : 1) : filled ? 1 : 0.5).contentShape(Capsule()).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.1), value: over)
    }
  }
}

/// a symbol in a 32 pt hit area; its words are the tooltip and what a screen reader says
struct IconButton: View {
  let symbol: String, words: String
  var size: CGFloat = 32
  var on = false
  var action: () -> Void
  @State private var over = false
  @Environment(\.isEnabled) private var enabled
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: size >= 32 ? 16 : 13)).foregroundStyle(on || over ? T.text : T.text2).frame(width: size, height: size)
        .background(RoundedRectangle(cornerRadius: size >= 32 ? 10 : 7, style: .continuous).fill(on ? T.selected : over && enabled ? T.hover : .clear)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().opacity(enabled ? 1 : 0.4).onHover { over = $0 }.animation(.easeOut(duration: 0.1), value: over).help(words).accessibilityLabel(words)
  }
}

struct Chevron: View {
  var open: Bool
  var body: some View { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2).rotationEffect(.degrees(open ? 90 : 0)).moves(.easeInOut(duration: 0.18), open) }
}

/// how many came since you read it
struct Badge: View {
  let count: Int
  var body: some View { Text(count > 99 ? "99+" : "\(count)").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(T.onBadge).padding(.horizontal, 6).frame(minWidth: 18, minHeight: 18).background(T.badge, in: .capsule).fixedSize() }
}

extension View {
  /// a card: raised, with the same line on all sides. Orange line = it waits for you
  func raisedCard(_ radius: CGFloat = 16, line: Color = T.line) -> some View { background(T.raised, in: .rect(cornerRadius: radius, style: .continuous)).overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(line, lineWidth: 1)) }
  func floating() -> some View { shadow(color: Color(light: RGB.black, dark: RGB.black, lightAlpha: 0.16, darkAlpha: 0.3), radius: 12, y: 5) }
}
