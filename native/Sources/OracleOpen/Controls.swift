import OracleCore
import OracleKit
import SwiftUI

/// the one button with words: a capsule. 32 high, 24 or 20 in rows.
struct SoftButton: ButtonStyle {
  /// primary: the one filled button of a card. soft: the others. danger: sends a denial
  enum Kind { case primary, soft, danger, plain }
  var kind = Kind.soft
  var height: CGFloat = 32
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, height: height) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, height: CGFloat
    @State private var over = false
    @Environment(\.isEnabled) private var on
    var body: some View {
      let (ground, ink): (Color, Color) = switch kind {
      case .primary: (T.primary, T.onPrimary)
      // ink, not a fixed grey: it has to show on the page, on a white card and on a selected row
      case .soft: (T.ink(0.1), T.text)
      case .danger: (Color(light: "#B41C38", dark: "#B41C38"), .white)
      case .plain: (.clear, T.text2)
      }
      label.font(.system(size: height >= 28 ? 13 : 12, weight: .medium)).lineLimit(1).fixedSize().foregroundStyle(ink)
        .padding(.horizontal, height >= 28 ? 16 : 9).frame(height: height).background(ground, in: .capsule).overlay(Capsule().fill(T.ink(over && on ? 0.08 : 0)))
        .scaleEffect(pressed ? 0.96 : 1).animation(.easeOut(duration: 0.12), value: pressed).opacity(on ? 1 : 0.4).contentShape(Capsule()).hand().onHover { over = $0 }
    }
  }
}

/// a symbol in a round 28 pt hit area; its words are the tooltip and what a screen reader says
struct IconButton: View {
  let symbol: String, words: String
  var size: CGFloat = 28
  var on = false
  var action: () -> Void
  @State private var over = false
  @Environment(\.isEnabled) private var enabled
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: size >= 28 ? 14 : 12)).foregroundStyle(on || over ? T.text : T.text3).frame(width: size, height: size)
        .background(Circle().fill(on ? T.selected : over && enabled ? T.hover : .clear)).contentShape(Circle())
    }.buttonStyle(.plain).hand().opacity(enabled ? 1 : 0.4).onHover { over = $0 }.help(words).accessibilityLabel(words)
  }
}

/// on or off, in our own green. The system's switch turns grey while the window is behind another one, and then nobody
/// can tell which of them are on
struct GreenSwitch: ToggleStyle {
  func makeBody(configuration c: Configuration) -> some View {
    Button { c.isOn.toggle() } label: {
      Capsule().fill(c.isOn ? T.success : T.ink(0.22)).frame(width: 34, height: 20)
        .overlay(alignment: c.isOn ? .trailing : .leading) { Circle().fill(.white).shadow(color: .black.opacity(0.18), radius: 1, y: 0.5).padding(2) }
        .moves(.easeOut(duration: 0.12), c.isOn).frame(minHeight: 28).contentShape(Rectangle())
    }.buttonStyle(.plain).hand()
  }
}

struct Chevron: View {
  var open: Bool
  var body: some View { Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3).rotationEffect(.degrees(open ? 90 : 0)).moves(.timingCurve(0.23, 1, 0.32, 1, duration: 0.16), open) }
}

/// how many, on blue: a section's unread chats; orange: requests that wait
struct CountChip: View {
  let count: Int
  var needs = false
  var body: some View { Text(count > 99 ? "99+" : "\(count)").font(.system(size: 11, weight: .bold)).monospacedDigit().foregroundStyle(needs ? .black : .white).padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).background(needs ? T.needs : T.count, in: .capsule).fixedSize() }
}

extension View {
  /// a card, with the same line on all sides
  func raisedCard(_ radius: CGFloat = 14) -> some View { background(T.raised, in: .rect(cornerRadius: radius, style: .continuous)).overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1)) }
}
