import OracleCore
import OracleKit
import SwiftUI

/// The window: whom one can talk to, the chat, and beside it what the chat is about, where there is room for three. Everything else is one sheet
struct Root: View {
  let nav: Nav
  @State private var isTight = false
  /// the details stand beside the chat wherever there is room for them, as on the Mac, until somebody closes them
  @AppStorage("panel") private var wants = true
  /// the app itself opens or closes them now, because the window has got another width: that is nobody's wish
  @State private var turns = false
  var body: some View {
    Shell(nav: nav, sideWidth: isTight ? 300 : 340) { ListView(nav: nav) } main: { id in ChatView(nav: nav, id: id) } empty: { ChatNone(nav: nav) } beside: { p in
      NavigationStack { PanelView(nav: nav, panel: p) }.environment(\.closes, Closer(nav: nav, layer: nil))
    }
    .onGeometryChange(for: Bool.self) { $0.size.width < 700 } action: { isTight = $0 }
    .layers(nav) { layer in
      NavigationStack { SheetView(nav: nav, layer: layer) }.environment(\.closes, Closer(nav: nav, layer: layer)).tint(T.accent).presentationBackground(T.side).presentationDetents([.large])
    }
    .tint(T.accent)
    // the terminal stands in the place of the messages, and the search is in the list
    .onAppear { nav.ownPages = [.screen]; nav.ownsPalette = true }
    .onGeometryChange(for: Bool.self) { $0.size.width >= 1100 } action: { room in
      // (a picture shows what its script says)
      guard !Boot.shared.isStage else { return }
      turns = true
      // once the shell knows whether they are a column or a sheet
      Task { nav.panel = room && wants ? .details : nil; try? await Task.sleep(for: .seconds(0.3)); turns = false }
    }
    .onChange(of: nav.panel) { if !turns, !nav.panelIsLayer, nav.panel != .needs, !Boot.shared.isStage { wants = nav.panel != nil } }
    // somebody one looked at stands in the list of lately, too
    .onChange(of: nav.chat, initial: true) { if let b = Here.board.body(nav.chat), let s = Here.board.soul(of: nav.chat), Talked.time(b, nav.current, in: s) == 0 { Talked.touch(b) } }
  }
}

private struct PanelView: View {
  let nav: Nav, panel: Nav.Panel
  var body: some View { switch panel { case .details: DetailsView(nav: nav); case .needs: NeedsView(nav: nav) } }
}
private struct SheetView: View {
  let nav: Nav, layer: Nav.Layer
  var body: some View {
    switch layer {
    case .panel(let p): PanelView(nav: nav, panel: p)
    case .page(.settings): SettingsView(nav: nav)
    case .page where nav.about == Casts.page: CastPage(nav: nav)
    default: PlacesPage(nav: nav)
    }
  }
}

extension Here {
  /// a chat as the parts of a chat view want it: called and coloured as its oracle
  static func dress(_ c: Chat) -> Chat {
    guard let s = board.soul(of: c.id) else { return c }
    var c = c
    (c.name, c.about, c.face) = (s.name, s.name, face(s))
    return c
  }
}
extension Nav {
  /// marked in the list: only where the chat stands beside it
  func isOpen(_ id: ChatID) -> Bool { isSplit && chat == id }
  var isSearching: Bool { !words.trimmingCharacters(in: .whitespaces).isEmpty }
  func speaker(_ c: Chat) -> String { Here.board.soul(of: c.id)?.name ?? Say.speaker(c) }
}
extension T {
  /// the same as a mark, not as words
  static let needsDot = Color(light: "#E08600", dark: "#FF9F0A")
  /// herdr's colours for a pane at work, and for one that has finished
  static let working = Color(light: "#A86400", dark: "#E5B454"), done = Color(light: "#0B7682", dark: "#5CC3CE")
}

/// "v26.12.27-alpha.2130", as it was built; nil from Xcode
enum AppVersion { static let text = (Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String).flatMap { $0.isEmpty ? nil : $0 } }
