import OracleCore
import OracleKit
import SwiftUI

/// lines for a list of our own (whom to write to, who does a task). The kit's PaletteItem and PaletteSection cannot be
/// made outside the kit yet, so a line is a copy of one of ⌘K's commands, which are always there, with everything replaced.
@MainActor enum PaletteMake {
  private static var kept: PaletteSection?
  private static func pattern(_ nav: Nav) -> PaletteSection? { if kept == nil { kept = nav.paletteSections("").first { !$0.items.isEmpty } }; return kept }
  static func maker(_ nav: Nav) -> (String, String, String, Face?, String?, String?, @escaping @MainActor () -> Void) -> PaletteItem? {
    let one = pattern(nav)?.items.first
    return { id, title, hint, face, symbol, keys, run in
      guard var i = one else { return nil }
      i.id = id; i.title = title; i.hint = hint; i.face = face; i.symbol = symbol; i.keys = keys; i.run = run
      return i
    }
  }
  static func section(_ title: String, _ items: [PaletteItem], _ nav: Nav) -> PaletteSection? {
    guard !items.isEmpty, var s = pattern(nav) else { return nil }
    s.title = title; s.items = items
    return s
  }
}
