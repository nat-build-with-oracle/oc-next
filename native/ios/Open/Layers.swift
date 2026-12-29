import OracleCore
import OracleKit
import SwiftUI

/// whatever lies over the chat, as the one sheet of this window
struct LayerView: View {
  let nav: Nav, layer: Nav.Layer
  var body: some View {
    Group {
      switch layer {
      case .form(.newGroup): GroupForm(nav: nav)
      case .form(.newJob(let from)): JobForm(nav: nav, from: from)
      case .form(.rename(let id)): RenameForm(nav: nav, id: id)
      case .form(.look(let id)): LookForm(nav: nav, id: id)
      case .form: EmptyView()
      case .palette: PaletteView(nav: nav, close: nav.closeLayers)
      // an iPad has room for both sides of these two
      case .page(.tasks): TasksView(nav: nav, close: nav.closeLayers).presentationSizing(.page)
      case .page(.settings): SettingsView(nav: nav, close: nav.closeLayers)
      case .page: NewChatView(nav: nav, close: nav.closeLayers)
      case .panel(.needs): NeedsView(nav: nav, close: nav.closeLayers).presentationSizing(.page)
      case .panel(.details): DetailsView(nav: nav, close: nav.closeLayers).modifier(HalfFirst())
      }
    }.tint(T.accentText).presentationBackground(T.page)
  }
}

/// half of the screen first, so that the chat behind it stays in sight. Very large letters need all of it
private struct HalfFirst: ViewModifier {
  @Environment(\.dynamicTypeSize) private var reader
  func body(content: Content) -> some View { content.presentationDetents(reader.isAccessibilitySize ? [.large] : [.medium, .large]) }
}

/// the same pages as a column beside the chat, where there is room for three
struct Beside: View {
  let nav: Nav, panel: Nav.Panel
  var body: some View {
    let close = { nav.panel = nil }
    switch panel {
    case .details: DetailsView(nav: nav, close: close)
    case .needs: NeedsView(nav: nav, close: close)
    }
  }
}
