import OracleCore
import OracleKit
import SwiftUI

/// a symbol that grows with the reader's text; what it means is said by the words next to it
struct Icon: View {
  let name: String, size: CGFloat, color: Color, weight: Font.Weight
  @Environment(\.dynamicTypeSize) private var reader
  init(_ name: String, _ size: CGFloat, _ color: Color, _ weight: Font.Weight = .medium) { self.name = name; self.size = size; self.color = color; self.weight = weight }
  var body: some View { Image(systemName: name).font(.system(size: Role.scaled(size, reader), weight: weight)).foregroundStyle(color).accessibilityHidden(true) }
}

/// 0:42, counting, in a role of ours
struct Clock: View {
  let since: Date, role: Role, color: Color
  @Environment(\.dynamicTypeSize) private var reader
  init(_ since: Date, _ role: Role, _ color: Color) { self.since = since; self.role = role; self.color = color }
  var body: some View { RunningClock(since: since).font(role.scaled(reader).font).foregroundStyle(color).fixedSize() }
}

/// the button with words: a capsule. 48 in cards, 36 in rows, where 44 points answer to a finger all the same
struct SoftButton: ButtonStyle {
  /// primary: the one filled button of a card. soft: the others. danger: sends a denial. plain: words only
  enum Kind { case primary, soft, danger, plain }
  var kind = Kind.soft
  var height: CGFloat = 48
  /// as wide as it may be
  var fills = false
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, height: height, fills: fills) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, height: CGFloat, fills: Bool
    @Environment(\.isEnabled) private var on
    @Environment(\.dynamicTypeSize) private var reader
    var body: some View {
      let (ground, ink): (Color, Color) = switch kind {
      // asleep it is grey, not pale: its words often say what is still missing
      case .primary where !on, .danger where !on: (T.selected, T.text3)
      case .primary: (T.primary, T.onPrimary)
      case .danger: (Color(light: "#B41C38", dark: "#B41C38"), .white)
      // ink, not a fixed grey: it has to show on the page, on a card and on a selected row
      case .soft: (T.ink(on ? 0.09 : 0.05), on ? T.text : T.text3)
      case .plain: (.clear, on ? T.text2 : T.text3)
      }
      let small = height < 44, r = (small ? Role.about.weight(.semibold) : .button).scaled(reader)
      let shape = RoundedRectangle(cornerRadius: min(height, r.line + 22) / 2, style: .continuous)
      label.font(r.font).multilineTextAlignment(.center).foregroundStyle(ink)
        .padding(.horizontal, small ? 14 : 18).padding(.vertical, small ? 6 : 10).frame(maxWidth: fills ? .infinity : nil, minHeight: height).background(ground, in: shape)
        .contentShape(.hoverEffect, .capsule).hoverEffect(.highlight)
        // what scrolls under a sleeping one does not shine through
        .opacity(pressed ? 0.7 : 1).background(on || kind == .plain ? .clear : T.page, in: shape).frame(minHeight: 44).contentShape(Rectangle())
    }
  }
}

/// two buttons side by side, each half the width; one under the other where the words of one do not fit its half
struct Pair: Layout {
  private let gap: CGFloat = 10
  private func plan(_ width: CGFloat, _ v: Subviews) -> (each: CGFloat, isRow: Bool) {
    let half = (width - gap * CGFloat(v.count - 1)) / CGFloat(max(1, v.count)), isRow = v.allSatisfy { $0.sizeThatFits(.unspecified).width <= half + 1 }
    return (isRow ? half : width, isRow)
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews v: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width, p = plan(width, v)
    let heights = v.map { $0.sizeThatFits(ProposedViewSize(width: p.each, height: nil)).height }
    return CGSize(width: width, height: p.isRow ? heights.max() ?? 0 : heights.reduce(-gap) { $0 + $1 + gap })
  }
  func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews v: Subviews, cache: inout ()) {
    let p = plan(r.width, v), one = ProposedViewSize(width: p.each, height: nil)
    var at = r.origin
    for s in v { s.place(at: at, proposal: one); if p.isRow { at.x += p.each + gap } else { at.y += s.sizeThatFits(one).height + gap } }
  }
}

/// buttons as wide as their words, side by side; one under the other where they do not all fit
struct ButtonRow<Content: View>: View {
  @ViewBuilder let content: Content
  var body: some View { ViewThatFits(in: .horizontal) { HStack(spacing: 8) { content }; VStack(alignment: .leading, spacing: 0) { content } } }
}

/// a symbol in a round 44 pt place; its words are what a screen reader says
struct IconButton: View {
  let symbol: String, words: String
  var size: CGFloat = 17
  var color = T.text2
  var action: () -> Void
  @Environment(\.isEnabled) private var on
  init(_ symbol: String, _ words: String, size: CGFloat = 17, color: Color = T.text2, action: @escaping () -> Void) { self.symbol = symbol; self.words = words; self.size = size; self.color = color; self.action = action }
  var body: some View {
    Button(action: action) { Icon(symbol, size, color).touchable().contentShape(.hoverEffect, .circle).hoverEffect(.highlight) }.buttonStyle(.plain).opacity(on ? 1 : 0.35).accessibilityLabel(words)
  }
}

/// rows and tiles answer to the finger with a ground, never by moving
struct PressStyle: ButtonStyle {
  var radius = R.row
  var ground = Color.clear
  func makeBody(configuration c: Configuration) -> some View {
    c.label.background(c.isPressed ? T.ink(0.07) : ground, in: .rect(cornerRadius: radius, style: .continuous)).contentShape(.rect(cornerRadius: radius)).contentShape(.hoverEffect, .rect(cornerRadius: radius)).hoverEffect(.highlight)
  }
}

struct Chevron: View {
  var open: Bool
  var body: some View { Icon("chevron.right", 12, T.text3, .semibold).rotationEffect(.degrees(open ? 90 : 0)).moves(.snappy(duration: 0.2), open) }
}

/// how many: orange for what waits, blue for what is new
struct CountChip: View {
  let count: Int
  var needs = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    Text(count > 99 ? "99+" : "\(count)").font(.system(size: min(18, Role.scaled(12, reader)), weight: .bold)).monospacedDigit().contentTransition(.numericText()).foregroundStyle(needs ? .black : .white)
      .padding(.horizontal, 6).frame(minWidth: 21, minHeight: 21).background(needs ? T.needs : T.count, in: .capsule).fixedSize()
  }
}

/// a symbol on a soft tint of its colour: what kind of card this is
struct Sign: View {
  let symbol: String, tint: Color, ink: Color
  var size: CGFloat = 40
  var body: some View { Image(systemName: symbol).font(.system(size: size * 0.45, weight: .semibold)).foregroundStyle(ink).frame(width: size, height: size).background(tint.opacity(0.16), in: .rect(cornerRadius: size * Face.soft, style: .continuous)).accessibilityHidden(true) }
}

/// a picture and the words that belong to it. With very large letters it stands over them, and they get the whole width
struct Pictured<Picture: View, Words: View>: View {
  @ViewBuilder let picture: Picture
  @ViewBuilder let words: Words
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let all = reader.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    all { picture; words }
  }
}

/// at most so many lines; with very large letters two more, so that words wrap instead of being cut
private struct Lines: ViewModifier {
  let most: Int
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.lineLimit(reader.isAccessibilitySize ? most + 2 : most) }
}

/// A name in a list. With very large letters it may take more lines; one word that is wider than its column gets smaller there,
/// before its last letter falls onto the next line
struct Name: View {
  let words: String, role: Role
  @Environment(\.dynamicTypeSize) private var reader
  init(_ words: String, _ role: Role = .name) { self.words = words; self.role = role }
  var body: some View {
    if reader.isAccessibilitySize, !words.contains(" ") { ViewThatFits(in: .horizontal) { line(1); line(0.85); line(0.72); Txt(words, role, T.text).lines(1) } } else { Txt(words, role, T.text).lines(1) }
  }
  private func line(_ k: CGFloat) -> some View { Txt(words, Role(role.size * k, role.weight, line: role.line * k, thai: role.thai * k), T.text).lineLimit(1) }
}

extension View {
  func lines(_ most: Int) -> some View { modifier(Lines(most: most)) }
  /// a row that goes on to the side ends softly at its own edges. By itself it runs on below the clock and the tabs of an iPhone Duo
  func softEnds(_ width: CGFloat) -> some View {
    mask {
      HStack(spacing: 0) {
        LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: width)
        Rectangle()
        LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: width)
      }
    }
  }
  /// a card, with the same thin line on all sides
  func card(_ radius: CGFloat = R.card, line: Color = T.strongLine, width: CGFloat = 1) -> some View {
    background(T.raised, in: .rect(cornerRadius: radius, style: .continuous)).overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(line, lineWidth: width))
  }
}

/// the ground of a text field, with a ring while the cursor is in it: raised on a page, like the one in a chat, and sunk on a card
struct FieldBox: ViewModifier {
  var isOnCard = false
  @FocusState private var on: Bool
  func body(content: Content) -> some View {
    content.focused($on).padding(.horizontal, 14).padding(.vertical, 11).frame(minHeight: 48).background(isOnCard ? T.page : T.raised, in: .rect(cornerRadius: R.row, style: .continuous)).overlay(RoundedRectangle(cornerRadius: R.row, style: .continuous).strokeBorder(on ? T.focusLine : T.strongLine)).contentShape(Rectangle()).onTapGesture { on = true }
  }
}
/// a text field that grows with its words
struct GrowField: View {
  let hint: String
  @Binding var text: String
  var lines = 1...5, isOnCard = false
  @Environment(\.dynamicTypeSize) private var reader
  init(_ hint: String, text: Binding<String>, lines: ClosedRange<Int> = 1...5, isOnCard: Bool = false) { self.hint = hint; _text = text; self.lines = lines; self.isOnCard = isOnCard }
  var body: some View {
    TextField("", text: $text, prompt: Text(hint).foregroundStyle(T.text3), axis: .vertical).lineLimit(reader.isAccessibilitySize ? lines.lowerBound + 2...lines.upperBound + 2 : lines).font(Role.body.scaled(reader).font).foregroundStyle(T.text).accessibilityLabel(hint).modifier(FieldBox(isOnCard: isOnCard))
  }
}

extension View {
  /// What stands over a page's content stands on the page itself, and the content runs out softly under it: a title stays
  /// readable whatever passes below. The system's own pane is lighter than the page, and on an iPad it ends under the clock, as a band
  func onPage(_ edge: VerticalEdge) -> some View {
    let top = edge == .top, soft: CGFloat = 14
    return frame(maxWidth: .infinity).background {
      VStack(spacing: 0) {
        if !top { LinearGradient(colors: [T.page.opacity(0), T.page], startPoint: .top, endPoint: .bottom).frame(height: soft) }
        T.page
        if top { LinearGradient(colors: [T.page, T.page.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: soft) }
      }.padding(top ? .bottom : .top, -soft).ignoresSafeArea(edges: [top ? .top : .bottom, .horizontal]).allowsHitTesting(false)
    }
  }
}
