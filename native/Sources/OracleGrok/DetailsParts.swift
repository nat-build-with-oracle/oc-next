import OracleCore
import OracleKit
import SwiftUI

// The few shapes that the side panels, the tasks page, the menu bar and the dialogs share, so they line up with each other.

/// the 52 pt head of a panel or a page: its name, its buttons, and one can drag the window by it
struct SurfaceHead<Right: View>: View {
  let title: String
  var count = 0
  @ViewBuilder var right: Right
  var body: some View {
    HStack(spacing: 8) {
      Txt(title, .name.weight(.semibold), T.text).lineLimit(1)
      if count > 0 { Txt("\(count)", .row, T.text2).monospacedDigit() }
      Spacer(minLength: 8)
      right
    }
    .padding(.leading, 19).padding(.trailing, 12).frame(height: 52).dragsWindow()
    .overlay(alignment: .bottom) { T.line.frame(height: 1) }
  }
}

/// the small title over a group of rows, with room for one button
struct SurfaceTitle<Right: View>: View {
  let words: String
  var count = 0
  @ViewBuilder var right: Right
  var body: some View {
    HStack(spacing: 6) {
      Txt(words, .section, T.text3).lineLimit(1)
      if count > 0 { Txt("\(count)", .section.weight(.regular), T.text3).monospacedDigit() }
      Spacer(minLength: 4)
      right
    }.padding(.horizontal, 4).frame(minHeight: 24)
  }
}
extension SurfaceTitle where Right == EmptyView { init(_ words: String, count: Int = 0) { self.init(words: words, count: count) { EmptyView() } } }

/// facts or rows that belong together: one rounded box, every second row faintly tinted instead of lines between them
struct SurfaceBox<Content: View>: View {
  var fill = T.side
  @ViewBuilder var content: Content
  var body: some View {
    VStack(spacing: 0) {
      Group(subviews: content) { rows in
        ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in row.frame(maxWidth: .infinity, alignment: .leading).background(T.ink(i.isMultiple(of: 2) ? 0 : 0.03)) }
      }
    }
    .background(fill).clipShape(.rect(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.ink(0.07), lineWidth: 1))
  }
}

/// a row or a tile one can click: the ground answers to the pointer, nothing moves
struct SurfacePress: ButtonStyle {
  var radius: CGFloat = 0, rest = 0.0
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, radius: radius, rest: rest) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool, radius: CGFloat, rest: Double
    @State private var over = false
    @Environment(\.isEnabled) private var on
    var body: some View {
      label.contentShape(Rectangle()).background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(T.ink(on ? pressed ? 0.12 : over ? 0.08 : rest : rest)))
        .opacity(on ? 1 : 0.45).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.1), value: over)
    }
  }
}

/// a face with what the chat is doing on it. A group shows two of its members.
struct SurfaceFace: View {
  let chat: Chat
  var size: CGFloat = 28
  var ground = T.side
  var dot = true
  var body: some View {
    Group {
      if chat.kind == .group, chat.members.count > 1 {
        ZStack {
          FaceView(chat.members[1].face, size: size * 0.68).frame(width: size, height: size, alignment: .topTrailing)
          FaceView(chat.members[0].face, size: size * 0.68).padding(1.5).background(ground, in: .circle).padding(-1.5).frame(width: size, height: size, alignment: .bottomLeading)
        }
      } else { FaceView(chat.face, size: size) }
    }
    .overlay(alignment: .bottomTrailing) { if dot, let c = mark { spot(c).padding(2).background(ground, in: .circle).offset(x: 3, y: 3) } }
  }
  private var d: CGFloat { max(7, (size * 0.18).rounded()) }
  private var mark: Color? {
    switch chat.state {
    case .needsYou: T.needs
    case .failed: T.danger
    case .working: T.working
    case .awake: T.success
    case .asleep: nil
    }
  }
  @ViewBuilder private func spot(_ c: Color) -> some View { if chat.state.isWorking { PulseDots(c, size: d, count: 1).frame(width: d, height: d) } else { Circle().fill(c).frame(width: d, height: d) } }
}

/// a chat as one row of a box: face, name, one line, and what the place adds on the right
struct SurfaceRow<Right: View>: View {
  let chat: Chat
  var title: String?
  var sub: String?
  var tone = T.text2
  let action: () -> Void
  @ViewBuilder var right: Right
  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        SurfaceFace(chat: chat)
        VStack(alignment: .leading, spacing: 1) {
          Txt(title ?? Say.name(chat), .button, T.text).lineLimit(1)
          if let sub, !sub.isEmpty { Txt(sub, .small, tone).lineLimit(1) }
        }
        Spacer(minLength: 4)
        right
      }.padding(.leading, 12).padding(.trailing, 10).padding(.vertical, 6).frame(minHeight: 48)
    }.buttonStyle(SurfacePress())
  }
}
extension SurfaceRow where Right == EmptyView {
  init(_ chat: Chat, title: String? = nil, sub: String? = nil, tone: Color = T.text2, action: @escaping () -> Void) { self.init(chat: chat, title: title, sub: sub, tone: tone, action: action) { EmptyView() } }
}

/// a line with words that does something: "show all 24", "new topic"
struct SurfaceLine: View {
  let words: String
  var symbol: String?
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        if let symbol { Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(T.text2).frame(width: 28) }
        Txt(words, .button, T.text2).lineLimit(1)
        Spacer(minLength: 0)
      }.padding(.horizontal, 12).frame(minHeight: 36)
    }.buttonStyle(SurfacePress())
  }
}

/// how long a turn runs, counting
struct SurfaceClock: View {
  let since: Date
  var body: some View { RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text2).fixedSize() }
}

/// text that may be very long: a few lines, then "show all". It opens in place; there is never a scroll box in a scroll box.
struct SurfaceText: View {
  let text: String
  var role = Role.code
  var color = T.text
  var lines = 6
  /// a request keeps this itself, because it may be allowed only when all of it was open
  var whole: Binding<Bool>?
  @State private var mine = false
  private var open: Bool { whole?.wrappedValue ?? mine }
  @State private var full: CGFloat = 0
  var body: some View {
    let line = text.isThai ? role.thai : role.line, many = Int((full / line).rounded()), long = many > lines + 2
    VStack(alignment: .leading, spacing: 6) {
      words.lineLimit(open || !long ? nil : lines).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topLeading) { words.fixedSize(horizontal: false, vertical: true).hidden().accessibilityHidden(true).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { full = $0 } }
      if long {
        ShowAll(words: L("แสดงทั้งหมด \(many) บรรทัด", "Show all \(many) lines"), open: whole ?? $mine)
      }
    }
    .preference(key: IsCut.self, value: long && !open)
  }
  private var words: some View { Text(text).font(role.font).foregroundStyle(color).lineBox(text.isThai ? role.thai : role.line, size: role.size) }
}

/// some text above is shown only in part
struct IsCut: PreferenceKey {
  static let defaultValue = false
  static func reduce(value: inout Bool, nextValue: () -> Bool) { value = nextValue() || value }
}

/// opens the rest of something long in its place, and closes it again
struct ShowAll: View {
  let words: String
  @Binding var open: Bool
  var body: some View {
    Button { open.toggle() } label: { HStack(spacing: 6) { Chevron(open: open); Txt(open ? L("ย่อ", "Show less") : words, .small.weight(.medium), T.text2) }.padding(.horizontal, 6).frame(minHeight: 24) }
      .buttonStyle(SurfacePress(radius: 7)).padding(.leading, -6)
  }
}

/// the frame of a one-line field. on: the cursor is in it
struct SurfaceField<Content: View>: View {
  var height: CGFloat = 36, on = true
  @ViewBuilder var content: Content
  var body: some View {
    content.padding(.horizontal, 11).frame(minHeight: height).background(T.ink(0.05), in: .rect(cornerRadius: 10, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? T.accent : T.strongLine, lineWidth: 1))
  }
}

extension Say.Tone {
  /// the colour of a row's second line
  var ink: Color { switch self { case .needs: T.needs; case .failed: T.danger; default: T.text2 } }
}

extension View {
  /// a panel that lies over the window. The shadow belongs to its ground only: on the whole view every word in it would get one
  func surfaceFloat(_ radius: CGFloat = 17) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    return clipShape(shape).background { shape.fill(T.raised).floating() }.overlay { shape.strokeBorder(T.line, lineWidth: 1).allowsHitTesting(false) }
  }
  /// put it inside a ScrollView's content. Thin scrollers that lie over the content, also with a mouse attached: SwiftUI
  /// sets the wide ones back while it lays out, and their gutter would push every card off the middle.
  func surfaceScrollers() -> some View { background(SurfaceScrollers().frame(width: 0, height: 0)) }
}
private struct SurfaceScrollers: NSViewRepresentable {
  final class Keeper: NSView {
    private var watch: NSKeyValueObservation?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      watch = window == nil ? nil : enclosingScrollView?.observe(\.scrollerStyle, options: [.initial, .new]) { v, _ in
        MainActor.assumeIsolated { if v.scrollerStyle != .overlay { v.scrollerStyle = .overlay } }
      }
    }
  }
  func makeNSView(context: Context) -> Keeper { Keeper() }
  func updateNSView(_ v: Keeper, context: Context) {}
}
