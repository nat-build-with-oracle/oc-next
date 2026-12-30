import OracleCore
import OracleKit
import SwiftUI

/// the main window: whom one can talk to, the chat (or all chats of one oracle in its place), and beside it what the chat is about: its
/// terminal, its place. In a narrow window that panel lies over the chat, and only when it is called
struct Root: View {
  @Bindable var nav: Nav
  @AppStorage("list") private var wish = 276.0
  @AppStorage("panelWidth") private var panelWidth = 340.0
  /// the panel stands beside the chat wherever there is room for it
  @AppStorage("panel") private var wants = true
  static let chatMin: CGFloat = 440
  var body: some View {
    GeometryReader { g in
      // a narrow window takes from the list first, the chat keeps its room
      let list = nav.listHidden ? 0 : max(248, min(wish, g.size.width - Self.chatMin)), room = g.size.width - list - panelWidth >= Self.chatMin
      HStack(spacing: 0) {
        if list > 0 {
          ChatList(nav: nav).frame(width: list).background(T.side)
          PaneDivider(width: $wish, range: 248...380, normal: 276, line: T.edge, thickness: 0.5)
        }
        page(alone: list == 0).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page).overlay(alignment: .top) { PluginNews(nav: nav) }
        if nav.panel != nil, room {
          PaneDivider(width: $panelWidth, range: 300...520, normal: 340, fromRight: true, line: T.edge, thickness: 0.5)
          DetailsPanel(nav: nav).frame(width: panelWidth)
        }
      }
      .overlay(alignment: .trailing) { FloatingPanel(nav: nav, width: room ? nil : min(panelWidth, g.size.width - 80)) }
      .overlay { Dialog(nav: nav) }
      .onChange(of: room, initial: true) {
        nav.panelStays = room
        // (a picture shows what its script says)
        if !Boot.shared.isStage { nav.panel = room && wants ? .details : nil }
      }
      .onChange(of: nav.panel) { if room, !Boot.shared.isStage { wants = nav.panel != nil } }
    }
    .background { EscapeKey(nav: nav) }
    // the search is in the list
    .onChange(of: nav.palette) { if nav.palette, nav.listHidden { nav.listHidden = false } }
    .ignoresSafeArea()
  }
  @ViewBuilder private func page(alone: Bool) -> some View {
    let lead: CGFloat = alone ? 74 : 0
    switch nav.page {
    case .places where nav.about == Casts.page: CastPage(nav: nav, lead: lead, showsList: alone)
    case .places: PlacesPage(nav: nav, lead: lead, showsList: alone)
    case .chat, .tasks, .new, .screen, .all: ChatView(nav: nav, lead: lead, showsList: alone)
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
      let room = g.size.width - panelWidth >= Root.chatMin
      HStack(spacing: 0) {
        Group { if nav.page == .places, nav.about == Casts.page { CastPage(nav: nav, lead: 84, showsList: false) } else if nav.page == .places { PlacesPage(nav: nav, lead: 84, showsList: false) } else { ChatView(nav: nav, lead: 84) } }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
        if nav.panel != nil, room {
          PaneDivider(width: $panelWidth, range: 300...520, normal: 340, fromRight: true, line: T.edge, thickness: 0.5)
          DetailsPanel(nav: nav).frame(width: panelWidth)
        }
      }
      .overlay(alignment: .trailing) { FloatingPanel(nav: nav, width: room ? nil : min(panelWidth, g.size.width - 48)) }
      .overlay { Dialog(nav: nav) }
      .onChange(of: room, initial: true) { nav.panelStays = room }
    }
    .background { EscapeKey(nav: nav) }
    // the search is in the main window
    .onChange(of: nav.palette) { if nav.palette { nav.palette = false; Boot.showMain(); Boot.shared.nav.palette = true } }
    .ignoresSafeArea().frame(minWidth: 420, minHeight: 420).trafficLights(x: 16, y: 30)
  }
}

/// the same panel over the chat's right edge, when the window has no room for one more pane
private struct FloatingPanel: View {
  let nav: Nav, width: CGFloat?
  var body: some View {
    ZStack(alignment: .trailing) {
      if let width, nav.panel != nil {
        DetailsPanel(nav: nav).frame(width: width).clipShape(.rect(cornerRadius: 16, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5))
          .shadow(color: .black.opacity(0.18), radius: 20, y: 6).padding(8)
          .transition(.move(edge: .trailing).combined(with: .opacity))
      }
    }.moves(.easeOut(duration: 0.22), nav.panel)
  }
}

/// a dialog, and the window behind it darker. (A click beside it closes it only while nothing is written in it)
private struct Dialog: View {
  let nav: Nav
  var body: some View {
    ZStack {
      if let s = nav.sheet {
        Color.black.opacity(0.28).contentShape(Rectangle()).onTapGesture { if case .close = s { nav.sheet = nil } }.accessibilityHidden(true)
        SheetView(nav: nav, sheet: s).transition(.scale(scale: 0.97).combined(with: .opacity))
      }
    }.moves(.easeOut(duration: 0.16), nav.sheet)
  }
}

struct ShowList: View {
  let nav: Nav
  var body: some View { RoundButton(symbol: "sidebar.left", words: L("แสดงรายชื่อ ⌃⌘S", "Show the list ⌃⌘S"), size: 30) { nav.listHidden = false } }
}

/// Esc when the cursor is in no field: fields answer it themselves, before this one hears of it
private struct EscapeKey: View {
  let nav: Nav
  var body: some View { Button("") { nav.escape() }.keyboardShortcut(.cancelAction).buttonStyle(.plain).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
}
