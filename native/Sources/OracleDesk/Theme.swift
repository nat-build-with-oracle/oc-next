import OracleKit
import SwiftUI

/// the paper of Oracle One, and herdr's colours for what a pane does
enum T {
  static let page = Color(light: "#FFFFFF", dark: "#171717")
  /// what is unfolded lies a step lower
  static let well = Color(light: "#F4F3F0", dark: "#0E0E0E")
  static let card = Color(light: "#F1F0EC", dark: "#1F1F1F")
  /// a session, on `well`
  static let tile = Color(light: "#FFFFFF", dark: "#1B1B1B")
  static let picked = Color(light: "#E7F1FD", dark: "#0F2A45")
  /// the chosen part of a switch
  static let chosen = Color(light: "#FFFFFF", dark: "#3A3A3A")
  /// the card in the corner
  static let float = Color(light: "#FFFFFF", dark: "#1B1B1D")
  /// over the page while something else comes before it, and the round places on it
  static let dim = Color(light: "#FFFFFF", dark: "#050508", lightAlpha: 0.4, darkAlpha: 0.42)
  /// round whoever a finger holds: the page is still there, and steps back to a half
  static let shade = Color(light: "#0B0B0C", dark: "#050508", lightAlpha: 0.32, darkAlpha: 0.5)
  static let moonTop = Color(light: "#FFFFFF", dark: "#3E3E42"), moonLow = Color(light: "#E9E8E4", dark: "#17171A")
  /// floats over the page
  static let bar = Color(light: "#FFFFFF", dark: "#2B2B2B")
  static let line = Color(light: "#E2E2E2", dark: "#2A2A2A")
  static let text = Color(light: "#0B0B0C", dark: "#F5F5F5")
  static let text2 = Color(light: "#636364", dark: "#AAAAAA")
  static let text3 = Color(light: "#6D6D6D", dark: "#959595")
  static let accent = Color(light: "#126FD4", dark: "#1084FE")
  static let accentText = Color(light: "#0B69CC", dark: "#7FC0FF")
  static let onText = Color(light: "#FFFFFF", dark: "#171717")
  static let danger = Color(light: "#CD2834", dark: "#FF5667")
  static let needsText = Color(light: "#B23A08", dark: "#FF8A47")
  static let worksText = Color(light: "#8F5A00", dark: "#E5B454")
  // the ticks: marks, not words
  static let needs = Color(light: "#D9480F", dark: "#FF7A2F")
  static let works = Color(light: "#E0A12C", dark: "#E5B454")
  static let done = Color(light: "#2C9AA6", dark: "#5CC3CE")
  static let free = Color(light: "#CFCECA", dark: "#4A4A4A")
  /// the text colour, thinned: hover 0.06, pressed 0.10
  static func ink(_ a: Double) -> Color { Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: a, darkAlpha: a) }
  /// what an oracle said, in the card
  @MainActor static var markdown: MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai
    m.text = text; m.second = text2; m.link = accentText; m.codeText = text
    m.codeFill = Color(light: "#EDECE8", dark: "#121214"); m.inlineFill = ink(0.08); m.grid = ink(0.14); m.headFill = ink(0.05)
    m.headings = [r.size + 2, r.size, r.size - 1]
    return m
  }
}

extension T {
  /// what plugins draw (PartsView)
  @MainActor static var parts: PartsLook {
    var l = PartsLook()
    (l.text, l.second, l.line, l.box, l.onText) = (text, text2, line, well, onText)
    (l.needs, l.works, l.done, l.free, l.danger, l.accent) = ((needs, needsText), (works, worksText), (done, done), (free, text2), (danger, danger), (accent, accentText))
    (l.head, l.figure, l.title, l.row, l.body, l.small, l.mono) = (.crew, .count, .machine, .row, .body, .small, .mono)
    (l.press, l.least, l.face) = (Hand.level + 4, Hand.tile, Lane.face - 2)
    return l
  }
}

/// a tablet lies further from the eye than a window on a Mac
extension Role {
  private static func of(_ size: CGFloat, _ weight: Font.Weight, _ line: CGFloat, _ thai: CGFloat, mono: Bool = false) -> Role {
    #if os(iOS)
    let k: CGFloat = 1.14
    #else
    let k: CGFloat = 1
    #endif
    return Role((size * k * 2).rounded() / 2, weight, line: (line * k).rounded(), thai: (thai * k).rounded(), mono: mono)
  }
  static let total = Role(104, .semibold, line: 100, thai: 100)
  static let totalNarrow = Role(76, .semibold, line: 74, thai: 74)
  static let title = of(30, .semibold, 38, 44)
  static let beside = of(20, .semibold, 27, 30)
  static let machine = of(20, .semibold, 26, 29)
  static let count = of(28, .semibold, 34, 34)
  static let crew = of(16, .semibold, 22, 25)
  static let crewCount = of(19, .semibold, 24, 24)
  static let row = of(14.5, .medium, 20, 23)
  static let body = of(14, .regular, 20, 23)
  static let small = of(12.5, .regular, 17, 20)
  static let mono = of(12, .regular, 17, 19, mono: true)
  static let chat = of(14.5, .regular, 21, 24)
}
extension View {
  /// one line of figures, only as tall as `line`. (A line height below the font's own cuts them on iOS)
  func figures(_ r: Role) -> some View { font(r.font).lineLimit(1).fixedSize().padding(.vertical, (r.line - r.size * 1.2) / 2) }
}

extension View {
  /// What stands in a place of one height, and is large already (the head of a card, the number over a page), grows a little with the reader's text and then stops: else a name is cut and a
  /// button is pushed out of the card. All that one reads under it grows on
  func headText(_ most: DynamicTypeSize = .xLarge) -> some View { dynamicTypeSize(...most) }
}

/// a capsule with words
struct Pill: ButtonStyle {
  enum Kind { case primary, quiet, plain }
  var kind = Kind.quiet
  var height: CGFloat = 40
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, kind: kind, height: height) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, kind: Kind, height: CGFloat
    @State private var over = false
    @Environment(\.isEnabled) private var on
    @Environment(\.isPhone) private var phone
    var body: some View {
      // (on a phone a finger has 44 points of it: a large one is drawn so high, a small one is taken over its edge)
      let tall = phone && height >= 40 ? max(44, height) : height
      label.font(.system(size: height >= 40 ? Role.row.size : Role.small.size, weight: .semibold)).lineLimit(1).fixedSize().foregroundStyle(kind == .primary ? T.onText : kind == .quiet ? T.text : T.text2)
        .padding(.horizontal, height >= 40 ? 18 : 12).frame(height: tall)
        .background(kind == .primary ? T.text : kind == .quiet ? T.ink(0.08) : .clear, in: .capsule).overlay(Capsule().fill(kind == .primary ? T.onText.opacity(over && on ? 0.12 : 0) : T.ink(over && on ? 0.06 : 0)))
        .scaleEffect(pressed ? 0.98 : 1).opacity(on ? 1 : 0.4).contentShape(Capsule().inset(by: phone ? min(0, (tall - 44) / 2) : 0)).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over)
    }
  }
}

/// the round "+" at the end of a row: a new session right there
struct Plus: View {
  let words: String, quiet: Bool, action: () -> Void
  @Environment(\.isPhone) private var phone
  @State private var over = false
  @Environment(\.isEnabled) private var on
  var body: some View {
    Button(action: action) {
      Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(T.text).frame(width: 40, height: 40)
        .background(Circle().fill(quiet ? .clear : T.ink(0.08))).overlay(Circle().fill(T.ink(over && on ? 0.08 : 0))).frame(width: phone ? 44 : 40, height: phone ? 44 : 40).contentShape(Circle())
    }.buttonStyle(.plain).hand().opacity(on ? 1 : 0.35).onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over).help(words).accessibilityLabel(words)
  }
}

struct Chevron: View {
  let open: Bool
  var body: some View { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(open ? T.text : T.text2).rotationEffect(.degrees(open ? 90 : 0)).moves(.easeOut(duration: 0.16), open).frame(width: Lane.chevron, alignment: .leading).accessibilityHidden(true) }
}

/// what differs between a mouse and a finger
@MainActor enum Hand {
  #if os(macOS)
  static let row: CGFloat = 40, tile: CGFloat = 52, crew: CGFloat = 50, machine: CGFloat = 84, level: CGFloat = 26, tiny: CGFloat = 22, pin: CGFloat = 36, face: CGFloat = 74, orbit: CGFloat = 104, host: CGFloat = 42, hasKeys = true
  #else
  static let row: CGFloat = 48, tile: CGFloat = 60, crew: CGFloat = 60, machine: CGFloat = 94, level: CGFloat = 34, tiny: CGFloat = 26, pin: CGFloat = 44, face: CGFloat = 88, orbit: CGFloat = 122, host: CGFloat = 52
  /// the screen's own keyboard never comes up unasked
  static var hasKeys: Bool { ComposerFocus.hasKeys }
  #endif
}
extension View {
  @ViewBuilder func hand(_ on: Bool) -> some View { if on { hand() } else { self } }
}
/// too narrow for names, ticks and numbers side by side
/// isSlim: a phone
extension EnvironmentValues { @Entry var isNarrow = false; @Entry var isRoomy = false; @Entry var isSlim = false
  /// The window itself is as narrow as a phone, under a finger: not only what is left of it beside a card
  @Entry var isPhone = false }
