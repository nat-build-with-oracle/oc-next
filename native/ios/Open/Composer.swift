import OracleCore
import OracleKit
import SwiftUI

/// where one writes: a card with the text field, and above it what belongs to the next message or stands in its way
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  @Environment(\.verticalSizeClass) private var height
  @Environment(\.dynamicTypeSize) private var reader

  /// with the cursor in it the field gets the whole width and its tools a row of their own. Not on a phone on its side:
  /// the keyboard leaves no room there
  private var isOpen: Bool { nav.focus.isOn && height != .compact }
  /// one writes to the oracle, whatever the topic is called; and a chat nobody has written in has not begun
  private var words: String {
    // what fits one line of very large letters
    if reader.isAccessibilitySize, c.isBusy || !chat.asks.isEmpty { return L("พิมพ์รอไว้ได้", "Type ahead") }
    // these two are short enough for a small phone, also with Stop beside them
    if !chat.asks.isEmpty { return L("ตอบด้านบนก่อน หรือพิมพ์รอไว้", "Answer above, or type ahead") }
    if c.isBusy { return L("พิมพ์ต่อได้เลย จะส่งให้เมื่อว่าง", "Keep typing, it waits in line") }
    return chat.isNew ? L("พิมพ์ข้อความแรก", "Write the first message") : Say.placeholder(chat.kind == .topic ? asOracle : chat, busy: false)
  }
  private var asOracle: Chat { var o = chat; o.kind = .oracle; o.name = Who.name(chat, nav.store); return o }
  private var plan: [Todo] {
    if let t = c.turn { return t.plan.contains { $0.state != .done } ? t.plan : [] }
    // a turn that ended with something left open
    guard let m = c.messages.last, m.author == .oracle, m.plan.contains(where: { $0.state != .done }) else { return [] }
    return m.plan
  }

  var body: some View {
    VStack(spacing: 8) {
      if !nav.mentions.isEmpty { MentionList(nav: nav) }
      HiddenNote(nav: nav)
      // what an earlier answer left open gives its place to the messages while one types
      if !plan.isEmpty, c.isBusy || !isOpen { PlanCard(plan: plan, busy: c.isBusy) }
      if let p = c.problem, !nav.store.isOffline { ProblemLine(words: Say.problem(p)) { c.problem = nil } }
      if nav.store.isOffline { OfflineLine(store: nav.store) }
      if !c.queue.isEmpty { QueueView(nav: nav, c: c, chat: chat) }
      card
    }
    .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8)
    // what failed for want of a connection says so at the message itself
    .onChange(of: nav.store.isOffline) { if !nav.store.isOffline { c.problem = nil } }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let q = c.quote { QuoteStrip(quote: q) { c.quote = nil }.padding([.horizontal, .top], 8) }
      if !c.files.isEmpty { FileStrip(c: c, isOffline: nav.store.isOffline).padding(.top, 8) }
      FieldLayout(isOpen: isOpen) {
        ComposerField(text: $c.draft, focus: nav.focus, placeholder: words, size: Role.chat.size, color: T.text, hint: T.text3, maxHeight: 180, keys: nav.keys) { nav.store.attach($0, to: c.id) }
        HStack(spacing: 0) {
          AttachMenu(nav) { Icon("plus", 19, T.text2).touchable() }
          if isOpen {
            if chat.kind == .group { IconButton("at", L("เรียก oracle ในกลุ่ม", "Ask one of the group")) { nav.focus.insert("@") } } else { ModelMenu(store: nav.store, chat: chat) }
          }
        }
        buttons
      }
    }
    .background(T.raised, in: .rect(cornerRadius: R.field, style: .continuous)).overlay(RoundedRectangle(cornerRadius: R.field, style: .continuous).strokeBorder(nav.focus.isOn ? T.focusLine : T.strongLine))
    .contentShape(Rectangle()).onTapGesture { nav.focus.call() }
    .moves(.snappy(duration: 0.2), isOpen)
  }

  /// send; or stop, while it works and nothing is typed; both when there is something to put in line. Pressed while a file is
  /// still on its way, the message goes out by itself when it is there
  @ViewBuilder private var buttons: some View {
    HStack(spacing: 0) {
      if c.canStop { round("stop.fill", L("หยุดคำตอบ", "Stop the answer"), 13, filled: !c.canSend) { nav.store.stopTurn(c.id) }.mark(.stop) }
      if c.sendsWhenUp { SpinArc(T.text3, width: 2).frame(width: 20, height: 20).touchable().accessibilityElement().accessibilityLabel(L("ส่งเมื่ออัปโหลดเสร็จ", "Goes out when the upload is done")) }
      else if c.canSend || !c.canStop {
        let line = c.isBusy || nav.store.isOffline || !chat.asks.isEmpty
        round("arrow.up", line ? L("เข้าคิวไว้ ส่งให้เองเมื่อว่าง", "Put in line, goes out by itself") : L("ส่ง", "Send"), 17) { nav.send() }.disabled(!c.canSend).mark(.send)
      }
    }.sensoryFeedback(.impact(weight: .light), trigger: c.draft.isEmpty) { !$0 && $1 }
  }
  private func round(_ symbol: String, _ words: String, _ size: CGFloat, filled: Bool = true, action: @escaping () -> Void) -> some View {
    Button(action: action) { RoundSymbol(symbol: symbol, size: size, filled: filled) }.buttonStyle(.plain).accessibilityLabel(words)
  }
}

private struct RoundSymbol: View {
  let symbol: String, size: CGFloat, filled: Bool
  @Environment(\.isEnabled) private var on
  var body: some View {
    Image(systemName: symbol).font(.system(size: size, weight: .bold)).foregroundStyle(!on ? T.text3 : filled ? T.onPrimary : T.text).frame(width: 36, height: 36).background(!on ? T.selected : filled ? T.primary : T.ink(0.1), in: .circle)
      .touchable().contentShape(.hoverEffect, .circle).hoverEffect(.highlight)
  }
}

/// The field, its tools and its buttons: in one line at rest, the field above the others while one types. One layout for both,
/// so the field stays the same field and keeps its cursor
private struct FieldLayout: Layout {
  let isOpen: Bool
  var animatableData: Double { get { open } set { open = newValue } }
  private var open: Double
  init(isOpen: Bool) { self.isOpen = isOpen; open = isOpen ? 1 : 0 }
  private let edge: CGFloat = 4, side: CGFloat = 16, top: CGFloat = 12
  private func sizes(_ w: CGFloat, _ v: Subviews) -> (field: CGSize, tools: CGSize, buttons: CGSize) {
    let t = v[1].sizeThatFits(.unspecified), b = v[2].sizeThatFits(.unspecified)
    let room = isOpen ? w - side * 2 : w - t.width - b.width - edge * 2 - 4
    return (v[0].sizeThatFits(ProposedViewSize(width: max(60, room), height: nil)), t, b)
  }
  func sizeThatFits(proposal p: ProposedViewSize, subviews v: Subviews, cache: inout ()) -> CGSize {
    let w = p.replacingUnspecifiedDimensions(by: CGSize(width: 360, height: 0)).width, s = sizes(w, v), row = max(s.tools.height, s.buttons.height) + edge * 2
    return CGSize(width: w, height: isOpen ? top + s.field.height + row : max(row, s.field.height + 24))
  }
  func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews v: Subviews, cache: inout ()) {
    let s = sizes(r.width, v)
    v[0].place(at: isOpen ? CGPoint(x: r.minX + side, y: r.minY + top) : CGPoint(x: r.minX + edge + s.tools.width + 4, y: r.midY - s.field.height / 2), proposal: ProposedViewSize(s.field))
    // beside one line they stand in its middle, also when its letters are very large; beside several at the foot
    let isOneLine = !isOpen && s.field.height <= v[0].sizeThatFits(ProposedViewSize(width: 10_000, height: nil)).height + 1
    for (i, x, anchor) in [(1, r.minX + edge, UnitPoint.leading), (2, r.maxX - edge, UnitPoint.trailing)] {
      v[i].place(at: CGPoint(x: x, y: isOneLine ? r.midY : r.maxY - edge), anchor: isOneLine ? anchor : UnitPoint(x: anchor.x, y: 1), proposal: .unspecified)
    }
  }
}
