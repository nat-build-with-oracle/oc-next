import OracleCore
import OracleKit
import SwiftUI

/// colours of docs/design-one.md: the paper of Maus
enum T {
  static let page = Color(light: "#FFFFFF", dark: "#171717")
  static let side = Color(light: "#F4F3F0", dark: "#0E0E0E")
  static let panel = side
  /// a selected row
  static let raised = Color(light: "#E3E2DD", dark: "#242424")
  /// an oracle's bubble, grouped rows
  static let card = Color(light: "#EEEDE9", dark: "#1F1F1F")
  /// composer, floating pills, menus, cards that ask
  static let sheet = Color(light: "#FFFFFF", dark: "#1F1F1F")
  static let inset = Color(light: "#E9E8E4", dark: "#1B1B1B")
  /// the chosen half of a switch
  static let segment = Color(light: "#FFFFFF", dark: "#3A3A3A")
  static let line = Color(light: "#E2E2E2", dark: "#2A2A2A")
  static let strongLine = Color(light: "#C4C4C5", dark: "#383838")
  /// between panes, 0.5 pt
  static let edge = Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: 0.12, darkAlpha: 0.06)
  static let text = Color(light: "#0B0B0C", dark: "#F5F5F5")
  static let text2 = Color(light: "#636364", dark: "#AAAAAA")
  static let text3 = Color(light: "#6D6D6D", dark: "#959595")
  static let accent = Color(light: "#126FD4", dark: "#1084FE")
  static let accentText = Color(light: "#0B69CC", dark: "#7FC0FF")
  static let primary = text
  static let onPrimary = Color(light: "#FFFFFF", dark: "#171717")
  static let codeBlock = Color(light: "#E6E5E1", dark: "#151515")
  static let needs = Color(light: "#8F5200", dark: "#FF9800")
  /// the same as a mark, not as words
  static let needsDot = Color(light: "#E08600", dark: "#FF9800")
  /// herdr's colours for a pane at work, and for one that has finished
  static let working = Color(light: "#A86400", dark: "#E5B454")
  static let done = Color(light: "#0B7682", dark: "#5CC3CE")
  static let danger = Color(light: "#CD2834", dark: "#FF5667")
  static let success = Color(light: "#007A44", dark: "#38D591")
  static let scrim = 0.2
  /// the text colour, thinned: hover 0.06, pressed 0.08, rings 0.10
  static func ink(_ a: Double) -> Color { Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: a, darkAlpha: a) }

  @MainActor static var markdown: MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai
    m.text = text; m.second = text2; m.link = accentText; m.codeText = text
    m.codeFill = codeBlock; m.inlineFill = ink(0.06); m.grid = ink(0.14); m.headFill = ink(0.04)
    m.headings = [r.size + 2, r.size, r.size - 1]
    return m
  }
}

extension T {
  /// What apps draw, on their card: as they will stand in Oracle Desk, so in its colours (OracleDesk/Theme.swift)
  @MainActor static var parts: PartsLook {
    var l = PartsLook()
    (l.text, l.second, l.line, l.box, l.onText) = (text, text2, ink(0.1), Color(light: "#F4F3F0", dark: "#0E0E0E"), onPrimary)
    (l.needs, l.works, l.done, l.free, l.danger, l.accent) = ((Color(light: "#D9480F", dark: "#FF7A2F"), Color(light: "#B23A08", dark: "#FF8A47")), (Color(light: "#E0A12C", dark: "#E5B454"), Color(light: "#8F5A00", dark: "#E5B454")),
      (Color(light: "#2C9AA6", dark: "#5CC3CE"), Color(light: "#2C9AA6", dark: "#5CC3CE")), (Color(light: "#CFCECA", dark: "#4A4A4A"), text2), (danger, danger), (accent, accentText))
    (l.head, l.figure, l.title, l.row, l.body, l.small, l.mono) = (.cardTitle.weight(.semibold), Role(24, .semibold, line: 30, thai: 30), .section, .name, .body, .small, Role(12, line: 17, thai: 19, mono: true))
    (l.press, l.least, l.face) = (28, 46, 28)
    return l
  }
}

/// type of section 4
extension Role {
  static let title = Role(20, .semibold, line: 26, thai: 30)
  static let section = Role(17, .semibold, line: 22, thai: 27)
  static let cardTitle = Role(14, .medium, line: 20, thai: 23)
  static let name = Role(14, .medium, line: 18, thai: 21)
  static let rowName = Role(15, .medium, line: 20, thai: 22)
  static let body = Role(13, line: 18, thai: 20)
  static let preview = Role(13, line: 17, thai: 20)
  static let small = Role(12, line: 16, thai: 19)
  static let time = Role(12, .medium, line: 16, thai: 19)
  static let speaker = Role(13, .semibold, line: 18, thai: 20)
  static let tiny = Role(11, line: 14, thai: 16)
  static let code = Role(13, line: 19, thai: 21, mono: true)
  /// messages and the text field; follows the text-size setting
  @MainActor static var chat: Role { Role(15, line: 22, thai: 25).plus(Prefs.shared.step) }
}

/// what an oracle's own colour becomes: your bubble in its chat, the main button, its name in a group
@MainActor struct Tint {
  let bubble: Color, fill: Color, onFill: Color, name: Color
  private static var made: [String: Tint] = [:]
  static func of(_ face: Face) -> Tint {
    if let t = made[face.color] { return t }
    let c = RGB(face.color), light = RGB("#FFFFFF"), dark = RGB("#171717")
    // a yellow darkened until white reads on it turns to mud: it stays yellow and gets dark letters
    let yellow = (42...72).contains(c.hue) && c.luminance > 0.25
    let fill = yellow ? c : c.holdingWhite(4.6)
    let t = Tint(bubble: Color(light: light.mixed(c, 0.20), dark: dark.mixed(c, 0.26)), fill: fill.color, onFill: yellow ? RGB("#101410").color : .white, name: Color(light: c.readable(on: light), dark: c.readable(on: dark)))
    made[face.color] = t
    return t
  }
}
