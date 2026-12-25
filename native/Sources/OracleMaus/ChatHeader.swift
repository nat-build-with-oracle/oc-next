import OracleCore
import OracleKit
import SwiftUI

/// no band: a name pill in the middle, a few round buttons at the right, and empty space that moves the window
struct ChatHeader: View {
  let nav: Nav, chat: Chat, c: Conversation, lead: CGFloat, showsList: Bool, width: CGFloat
  @State private var health: Health?
  private struct Key: Equatable { var id: ChatID, busy: Bool }
  var body: some View {
    HeaderRow {
      HStack(spacing: 0) { Color.clear.frame(width: lead, height: 1); if showsList { ShowList(nav: nav) } }
      NamePill(nav: nav, chat: chat, tight: width < 600)
      HStack(spacing: 6) {
        if chat.kind != .group { ModelMenu(nav: nav, chat: chat, health: health, small: width < 640) }
        RoundButton(symbol: "magnifyingglass", words: L("ค้นในแชทนี้ ⌘F", "Find in this chat ⌘F"), floating: true, on: nav.find != nil) { nav.find = nav.find == nil ? "" : nil }
        if home?.kind == .oracle { RoundButton(symbol: "plus.bubble", words: L("เรื่องใหม่ ⌘T", "New topic ⌘T"), floating: true) { nav.newTopic() } }
        RoundButton(symbol: "sidebar.right", words: L("รายละเอียด ⌘I", "Details ⌘I"), floating: true, on: nav.panel == .details) { nav.toggle(.details) }
      }
    }
    .padding(.horizontal, 12).frame(height: 52).background(Color.clear.dragsWindow())
    .task(id: Key(id: chat.id, busy: c.isBusy)) { if !c.isBusy { let h = await nav.store.health(chat.id); if !Task.isCancelled { health = h } } }
  }
  private var home: Chat? { chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : chat }
}

/// left, middle, right. The middle stands in the window's middle as long as it fits there, then it moves aside.
private struct HeaderRow: Layout {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: proposal.width ?? 600, height: proposal.height ?? 60) }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    guard subviews.count == 3 else { return }
    let l = subviews[0].sizeThatFits(.unspecified).width, r = subviews[2].sizeThatFits(.unspecified).width, gap: CGFloat = 8
    let room = max(60, b.width - l - r - 2 * gap), w = min(room, subviews[1].sizeThatFits(ProposedViewSize(width: room, height: nil)).width)
    let x = min(max((b.width - w) / 2, l + gap), b.width - r - gap - w)
    subviews[0].place(at: CGPoint(x: b.minX, y: b.midY), anchor: .leading, proposal: .unspecified)
    subviews[1].place(at: CGPoint(x: b.minX + max(l, x), y: b.midY), anchor: .leading, proposal: ProposedViewSize(width: w, height: nil))
    subviews[2].place(at: CGPoint(x: b.maxX, y: b.midY), anchor: .trailing, proposal: .unspecified)
  }
}

/// who this is, which topic, and how it is. Behind it: its topics (or a group's members) and all one can do with the chat.
private struct NamePill: View {
  let nav: Nav, chat: Chat, tight: Bool
  private var home: Chat? { chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View {
    Group {
      HStack(spacing: 8) {
        if chat.kind == .group { faces } else { RowFace(chat: chat, size: 24, ground: T.sheet) }
        HStack(spacing: 5) {
          Txt(home?.name ?? Say.name(chat), .name.weight(.semibold), T.text).lineLimit(1).layoutPriority(home == nil ? 0 : 1)
          if home != nil { Txt("/", .name, T.text3); Txt(Say.name(chat), .name, T.text2).lineLimit(1) }
        }
        if !tight, let s = state { Txt(s.0, .small, s.1).lineLimit(1).fixedSize() }
        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3)
      }
      .padding(.leading, 6).padding(.trailing, 12).frame(height: 36).background(T.sheet, in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.1), lineWidth: 0.5))
      .shadow(color: Floating.shadow, radius: 6, y: 3).contentShape(Capsule())
    }.opensMenu([home?.name ?? "", Say.name(chat), state?.0 ?? ""].filter { !$0.isEmpty }.joined(separator: ", "), [Say.name(chat), chat.about ?? "", chat.place?.folder ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")) {
      if chat.kind == .group {
        Section(L("อยู่ในกลุ่มนี้", "In this group")) { ForEach(chat.members) { m in Button { if let b = member(m) { nav.go(b.id) } } label: { Text(m.name) }.disabled(member(m) == nil) } }
      } else if (home ?? chat).kind == .oracle { topics(home ?? chat) }
      Divider()
      RowMenu(nav: nav, chat: chat)
    }
  }
  @ViewBuilder private func topics(_ o: Chat) -> some View {
    Section(o.name) {
      Toggle(L("แชทหลัก", "Main chat"), isOn: Binding(get: { nav.chat == o.id }, set: { _ in nav.go(o.id) }))
      ForEach(nav.store.topics(of: o.id)) { t in Toggle(Say.name(t) + (t.needsYou ? L(" · รอคุณตอบ", " · waiting for you") : t.unread ? L(" · ใหม่", " · new") : ""), isOn: Binding(get: { nav.chat == t.id }, set: { _ in nav.go(t.id) })) }
    }
  }
  private func member(_ m: Member) -> Chat? { nav.store.chats.values.first { $0.bot != nil && $0.bot == "b:\(chat.team ?? "")/\(m.id)" } }
  /// at rest it needs no words; everything else says what it is
  private var state: (String, Color)? {
    if chat.needsYou { return (L("รอคุณตอบ", "Waiting for you"), T.needs) }
    switch chat.state {
    case .working: return (L("กำลังทำงาน", "Working"), T.text2)
    case .failed: return (L("ตอบไม่ได้", "No answer"), T.danger)
    case .asleep: return chat.kind == .group ? nil : (L("หลับอยู่", "Asleep"), T.text2)
    default: return nil
    }
  }
  private var faces: some View {
    HStack(spacing: -7) {
      ForEach(chat.members.prefix(tight ? 2 : 4)) { FaceView($0.face, size: 24).padding(1.5).background(T.sheet, in: .circle) }
      if chat.members.count > (tight ? 2 : 4) { Text("+\(chat.members.count - (tight ? 2 : 4))").font(Role.small.font).foregroundStyle(T.text2).fixedSize().padding(.leading, 11) }
    }.accessibilityHidden(true)
  }
}

/// which model answers from the next message on; also a warning when its memory is nearly full
private struct ModelMenu: View {
  let nav: Nav, chat: Chat, health: Health?, small: Bool
  @State private var over = false
  var body: some View {
    let chosen = nav.store.model(of: chat.id), full = (health?.context ?? 0) >= 0.8
    let name = chosen.map { id in nav.store.models.first { $0.id == id }?.name ?? Say.model(id) } ?? health?.model.map { Say.model($0) } ?? Say.model(nil)
    let words = L("โมเดล: \(name)", "Model: \(name)") + (full ? L(" · ความจำใช้ไป \(percent)", " · \(percent) of its memory used") : "")
    Group {
      HStack(spacing: 6) {
        Image(systemName: full ? "gauge.with.dots.needle.67percent" : "cpu").font(.system(size: 13, weight: .medium)).foregroundStyle(full ? T.needs : T.text2)
        if !small { Txt(full ? L("ความจำ \(percent)", "Memory \(percent)") : name, .body, full ? T.needs : T.text).lineLimit(1).fixedSize(); Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3) }
      }
      .padding(.horizontal, small ? 0 : 12).frame(minWidth: 36, minHeight: 36).background(T.sheet, in: .capsule).overlay(Capsule().fill(T.ink(over ? 0.06 : 0))).overlay(Capsule().strokeBorder(T.ink(0.1), lineWidth: 0.5)).contentShape(Capsule())
    }.fixedSize().onHover { over = $0 }.opensMenu(words) {
      Section(chat.place?.pane == nil ? L("ใช้ตั้งแต่ข้อความถัดไป", "From the next message on") : L("ตอนนี้ตื่นอยู่ จะใช้เมื่อหลับแล้วปลุกใหม่", "Awake now: used after it slept")) {
        ForEach(nav.store.models) { m in Toggle([m.name, m.about ?? ""].filter { !$0.isEmpty }.joined(separator: " · "), isOn: Binding(get: { (chosen ?? "default") == m.id }, set: { _ in nav.store.setModel(m.id, for: chat.id) })) }
      }
    }
  }
  private var percent: String { "\(Int(((health?.context ?? 0) * 100).rounded()))%" }
}
