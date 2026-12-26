import OracleCore
import OracleKit
import SwiftUI

// What panels and pages are built of: a header strip, facts in one rounded box, rows that open a chat.

/// the 38 pt strip on top of a page or a panel; its empty part moves the window
struct PageHeader<Trailing: View>: View {
  let title: String
  var count = 0
  @ViewBuilder var trailing: Trailing
  var body: some View {
    HStack(spacing: 8) {
      Txt(title, .header, T.text).lineLimit(1).accessibilityAddTraits(.isHeader)
      if count > 0 { CountChip(count: count, needs: true) }
      Spacer(minLength: 0)
      trailing
    }.padding(.leading, 16).padding(.trailing, 8).frame(height: 38).frame(maxWidth: .infinity).background { Color.clear.dragsWindow() }
  }
}

/// facts together in one rounded box; every second one has a faint tint, so no lines are needed
struct Facts<Content: View>: View {
  @ViewBuilder var content: Content
  var body: some View {
    VStack(spacing: 0) {
      Group(subviews: content) { all in
        ForEach(Array(all.enumerated()), id: \.element.id) { i, v in v.frame(maxWidth: .infinity, minHeight: 38, alignment: .leading).background(T.ink(i % 2 == 1 ? 0.03 : 0)) }
      }
    }.background(T.raised).clipShape(.rect(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1))
  }
}

/// a label on the left, what is so on the right
struct Fact<Value: View>: View {
  let label: String
  var symbol: String?
  @ViewBuilder var value: Value
  var body: some View {
    HStack(spacing: 8) {
      if let symbol { Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(T.text3).frame(width: 18).accessibilityHidden(true) }
      Txt(label, .preview, T.text2).lineLimit(1).fixedSize()
      Spacer(minLength: 8)
      value
    }.padding(.horizontal, 12).padding(.vertical, 5)
  }
}

/// a row that does something, with its symbol
struct FactButton: View {
  let label: String, symbol: String
  var hint: String?
  var danger = false
  let action: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(danger ? T.dangerText : T.text3).frame(width: 18)
        Txt(label, .preview, danger ? T.dangerText : T.text).lineLimit(1)
        Spacer(minLength: 8)
        if let hint { Txt(hint, .small, T.text3).lineLimit(1) }
      }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 38).background(T.ink(over ? 0.05 : 0)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }
  }
}

/// the name of a group of facts, and what one can add to it
struct FactsHead<Trailing: View>: View {
  let title: String
  var count: Int?
  @ViewBuilder var trailing: Trailing
  var body: some View {
    HStack(spacing: 6) {
      Txt(title, Role.section.weight(.medium), T.text2).accessibilityAddTraits(.isHeader)
      if let count { Txt("\(count)", .section, T.text3).monospacedDigit() }
      Spacer(minLength: 0)
      trailing
    }.padding(.horizontal, 4).frame(minHeight: 24)
  }
}
extension FactsHead where Trailing == EmptyView { init(title: String, count: Int? = nil) { self.init(title: title, count: count) { EmptyView() } } }

/// a chat as a row in a panel: face, name, one line, and something at the end
struct WhoRow<Trailing: View>: View {
  let nav: Nav, chat: Chat, line: String
  var ink = T.text3
  var lead = false
  /// the menu bar also has to bring the window
  var action: (() -> Void)?
  @ViewBuilder var trailing: Trailing
  @State private var over = false
  var body: some View {
    Button { action?() ?? nav.go(chat.id) } label: {
      HStack(spacing: 10) {
        ChatFace(chat: chat, size: 32)
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 5) { Txt(Who.title(chat, nav.store), Role.preview.weight(.semibold), T.text).lineLimit(1); if lead { Txt(L("หัวหน้า", "Lead"), .headerSub, T.text2).padding(.horizontal, 5).background(T.ink(0.07), in: .capsule).fixedSize() } }
          if !line.isEmpty { Txt(line, .small, ink).lineLimit(1) }
        }
        Spacer(minLength: 0)
        trailing
      }.padding(.horizontal, 12).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 50).background(T.ink(over ? 0.05 : 0)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.contextMenu { RowMenu(nav: nav, chat: chat) }
  }
}

/// what it does now, in words, on a tint of the state
struct StateChip: View {
  let chat: Chat
  var body: some View {
    let (ground, ink): (Color, Color) = chat.needsYou ? (T.needs.opacity(0.16), T.needsText) : chat.state == .failed ? (T.danger.opacity(0.12), T.dangerText) : (T.ink(0.06), T.text2)
    HStack(spacing: 6) {
      switch chat.state {
      case .needsYou: Image(systemName: "hand.raised.fill").font(.system(size: 11))
      case .failed: Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
      case .working: BusyDots(face: chat.face)
      case .awake: Circle().fill(T.success).frame(width: 7, height: 7)
      case .asleep: Image(systemName: "moon.fill").font(.system(size: 10))
      }
      Txt(Say.state(chat), .small, ink).lineLimit(1).truncationMode(.middle)
      if case .working(_, let since) = chat.state, RunningClock.knows(since) { Text("·"); RunningClock(since: since).font(.system(size: 12)).fixedSize() }
    }.foregroundStyle(ink).padding(.horizontal, 10).frame(minHeight: 26).background(ground, in: .capsule)
  }
}

/// the dots of an oracle at work, in its colour, dark or light enough to be seen
struct BusyDots: View {
  let face: Face
  var body: some View { let c = RGB(face.color); PulseDots(Color(light: c.readable(on: RGB("#E8E8EA"), 3), dark: c.readable(on: RGB("#2C2C2C"), 3)), size: 5, gap: 3).fixedSize().accessibilityHidden(true) }
}
