import OracleCore
import OracleKit
import SwiftUI

/// the colours of the Mac app (docs/design-grok.md, section 3). Grey everywhere; amber = waits for you, blue = the one
/// button, red = went wrong. Nothing else has a colour but the faces.
enum T {
  static let page = Color(light: "#FAFAFA", dark: "#070707")
  /// the list where it stands beside the chat
  static let side = Color(light: "#F1F2F4", dark: "#111111")
  /// a sheet over the page: in the dark a little lighter, or its edge would be lost
  static let sheet = Color(light: "#FAFAFA", dark: "#121212")
  /// what floats over the words: a list of names, the way to the newest message
  static let raised = Color(light: "#FFFFFF", dark: "#1C1C1C")
  static let selected = Color(light: "#D8DADF", dark: "#353535")
  static let line = Color(light: "#CDD0D5", dark: "#292929")
  static let strongLine = Color(light: "#B9BDC4", dark: "#3D3D3D")
  static let text = Color(light: "#1B1C1E", dark: "#F3F3F3")
  static let text2 = Color(light: "#5C6066", dark: "#ABABAB")
  /// section words and hints; never on `selected`
  static let text3 = Color(light: "#666B71", dark: "#8A8A8A")
  static let accent = Color(light: "#0068D9", dark: "#3295F6")
  static let onAccent = Color(light: "#FFFFFF", dark: "#071018")
  static let link = Color(light: "#005BBF", dark: "#5AAEFF")
  /// your own words. The text field has nearly the same tone: what is typed there ends up here
  static let bubble = Color(light: "#E8E9EB", dark: "#262626")
  static let field = Color(light: "#E7E8EA", dark: "#2D2D2D")
  /// code, commands, results: what one reads letter by letter. Thin ink, so it shows on the page and on a sheet
  static let well = Color(light: "#1B1C1E", dark: "#F3F3F3", lightAlpha: 0.045, darkAlpha: 0.055)
  /// amber as words. On a light page it has to be this dark to be read, for a sign a little less will do
  static let needs = Color(light: "#924600", dark: "#FF9F0A")
  static let needsSign = Color(light: "#B36B00", dark: "#FF9F0A")
  /// amber as a ground is as bright by day as at night: the words on it are dark
  static let needsFill = Color(light: "#FFAD33", dark: "#FF9F0A")
  static let onNeeds = Color(light: "#1B1C1E", dark: "#111111")
  static let danger = Color(light: "#B3261E", dark: "#FF766F")
  /// how many are new, and Stop
  static let badge = Color(light: "#1B1C1E", dark: "#F3F3F3")
  static let onBadge = Color(light: "#FFFFFF", dark: "#111111")
  /// behind a row that is swiped aside
  static let swipe = Color(light: "#5C6066", dark: "#4A4A4A")
  /// the text colour, thinned
  static func ink(_ a: Double) -> Color { Color(light: "#1B1C1E", dark: "#F3F3F3", lightAlpha: a, darkAlpha: a) }

  /// from the page's edge to its words
  static let edge: CGFloat = 20
  /// and to the faces of a list, which stand in line with the system's large title
  static let rowEdge: CGFloat = 16

  /// an answer is a page, not a bubble: large words, room between paragraphs, tables and code as wide as the page
  @MainActor static var markdown: MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai
    m.text = text; m.second = text2; m.link = link; m.codeText = text
    m.codeFill = well; m.inlineFill = ink(0.07); m.grid = line; m.headFill = ink(0.03)
    m.codeSize = 14; m.codeRadius = 12; m.tableRadius = 12; m.codeColours = false
    m.headings = [r.size + 5, r.size + 2.5, r.size]
    m.gap = 14; m.indent = 24
    return m
  }
  /// an oracle's own colour, readable on the page: its name in a group
  @MainActor static func ink(of face: Face) -> Color {
    if let c = inks[face.color] { return c }
    let c = RGB(face.color), made = Color(light: c.readable(on: RGB("#FAFAFA")), dark: c.readable(on: RGB("#070707")))
    inks[face.color] = made
    return made
  }
  @MainActor private static var inks: [String: Color] = [:]
}

extension EnvironmentValues {
  /// what things stand on here: the page, the list beside it, a sheet. What fades, and what is cut out of a face, takes it
  @Entry var ground: Color = T.page
  /// what the words of a chat scroll in: a line that opens in place asks it to stay where it is, under the finger
  @Entry var scroller: ChatScroller?
}

/// one scale of type, a step larger than on the Mac
extension Role {
  /// the question of an empty chat
  static let big = Role(28, .semibold, line: 34, thai: 42)
  static let title = Role(22, .semibold, line: 28, thai: 34)
  static let name = Role(17, .medium, line: 22, thai: 27)
  static let row = Role(17, line: 22, thai: 27)
  static let preview = Role(15, line: 20, thai: 24)
  static let button = Role(16, .medium, line: 21, thai: 25)
  static let small = Role(13, line: 18, thai: 21)
  static let section = Role(13, .semibold, line: 18, thai: 21)
  static let code = Role(14, line: 21, thai: 24, mono: true)
  /// messages and the text field; follows the text size of the settings
  @MainActor static var chat: Role { Role(17.5, line: 26, thai: 31).plus(Prefs.shared.step) }
}
