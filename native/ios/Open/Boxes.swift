import OracleCore
import OracleKit
import SwiftUI

// What pages, sheets and the details are built of: a heading, a box with lines in it, and the lines.

/// a heading over a box, with how many there are and what one can add
struct Head<End: View>: View {
  let title: String
  var count = 0
  @ViewBuilder var end: End
  var body: some View {
    HStack(spacing: 8) {
      Txt(title, .section, T.text).accessibilityAddTraits(.isHeader)
      if count > 0 { Txt("\(count)", .section.weight(.regular), T.text3).monospacedDigit() }
      Spacer(minLength: 0)
      end
    }.padding(.horizontal, 4).frame(minHeight: 36)
  }
}
/// a heading and its box
struct Part<Content: View, End: View>: View {
  let title: String
  var count = 0
  @ViewBuilder var content: Content
  @ViewBuilder var end: End
  var body: some View { VStack(alignment: .leading, spacing: 4) { Head(title: title, count: count) { end }; Box { content } } }
}
extension Part where End == EmptyView { init(_ title: String, count: Int = 0, @ViewBuilder content: () -> Content) { self.init(title: title, count: count, content: content) { EmptyView() } } }

/// lines that belong together, in one card with a hair between them
struct Box<Content: View>: View {
  @ViewBuilder var content: Content
  var body: some View {
    VStack(spacing: 0) {
      Group(subviews: content) { all in
        ForEach(all) { v in
          if v.id != all.first?.id { Rectangle().fill(T.ink(0.08)).frame(height: 1).padding(.leading, 16) }
          v.frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }.clipShape(.rect(cornerRadius: R.card, style: .continuous)).card()
  }
}

/// what it is, and at the end how it is. Where both do not fit side by side, the end goes under the name
struct Fact<Value: View>: View {
  let label: String, symbol: String
  @ViewBuilder var value: Value
  var body: some View {
    HStack(spacing: 12) {
      Icon(symbol, 16, T.text3).frame(minWidth: 24)
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 12) { Txt(label, .body, T.text).lineLimit(1).fixedSize(); Spacer(minLength: 8); value }
        VStack(alignment: .leading, spacing: 4) { Txt(label, .body, T.text).fixedSize(horizontal: false, vertical: true); value }.frame(maxWidth: .infinity, alignment: .leading)
      }
    }.padding(.horizontal, 16).padding(.vertical, 6).frame(minHeight: 52)
  }
}

/// a line that does something
struct DoRow: View {
  let label: String, symbol: String
  var more: String?
  var danger = false
  /// it leads somewhere
  var opens = false
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Icon(symbol, 16, danger ? T.dangerText : T.accentText).frame(minWidth: 24)
        VStack(alignment: .leading, spacing: 0) {
          Txt(label, .body, danger ? T.dangerText : T.text)
          if let more { Txt(more, .small, T.text3) }
        }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        if opens { Icon("chevron.right", 12, T.text3, .semibold) }
      }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52)
    }.buttonStyle(PressStyle(radius: 0))
  }
}

/// a line with a switch; the whole of it is the switch for a screen reader
struct SwitchRow: View {
  let label: String, symbol: String
  var more: String?
  @Binding var isOn: Bool
  var body: some View {
    Toggle(isOn: $isOn) {
      HStack(spacing: 12) {
        Icon(symbol, 16, T.text3).frame(minWidth: 24)
        VStack(alignment: .leading, spacing: 0) {
          Txt(label, .body, T.text)
          if let more { Txt(more, .small, T.text3) }
        }.fixedSize(horizontal: false, vertical: true)
      }
    }.tint(Color(light: "#1E8E57", dark: "#2FA86F")).padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 52)
  }
}

/// a chat as a line on a page: its face, its name, one line, and something at the end
struct WhoRow<End: View>: View {
  let nav: Nav, chat: Chat, line: String
  var ink = T.text3
  var lead = false
  @ViewBuilder var end: End
  var body: some View {
    Button { nav.go(chat.id) } label: {
      HStack(spacing: 12) {
        ChatFace(chat: chat, size: 40)
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 6) {
            Txt(Who.title(chat, nav.store), .body.weight(.medium), T.text).lines(1)
            if lead { Txt(L("หัวหน้า", "Lead"), .small, T.text2).padding(.horizontal, 7).background(T.ink(0.08), in: .capsule).fixedSize() }
          }
          if !line.isEmpty { Txt(line, .about, ink).lines(1) }
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 4)
        end
      }.padding(.horizontal, 14).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 60)
    }.buttonStyle(PressStyle(radius: 0)).contextMenu { RowMenu(nav: nav, chat: chat) }
  }
}

/// what it does now, in words, on a tint of the state
struct StateChip: View {
  let chat: Chat
  var body: some View {
    let (ground, ink): (Color, Color) = chat.needsYou ? (T.needs.opacity(0.16), T.needsText) : chat.state == .failed ? (T.danger.opacity(0.12), T.dangerText) : (T.ink(0.07), T.text2)
    HStack(spacing: 7) {
      switch chat.state {
      case .needsYou: Icon("hand.raised.fill", 13, ink)
      case .failed: Icon("xmark", 12, ink, .bold)
      case .working: PulseDots(T.ink(of: chat.face, 3), size: 5, gap: 3, rise: 2, seconds: 0.9).frame(height: 7)
      case .awake: Circle().fill(T.success).frame(width: 8, height: 8)
      case .asleep: Icon(chat.isNew ? "bubble.left" : "moon.fill", 12, ink)
      }
      Txt(chat.isNew ? RowWords.state(chat) : Say.state(chat), .about.weight(.medium), ink).lines(1).truncationMode(.middle)
      if case .working(_, let since) = chat.state { Clock(since, .about, ink) }
    }.padding(.horizontal, 14).frame(minHeight: 32).background(ground, in: .capsule).accessibilityElement(children: .combine)
  }
}

/// one of a few: the chosen one stands out. Side by side, or, with very large letters, one under the other
struct Choice<V: Hashable>: View {
  @Binding var value: V
  let all: [(V, String)]
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 0) { choices }
      VStack(spacing: 0) { choices }
    }.background(T.ink(0.06), in: .rect(cornerRadius: R.field, style: .continuous))
  }
  private var choices: some View {
    ForEach(all, id: \.0) { v, words in
      let on = v == value
      Button { value = v } label: { Txt(words, .preview.weight(on ? .semibold : .regular), on ? T.text : T.text2).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 36).background(on ? T.raised : .clear, in: .capsule).shadow(color: .black.opacity(on ? 0.12 : 0), radius: 2, y: 1).padding(4).contentShape(Rectangle()) }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
  }
}

extension View {
  /// the way out of a sheet or a column, in the corner the system keeps for it; nil: a tab has none
  func closes(_ close: (() -> Void)?) -> some View {
    toolbar { if let close { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark", action: close).mark(.close) } } }
  }
  /// a page's ground and how wide its lines may get
  func page() -> some View { padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 32).readingWidth(620) }
}
