import OracleCore
import OracleKit
import SwiftUI

extension EnvironmentValues {
  /// room at the left of the chat's header for the window's three buttons, when no list stands there
  @Entry var lightsRoom: CGFloat = 0
  /// a chat in a window of its own: it has no list to bring back
  @Entry var isOwnWindow = false
}

/// the main window: list, chat (or a page in its place), side panel, and what floats over them.
/// Too narrow for all: the side panel floats over the chat first, then the list gets narrower.
struct Root: View {
  @Bindable var nav: Nav
  @AppStorage("listWidth") private var listWidth = 280.0
  @AppStorage("panelWidth") private var panelWidth = 320.0
  private static let chat = 424.0

  var body: some View {
    GeometryReader { g in
      let w = g.size.width
      let list = nav.listHidden ? 0 : min(listWidth, max(240, w - Self.chat - 1))
      let docked = nav.panel != nil && w >= list + panelWidth + Self.chat + 2
      HStack(spacing: 0) {
        if !nav.listHidden {
          ChatList(nav: nav).frame(width: list).background(T.side)
          PaneDivider(width: $listWidth, range: 240...max(240, min(400, w - Self.chat - 1 - (docked ? panelWidth + 1 : 0))), normal: 280, line: T.line)
        }
        page.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page).environment(\.lightsRoom, nav.listHidden ? 74 : 0)
        if docked {
          PaneDivider(width: $panelWidth, range: 280...max(280, min(440, w - list - Self.chat - 2)), normal: 320, fromRight: true, line: T.line)
          panel.frame(width: panelWidth).background(T.panel)
        }
      }
      .overlay(alignment: .trailing) {
        if nav.panel != nil, !docked {
          panel.frame(width: min(panelWidth, w - 40)).background(T.panel).clipShape(.rect(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1)).floating().padding(8)
        }
      }
      // what lies behind a dialog cannot be reached, by a screen reader neither
      .accessibilityHidden(nav.palette || nav.sheet != nil)
      .overlay { over }
    }
    .ignoresSafeArea().onExitCommand { nav.escape() }
  }

  @ViewBuilder private var page: some View {
    switch nav.page {
    case .chat, .places, .screen, .all: ChatView(nav: nav)
    case .tasks: beside { TasksPage(nav: nav) }
    case .new: beside { NewChatPage(nav: nav) }
    // for pictures only: their real place is the menu bar and the settings window
    case .menu: MenuBarPanel(nav: nav).clipShape(.rect(cornerRadius: 12)).shadow(radius: 12).frame(maxWidth: .infinity, maxHeight: .infinity)
    case .settings: SettingsView().clipShape(.rect(cornerRadius: 12)).shadow(radius: 12).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
  /// without the list the window's buttons would sit on the page's own header: a strip of its own keeps them apart
  @ViewBuilder private func beside<P: View>(@ViewBuilder _ page: () -> P) -> some View {
    VStack(spacing: 0) {
      if nav.listHidden { HStack { ShowList(nav: nav); Spacer() }.padding(.leading, 84).frame(height: 52).background { Color.clear.dragsWindow() } }
      page().frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
  @ViewBuilder private var panel: some View {
    switch nav.panel {
    case .details: DetailsPanel(nav: nav)
    case .needs: NeedsPanel(nav: nav)
    case nil: EmptyView()
    }
  }
  /// dialogs and ⌘K, over a darkened window
  private var over: some View {
    ZStack {
      if nav.palette || nav.sheet != nil {
        Color.black.opacity(T.scrim).contentShape(Rectangle()).onTapGesture { nav.escape() }.accessibilityHidden(true).transition(.opacity)
      }
      if let s = nav.sheet { SheetView(nav: nav, sheet: s).frame(maxWidth: .infinity, maxHeight: .infinity).transition(.opacity) }
      if nav.palette { VStack(spacing: 0) { PaletteView(nav: nav); Spacer(minLength: 0) }.padding(.top, 96).transition(.scale(scale: 0.98).combined(with: .opacity)) }
    }.moves(.easeOut(duration: 0.14), nav.palette).moves(.easeOut(duration: 0.14), nav.sheet)
  }
}

/// brings a hidden list back
struct ShowList: View {
  let nav: Nav
  var body: some View { IconButton(symbol: "sidebar.left", words: L("แสดงรายชื่อ ⌃⌘S", "Show the list ⌃⌘S")) { nav.listHidden = false } }
}

/// a chat in a window of its own: no list
struct ChatWindow: View {
  let nav: Nav
  @AppStorage("panelWidth") private var panelWidth = 320.0
  var body: some View {
    GeometryReader { g in
      let docked = g.size.width >= panelWidth + 426
      HStack(spacing: 0) {
        ChatView(nav: nav).frame(maxWidth: .infinity, maxHeight: .infinity)
        if nav.panel != nil, docked { Rectangle().fill(T.line).frame(width: 1); panel.frame(width: panelWidth) }
      }
      .overlay(alignment: .trailing) {
        if nav.panel != nil, !docked {
          panel.frame(width: min(panelWidth, g.size.width - 40)).background(T.panel).clipShape(.rect(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1)).floating().padding(8)
        }
      }
      .overlay { if let s = nav.sheet { Color.black.opacity(T.scrim).onTapGesture { nav.escape() }; SheetView(nav: nav, sheet: s) } }
    }
    .background(T.page).environment(\.lightsRoom, 74).environment(\.isOwnWindow, true)
    .frame(minWidth: 480, minHeight: 480).ignoresSafeArea().trafficLights(x: 18, y: 26).onExitCommand { nav.escape() }
  }
  @ViewBuilder private var panel: some View { if nav.panel == .needs { NeedsPanel(nav: nav) } else { DetailsPanel(nav: nav) } }
}
