import OracleCore
import OracleKit
import SwiftUI

/// The colours of the Mac app (docs/design-maus.md, section 3): warm paper and ink. Every other colour belongs to an oracle
/// (`Tint`) or says how something stands: waiting, wrong, done.
enum T {
  /// the chat
  static let page = Color(light: "#FFFFFF", dark: "#171717")
  /// the paper everything else lies on: the list, sheets, the details
  static let side = pick("#F2F1EE", "#0E0E0E", instead: "#F2F1EE", "#181818", when: lifted)
  /// the open chat in the list
  static let raised = Color(light: "#E1E0DB", dark: "#262626")
  /// an answer
  static let card = Color(light: "#EEEDE9", dark: "#212121")
  /// what lies on the paper: rows that belong together, a card that asks
  static let sheet = pick("#FFFFFF", "#1F1F1F", instead: "#FFFFFF", "#272727", when: lifted)
  /// the one that is on, of a few choices side by side
  static let chosen = Color(light: "#FFFFFF", dark: "#4A4A4A")
  static let text = Color(light: "#0B0B0C", dark: "#F5F5F5")
  /// the second voice; nearer to the first one for somebody who asked iOS for more contrast
  static let text2 = pick("#5F5F60", "#AAAAAA", instead: "#3A3A3B", "#D6D6D6") { $0.accessibilityContrast == .high }
  static let accent = Color(light: "#126FD4", dark: "#1084FE")
  static let accentText = Color(light: "#0B63C1", dark: "#7FC0FF")
  static let onInk = Color(light: "#FFFFFF", dark: "#171717")
  static let codeBlock = Color(light: "#E3E2DD", dark: "#151515")
  static let needs = Color(light: "#8F5300", dark: "#FF9F0A")
  // red and green are a touch darker than on the Mac: they read on their own tint too, and out in the sun
  static let danger = Color(light: "#B91F2A", dark: "#FF6E7D")
  static let success = Color(light: "#006F3D", dark: "#38D591")
  /// the ink, thinned: grounds of buttons 0.07, pressed 0.12, hair lines 0.1
  static func ink(_ a: Double) -> Color { Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: a, darkAlpha: a) }

  /// the one filled button at the foot of a form while it is off: at night a step lighter than the cards that pass under it
  static let inkOff = Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: 0.06, darkAlpha: 0.12)

  /// What a swipe uncovers under a row. iOS writes white on it, by day and at night, so each is one colour for both.
  static let swipeRead = RGB("#126FD4").color, swipePin = RGB("#A86400").color, swipeMute = RGB("#6E5FA8").color, swipeHide = RGB("#6B6B6D").color

  /// At night what lies over the dimmed chat (a sheet) is a step lighter than the list beside it: else it would have no edge.
  private static func lifted(_ t: UITraitCollection) -> Bool { t.userInterfaceLevel == .elevated }
  /// a colour by day and one at night, and two others where something more is true
  private static func pick(_ day: String, _ night: String, instead day2: String, _ night2: String, when more: @escaping (UITraitCollection) -> Bool) -> Color {
    let all = [day, night, day2, night2].map { UIColor(RGB($0).color) }
    return Color(uiColor: UIColor { all[($0.userInterfaceStyle == .dark ? 1 : 0) + (more($0) ? 2 : 0)] })
  }

  /// Round corners: inside a card; small rows, tiles and pictures; a card, a bubble, a row; the text field. What one presses or
  /// types into is a capsule: half as round as one line is high, and it stays so when the words need more lines.
  static let inner: CGFloat = 12, small: CGFloat = 16, corner: CGFloat = 20, field: CGFloat = 26

  @MainActor static var markdown: MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai; m.codeSize = Role.code.size
    m.text = text; m.second = text2; m.link = accentText; m.codeText = text
    m.codeFill = codeBlock; m.inlineFill = ink(0.07); m.grid = ink(0.14); m.headFill = ink(0.05)
    m.headings = [r.size + 3, r.size + 1, r.size]
    return m
  }
}

/// one scale for all words: 28 and 22 for titles, 17 for reading, 15 beside it, 13 for what is small
extension Role {
  static let title = Role(28, .bold, line: 34, thai: 40)
  static let heading = Role(22, .bold, line: 28, thai: 33)
  static let name = Role(17, .semibold, line: 22, thai: 26)
  static let body = Role(17, line: 22, thai: 26)
  static let label = Role(15, .medium, line: 20, thai: 23)
  static let preview = Role(15, line: 20, thai: 23)
  static let small = Role(13, line: 18, thai: 20)
  static let code = Role(14, line: 20, thai: 23, mono: true)
  /// messages; follows the app's own text size too
  @MainActor static var chat: Role { Role(17, line: 23, thai: 28).plus(Prefs.shared.step) }
}

extension View {
  /// for words `Txt` cannot draw (clocks, counts): the same scale, as large as the reader wants words
  func role(_ role: Role) -> some View { modifier(InRole(role: role)) }
}
private struct InRole: ViewModifier {
  let role: Role
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.font(role.scaled(reader).font) }
}

/// what an oracle's own colour becomes: your bubble in its chat, the one filled button, its name and the ring of its face
@MainActor struct Tint {
  let bubble: Color, fill: Color, onFill: Color, name: Color
  private static var made: [String: Tint] = [:]
  /// a group belongs to nobody alone: one's words there are grey, and the button that sends them is ink
  private static let group = Tint(bubble: T.ink(0.09), fill: T.text, onFill: T.onInk, name: T.text2)
  static func of(_ chat: Chat) -> Tint { chat.kind == .group ? group : of(chat.face) }
  static func of(_ face: Face) -> Tint {
    if let t = made[face.color] { return t }
    let c = RGB(face.color), light = RGB("#F2F1EE"), dark = RGB("#171717")
    // a yellow darkened until white reads on it turns to mud: it stays yellow and gets dark letters
    let yellow = (42...72).contains(c.hue) && c.luminance > 0.25
    let fill = yellow ? c : c.holdingWhite(4.6)
    let t = Tint(bubble: Color(light: RGB.white.mixed(c, 0.20), dark: dark.mixed(c, 0.30)), fill: fill.color, onFill: yellow ? RGB("#101410").color : .white, name: Color(light: c.readable(on: light), dark: c.readable(on: dark)))
    made[face.color] = t
    return t
  }
}
