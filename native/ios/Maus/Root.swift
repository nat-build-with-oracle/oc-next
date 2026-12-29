import OracleCore
import OracleKit
import SwiftUI

/// the window: list and chat, the details beside them where there is room, and one sheet for everything that lies over them
struct Root: View {
  let nav: Nav
  /// an open iPhone Duo held upright has room for both columns, but not for a wide list
  @State private var isTight = false
  var body: some View {
    Shell(nav: nav, sideWidth: isTight ? 300 : 330) { ListView(nav: nav) } main: { id in ChatView(nav: nav, id: id).toolbar { OthersWait(nav: nav, id: id) } } empty: { ChatNone(nav: nav) } beside: { p in
      NavigationStack { PanelView(nav: nav, panel: p) }.environment(\.closes, Closer(nav: nav, layer: nil))
    }
    .onGeometryChange(for: Bool.self) { $0.size.width < 700 } action: { isTight = $0 }
    .sheets(nav)
  }
}

extension View {
  /// on the root of a window, once
  fileprivate func sheets(_ nav: Nav) -> some View {
    layers(nav) { layer in
      NavigationStack { SheetView(nav: nav, layer: layer) }.environment(\.closes, Closer(nav: nav, layer: layer)).tint(T.accent)
        .presentationBackground(T.side).presentationDetents(layer.isShort ? [.medium, .large] : [.large])
    }.tint(T.accent)
  }
}
extension Nav.Layer {
  /// only a name is short enough to leave the chat in sight
  fileprivate var isShort: Bool { if case .form(.rename) = self { return true }; return false }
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
    case .palette: PaletteView(nav: nav)
    case .page(.new): NewChatView(nav: nav)
    case .page(.settings): SettingsView()
    case .page: TasksView(nav: nav)
    case .form(.newGroup): GroupForm(nav: nav)
    case .form(.newJob(let c)): JobForm(nav: nav, chat: c)
    case .form(.rename(let id)): RenameForm(nav: nav, id: id)
    case .form(.look(let id)): if let c = nav.store.chat(id) { LookForm(nav: nav, chat: c) }
    case .form: EmptyView()
    }
  }
}
