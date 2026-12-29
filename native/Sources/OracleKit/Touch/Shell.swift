#if os(iOS)
import OracleCore
import SwiftUI

extension Nav {
  /// what lies over the chat on a touch screen. One thing at a time: a new one takes the place of the last
  public enum Layer: Hashable, Identifiable, Sendable { case form(Sheet), palette, page(Page), panel(Panel); public var id: Self { self }
    var isWritten: Bool { switch self { case .form(.newGroup), .form(.newJob), .form(.branch): true; default: false } }
  }
  public var layer: Layer? {
    if let sheet { return .form(sheet) }
    if palette, !ownsPalette { return .palette }
    if page != .chat, page != .menu, !ownPages.contains(page) { return .page(page) }
    if panelIsLayer, let panel, !ownPanels.contains(panel) { return .panel(panel) }
    return nil
  }
  public func closeLayers() {
    sheet = nil
    if !ownsPalette { palette = false }
    if !ownPages.contains(page) { page = .chat }
    if panelIsLayer, let p = panel, !ownPanels.contains(p) { panel = nil }
  }
  /// the list is on the screen: what waits stands on top of it, a new answer in its row
  var showsList: Bool { isOnTop && (isSplit ? !listHidden : !isInChat) && !ownPanels.contains { $0 == panel } }
  /// what waits is there to be answered, in the list or in the panel that has nothing else
  var showsNeeds: Bool { showsList || (panel == .needs && (isOnTop || layer == .panel(.needs))) }
  private var isOnTop: Bool { layer == nil && page == .chat && !palette && !AskGate.shared.isReading }
  /// back from a form to what it was opened from (the details, the tasks), or to the chat
  public func closeForm() { sheet = nil }
}

/// The two columns of an app: the list and the chat, and beside them, where there is room, the details. On a phone (and on
/// the outer screen of an iPhone Duo, and in a narrow iPad window) it is one column with the list first. All of it is the
/// system's own split view, so rotation, folding, Split View and the swipe back work as everywhere.
public struct Shell<Side: View, Main: View, Empty: View, Beside: View>: View {
  @Bindable var nav: Nav
  let side: Side, main: (ChatID) -> Main, empty: Empty, beside: (Nav.Panel) -> Beside
  let sideWidth: CGFloat, besideWidth: CGFloat?
  @Environment(\.horizontalSizeClass) private var width
  @Environment(\.colorScheme) private var scheme
  /// both from the first frame; `stand` takes the list away again where it would be too narrow
  @State private var columns = NavigationSplitViewVisibility.all
  /// the list stands beside the chat all the time: an upright iPad too, and an open iPhone Duo. True until the width is
  /// known, so that a wide window has both from its first frame
  @State private var isWide = true
  /// and the details get a column of their own
  @State private var isRoomy = false
  /// When the width changed last. While an iPhone Duo that is folded half turns, the system hides the list for a quarter of a second
  /// and brings it back: that is nobody's wish, and answering it now and then left the chat on one side of the fold and nothing on the other
  @State private var moved = Date.distantPast
  /// main: a chat, given its id; it brings its own toolbar. beside: the details or what waits, as a column. besideWidth nil: the look has a place of
  /// its own for them, beside all of this, and says itself whether there is room (`nav.panelIsLayer`)
  public init(nav: Nav, sideWidth: CGFloat = 330, besideWidth: CGFloat? = 330, @ViewBuilder side: () -> Side, @ViewBuilder main: @escaping (ChatID) -> Main, @ViewBuilder empty: () -> Empty, @ViewBuilder beside: @escaping (Nav.Panel) -> Beside) {
    self.nav = nav; self.sideWidth = sideWidth; self.besideWidth = besideWidth; self.side = side(); self.main = main; self.empty = empty(); self.beside = beside
  }
  private var isNarrow: Bool { width == .compact }
  private var hasBeside: Bool { besideWidth != nil && isRoomy && nav.panel != nil }
  /// the chat can be seen: it counts as read
  private var isSeen: Bool { !isNarrow || nav.isInChat }
  public var body: some View {
    NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: Binding(get: { nav.isInChat ? .detail : .sidebar }, set: { nav.isInChat = $0 == .detail })) {
      side.toolbarColorScheme(scheme, for: .navigationBar)
        .background(SideBySide(hasThird: hasBeside).frame(width: 0, height: 0).accessibilityHidden(true)).navigationSplitViewColumnWidth(min: 280, ideal: sideWidth, max: 520)
      // (520: folded half like a book, an iPhone Duo gives each column its own side of the fold, 476 points)
    } detail: {
      // with a least width of its own the chat stays beside the list. Without one the system takes its own, which is more than
      // an open iPhone Duo or an upright iPad mini has left, and lays the list over the chat
      NavigationStack {
        Group { if let id = nav.chat { main(id).id(id) } else { empty } }.steadyTop(scheme)
      }.navigationSplitViewColumnWidth(min: 320, ideal: 560)
    }
    .navigationSplitViewStyle(.balanced)
    .inspector(isPresented: Binding(get: { hasBeside }, set: { if !$0, hasBeside { nav.panel = nil } })) {
      if let p = nav.panel { beside(p).inspectorColumnWidth(min: 280, ideal: besideWidth ?? 330, max: 420) }
    }
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { isWide = $0 >= 640; isRoomy = $0 >= 1100; settle() }
    .onChange(of: isRoomy, initial: true) { if besideWidth != nil { nav.panelIsLayer = !isRoomy } }
    .onChange(of: isWide, initial: true) { stand() }
    .onChange(of: isNarrow, initial: true) { nav.isSplit = !isNarrow }
    .onChange(of: isSeen, initial: true) { see(isSeen ? nav.chat : nil) }
    .onChange(of: nav.chat) { if isSeen { see(nav.chat) } }
    // Somebody hid the list, or brought it back. In one column it is no wish: the system calls `.automatic` "only the chat" there, and a
    // Duo that was closed like that would open without its list
    .onChange(of: columns) { if isWide, !isNarrow, moved.timeIntervalSinceNow < -0.8 { nav.listHidden = columns == .detailOnly } }
    .onChange(of: nav.listHidden) { withAnimation { stand() } }
  }
  /// what counts as open is the chat of the window in front; one that lies behind it, or beside it, only says what it shows
  private func see(_ id: ChatID?) {
    nav.shows(id)
    let front = FrontWindow.shared.nav
    if front == nil || front === nav || front?.store !== nav.store { nav.store.open = id }
  }
  /// once the turning is over, what was wished for stands again
  private func settle() {
    let now = Date.now
    moved = now
    Task { try? await Task.sleep(for: .seconds(1)); if now == moved, isWide, nav.isSplit, (columns == .detailOnly) != nav.listHidden { stand() } }
  }
  private func stand() { columns = nav.listHidden ? .detailOnly : isWide ? .all : .automatic }
}

extension View {
  /// The top of a chat stays light in a light app and dark in a dark one. iOS 26 goes by what lies under the bar: over a dark
  /// picture or message the title turns white and the whole top grey. Said outright the title keeps its colour, and a hard
  /// edge keeps the ground under it; a soft one still turns grey there. For the views of a navigation stack that holds a chat,
  /// `Shell` has it already.
  public func steadyTop(_ scheme: ColorScheme) -> some View { toolbarColorScheme(scheme, for: .navigationBar).scrollEdgeEffectStyle(.top26, for: .top) }
}
extension ScrollEdgeEffectStyle {
  /// what a look that wants a soft edge under the bar of a chat may have without that grey: soft from iOS 27 on
  public static var softTop: ScrollEdgeEffectStyle { if #available(iOS 27, *) { .soft } else { .hard } }
  fileprivate static var top26: ScrollEdgeEffectStyle { if #available(iOS 27, *) { .automatic } else { .hard } }
}

/// The system decides whether the list fits beside the chat once, while the window opens. On an upright iPad mini the same
/// numbers give "beside" at one start and "over the chat" at the next, and it never asks itself again. This does, from inside
/// the list, when there is room for both.
private struct SideBySide: UIViewControllerRepresentable {
  final class Asker: UIViewController {
    /// at most a few times for one width, so that two opinions can never chase each other
    private var tries = 0, width: CGFloat = 0
    /// the details stand in their column now
    var hasThird = false
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); ask() }
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); tries = 0; ask() }
    private func ask() {
      DispatchQueue.main.async { [weak self] in
        guard let self, view.window != nil, let s = splitViewController, !s.isCollapsed else { return }
        // A window that began as one column with a chat in it (an app opened on a closed iPhone Duo) gets the third column too when it is
        // unfolded, an empty one. SwiftUI knows nothing of it and never takes it away, and the list lies over what it leaves of the chat
        if !hasThird, let third = s.parent?.splitViewController, !third.isCollapsed, third.isShowing(.inspector) {
          UIView.performWithoutAnimation { third.hide(.inspector); third.view.layoutIfNeeded() }
        }
        guard s.preferredSplitBehavior == .tile, s.displayMode == .oneOverSecondary else { return }
        let now = s.view.bounds.width
        if now != width { width = now; tries = 0 }
        guard now >= s.primaryColumnWidth + s.minimumSecondaryColumnWidth, tries < 4 else { return }
        tries += 1
        UIView.performWithoutAnimation {
          s.preferredSplitBehavior = .automatic
          s.preferredSplitBehavior = .tile
          s.view.layoutIfNeeded()
        }
      }
    }
  }
  let hasThird: Bool
  func makeUIViewController(context: Context) -> Asker { Asker() }
  func updateUIViewController(_ c: Asker, context: Context) { c.hasThird = hasThird }
}

extension View {
  /// on the root of a window, once: whatever lies over the chat, as one sheet whose content changes. A swipe down closes all of it.
  public func layers<L: View>(_ nav: Nav, @ViewBuilder _ content: @escaping (Nav.Layer) -> L) -> some View { modifier(Layers(nav: nav, layer: content)) }
}
private struct Layers<L: View>: ViewModifier {
  let nav: Nav, layer: (Nav.Layer) -> L
  func body(content: Content) -> some View {
    content.sheet(isPresented: Binding(get: { nav.layer != nil }, set: { if !$0 { nav.closeLayers() } })) {
      // what somebody wrote into a form does not go with a swipe: it has a button to close it
      if let l = nav.layer { layer(l).id(l).interactiveDismissDisabled(l.isWritten) }
    }
  }
}
#endif
