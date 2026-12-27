import OracleCore
import OracleKit
import SwiftUI

/// What one presses is a capsule. One of them in a card is filled, with the oracle's colour; the others are ink on paper.
/// One that is off loses its colour, never its words: they say what the page is for.
struct Pill: ButtonStyle {
  enum Kind { case tint(Tint), ink, quiet, danger, plain }
  var kind = Kind.quiet
  /// as wide as it may get: two of them share a card's width
  var wide = false
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, wide: wide) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, wide: Bool
    @Environment(\.isEnabled) private var on
    @Environment(\.dynamicTypeSize) private var reader
    var body: some View {
      let (ground, ink, off): (Color, Color, Color) = switch kind {
      case .tint(let t): (t.fill, t.onFill, T.ink(0.06))
      case .ink: (T.text, T.onInk, T.inkOff)
      case .quiet: (T.ink(0.07), T.text, T.ink(0.06))
      case .danger: (T.ink(0.07), T.danger, T.ink(0.06))
      case .plain: (.clear, T.text, .clear)
      }
      label.font(Role(16, .semibold, line: 21, thai: 25).scaled(reader).font).multilineTextAlignment(.center).foregroundStyle(on ? ink : T.text2)
        .padding(.horizontal, 18).padding(.vertical, 8).frame(maxWidth: wide ? .infinity : nil, minHeight: 44)
        .background { Capsule().fill(on ? ground : off); if pressed { Capsule().fill(T.ink(0.1)) } }
        .contentShape(Capsule()).contentShape(.hoverEffect, Capsule()).hoverEffect(.highlight)
    }
  }
}

/// a round button with a picture on it; its words are read out
struct RoundButton: View {
  let symbol: String, words: String
  /// the circle one sees; a finger always gets 44
  var size: CGFloat = 32
  var ground = T.ink(0.07)
  var ink = T.text
  let action: () -> Void
  init(_ symbol: String, _ words: String, size: CGFloat = 32, ground: Color = T.ink(0.07), ink: Color = T.text, action: @escaping () -> Void) { self.symbol = symbol; self.words = words; self.size = size; self.ground = ground; self.ink = ink; self.action = action }
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: size * 0.44, weight: .semibold)).foregroundStyle(ink).frame(width: size, height: size).background(ground, in: .circle).touchable()
    }.buttonStyle(Press(shape: Circle(), fades: false)).accessibilityLabel(words)
  }
}

/// a surface one can press that is no button to the eye: a row, a card's head, a face
struct Press<S: Shape>: ButtonStyle {
  let shape: S, ground: Color, fades: Bool
  @Environment(\.isEnabled) private var on
  /// fades: off, it turns pale. Not for what is no button at the moment (a member without a chat), nor for what has a dress of its own for it.
  init(shape: S, ground: Color = .clear, fades: Bool = true) { self.shape = shape; self.ground = ground; self.fades = fades }
  func makeBody(configuration c: Configuration) -> some View {
    c.label.opacity(on || !fades ? 1 : 0.4).background { shape.fill(ground); if c.isPressed { shape.fill(T.ink(0.08)) } }
      .contentShape(shape).contentShape(.hoverEffect, shape).hoverEffect(.highlight)
  }
}
extension ButtonStyle where Self == Press<RoundedRectangle> {
  static func row(_ radius: CGFloat = T.corner, on: Bool = false, fades: Bool = true) -> Self { Press(shape: RoundedRectangle(cornerRadius: radius, style: .continuous), ground: on ? T.raised : .clear, fades: fades) }
}

/// words to type, with a hint one can read
struct WordsField: View {
  let hint: String
  @Binding var text: String
  /// more than one: the field grows, and Return makes a new line
  var lines = 1...1
  var takesFocus = false
  @FocusState private var typing: Bool
  init(_ hint: String, text: Binding<String>, lines: ClosedRange<Int> = 1...1, takesFocus: Bool = false) { self.hint = hint; _text = text; self.lines = lines; self.takesFocus = takesFocus }
  var body: some View {
    TextField("", text: $text, prompt: Text(hint).foregroundStyle(T.text2), axis: lines.upperBound > 1 ? .vertical : .horizontal).lineLimit(lines).role(.body).foregroundStyle(T.text)
      .focused($typing).accessibilityLabel(hint).onAppear { if takesFocus { typing = true } }
  }
}

/// a number on a round ground
struct CountBadge: View {
  let n: Int
  var ground = T.accentText
  var ink = T.onInk
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let k = min(1.4, Role.factor(reader))
    Text(n > 99 ? "99+" : "\(n)").font(.system(size: 13 * k, weight: .semibold)).monospacedDigit().foregroundStyle(ink).padding(.horizontal, 6 * k).frame(minWidth: 22 * k, minHeight: 22 * k).background(ground, in: .capsule).fixedSize()
      .contentTransition(.numericText())
  }
}

/// open or closed
struct Chevron: View {
  let open: Bool
  var body: some View { Image(systemName: "chevron.right").sign(12, .semibold).foregroundStyle(T.text2).rotationEffect(.degrees(open ? 90 : 0)).moves(.easeOut(duration: 0.18), open).accessibilityHidden(true) }
}
/// a tap opens a menu to choose from
struct ChooseSign: View {
  var body: some View { Image(systemName: "chevron.up.chevron.down").sign(12, .semibold).foregroundStyle(T.text2).accessibilityHidden(true) }
}

extension View {
  /// a card on the paper
  func paperCard(_ radius: CGFloat = T.corner, ring: Color = T.ink(0.09)) -> some View {
    background(T.sheet, in: .rect(cornerRadius: radius, style: .continuous)).overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(ring, lineWidth: 0.5).allowsHitTesting(false) }
  }
  /// what floats over the messages and holds one's own words: glass with enough of the page in it that what runs behind never
  /// mixes with them, and an edge one still sees on white
  func fieldShape() -> some View {
    let shape = RoundedRectangle(cornerRadius: T.field, style: .continuous)
    return clipShape(shape).glassEffect(.regular.tint(T.page.opacity(0.72)), in: shape).overlay { shape.strokeBorder(T.ink(0.12), lineWidth: 0.5).allowsHitTesting(false) }
  }
  /// a picture sign beside words: it grows with them, up to half its size again
  func sign(_ size: CGFloat, _ weight: Font.Weight = .medium) -> some View { modifier(AsSign(size: size, weight: weight)) }
  /// words that may take as many lines as they need
  func whole() -> some View { fixedSize(horizontal: false, vertical: true) }
}

private struct AsSign: ViewModifier {
  let size: CGFloat, weight: Font.Weight
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.font(.system(size: size * min(1.5, Role.factor(reader)), weight: weight)) }
}

/// Side by side and all as wide while each has its words in one line; else, and with very large words, under each other.
struct SideBySide<Content: View>: View {
  var spacing: CGFloat = 8
  @ViewBuilder let content: Content
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View { Shares(spacing: spacing, stacked: reader.isAccessibilitySize) { content } }
}
/// (`ViewThatFits` adds up what each would like to have, but then every one gets the same share, and the longer one breaks)
private struct Shares: Layout {
  let spacing: CGFloat, stacked: Bool
  /// the width of one, and whether they stand under each other
  private func share(_ width: CGFloat?, _ views: Subviews) -> (CGFloat, Bool) {
    let n = CGFloat(views.count), most = views.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0, gaps = spacing * (n - 1)
    guard let width, width.isFinite else { return (most, stacked) }
    return stacked || most * n + gaps > width ? (width, true) : ((width - gaps) / n, false)
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard !subviews.isEmpty else { return .zero }
    let (w, under) = share(proposal.width, subviews), n = CGFloat(subviews.count), tall = subviews.map { $0.sizeThatFits(ProposedViewSize(width: w, height: nil)).height }
    return under ? CGSize(width: w, height: tall.reduce(0, +) + spacing * (n - 1)) : CGSize(width: w * n + spacing * (n - 1), height: tall.max() ?? 0)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let (w, under) = share(bounds.width, subviews)
    var at = bounds.origin
    for v in subviews {
      let h = under ? v.sizeThatFits(ProposedViewSize(width: w, height: nil)).height : bounds.height
      v.place(at: at, proposal: ProposedViewSize(width: w, height: h))
      if under { at.y += h + spacing } else { at.x += w + spacing }
    }
  }
}

/// a few choices side by side, one of them on; under each other with very large words
struct ChoiceRow<V: Hashable>: View {
  @Binding var picked: V
  let all: [(V, String)]
  var body: some View {
    SideBySide(spacing: 4) {
      ForEach(all, id: \.0) { v, words in
        let on = v == picked
        Button { withAnimation(.snappy(duration: 0.2)) { picked = v } } label: { Txt(words, .label.weight(on ? .semibold : .medium), on ? T.text : T.text2).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 40).background { if on { Capsule().fill(T.chosen).shadow(color: .black.opacity(0.12), radius: 2, y: 1) } } }
          .buttonStyle(Press(shape: Capsule())).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.padding(3).background(T.ink(0.06), in: .rect(cornerRadius: 23, style: .continuous))
  }
}
