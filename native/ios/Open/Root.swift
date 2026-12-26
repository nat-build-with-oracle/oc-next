import OracleCore
import OracleKit
import SwiftUI

/// Where one is. A narrow window shows four places as tabs, and the search beside them; with more width the same places stand
/// at the foot of the rail and open over the chat.
enum Spot: Hashable { case chats, waiting, tasks, settings, search }

struct Root: View {
  let nav: Nav
  @Environment(\.horizontalSizeClass) private var size
  /// the places are the system's tabs; false: they stand in the rail
  @State private var hasTabs = true
  /// the window has buttons of its own in the upper left corner: a small one on an iPad. A display's round corner is smaller than
  /// that. Asked here and not in the list: its bar, which comes for them, would change the answer
  @State private var hasButtons = false
  /// a phone on its side: the tabs are all its foot can take
  @State private var isLow = false
  var body: some View {
    let waits = nav.store.needsYou.count, runs = nav.store.jobs.filter { $0.state == .doing }.count
    // All tabs stay in the list all the time and the list and the chat live in the first one, whatever the width: a fold or a
    // turn moves nothing out of its place, so the cursor, the scroll and half a sentence stay where they are
    TabView(selection: Binding(get: { place }, set: open)) {
      Tab(L("แชท", "Chats"), systemImage: "bubble.left.and.bubble.right.fill", value: Spot.chats) {
        Shell(nav: nav, sideWidth: hasTabs ? 300 : 376, besideWidth: 340) { ListView(nav: nav, hasRail: !hasTabs, hasButtons: hasButtons, hasFoot: hasFoot) } main: { ChatView(nav: nav, id: $0) } empty: { NoChat(nav: nav) } beside: { Beside(nav: nav, panel: $0) }
          // inside a chat the text field has the foot of the screen
          .background(TabBar(shows: hasTabs && !(size == .compact && nav.isInChat && place == .chats), after: [waits, runs]))
      }
      Tab(L("รอคุณ", "Waiting"), systemImage: "hand.raised.fill", value: Spot.waiting) { NeedsView(nav: nav) }.badge(waits).accessibilityIdentifier(Mark.needs.rawValue)
      Tab(L("งาน", "Tasks"), systemImage: "checklist", value: Spot.tasks) { TasksView(nav: nav, hasFoot: hasFoot) }.badge(runs).accessibilityIdentifier(Mark.tasks.rawValue)
      Tab(L("ตั้งค่า", "Settings"), systemImage: "gearshape.fill", value: Spot.settings) { SettingsView(nav: nav) }.accessibilityIdentifier(Mark.settings.rawValue)
      Tab(value: Spot.search, role: .search) { SearchView(nav: nav) }.accessibilityIdentifier(Mark.search.rawValue)
    }
    .tabViewSearchActivation(.searchTabSelection)
    // the bar stays whole while one reads down a list: its numbers say who waits and what runs
    .tabBarMinimizeBehavior(.never).newFoot(nav, new)
    .layers(nav) { LayerView(nav: nav, layer: $0) }
    // the open iPhone Duo stands its bar at the side, where the finger found it before: there it stays, though it is wide
    .onGeometryChange(for: Bool.self) { g in g.size.width < 700 || max(g.safeAreaInsets.leading, g.safeAreaInsets.trailing) > 40 } action: { hasTabs = $0 }
    .onGeometryChange(for: Bool.self) { g in
      let corner = g.containerCornerInsets.topLeading, safe = g.safeAreaInsets
      return corner.width - safe.leading > 40 && corner.height - safe.top > 40
    } action: { hasButtons = $0 }
    .onGeometryChange(for: Bool.self) { g in g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom < 450 } action: { isLow = $0 }
    .onChange(of: hasTabs, initial: true) { nav.ownPages = hasTabs ? [.tasks, .settings] : []; nav.ownPanels = hasTabs ? [.needs] : []; nav.ownsPalette = hasTabs }
    // the last word counts, from a key as from a finger: ⌘K leaves the tasks, ⇧⌘K leaves the search
    .onChange(of: nav.palette) { if hasTabs, nav.palette { open(.search) } }
    .onChange(of: nav.page) { if hasTabs, nav.page != .chat { nav.palette = false } }
    .onChange(of: nav.panel) { if hasTabs, nav.panel == .needs { nav.palette = false } }
    .sensoryFeedback(.success, trigger: JustAnswered.shared.count)
    .tint(T.accentText).background(T.page.ignoresSafeArea())
  }
  private var place: Spot {
    guard hasTabs else { return .chats }
    return nav.palette ? .search : nav.page == .tasks ? .tasks : nav.page == .settings ? .settings : nav.panel == .needs ? .waiting : .chats
  }
  /// something new is made across the foot of the window; elsewhere by a plus in a bar
  private var hasFoot: Bool { hasTabs && size == .compact && !isLow }
  /// what the foot makes here
  private var new: NewButton.Kind? {
    guard hasFoot else { return nil }
    return switch place {
    case .chats: nav.isInChat || nav.store.chats.isEmpty ? nil : .chat
    case .tasks: nav.canGiveJob && !nav.store.jobs.isEmpty && TaskPlace.shared.path.isEmpty ? .task : nil
    default: nil
    }
  }
  private func open(_ p: Spot) {
    nav.palette = p == .search
    nav.page = p == .tasks ? .tasks : p == .settings ? .settings : .chat
    if p == .waiting { nav.panel = .needs } else if nav.panel == .needs { nav.panel = nil }
  }
}
