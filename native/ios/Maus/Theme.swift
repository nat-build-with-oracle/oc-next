import OracleCore
import OracleKit
import SwiftUI

/// the colours of the Mac app (docs/design-maus.md, section 3)
enum T {
  static let page = Color(light: "#FFFFFF", dark: "#171717")
  static let side = Color(light: "#F2F1EE", dark: "#0E0E0E")
  static let raised = Color(light: "#E1E0DB", dark: "#202020")
  static let card = Color(light: "#EEEDE9", dark: "#1F1F1F")
  static let sheet = Color(light: "#FFFFFF", dark: "#1F1F1F")
  static let inset = Color(light: "#E6E5E1", dark: "#1B1B1B")
  static let line = Color(light: "#E2E2E2", dark: "#2A2A2A")
  static let text = Color(light: "#0B0B0C", dark: "#F5F5F5")
  static let text2 = Color(light: "#636364", dark: "#AAAAAA")
  static let accent = Color(light: "#126FD4", dark: "#1084FE")
  static let accentText = Color(light: "#0B69CC", dark: "#7FC0FF")
  static let codeBlock = Color(light: "#E6E5E1", dark: "#151515")
  static let needs = Color(light: "#9C5B00", dark: "#FF9800")
  static let danger = Color(light: "#CD2834", dark: "#FF5667")
  static let success = Color(light: "#007A44", dark: "#38D591")
  static func ink(_ a: Double) -> Color { Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: a, darkAlpha: a) }

  @MainActor static var markdown: MarkdownStyle {
    var m = MarkdownStyle()
    let r = Role.chat
    m.size = r.size; m.line = r.line; m.thaiLine = r.thai; m.codeSize = 14
    m.text = text; m.second = text2; m.link = accentText; m.codeText = text
    m.codeFill = codeBlock; m.inlineFill = ink(0.06); m.grid = ink(0.14); m.headFill = ink(0.04)
    m.headings = [r.size + 3, r.size + 1, r.size]
    return m
  }
}

/// type for a phone in the hand: a step larger than on the Mac
extension Role {
  static let name = Role(17, .semibold, line: 22, thai: 26)
  static let preview = Role(15, line: 20, thai: 24)
  static let small = Role(13, line: 18, thai: 21)
  static let speaker = Role(14, .semibold, line: 19, thai: 22)
  static let code = Role(14, line: 20, thai: 23, mono: true)
  @MainActor static var chat: Role { Role(17, line: 23, thai: 28).plus(Prefs.shared.step) }
}
