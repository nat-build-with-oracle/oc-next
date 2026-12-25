import OracleCore
import OracleKit
import SwiftUI

/// colours of docs/design-grok.md, section 3
enum T {
  static let page = Color(light: "#FAFAFA", dark: "#070707")
  static let side = Color(light: "#F1F2F4", dark: "#111111")
  static let panel = page
  /// cards, palette, popovers, dialogs; with a line around them
  static let raised = Color(light: "#FFFFFF", dark: "#1C1C1C")
  static let hover = Color(light: "#E6E7EA", dark: "#1F1F1F")
  static let selected = Color(light: "#D8DADF", dark: "#353535")
  static let line = Color(light: "#CDD0D5", dark: "#292929")
  static let strongLine = Color(light: "#B9BDC4", dark: "#3D3D3D")
  static let text = Color(light: "#1B1C1E", dark: "#F3F3F3")
  static let text2 = Color(light: "#5C6066", dark: "#ABABAB")
  /// section titles and hints; never on `selected`
  static let text3 = Color(light: "#666B71", dark: "#8A8A8A")
  static let accent = Color(light: "#0068D9", dark: "#3295F6")
  static let onAccent = Color(light: "#FFFFFF", dark: "#071018")
  static let link = Color(light: "#005BBF", dark: "#5AAEFF")
  static let ownBubble = Color(light: "#D9E8FC", dark: "#4A4A4A")
  static let ownText = Color(light: "#1B1C1E", dark: "#FFFFFF")
  static let bubble = Color(light: "#E8E9EB", dark: "#262626")
  static let composer = Color(light: "#E7E8EA", dark: "#2D2D2D")
  static let codeBlock = Color(light: "#FFFFFF", dark: "#101010")
  /// orange = you must act, and nothing else
  static let needs = Color(light: "#924600", dark: "#FF9F0A")
  static let onNeeds = Color(light: "#FFFFFF", dark: "#111111")
  /// red = failed
  static let danger = Color(light: "#B3261E", dark: "#FF6B63")
  static let success = Color(light: "#17703F", dark: "#35C27A")
  /// blue = at work. One colour for everybody: an oracle's own could be red, orange or green, and those mean something here
  static let working = accent
  /// white badge = unread
  static let badge = Color(light: "#1B1C1E", dark: "#F3F3F3")
  static let onBadge = Color(light: "#FFFFFF", dark: "#111111")
  static let scrim = 0.35
  /// the text colour, thinned
  static func ink(_ a: Double) -> Color { Color(light: "#1B1C1E", dark: "#F3F3F3", lightAlpha: a, darkAlpha: a) }

  /// own: inside your own bubble
  @MainActor static func markdown(own: Bool = false) -> MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai
    m.text = own ? ownText : text; m.second = own ? ownText.opacity(0.75) : text2; m.link = own ? ownText : link; m.codeText = text
    m.codeFill = codeBlock; m.inlineFill = own ? ink(0.1) : codeBlock; m.grid = strongLine; m.headFill = ink(0.05)
    m.codeRadius = 10; m.tableRadius = 10
    m.headings = [r.size + 3.5, r.size + 1.5, r.size]
    return m
  }
  /// an oracle's own colour, readable on a bubble: its name in a group
  @MainActor static func ink(of face: Face) -> Color {
    if let c = inks[face.color] { return c }
    let c = RGB(face.color), made = Color(light: c.readable(on: RGB("#E8E9EB")), dark: c.readable(on: RGB("#262626")))
    inks[face.color] = made
    return made
  }
  @MainActor private static var inks: [String: Color] = [:]
}

/// type of section 4
extension Role {
  static let empty = Role(21, .medium, line: 26, thai: 32)
  static let title = Role(18, .semibold, line: 23, thai: 28)
  static let name = Role(16, .medium, line: 20, thai: 24)
  static let preview = Role(14, line: 19, thai: 22)
  static let cardTitle = Role(14, .semibold, line: 19, thai: 22)
  static let row = Role(13, line: 17, thai: 21)
  static let button = Role(13, .medium, line: 17, thai: 21)
  static let small = Role(12, line: 16, thai: 19)
  static let section = Role(11, .semibold, line: 14, thai: 18)
  static let code = Role(13, line: 19, thai: 22, mono: true)
  /// messages and the text field; follows the text-size setting
  @MainActor static var chat: Role { Role(15.5, line: 22, thai: 26).plus(Prefs.shared.step) }
}
