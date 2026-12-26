import OracleCore
import OracleKit
import SwiftUI

/// the side panel about the open chat: who it is, what it does now, and everything one can change about it
struct DetailsPanel: View {
  let nav: Nav
  var body: some View {
    VStack(spacing: 0) {
      DetailsHead(title: L("รายละเอียด", "Details"), keys: "⌘I") { nav.panel = nil }
      if let c = nav.current {
        ScrollView { DetailsBody(chat: c, nav: nav).padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 24) }.id(c.id)
      } else { DetailsEmpty("bubble.left", L("ยังไม่ได้เปิดแชท", "No chat is open"), L("เลือกแชททางซ้าย", "Pick one on the left")).frame(maxHeight: .infinity) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.side)
  }
}

private struct DetailsBody: View {
  let chat: Chat, nav: Nav
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      DetailsWho(chat: chat, nav: nav).frame(maxWidth: .infinity)
      ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav, place: .panel) }
      DetailsActions(chat: chat, nav: nav)
      if let p = plan { DetailsPlan(plan: p, busy: chat.state.isWorking) }
      if chat.kind == .group { DetailsMembers(chat: chat, nav: nav) } else { DetailsFacts(chat: chat, nav: nav) }
      if chat.kind == .oracle { DetailsTopics(chat: chat, nav: nav) }
      if chat.bot != nil { DetailsJobs(chat: chat, nav: nav) }
      if chat.kind == .topic || chat.kind == .group { DetailsHide(chat: chat, nav: nav) }
    }
  }
  /// the plan being worked on, or the last one with something left. A finished plan is history.
  private var plan: [Todo]? {
    guard let c = nav.conversation else { return nil }
    if let p = c.turn?.plan, !p.isEmpty { return p }
    guard let p = c.messages.last(where: { !$0.plan.isEmpty })?.plan, p.contains(where: { $0.state != .done }) else { return nil }
    return p
  }
}

/// face, name, what it does, and the state in words
private struct DetailsWho: View {
  let chat: Chat, nav: Nav
  @State private var over = false
  var body: some View {
    VStack(spacing: 4) {
      Group {
        if chat.kind == .group { DetailsCrowd(members: chat.members) }
        else {
          Button { nav.sheet = .look(chat.kind == .topic ? chat.parent ?? chat.id : chat.id) } label: {
            RowFace(chat: chat, size: 84, ground: T.side)
              .overlay(alignment: .topTrailing) { Image(systemName: "pencil").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2).frame(width: 24, height: 24).background(T.sheet, in: .circle).overlay(Circle().strokeBorder(T.ink(0.14), lineWidth: 0.5)).offset(x: 5, y: -3) }
          }.buttonStyle(.plain).hand().help(L("เปลี่ยนรูป อีโมจิ หรือสี", "Change the picture, emoji or colour")).accessibilityLabel(L("เปลี่ยนหน้าตาของ \(chat.name)", "Change how \(chat.name) looks"))
        }
      }.padding(.bottom, 8).padding(.top, 6)
      Txt(Say.name(chat), Role(18, .semibold, line: 24, thai: 29), T.text).multilineTextAlignment(.center).lineLimit(3)
      if let a = under { Txt(a, .body, T.text2).multilineTextAlignment(.center).lineLimit(3) }
      state.padding(.top, 4)
    }
  }
  private var under: String? {
    switch chat.kind {
    case .topic: chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") }
    case .group: [L("กลุ่ม \(chat.members.count) oracle", "Group of \(chat.members.count)"), nav.store.teams.first { $0.id == chat.team }?.name].compactMap { $0 }.joined(separator: " · ")
    case .session: L("เซสชันบนเครื่องนี้", "A session on this Mac") + (chat.about.map { " · \($0)" } ?? "")
    case .oracle, .bot: [chat.about, team].compactMap { $0 }.joined(separator: "\n")
    }
  }
  private var team: String? { nav.store.teams.first { $0.id == chat.team }.map { chat.leads ? L("หัวหน้า\($0.name.hasPrefix("ทีม") ? "" : "ทีม ")\($0.name)", "Leads \($0.name)") : L("อยู่ใน\($0.name.hasPrefix("ทีม") ? "" : "ทีม ")\($0.name)", "In \($0.name)") } }
  @ViewBuilder private var state: some View {
    let ink = switch chat.state { case .needsYou: T.needs; case .failed: T.danger; case .awake: T.success; default: T.text2 }
    if chat.kind != .group || chat.state.isWorking {
      HStack(spacing: 6) {
        Txt(Say.state(chat), Role(13, .medium, line: 18, thai: 20), ink).lineLimit(2).multilineTextAlignment(.center)
        if case .working(_, let since) = chat.state { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text3) }
      }.padding(.horizontal, 12).padding(.vertical, 5).background(ink.opacity(0.10), in: .rect(cornerRadius: 14, style: .continuous))
    }
    if chat.queued > 0 { Txt(L("รอส่ง \(chat.queued) ข้อความ", "\(chat.queued) waiting to go out"), .small, T.text2) }
  }
}

/// a group's faces, one over the other
struct DetailsCrowd: View {
  let members: [Member]
  var size: CGFloat = 52
  var body: some View {
    HStack(spacing: -size * 0.28) {
      ForEach(members.prefix(4)) { FaceView($0.face, size: size).padding(2).background(T.side, in: .circle) }
      if members.count > 4 { Text("+\(members.count - 4)").font(.system(size: 14, weight: .semibold)).foregroundStyle(T.text2).frame(width: size, height: size).background(T.raised, in: .circle).padding(2).background(T.side, in: .circle) }
    }.accessibilityHidden(true)
  }
}

/// the few things one does with a chat, with their names under them
private struct DetailsActions: View {
  let chat: Chat, nav: Nav
  @State private var busy = false
  var body: some View {
    HStack(spacing: 8) {
      switch chat.kind {
      case .oracle: tile("plus.bubble", L("เรื่องใหม่", "New topic"), L("แชทแยกอีกอันกับ \(chat.name) ⌘T", "Another chat with \(chat.name) ⌘T")) { nav.newTopic(with: chat.id) }
      case .topic: tile("pencil", L("เปลี่ยนชื่อ", "Rename"), L("เปลี่ยนชื่อเรื่องนี้", "Give this topic another name")) { nav.sheet = .rename(chat.id) }
      case .bot: tile("checklist", L("มอบงาน", "New task"), L("ให้ไปทำแล้วมาบอกผล ⇧⌘T", "Done on its own, then reported ⇧⌘T")) { nav.sheet = .newJob(chat.id) }
      case .group, .session: EmptyView()
      }
      if chat.kind != .session { tile(chat.pinned ? "pin.fill" : "pin", chat.pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin"), chat.pinned ? L("เอาออกจากด้านบนของรายชื่อ", "Take it from the top of the list") : L("ให้อยู่บนสุดของรายชื่อ", "Keep it at the top of the list"), on: chat.pinned) { nav.store.toggle(pin: chat.id) } }
      tile(chat.muted ? "bell.slash.fill" : "bell", chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), chat.muted ? L("แจ้งเตือนอีกครั้ง", "Tell me about it again") : L("ไม่ต้องแจ้งเตือนเรื่องนี้", "No notifications from this chat"), on: chat.muted) { nav.store.toggle(mute: chat.id) }
      if chat.session != nil {
        if busy { tile("ellipsis", L("รอสักครู่", "One moment"), "") {}.disabled(true) }
        else if chat.state == .awake { tile("moon.zzz", L("ให้หลับ", "Sleep"), L("แชทยังอยู่ พิมพ์เมื่อไหร่ก็ตื่น", "The chat stays. A message wakes it.")) { change { try await nav.store.sleep(chat.id) } } }
        else if chat.state == .asleep || chat.state == .failed { tile("sunrise", L("ปลุกไว้", "Wake"), L("ให้ตื่นค้างไว้ จะตอบเร็วขึ้น", "Keep it awake, so it answers faster")) { change { try await nav.store.wake(chat.id) } } }
      }
    }
  }
  private func change(_ work: @escaping () async throws -> Void) {
    busy = true
    Task { do { try await work() } catch { nav.store.conversation(chat.id).problem = error.localizedDescription }; busy = false }
  }
  private func tile(_ symbol: String, _ words: String, _ help: String, on: Bool = false, _ act: @escaping () -> Void) -> some View {
    Button(action: act) {
      VStack(spacing: 3) {
        Image(systemName: symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(on ? T.text : T.text2).frame(height: 20)
        Txt(words, .small, T.text).lineLimit(1)
      }.frame(maxWidth: .infinity, minHeight: 56)
    }.buttonStyle(DetailsPress()).background(T.sheet).clipShape(.rect(cornerRadius: 12, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.ink(on ? 0.35 : 0.08), lineWidth: on ? 1 : 0.5)).help(help).accessibilityLabel(words)
  }
}
