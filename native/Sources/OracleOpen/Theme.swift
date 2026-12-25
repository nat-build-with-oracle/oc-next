import OracleCore
import OracleKit
import SwiftUI

/// our own colours: cool greys, a blue that white words can stand on, and one colour each for "waits", "failed", "done"
enum T {
  static let page = Color(light: "#F4F5F7", dark: "#15161A")
  static let side = page
  static let panel = page
  static let raised = Color(light: "#FFFFFF", dark: "#22242A")
  static let hover = Color(light: "#E9EBEE", dark: "#24262C")
  static let selected = Color(light: "#DDE0E5", dark: "#2E3138")
  static let line = Color(light: "#E3E5E9", dark: "#1E2025")
  static let strongLine = Color(light: "#DBDEE3", dark: "#313540")
  /// the text field with the cursor in it
  static let focusLine = Color(light: "#8A8F9A", dark: "#6B707C")
  static let text = Color(light: "#16181D", dark: "#FAFBFC")
  static let text2 = Color(light: "#383C45", dark: "#DADDE3")
  static let text3 = Color(light: "#5B606B", dark: "#969CA8")
  static let accent = Color(light: "#2D6BE8", dark: "#2D6BE8")
  static let accentText = Color(light: "#1F55C4", dark: "#86ABFF")
  static let count = Color(light: "#2459CC", dark: "#2459CC")
  static let bubble = Color(light: "#E9EBF0", dark: "#22242A")
  static let codeBlock = Color(light: "#E0E3E9", dark: "#2B2E35")
  static let primary = Color(light: "#1B1E24", dark: "#EFF1F4")
  static let onPrimary = Color(light: "#FFFFFF", dark: "#15161A")
  /// the badge; words use needsText
  static let needs = Color(light: "#E0821A", dark: "#F79A2E")
  static let needsText = Color(light: "#8A4B00", dark: "#F9A64A")
  static let danger = Color(light: "#D42A44", dark: "#DA3B52")
  static let dangerText = Color(light: "#B41C38", dark: "#FF7A8B")
  static let success = Color(light: "#126340", dark: "#3CCB8B")
  static let unread = Color(light: "#4A285C", dark: "#6B3F84")
  static let scrim = 0.25
  /// your bubble in a group
  static let group = RGB("#5A5FD0")
  /// the text colour, thinned
  static func ink(_ a: Double) -> Color { Color(light: "#16181D", dark: "#FAFBFC", lightAlpha: a, darkAlpha: a) }

  /// inside a bubble of this colour; nil = an oracle's neutral bubble
  @MainActor static func markdown(on own: RGB? = nil) -> MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat, ink = own?.text.color
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai
    m.text = ink ?? text; m.second = ink?.opacity(0.8) ?? text3; m.link = ink ?? accentText; m.codeText = ink ?? text2
    m.codeFill = ink?.opacity(0.14) ?? codeBlock; m.inlineFill = ink?.opacity(0.14) ?? codeBlock; m.grid = ink?.opacity(0.3) ?? Color(light: "#CBD0D9", dark: "#3B3F49"); m.headFill = .clear
    m.codeRadius = 8; m.tableRadius = 12; m.indent = 18
    m.codeSize = 13 + Prefs.shared.step
    m.headings = [r.size + 3, r.size + 1, r.size]
    return m
  }
}

/// type of section 4
extension Role {
  static let empty = Role(18, .semibold, line: 24, thai: 28)
  static let cardTitle = Role(14, .semibold, line: 20, thai: 22)
  static let name = Role(14, .semibold, line: 18, thai: 20)
  static let about = Role(12, line: 16, thai: 18)
  static let preview = Role(13, line: 17, thai: 20)
  static let small = Role(12, line: 16, thai: 18)
  static let pinned = Role(13, .medium, line: 16, thai: 18)
  static let section = Role(13, line: 16, thai: 18)
  static let header = Role(13, .semibold, line: 16, thai: 18)
  static let headerSub = Role(11, line: 14, thai: 16)
  static let button = Role(13, .medium, line: 16, thai: 18)
  static let code = Role(13, line: 19, thai: 22, mono: true)
  /// messages and the text field; follows the text-size setting
  @MainActor static var chat: Role { Role(15, line: 22, thai: 25).plus(Prefs.shared.step) }
}
/// faces are soft squares here: FaceView(face, size: 44, corner: Face.soft)
extension Face { static let soft: CGFloat = 0.34 }
