import OracleCore
import OracleKit
import SwiftUI

/// the colours of the Mac app: cool greys, one colour each for "waits", "failed", "done", and the oracles' own
enum T {
  static let page = Color(light: "#F4F5F7", dark: "#15161A")
  /// cards, the text field, tiles
  static let raised = Color(light: "#FFFFFF", dark: "#22242A")
  static let selected = Color(light: "#DDE0E5", dark: "#2E3138")
  static let strongLine = Color(light: "#DBDEE3", dark: "#313540")
  /// a text field with the cursor in it
  static let focusLine = Color(light: "#8A8F9A", dark: "#6B707C")
  static let text = Color(light: "#16181D", dark: "#FAFBFC")
  static let text2 = Color(light: "#383C45", dark: "#DADDE3")
  static let text3 = Color(light: "#5B606B", dark: "#969CA8")
  static let accent = Color(light: "#2D6BE8", dark: "#2D6BE8")
  static let accentText = Color(light: "#1F55C4", dark: "#86ABFF")
  static let count = Color(light: "#2459CC", dark: "#2459CC")
  static let bubble = Color(light: "#E9EBF0", dark: "#22242A")
  static let codeBlock = Color(light: "#E0E3E9", dark: "#2B2E35")
  /// the one filled button of a card
  static let primary = Color(light: "#1B1E24", dark: "#EFF1F4")
  static let onPrimary = Color(light: "#FFFFFF", dark: "#15161A")
  /// the badge; words use needsText
  static let needs = Color(light: "#E0821A", dark: "#F79A2E")
  static let needsText = Color(light: "#8A4B00", dark: "#F9A64A")
  static let danger = Color(light: "#D42A44", dark: "#DA3B52")
  static let dangerText = Color(light: "#B41C38", dark: "#FF7A8B")
  static let success = Color(light: "#126340", dark: "#3CCB8B")
  static let unread = Color(light: "#4A285C", dark: "#6B3F84")
  /// your bubble in a group
  static let group = RGB("#5A5FD0")
  static let pageLight = RGB("#F4F5F7"), pageDark = RGB("#15161A")
  /// the text colour, thinned
  static func ink(_ a: Double) -> Color { Color(light: "#16181D", dark: "#FAFBFC", lightAlpha: a, darkAlpha: a) }
  /// a face's colour, moved until it can be read on the page: names in a group, working dots
  @MainActor static func ink(of f: Face, _ ratio: Double = 4.5) -> Color { let c = RGB(f.color); return Color(light: c.readable(on: pageLight, ratio), dark: c.readable(on: pageDark, ratio)) }

  /// inside a bubble of this colour; nil = an oracle's neutral bubble
  @MainActor static func markdown(on own: RGB? = nil) -> MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat, ink = own?.text.color
    // on a colour, code and quotes stand on a ground further away from their letters, not nearer to them
    let block = own.map { $0.mixed($0.text == .white ? .black : .white, 0.2) }, quiet = own.map { $0.text.mixed($0, 0.2).readable(on: $0, 4.6) }
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai
    m.text = ink ?? text; m.second = quiet?.color ?? text3; m.link = ink ?? accentText; m.codeText = ink ?? text2; m.codeColours = own == nil
    m.codeFill = block?.color ?? codeBlock; m.inlineFill = m.codeFill; m.grid = ink?.opacity(0.3) ?? Color(light: "#CBD0D9", dark: "#3B3F49"); m.headFill = .clear
    m.codeRadius = R.box; m.tableRadius = R.box; m.indent = 20
    m.codeSize = 14 + Prefs.shared.step
    m.headings = [r.size + 3, r.size + 1, r.size]
    return m
  }
}

/// one set of corners. A face is a soft square: 34% of its size
enum R { static let box: CGFloat = 12, row: CGFloat = 16, card: CGFloat = 20, field: CGFloat = 24 }
extension Face { static let soft: CGFloat = 0.34 }

/// type for a phone in the hand: a step larger than on the Mac
extension Role {
  static let empty = Role(22, .semibold, line: 28, thai: 33)
  static let title = Role(17, .semibold, line: 22, thai: 26)
  static let name = Role(17, .semibold, line: 22, thai: 25)
  static let body = Role(17, line: 22, thai: 27)
  static let preview = Role(15, line: 20, thai: 23)
  static let about = Role(14, line: 18, thai: 21)
  static let small = Role(13, line: 17, thai: 20)
  static let section = Role(15, .semibold, line: 20, thai: 24)
  static let tile = Role(13, .medium, line: 17, thai: 20)
  static let button = Role(16, .semibold, line: 21, thai: 25)
  static let code = Role(14, line: 20, thai: 24, mono: true)
  /// messages and the text field; follows the text-size setting
  @MainActor static var chat: Role { Role(17, line: 23, thai: 28).plus(Prefs.shared.step) }
}
