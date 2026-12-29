import OracleCore
import OracleKit
import SwiftUI

/// the main window: teams, list, chat (or a page in its place), side panel, and what floats over them
struct Root: View {
  @Bindable var nav: Nav
  @AppStorage("listWidth") private var listWidth = 280.0
  @AppStorage("panelWidth") private var panelWidth = 340.0
  var body: some View {
    GeometryReader { g in
      let p = PanePlan.fit(g.size.width, hidden: nav.listHidden, teams: !nav.store.teams.isEmpty, list: listWidth, panel: nav.panel == nil ? 0 : panelWidth)
      HStack(spacing: 0) {
        if p.rail { TeamRail(nav: nav).frame(width: PanePlan.railWidth).background(T.side) }
        if p.list > 0 {
          ChatList(nav: nav, width: p.list, compact: p.compact, teamMenu: p.teamMenu).frame(width: p.list).background(T.side)
          PaneDivider(width: $listWidth, range: 80...360, normal: 280, line: T.edge, thickness: 0.5)
        }
        page(p).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
        if nav.panel != nil, !p.floats {
          PaneDivider(width: $panelWidth, range: 320...420, normal: 340, fromRight: true, line: T.edge, thickness: 0.5)
          SidePanel(nav: nav).frame(width: p.panel)
        }
      }
      .overlay(alignment: .trailing) { FloatingPanel(nav: nav, width: p.floats ? min(p.panel, g.size.width - 80) : nil) }
    }
    .modifier(OverWindow(nav: nav))
    .ignoresSafeArea()
  }
  @ViewBuilder private func page(_ p: PanePlan) -> some View {
    let alone = p.list == 0
    switch nav.page {
    case .chat, .places, .screen, .all: ChatView(nav: nav, lead: alone ? 84 : 0, showsList: alone)
    case .tasks: TasksPage(nav: nav).modifier(BesideLights(nav: nav, alone: alone))
    case .new: NewChatPage(nav: nav).modifier(BesideLights(nav: nav, alone: alone))
    // for pictures only: their real place is the menu bar and the settings window
    case .menu: MenuBarPanel(nav: nav).clipShape(.rect(cornerRadius: 12)).shadow(radius: 12).frame(maxWidth: .infinity, maxHeight: .infinity)
    case .settings: SettingsView().clipShape(.rect(cornerRadius: 12)).shadow(radius: 12).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

/// a chat in a window of its own: no list
struct ChatWindow: View {
  let nav: Nav
  @AppStorage("panelWidth") private var panelWidth = 340.0
  var body: some View {
    GeometryReader { g in
      let floats = g.size.width - panelWidth < PanePlan.chatMin
      HStack(spacing: 0) {
        ChatView(nav: nav, lead: 84).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
        if nav.panel != nil, !floats {
          PaneDivider(width: $panelWidth, range: 320...420, normal: 340, fromRight: true, line: T.edge, thickness: 0.5)
          SidePanel(nav: nav).frame(width: panelWidth)
        }
      }
      .overlay(alignment: .trailing) { FloatingPanel(nav: nav, width: floats ? min(panelWidth, g.size.width - 48) : nil) }
    }
    .modifier(OverWindow(nav: nav))
    .ignoresSafeArea()
    .frame(minWidth: 420, minHeight: 420)
    .trafficLights(x: 16, y: 26)
  }
}

/// who gets how much room. A narrow window first lets the side panel float, then turns the team rail into a menu (nothing
/// is lost by that), then takes width from the list. The chat keeps at least 440.
struct PanePlan {
  static let railWidth: CGFloat = 56, chatMin: CGFloat = 440
  var rail = false, teamMenu = false, list: CGFloat = 0, compact = false, panel: CGFloat = 0, floats = false

  static func fit(_ total: CGFloat, hidden: Bool, teams: Bool, list wish: Double, panel: Double) -> PanePlan {
    var p = PanePlan()
    p.panel = panel
    guard !hidden else { p.floats = panel > 0 && total - panel < chatMin; return p }
    // dragged very narrow, the list becomes a column of faces
    p.compact = wish < 170
    p.rail = teams
    func listWidth() -> CGFloat { p.compact ? (p.rail ? 68 : 84) : max(240, wish) }
    func rest() -> CGFloat { total - (p.rail ? railWidth : 0) - listWidth() - (p.floats ? 0 : panel) }
    if panel > 0, rest() < chatMin { p.floats = true }
    if p.rail, rest() < chatMin { p.rail = false; p.teamMenu = true }
    p.list = listWidth()
    if !p.compact, rest() < chatMin { p.list = max(240, p.list - (chatMin - rest())) }
    return p
  }
}

private struct SidePanel: View {
  let nav: Nav
  var body: some View {
    Group {
      switch nav.panel {
      case .details: DetailsPanel(nav: nav)
      case .needs: NeedsPanel(nav: nav)
      case nil: EmptyView()
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.panel)
  }
}

/// the same panel over the chat's right edge, when the window has no room for one more pane
private struct FloatingPanel: View {
  let nav: Nav, width: CGFloat?
  var body: some View {
    ZStack(alignment: .trailing) {
      if let width, nav.panel != nil {
        SidePanel(nav: nav).frame(width: width).clipShape(.rect(cornerRadius: 16, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5))
          .shadow(color: .black.opacity(0.18), radius: 20, y: 6).padding(8)
          .transition(.move(edge: .trailing).combined(with: .opacity))
      }
    }.moves(.easeOut(duration: 0.22), nav.panel)
  }
}

/// a page that starts at the window's left edge (list hidden) begins under the window's buttons
private struct BesideLights: ViewModifier {
  let nav: Nav, alone: Bool
  func body(content: Content) -> some View {
    VStack(spacing: 0) {
      if alone { HStack { ShowList(nav: nav).padding(.leading, 84); Spacer() }.frame(height: 52).background(Color.clear.dragsWindow()) }
      content
    }
  }
}
struct ShowList: View {
  let nav: Nav
  var body: some View { RoundButton(symbol: "sidebar.left", words: L("แสดงรายชื่อ ⌃⌘S", "Show the list ⌃⌘S")) { nav.listHidden = false } }
}

/// what lies over the whole window: the search and the dialogs, with everything behind them darkened
private struct OverWindow: ViewModifier {
  let nav: Nav
  func body(content: Content) -> some View {
    content.overlay {
      ZStack {
        if nav.palette || nav.sheet != nil {
          Button { nav.escape() } label: { Color.black.opacity(T.scrim).contentShape(Rectangle()) }.buttonStyle(StillPress()).accessibilityHidden(true).transition(.opacity)
        }
        if let s = nav.sheet { SheetView(nav: nav, sheet: s).transition(.scale(scale: 0.96).combined(with: .opacity)) }
        if nav.palette {
          GeometryReader { g in PaletteView(nav: nav).frame(maxWidth: .infinity).padding(.top, g.size.height * 0.14) }
            .transition(.scale(scale: 0.98, anchor: .top).combined(with: .opacity))
        }
      }.moves(.easeOut(duration: 0.16), nav.palette).moves(.easeOut(duration: 0.16), nav.sheet)
    }
    // Esc when the cursor is in no field: fields answer it themselves, before this one hears of it
    .background { Button("") { nav.escape() }.keyboardShortcut(.cancelAction).buttonStyle(.plain).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
  }
}
