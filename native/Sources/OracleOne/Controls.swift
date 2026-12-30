import OracleCore
import OracleKit
import SwiftUI

/// the one button with words: a capsule. 44 high at the foot of a card, 36 in the chat, 28 in panels, 24 in rows.
struct Pill: ButtonStyle {
  enum Kind { case tint(Tint), primary, quiet, danger, floating }
  var kind = Kind.quiet
  var height: CGFloat = 36
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, height: height) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, height: CGFloat
    @State private var over = false
    @Environment(\.isEnabled) private var on
    var body: some View {
      let (ground, ink): (Color, Color) = switch kind {
      case .tint(let t): (t.fill, t.onFill)
      case .primary: (T.primary, T.onPrimary)
      case .quiet: (T.ink(0.07), T.text)
      case .danger: (T.ink(0.07), T.danger)
      case .floating: (T.sheet, T.text)
      }
      label.font(.system(size: height >= 44 ? 15 : height >= 36 ? 14 : height >= 28 ? 13 : 12, weight: .medium)).lineLimit(1).fixedSize()
        .foregroundStyle(ink).padding(.horizontal, height >= 44 ? 22 : height >= 36 ? 16 : height >= 28 ? 12 : 9).frame(height: height)
        .background(ground, in: .capsule).overlay(Capsule().fill(T.ink(over && on ? 0.06 : 0)))
        .overlay { if case .floating = kind { Capsule().strokeBorder(T.ink(0.1), lineWidth: 0.5) } }
        .scaleEffect(pressed ? 0.98 : 1).opacity(on ? 1 : 0.45).contentShape(Capsule()).hand()
        .onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over)
    }
  }
}

/// a round button with a symbol; its words are the tooltip and what a screen reader says
struct RoundButton: View {
  let symbol: String, words: String
  var size: CGFloat = 36
  /// floats over the chat: with a ground and a ring
  var floating = false
  var on = false
  var action: () -> Void
  @State private var over = false
  @Environment(\.isEnabled) private var enabled
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: size >= 36 ? 15 : 13, weight: .medium)).foregroundStyle(on ? T.text : T.text2).frame(width: size, height: size)
        .background(Circle().fill(floating ? T.sheet : .clear)).overlay(Circle().fill(T.ink(over && enabled ? 0.07 : on ? 0.08 : 0)))
        .overlay { if floating { Circle().strokeBorder(T.ink(0.1), lineWidth: 0.5) } }.contentShape(Circle())
    }.buttonStyle(.plain).hand().opacity(enabled ? 1 : 0.4).onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over).help(words).accessibilityLabel(words)
  }
}

/// a key one can press: ⌘K
struct Keycap: View {
  let keys: String
  init(_ keys: String) { self.keys = keys }
  var body: some View { Text(keys).font(.system(size: 11)).foregroundStyle(T.text2).padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).background(T.ink(0.06), in: .rect(cornerRadius: 5)) }
}

struct Chevron: View {
  var open: Bool
  var body: some View { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text3).rotationEffect(.degrees(open ? 90 : 0)).moves(.easeOut(duration: 0.18), open) }
}

extension View {
  /// a card that asks or floats: sheet with a hair line, never a line on one side only
  func sheetCard(_ radius: CGFloat = 18) -> some View { background(T.sheet, in: .rect(cornerRadius: radius, style: .continuous)).overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5)) }
}

/// a surface that can be clicked but is no button to the eye: it does not change while it is pressed
struct StillPress: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label } }

/// a number on a round ground, readable in both appearances
struct CountBadge: View {
  let n: Int, ground: Color, ink: Color
  init(_ n: Int, ground: Color = T.accentText, ink: Color = T.onPrimary) { self.n = n; self.ground = ground; self.ink = ink }
  var body: some View { Text(n > 99 ? "99+" : "\(n)").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(ink).padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).background(ground, in: .capsule).fixedSize() }
}
