import OracleCore
import SwiftUI

/// what the field does with keys it does not use itself; true = done
public struct ComposerKeys {
  public var send: () -> Void
  /// ↑ in an empty field
  public var up: () -> Bool = { false }
  /// ← → in an empty field: -1, 1
  public var side: (Int) -> Bool = { _ in false }
  public var escape: () -> Bool = { false }
  /// 1...9 in an empty field: a menu card takes them
  public var digit: (Int) -> Bool = { _ in false }
  /// ↑ ↓ return tab while a list of names is open
  public var pick: (Pick) -> Bool = { _ in false }
  public enum Pick { case up, down, take }
  /// another list than that of the names after an @ is open, and takes those keys
  public var lists: () -> Bool = { false }
  public init(send: @escaping () -> Void) { self.send = send }
  /// what goes into the field at this place: an "@" calls somebody only after a space
  static func spaced(_ s: String, in text: String, at place: Int) -> String {
    guard s.hasPrefix("@"), place > 0, place <= (text as NSString).length else { return s }
    if let u = UnicodeScalar((text as NSString).character(at: place - 1)), CharacterSet.whitespacesAndNewlines.contains(u) { return s }
    return " " + s
  }
}

/// the ⌘K list (or any other list under a KeyField): words, the chosen line, and what the keys do. The look only draws it.
@MainActor @Observable public final class PaletteModel {
  public var words = "" { didSet { if words != oldValue { index = 0 } } }
  public private(set) var index = 0
  @ObservationIgnored private let make: (String) -> [PaletteSection]
  @ObservationIgnored private let close: () -> Void
  /// ⌘K itself
  public convenience init(_ nav: Nav) { self.init(close: { nav.palette = false; nav.focus.take() }) { nav.paletteSections($0) } }
  /// another list, for example whom to write to
  public init(close: @escaping () -> Void, _ make: @escaping (String) -> [PaletteSection]) { self.close = close; self.make = make }
  public var sections: [PaletteSection] { make(words) }
  private var items: [PaletteItem] { sections.flatMap(\.items) }
  /// the line that Return takes
  public var chosen: String? { let i = items; return i.isEmpty ? nil : i[min(index, i.count - 1)].id }
  /// the pointer moved onto a line
  public func point(at id: String) { if let i = items.firstIndex(where: { $0.id == id }), i != index { index = i } }
  /// give this to the KeyField
  public func key(_ k: KeyField.Key) -> Bool {
    let n = items.count
    switch k {
    case .up: if n > 0 { index = (min(index, n - 1) + n - 1) % n }; return true
    case .down: if n > 0 { index = (min(index, n - 1) + 1) % n }; return true
    case .take: if n > 0 { items[min(index, n - 1)].run() }; return true
    case .escape: if words.isEmpty { close() } else { words = "" }; return true
    case .backspaceOnEmpty: return false
    }
  }
}
