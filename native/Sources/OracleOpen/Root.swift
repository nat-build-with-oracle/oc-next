import OracleCore
import OracleKit
import SwiftUI

/// the main window: rail, list, chat (or a page in its place), side panel, and what floats over them
struct Root: View {
  @Bindable var nav: Nav
  @AppStorage("listWidth") private var listWidth = 280.0
  @AppStorage("panelWidth") private var panelWidth = 320.0

  var body: some View {
    GeometryReader { g in
      let p = Panes(width: g.size.width, list: listWidth, panel: panelWidth, listHidden: nav.listHidden, hasPanel: nav.panel != nil)
      HStack(spacing: 0) {
        if p.rail > 0 { Rail(nav: nav).frame(width: p.rail) }
        if p.list > 0 {
          ChatList(nav: nav, width: p.list, hasRail: p.rail > 0).frame(width: p.list).background(T.side)
          if p.compact { Rectangle().fill(T.line).frame(width: 1) } else { PaneDivider(width: $listWidth, range: 240...400, normal: 280, line: T.line) }
        }
        page(p).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
        if p.docked { SidePanel(nav: nav, width: $panelWidth, floats: false) }
      }
      .overlay(alignment: .trailing) { if nav.panel != nil, !p.docked { SidePanel(nav: nav, width: .constant(min(panelWidth, g.size.width - 40)), floats: true) } }
      .animation(nil, value: g.size.width)
    }
    .background(T.page)
    .layers(nav)
    .ignoresSafeArea()
  }

  @ViewBuilder private func page(_ p: Panes) -> some View {
    // with no rail and no list the window's three buttons lie over this pane
    let bare = p.rail == 0 && p.list == 0
    switch nav.page {
    case .chat, .places, .screen, .all: ChatView(nav: nav, lead: bare ? 78 : 0)
    case .tasks: TasksPage(nav: nav).padding(.top, bare ? 38 : 0)
    case .new: NewChatPage(nav: nav).padding(.top, bare ? 38 : 0)
    // for pictures only: their real place is the menu bar and the settings window
    case .menu: MenuBarPanel(nav: nav).clipShape(.rect(cornerRadius: 12)).shadow(radius: 12)
    case .settings: SettingsView().clipShape(.rect(cornerRadius: 12)).shadow(radius: 12)
    }
  }
}

/// who gives way when the window gets narrow: first the side panel floats, then the list shrinks, then it shows faces
/// only, then the rail goes (its tiles move into a menu over the list). The chat never gets less than 424.
struct Panes: Equatable {
  var rail: CGFloat, list: CGFloat, compact: Bool, docked: Bool
  static let chat: CGFloat = 424, narrow: CGFloat = 88
  init(width: CGFloat, list want: CGFloat, panel: CGFloat, listHidden: Bool, hasPanel: Bool) {
    rail = width < 680 ? 0 : 72
    compact = width < 816
    list = listHidden ? 0 : compact ? Self.narrow : min(want, max(240, width - rail - Self.chat))
    docked = hasPanel && width - rail - list - panel >= Self.chat
  }
}

/// details or "waiting for you": a column when there is room, else a card over the chat
struct SidePanel: View {
  let nav: Nav
  @Binding var width: Double
  let floats: Bool
  var body: some View {
    HStack(spacing: 0) {
      if !floats { PaneDivider(width: $width, range: 280...400, normal: 320, fromRight: true, line: T.line) }
      Group {
        switch nav.panel {
        case .needs: NeedsPanel(nav: nav)
        default: DetailsPanel(nav: nav)
        }
      }
      .frame(width: width).frame(maxHeight: .infinity).background(T.panel)
      .clipShape(.rect(cornerRadius: floats ? 14 : 0, style: .continuous))
      .overlay { if floats { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.strongLine) } }
      .shadow(color: .black.opacity(floats ? 0.22 : 0), radius: 24, y: 8)
      .padding(floats ? 8 : 0)
    }
    .transition(floats ? .move(edge: .trailing).combined(with: .opacity) : .identity)
  }
}

extension View {
  /// the dialogs and ⌘K over a darkened window; Esc closes the top-most thing, wherever the cursor is
  func layers(_ nav: Nav) -> some View {
    overlay {
      ZStack(alignment: .top) {
        HiddenNote(nav: nav).padding(.bottom, 84).padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).moves(.easeOut(duration: 0.16), JustHidden.shared.chat?.id)
        if nav.palette || nav.sheet != nil {
          Color.black.opacity(T.scrim).contentShape(Rectangle()).onTapGesture { nav.escape() }.accessibilityHidden(true).transition(.opacity)
        }
        if let s = nav.sheet { SheetView(nav: nav, sheet: s).padding(16).frame(maxWidth: .infinity, maxHeight: .infinity) }
        if nav.palette { GeometryReader { g in PaletteView(nav: nav).padding(.horizontal, 16).frame(maxWidth: .infinity).padding(.top, g.size.height * 0.14) } }
      }
      .moves(.easeOut(duration: 0.1), nav.palette).moves(.easeOut(duration: 0.1), nav.sheet)
    }
    .onExitCommand { nav.escape() }
  }
}
