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
  /// as large as the person set text in the system's settings
  public func scaled(_ reader: DynamicTypeSize) -> Role { let k = Self.factor(reader); guard k != 1 else { return self }; var r = self; r.size *= k; r.line = (r.line * k).rounded(); r.thai = (r.thai * k).rounded(); return r }
  public static func scaled(_ size: CGFloat, _ reader: DynamicTypeSize) -> CGFloat { size * factor(reader) }
  /// 1 at the size a device comes with. A chat stays usable at the largest sizes, so it stops at double
  public static func factor(_ reader: DynamicTypeSize) -> CGFloat {
    switch reader {
    case .xSmall: 0.88
    case .small: 0.92
    case .medium: 0.96
    case .large: 1
    case .xLarge: 1.1
    case .xxLarge: 1.2
    case .xxxLarge: 1.32
    case .accessibility1: 1.5
    case .accessibility2: 1.7
    default: 2
    }
  }
}

/// words in a role. The line is as tall as its letters need, so Thai marks are never cut and never touch the line above.
public struct Txt: View {
  let words: String, role: Role, color: Color
  public init(_ words: String, _ role: Role, _ color: Color = .primary) { self.words = words; self.role = role; self.color = color }
  @Environment(\.dynamicTypeSize) private var reader
  public var body: some View { let r = role.scaled(reader); Text(words).font(r.font).foregroundStyle(color).lineBox(words.isThai ? r.thai : r.line, size: r.size) }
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
