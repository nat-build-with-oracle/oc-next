#if os(iOS)
import OracleCore
import SwiftUI

extension Nav {
  /// what lies over the chat on a touch screen. One thing at a time: a new one takes the place of the last
  public enum Layer: Hashable, Identifiable, Sendable { case form(Sheet), palette, page(Page), panel(Panel); public var id: Self { self } }
  public var layer: Layer? {
    if let sheet { return .form(sheet) }
    if palette { return .palette }
    if page != .chat, page != .menu, !ownPages.contains(page) { return .page(page) }
    if panelIsLayer, let panel { return .panel(panel) }
    return nil
  }
  public func closeLayers() {
    sheet = nil
    palette = false
    if !ownPages.contains(page) { page = .chat }
    if panelIsLayer { panel = nil }
  }
  /// back from a form to what it was opened from (the details, the tasks), or to the chat
  public func closeForm() { sheet = nil }
}

/// The two columns of an app: the list and the chat, and beside them, where there is room, the details. On a phone (and on
/// the outer screen of an iPhone Duo, and in a narrow iPad window) it is one column with the list first. All of it is the
/// system's own split view, so rotation, folding, Split View and the swipe back work as everywhere.
public struct Shell<Side: View, Main: View, Empty: View, Beside: View>: View {
  @Bindable var nav: Nav
  let side: Side, main: (ChatID) -> Main, empty: Empty, beside: (Nav.Panel) -> Beside
  let sideWidth: CGFloat, besideWidth: CGFloat
  @Environment(\.horizontalSizeClass) private var width
  @State private var columns = NavigationSplitViewVisibility.automatic
  /// the list stands beside the chat all the time: an upright iPad too, and an open iPhone Duo
  @State private var isWide = false
  /// and the details get a column of their own
  @State private var isRoomy = false
  /// main: a chat, given its id; it brings its own toolbar. beside: the details or what waits, as a column
  public init(nav: Nav, sideWidth: CGFloat = 330, besideWidth: CGFloat = 330, @ViewBuilder side: () -> Side, @ViewBuilder main: @escaping (ChatID) -> Main, @ViewBuilder empty: () -> Empty, @ViewBuilder beside: @escaping (Nav.Panel) -> Beside) {
    self.nav = nav; self.sideWidth = sideWidth; self.besideWidth = besideWidth; self.side = side(); self.main = main; self.empty = empty(); self.beside = beside
  }
  private var isNarrow: Bool { width == .compact }
  /// the chat can be seen: it counts as read
  private var isSeen: Bool { !isNarrow || nav.isInChat }
  public var body: some View {
    NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: Binding(get: { nav.isInChat ? .detail : .sidebar }, set: { nav.isInChat = $0 == .detail })) {
      side.navigationSplitViewColumnWidth(min: 280, ideal: sideWidth, max: 420)
    } detail: {
      NavigationStack {
        if let id = nav.chat { main(id).id(id) } else { empty }
      }
    }
    .navigationSplitViewStyle(.balanced)
    .inspector(isPresented: Binding(get: { isRoomy && nav.panel != nil }, set: { if !$0, isRoomy { nav.panel = nil } })) {
      if let p = nav.panel { beside(p).inspectorColumnWidth(min: 280, ideal: besideWidth, max: 420) }
    }
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { isWide = $0 >= 640; isRoomy = $0 >= 1100 }
    .onChange(of: isRoomy, initial: true) { nav.panelIsLayer = !isRoomy }
    .onChange(of: isWide, initial: true) { stand() }
    .onChange(of: isNarrow, initial: true) { nav.isSplit = !isNarrow }
    .onChange(of: isSeen, initial: true) { nav.store.open = isSeen ? nav.chat : nil }
    .onChange(of: nav.chat) { if isSeen { nav.store.open = nav.chat } }
    .onChange(of: columns) { nav.listHidden = columns == .detailOnly }
    .onChange(of: nav.listHidden) { withAnimation { stand() } }
  }
  private func stand() { columns = nav.listHidden ? .detailOnly : isWide ? .all : .automatic }
}

extension View {
  /// on the root of a window, once: whatever lies over the chat, as one sheet whose content changes. A swipe down closes all of it.
  public func layers<L: View>(_ nav: Nav, @ViewBuilder _ content: @escaping (Nav.Layer) -> L) -> some View { modifier(Layers(nav: nav, layer: content)) }
}
private struct Layers<L: View>: ViewModifier {
  let nav: Nav, layer: (Nav.Layer) -> L
  func body(content: Content) -> some View {
    content.sheet(isPresented: Binding(get: { nav.layer != nil }, set: { if !$0 { nav.closeLayers() } })) {
      if let l = nav.layer { layer(l).id(l) }
    }
  }
}
#endif
