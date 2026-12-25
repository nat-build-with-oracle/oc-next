import OracleCore
import SwiftUI

/// a text style of a look: size, weight, and how tall one line is for Latin and for Thai letters
public struct Role: Sendable {
  public var size: CGFloat, weight: Font.Weight, line: CGFloat, thai: CGFloat, mono: Bool
  public init(_ size: CGFloat, _ weight: Font.Weight = .regular, line: CGFloat, thai: CGFloat, mono: Bool = false) { self.size = size; self.weight = weight; self.line = line; self.thai = thai; self.mono = mono }
  public func weight(_ w: Font.Weight) -> Role { var r = self; r.weight = w; return r }
  /// for the text-size setting: Role.chat.plus(Prefs.shared.step)
  public func plus(_ n: CGFloat) -> Role { var r = self; r.size += n; r.line += (n * 1.3).rounded(); r.thai += (n * 1.5).rounded(); return r }
  public var font: Font { .system(size: size, weight: weight, design: mono ? .monospaced : .default) }
}

/// words in a role. The line is as tall as its letters need, so Thai marks are never cut and never touch the line above.
public struct Txt: View {
  let words: String, role: Role, color: Color
  public init(_ words: String, _ role: Role, _ color: Color = .primary) { self.words = words; self.role = role; self.color = color }
  public var body: some View { Text(words).font(role.font).foregroundStyle(color).lineBox(words.isThai ? role.thai : role.line, size: role.size) }
}

/// the menu bar's item: a sign, and how many wait for the person
public struct MenuBarMark: View {
  let store: OracleStore, symbol: String
  public init(_ store: OracleStore, symbol: String) { self.store = store; self.symbol = symbol }
  public var body: some View {
    let n = store.needsYou.count
    HStack(spacing: 3) { Image(systemName: symbol); if n > 0 { Text("\(n)").monospacedDigit() } }.accessibilityLabel(n > 0 ? L("\(n) อย่างรอคุณ", "\(n) waiting for you") : "Oracle Chat")
  }
}
