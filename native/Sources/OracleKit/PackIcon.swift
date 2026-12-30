import OracleCore
import SwiftUI

/// The icon of an app: square, because what is made is square and people are round (docs/design-lab.md, "The icon")
public struct PackIcon: View {
  /// on: in its colour. shelf: grey. waits: grey with an orange rim and "!". newer: the same rim, in its colour, because the old one goes on
  public enum State: Equatable, Sendable { case on, shelf, waits, newer }
  /// whose it is, at the lower corner: a face, or a small sign (a computer, a file). Drawn from 44 points on
  public enum Corner { case face(Face), symbol(String) }
  let symbol: String, colour: PackColour?, size: CGFloat, state: State, corner: Corner?, badge: Int, isNew: Bool, ground: Color
  /// isNew: something is there that nobody has seen yet, a blue dot in the place of the number. ground: what it stands on, for the ring between it and its corner
  public init(_ symbol: String, _ colour: PackColour, size: CGFloat, state: State = .on, corner: Corner? = nil, badge: Int = 0, isNew: Bool = false, ground: Color = .clear) {
    (self.symbol, self.colour, self.size, self.state, self.corner, self.badge, self.isNew, self.ground) = (symbol, colour, size, state, corner, badge, isNew, ground)
  }
  /// the nine dots, for all apps: no colour of its own, black on white or the other way round
  public init(all size: CGFloat) { (symbol, colour, self.size, state, corner, badge, isNew, ground) = ("circle.grid.3x3.fill", nil, size, .on, nil, 0, false, .clear) }
  public var body: some View {
    let isLit = state == .on || state == .newer, rims = state == .waits || state == .newer, inner = rims ? size - 2 * Self.gap(size) : size, isLarge = size >= 44
    sign(isLarge && isLit).font(.system(size: inner * 0.44, weight: isLarge ? .medium : .semibold))
      .foregroundStyle(colour == nil ? Color(light: "#FFFFFF", dark: "#171717") : isLit ? .white : Color(light: "#636364", dark: "#AAAAAA"))
      .frame(width: inner, height: inner).background(colour == nil ? Color(light: "#0B0B0C", dark: "#F5F5F5") : isLit ? colour!.fill : Color.primary.opacity(0.08), in: .rect(cornerRadius: inner * 0.27, style: .continuous))
      .frame(width: size, height: size)
      .overlay { if rims { RoundedRectangle(cornerRadius: size * 0.27 + 0.5, style: .continuous).strokeBorder(Self.wants, lineWidth: max(1.5, size * 0.033)) } }
      .overlay(alignment: .topTrailing) { if rims { count("!", size * 0.29) } else if badge > 0 { count("\(min(99, badge))", max(17, size * 0.32)) } else if isNew { Circle().fill(Self.news).frame(width: max(8, size * 0.19), height: max(8, size * 0.19)).padding(2).background(ground, in: .circle).offset(x: size * 0.05 + 1, y: -size * 0.05 - 1) } }
      .overlay(alignment: .bottomTrailing) { if let corner, isLarge { signed(corner, size * 0.36) } }
      .accessibilityHidden(true)
  }
  /// between the rim and the square in it
  private static func gap(_ size: CGFloat) -> CGFloat { (size * 0.065).rounded() }
  /// what waits for the person: the same orange as everywhere, and what is written on it
  static let wants = Color(light: "#D9480F", dark: "#FF7A2F"), onWants = Color(light: "#FFFFFF", dark: "#171717")
  /// what nobody has seen yet: the blue of everywhere
  public static let news = Color(light: "#126FD4", dark: "#1084FE")
  /// filled and in two tones where it is large enough for that, else plain lines
  @ViewBuilder private func sign(_ isFull: Bool) -> some View { let i = Image(systemName: Self.known(symbol)); if isFull { i.symbolVariant(.fill).symbolRenderingMode(.hierarchical) } else { i } }
  private func count(_ words: String, _ high: CGFloat) -> some View {
    Text(words).font(.system(size: high * 0.58, weight: .bold)).monospacedDigit().foregroundStyle(Self.onWants).padding(.horizontal, high * 0.26).frame(minWidth: high).frame(height: high)
      .background(Self.wants, in: .capsule).padding(2).background(ground, in: .capsule).fixedSize().offset(x: high * 0.3 + 2, y: -high * 0.3 - 2)
  }
  @ViewBuilder private func signed(_ c: Corner, _ d: CGFloat) -> some View {
    Group {
      switch c {
      case .face(let f): FaceView(f, size: d)
      case .symbol(let s): Image(systemName: Self.known(s)).font(.system(size: d * 0.44, weight: .medium)).foregroundStyle(Color.primary).frame(width: d, height: d).background(Color.primary.opacity(0.14), in: .circle)
      }
    }.padding(2).background(ground, in: .circle).offset(x: d * 0.2 + 2, y: d * 0.2 + 2)
  }
  /// a symbol by its name, or a puzzle piece where this device has none of that name. Asked once for each: the bar is drawn often
  @MainActor public static func known(_ name: String) -> String { if let k = seen[name] { return k }; let k = Symbols.has(name) ? name : "puzzlepiece"; seen[name] = k; return k }
  @MainActor private static var seen: [String: String] = [:]
}
extension PackColour {
  /// white signs stand on it (3 to 1), and white words (4.5 to 1)
  public var fill: Color { Self.fills[self]! }
  public var underWords: Color { Self.grounds[self]! }
  private static let fills = Dictionary(uniqueKeysWithValues: allCases.map { ($0, RGB($0.hex).holdingWhite(3).color) }), grounds = Dictionary(uniqueKeysWithValues: allCases.map { ($0, RGB($0.hex).holdingWhite(4.5).color) })
}

/// How wide words are in a system font, without laying them out: for what has to know before it is drawn how much of it has room. Each is measured once
@MainActor public enum Ruler {
  private static var known: [String: CGFloat] = [:]
  public static func width(_ words: String, _ size: CGFloat, _ weight: Font.Weight = .regular) -> CGFloat {
    let heavy = [Font.Weight.regular, .medium, .semibold, .bold].firstIndex(of: weight) ?? 0, key = "\(size) \(heavy) \(words)"
    if let w = known[key] { return w }
    #if os(macOS)
    let font = NSFont.systemFont(ofSize: size, weight: [.regular, .medium, .semibold, .bold][heavy])
    #else
    let font = UIFont.systemFont(ofSize: size, weight: [.regular, .medium, .semibold, .bold][heavy])
    #endif
    if known.count > 4000 { known = [:] }
    let wide = (words as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    known[key] = wide
    return wide
  }
  public static func width(_ words: String, _ r: Role) -> CGFloat { width(words, r.size, r.weight) }
}
