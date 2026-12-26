import OracleKit
import SwiftUI

/// Something new: a chat, and among the tasks a task. On a phone it lies across the foot of the screen over the tabs, where the
/// thumb is; the rows end above it. Beside a chat, and on a phone on its side, it is a plus in the page's own bar.
/// Never a round button in the corner: one row always had its number or its time under it.
struct NewButton: View {
  enum Kind { case chat, task }
  let nav: Nav, kind: Kind
  /// across the foot, with its words
  var isFoot = false
  var body: some View {
    let words = kind == .chat ? L("แชทใหม่", "New chat") : L("มอบงานใหม่", "New task")
    Button { if kind == .chat { nav.page = .new } else { nav.sheet = .newJob(nav.chat) } } label: {
      if isFoot {
        HStack(spacing: 8) { Icon("plus", 17, T.text, .semibold); Txt(words, .button, T.text).lineLimit(1) }
          .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity).contentShape(.capsule)
      } else { Label(words, systemImage: "plus") }
    }.accessibilityIdentifier(kind == .chat ? Mark.newChat.rawValue : "newTask").dynamicTypeSize(...DynamicTypeSize.accessibility1)
  }
}

extension View {
  /// the foot over the tabs; nil: nothing new to make here
  @ViewBuilder func newFoot(_ nav: Nav, _ kind: NewButton.Kind?) -> some View {
    if #available(iOS 26.1, *) {
      tabViewBottomAccessory(isEnabled: kind != nil) { NewButton(nav: nav, kind: kind ?? .chat, isFoot: true).buttonStyle(.plain) }
    } else { self }
  }
  /// on the page itself: the plus in its bar, and the foot for the very first iOS 26, which cannot take the system's own away again
  func newHere(_ nav: Nav, _ kind: NewButton.Kind?, hasFoot: Bool) -> some View {
    toolbar { if !hasFoot, let kind { ToolbarItem(placement: .topBarTrailing) { NewButton(nav: nav, kind: kind).tint(T.accentText) } } }
      .safeAreaBar(edge: .bottom, spacing: 0) {
        if #unavailable(iOS 26.1), hasFoot, let kind { NewButton(nav: nav, kind: kind, isFoot: true).buttonStyle(.plain).fixedSize(horizontal: false, vertical: true).glassEffect(.regular.interactive(), in: .capsule).padding(.horizontal, 21).padding(.vertical, 8) }
      }
  }
}
