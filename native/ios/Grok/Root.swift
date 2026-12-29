import OracleCore
import OracleKit
import SwiftUI

/// one went to a chat because it waited, and wants to be back afterwards: from where, and to which
@MainActor @Observable final class Errand {
  private(set) var from: ChatID?
  private(set) var to: ChatID?
  func go(to id: ChatID, _ nav: Nav) {
    // two in a row: the way back still leads to where it began
    if from == nil || nav.chat != to { from = nav.chat }
    to = id
    nav.go(id)
  }
  func back(_ nav: Nav) { let f = from; end(); if let f { nav.go(f) } }
  func end() { from = nil; to = nil }
}

/// the list, the chat and the details: one after the other on a phone, side by side with one thin line between them where
/// there is room. The columns are the system's.
struct Root: View {
  @Bindable var nav: Nav
  @State private var errand = Errand()
  /// two columns with little room: the list gives way, so that the chat is as wide as on a phone. Not with very large words:
  /// a name would break in its middle
  @State private var isTight = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    Shell(nav: nav, sideWidth: isTight && !reader.isAccessibilitySize ? 290 : 330, besideWidth: 340) {
      ListView(nav: nav).overlay(alignment: .trailing) { if nav.isSplit { Between() } }
    } main: { ChatView(nav: nav, id: $0) } empty: { NoChat(nav: nav) } beside: {
      PanelView(nav: nav, panel: $0).environment(\.ground, T.side).overlay(alignment: .leading) { Between() }
    }
      .onGeometryChange(for: Bool.self) { $0.size.width < 800 } action: { isTight = $0 }
      .layers(nav) { LayerView(nav: nav, layer: $0) }
      // what the system draws for itself (a cursor, the signs of a menu) is ink; blue is only where it says blue
      .environment(errand).tint(T.text)
  }
}

/// one point between two columns, from the top of the window to its end
private struct Between: View { var body: some View { Rectangle().fill(T.line).frame(width: 1).ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true) } }

/// what lies over the chat: always one sheet
struct LayerView: View {
  let nav: Nav, layer: Nav.Layer
  var body: some View {
    Group {
      switch layer {
      case .form(let f): FormView(nav: nav, form: f)
      case .palette: PaletteView(nav: nav)
      case .page(.tasks): TasksView(nav: nav)
      case .page(.new): NewChatView(nav: nav)
      case .page: SettingsView(nav: nav)
      case .panel(let p): PanelView(nav: nav, panel: p).presentationDetents(p == .details && !nav.isSplit ? [.medium, .large] : [.large]).presentationDragIndicator(.visible)
      }
    }.environment(\.ground, T.sheet).presentationSizing(SheetSize(height: isForm ? 760 : 1010))
  }
  private var isForm: Bool { if case .form = layer { true } else { false } }
}
/// Over two columns a sheet is as wide as its lines. The system's own is so low that half of the settings would lie under its
/// lower edge with nothing to tell so; this one takes what height there is
private struct SheetSize: PresentationSizing {
  let height: CGFloat
  func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { ProposedViewSize(width: 600, height: height) }
}

/// the details of the open chat, or everything that waits: a sheet on a phone, a column where there is room
struct PanelView: View {
  let nav: Nav, panel: Nav.Panel
  var body: some View {
    switch panel {
    case .details: DetailsView(nav: nav)
    case .needs: NeedsView(nav: nav)
    }
  }
}
struct FormView: View {
  let nav: Nav, form: Nav.Sheet
  var body: some View {
    switch form {
    case .newGroup: GroupForm(nav: nav)
    case .newJob(let id): JobForm(nav: nav, from: id ?? nav.chat)
    case .rename(let id):
      // only a topic has a name of its own here; an oracle has a look instead
      if let c = nav.store.chat(id) { if c.kind == .topic { RenameForm(nav: nav, chat: c) } else { LookForm(nav: nav, chat: c) } }
    case .look(let id):
      if let c = nav.store.chat(id) { LookForm(nav: nav, chat: c.parent.flatMap { nav.store.chat($0) } ?? c) }
    case .branch, .close: EmptyView()
    }
  }
}

/// what every sheet shares: its ground, a title, and one way out
struct Sheeted<C: View>: View {
  let title: String, close: () -> Void
  let content: C
  @Environment(\.ground) private var ground
  init(_ title: String, close: @escaping () -> Void, @ViewBuilder content: () -> C) { self.title = title; self.close = close; self.content = content() }
  var body: some View {
    NavigationStack {
      content.head().background(ground.ignoresSafeArea()).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark", action: close).mark(.close) } }
    }.tint(T.text)
  }
}
