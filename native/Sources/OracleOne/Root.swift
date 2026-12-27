import OracleCore
import OracleKit
import SwiftUI

/// the main window: whom one can talk to, and the chat (or all chats of one oracle in its place). Nothing lies over either
struct Root: View {
  @Bindable var nav: Nav
  @AppStorage("list") private var wish = 276.0
  static let chatMin: CGFloat = 440
  var body: some View {
    GeometryReader { g in
      // a narrow window takes from the list first, the chat keeps its room
      let list = nav.listHidden ? 0 : max(248, min(wish, g.size.width - Self.chatMin))
      HStack(spacing: 0) {
        if list > 0 {
          ChatList(nav: nav).frame(width: list).background(T.side)
          PaneDivider(width: $wish, range: 248...380, normal: 276, line: T.edge, thickness: 0.5)
        }
        page(alone: list == 0).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
      }
    }
    .background { EscapeKey(nav: nav) }
    // the search is in the list
    .onChange(of: nav.palette) { if nav.palette, nav.listHidden { nav.listHidden = false } }
    .ignoresSafeArea()
  }
  @ViewBuilder private func page(alone: Bool) -> some View {
    let lead: CGFloat = alone ? 74 : 0
    switch nav.page {
    case .places: PlacesPage(nav: nav, lead: lead, showsList: alone)
    case .chat, .tasks, .new, .screen: ChatView(nav: nav, lead: lead, showsList: alone)
    // for pictures only: their real place is the menu bar and the settings window
    case .menu: MenuBarPanel(nav: nav).clipShape(.rect(cornerRadius: 12)).shadow(radius: 12).frame(maxWidth: .infinity, maxHeight: .infinity)
    case .settings: SettingsView().clipShape(.rect(cornerRadius: 12)).shadow(radius: 12).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

/// a chat in a window of its own: no list
struct ChatWindow: View {
  let nav: Nav
  var body: some View {
    Group { if nav.page == .places { PlacesPage(nav: nav, lead: 84, showsList: false) } else { ChatView(nav: nav, lead: 84) } }
      .background(T.page).background { EscapeKey(nav: nav) }
      // the search is in the main window
      .onChange(of: nav.palette) { if nav.palette { nav.palette = false; Boot.showMain(); Boot.shared.nav.palette = true } }
      .ignoresSafeArea().frame(minWidth: 420, minHeight: 420).trafficLights(x: 16, y: 30)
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
