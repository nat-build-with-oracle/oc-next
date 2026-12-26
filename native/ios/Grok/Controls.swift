import OracleCore
import OracleKit
import SwiftUI

/// a symbol that grows with the reader's text. What it means stands beside it or is the label of its button
struct Sign: View {
  let name: String, size: CGFloat, weight: Font.Weight, color: Color
  @Environment(\.dynamicTypeSize) private var reader
  init(_ name: String, _ size: CGFloat, _ color: Color = T.text2, weight: Font.Weight = .regular) { self.name = name; self.size = size; self.color = color; self.weight = weight }
  var body: some View { Image(systemName: name).font(.system(size: Role.scaled(size, reader), weight: weight)).foregroundStyle(color).accessibilityHidden(true) }
}

/// the place of a sign: it grows with the sign, so the words beside it stay in line and are never touched
private struct Slot: ViewModifier {
  let width: CGFloat, height: CGFloat?
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.frame(width: Role.scaled(width, reader), height: height.map { Role.scaled($0, reader) }) }
}
/// type for what is not a `Txt`: a running clock, a field
private struct Lettered: ViewModifier {
  let role: Role
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.font(role.scaled(reader).font) }
}
/// words that end after so many lines. Where they are very large they get two more: what is whole at the usual size is not cut off there
private struct Few: ViewModifier {
  let lines: Int?
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.lineLimit(lines.map { reader.isAccessibilitySize ? $0 + 2 : $0 }) }
}
extension View {
  func slot(_ width: CGFloat, _ height: CGFloat? = nil) -> some View { modifier(Slot(width: width, height: height)) }
  func lettered(_ role: Role) -> some View { modifier(Lettered(role: role)) }
  func few(_ lines: Int? = 1) -> some View { modifier(Few(lines: lines)) }
  /// a field of a form or a card: one ground, one roundness, and room between its lines for the marks of Thai letters
  func fieldGround() -> some View { lineSpacing(4).lettered(.row).foregroundStyle(T.text).padding(.horizontal, 18).padding(.vertical, 13).frame(minHeight: 50).background(T.field, in: .rect(cornerRadius: 22, style: .continuous)) }
}

/// the button with words: a capsule without a line. Large under a request and at the foot of a sheet, small in a row;
/// a finger gets 44 points in both
struct Capsuled: ButtonStyle {
  /// needs: "Allow". main: the one blue button of a place. quiet, danger: the others. bare: only words
  enum Kind { case needs, main, quiet, danger, bare }
  var kind = Kind.quiet
  var large = false
  /// as wide as there is room
  var wide = false
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, large: large, wide: wide) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, large: Bool, wide: Bool
    @Environment(\.isEnabled) private var on
    @Environment(\.dynamicTypeSize) private var reader
    var body: some View {
      let role = (large ? Role.button.weight(.semibold) : Role(15, .medium, line: 20, thai: 24)).scaled(reader)
      // a filled button that cannot be pressed yet is grey and still readable, not a pale ghost of its colour
      let filled = kind == .needs || kind == .main
      let (ground, ink): (Color, Color) = switch kind {
      case _ where filled && !on: (T.ink(0.08), T.text2)
      case .needs: (T.needsFill, T.onNeeds)
      case .main: (T.accent, T.onAccent)
      case .quiet: (T.ink(0.08), T.text)
      case .danger: (T.ink(0.08), T.danger)
      case .bare: (.clear, T.text2)
      }
      label.font(role.font).foregroundStyle(ink).multilineTextAlignment(.center)
        .padding(.horizontal, large ? 20 : 16).padding(.vertical, 6).frame(maxWidth: wide ? .infinity : nil, minHeight: large ? 50 : 36)
        .background(ground, in: .capsule).opacity(pressed ? 0.6 : on || filled ? 1 : 0.45)
        .padding(.vertical, large ? 0 : 4).contentShape(.interaction, Rectangle()).contentShape(.hoverEffect, .capsule).hoverEffect(.highlight)
    }
  }
}

/// a quiet symbol in a 44 point target; its words are what VoiceOver says and what a long press of a pointer shows
struct IconKey: View {
  let symbol: String, words: String
  var size: CGFloat = 17
  var color = T.text2
  let action: () -> Void
  init(_ symbol: String, _ words: String, size: CGFloat = 17, color: Color = T.text2, action: @escaping () -> Void) { self.symbol = symbol; self.words = words; self.size = size; self.color = color; self.action = action }
  var body: some View {
    Button(action: action) { Sign(symbol, size, color).touchable().contentShape(.hoverEffect, .rect(cornerRadius: 12)).hoverEffect(.highlight) }.buttonStyle(Dims()).accessibilityLabel(words).help(words)
  }
}

/// pressed, it dims: for things that already look like what they are
struct Dims: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle()).opacity(c.isPressed ? 0.45 : 1) } }

/// a line one can press, as wide as its place: the ground answers the finger
struct RowPress: ButtonStyle {
  var radius: CGFloat = 0
  func makeBody(configuration c: Configuration) -> some View {
    c.label.contentShape(Rectangle()).background(T.ink(c.isPressed ? 0.06 : 0), in: .rect(cornerRadius: radius, style: .continuous)).contentShape(.hoverEffect, .rect(cornerRadius: max(radius, 8))).hoverEffect(.highlight)
  }
}

struct Chevron: View {
  var open: Bool
  var body: some View { Sign("chevron.right", 11, T.text3, weight: .semibold).rotationEffect(.degrees(open ? 90 : 0)).moves(.easeInOut(duration: 0.18), open) }
}

/// how many came since you read it
struct Badge: View {
  let count: Int
  var body: some View {
    Txt(count > 99 ? "99+" : "\(count)", Role(12, .semibold, line: 16, thai: 16), T.onBadge).monospacedDigit().padding(.horizontal, 6).padding(.vertical, 2).frame(minWidth: 20).background(T.badge, in: .capsule).fixedSize()
  }
}

/// one point between two things that belong to different places
struct Hair: View { var body: some View { Rectangle().fill(T.line).frame(height: 1).accessibilityHidden(true) } }

/// the word over a part of a page or a list
struct SectionWord: View {
  let words: String, count: Int
  init(_ words: String, count: Int = 0) { self.words = words; self.count = count }
  var body: some View {
    HStack(spacing: 6) { Txt(words, .section, T.text3); if count > 0 { Txt("\(count)", .section.weight(.regular), T.text3).monospacedDigit() } }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
}

/// a layout that says where everything goes in a given width; its size follows from that
protocol Placed: Layout where Cache == Void { func places(_ width: CGFloat?, _ all: Subviews) -> [CGRect] }
extension Placed {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let all = places(proposal.width.flatMap { $0.isFinite ? $0 : nil }, subviews)
    return CGSize(width: all.map(\.maxX).max() ?? 0, height: all.map(\.maxY).max() ?? 0)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for (v, r) in zip(subviews, places(b.width, subviews)) { v.place(at: CGPoint(x: b.minX + r.midX, y: b.minY + r.midY), anchor: .center, proposal: ProposedViewSize(r.size)) }
  }
}

/// Buttons beside each other, and under each other where their words do not all fit on one line. Those that fill their place
/// are as wide as one another; one that needs more than its share takes it from the rest.
struct Keys: Placed {
  var spacing: CGFloat = 8
  var fills = false
  var alignment = HorizontalAlignment.leading
  func places(_ width: CGFloat?, _ all: Subviews) -> [CGRect] {
    let needs = all.map { $0.sizeThatFits(.unspecified).width }, gaps = spacing * CGFloat(max(0, all.count - 1)), sum = needs.reduce(0, +)
    let width = width ?? sum + gaps
    if sum + gaps <= width + 0.5 {
      var wide = needs, room = width - gaps, left = all.count
      if fills { for i in needs.indices.sorted(by: { needs[$0] > needs[$1] }) { wide[i] = max(needs[i], room / CGFloat(left)); room -= wide[i]; left -= 1 } }
      let high = zip(all, wide).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
      var x: CGFloat = 0
      return wide.map { w in defer { x += w + spacing }; return CGRect(x: x, y: 0, width: w, height: high) }
    }
    let wide = fills ? width : min(width, needs.max() ?? 0)
    var y: CGFloat = 0
    return zip(all, needs).map { v, need in
      let w = fills ? width : min(width, need), high = v.sizeThatFits(ProposedViewSize(width: w, height: nil)).height
      defer { y += high + spacing }
      return CGRect(x: alignment == .trailing ? wide - w : alignment == .center ? (wide - w) / 2 : 0, y: y, width: w, height: high)
    }
  }
}

/// Words with a sign before them, and what helps: beside them while that leaves them two lines, else under them. Four short
/// lines beside a button are hard to read.
struct Told<A: View>: View {
  let symbol: String, words: String, color: Color
  /// a small sign that closes it stays at the side
  var closes = false
  @ViewBuilder let action: A
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    Beside(indent: closes ? nil : Role.scaled(18, reader) + 10) {
      HStack(alignment: .firstTextBaseline, spacing: 10) { Sign(symbol, 14, color).slot(18); Txt(words, .preview, T.text).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
      action
    }
  }
  private struct Beside: Placed {
    /// where it stands under the words
    let indent: CGFloat?
    func places(_ width: CGFloat?, _ all: Subviews) -> [CGRect] {
      guard all.count == 2 else { return all.map { CGRect(origin: .zero, size: $0.sizeThatFits(ProposedViewSize(width: width, height: nil))) } }
      func high(_ w: CGFloat) -> CGFloat { all[0].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }
      let one = all[0].sizeThatFits(.unspecified), key = all[1].sizeThatFits(.unspecified), width = width ?? one.width + 12 + key.width
      let room = max(0, width - 12 - key.width), words = high(room)
      if let indent, words > one.height * 2.5 {
        let words = high(width), key = all[1].sizeThatFits(ProposedViewSize(width: width - indent, height: nil))
        return [CGRect(x: 0, y: 0, width: width, height: words), CGRect(x: indent, y: words + 4, width: key.width, height: key.height)]
      }
      let both = max(words, key.height)
      return [CGRect(x: 0, y: (both - words) / 2, width: room, height: words), CGRect(x: width - key.width, y: (both - key.height) / 2, width: key.width, height: key.height)]
    }
  }
}

/// words and what belongs to them side by side; under each other where the words are very large
struct Pair<C: View>: View {
  var spacing: CGFloat = 12
  @ViewBuilder var content: C
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View { (reader.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: max(8, spacing * 0.75))) : AnyLayout(HStackLayout(spacing: spacing))) { content } }
}

/// an empty place: what is not there, how it comes, and what helps
struct Blank<C: View>: View {
  let title: String, words: String, help: C
  init(_ title: String, _ words: String, @ViewBuilder help: () -> C = { EmptyView() }) { self.title = title; self.words = words; self.help = help() }
  var body: some View {
    VStack(spacing: 8) { Txt(title, .title, T.text).accessibilityAddTraits(.isHeader); if !words.isEmpty { Txt(words, .preview, T.text2) }; Group { help }.padding(.top, 12) }
      .multilineTextAlignment(.center).frame(maxWidth: 340).padding(T.edge)
  }
}

extension View {
  /// What stays at the lower edge while the rest scrolls: the text field, the one button of a form. The words fade into the
  /// page before they reach it. Flat, where the system would blur them: the last lines of an answer, which stand right
  /// there, stay sharp. The fade keeps free of what one types: a field is scrolled to above it, not into it.
  /// Without content it is only the end of the page, over a bar of the system.
  func foot<C: View>(@ViewBuilder _ content: () -> C = { Color.clear.frame(height: 0) }) -> some View {
    let content = content()
    return safeAreaInset(edge: .bottom, spacing: Fade.height) { content.background { Fade(up: false) } }
  }
  /// the same at the upper edge, under the title: a name is never read through the words that go past it
  func head<C: View>(shown: Bool = true, @ViewBuilder _ content: () -> C = { Color.clear.frame(height: 0) }) -> some View {
    let content = content()
    return safeAreaInset(edge: .top, spacing: 0) { content.background { Fade(up: true).opacity(shown ? 1 : 0) } }.scrollEdgeEffectHidden(true, for: .top)
  }
}
/// the ground of the page behind what stays, out to the edge of the screen, and a soft end where the words go under it
private struct Fade: View {
  static let height: CGFloat = 14
  let up: Bool
  @Environment(\.ground) private var ground
  var body: some View {
    ground.ignoresSafeArea(edges: up ? .top : .bottom).overlay(alignment: up ? .bottom : .top) {
      LinearGradient(colors: [ground, ground.opacity(0)], startPoint: up ? .top : .bottom, endPoint: up ? .bottom : .top).frame(height: Self.height).offset(y: up ? Self.height : -Self.height)
    }.allowsHitTesting(false)
  }
}
