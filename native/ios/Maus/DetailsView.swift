import OracleCore
import OracleKit
import SwiftUI

/// About the open chat: who it is, what one can do with it, and everything that is known. A sheet, or a column where there
/// is room.
struct DetailsView: View {
  let nav: Nav
  var body: some View {
    PaperPage(L("รายละเอียด", "Details")) {
      if let c = nav.current {
        DetailsWho(chat: c, nav: nav)
        DetailsActions(chat: c, nav: nav)
        if let p = plan { PaperBlock(L("แผน เสร็จ \(p.count { $0.state == .done }) จาก \(p.count)", "Plan, \(p.count { $0.state == .done }) of \(p.count) done")) { PlanList(plan: p, live: nav.conversation?.turn != nil).padding(16) } }
        if c.kind == .group { DetailsMembers(chat: c, nav: nav) } else { DetailsFacts(chat: c, nav: nav) }
        if c.kind == .oracle { DetailsTopics(chat: c, nav: nav) }
        if c.bot != nil { DetailsJobs(chat: c, nav: nav) }
        if c.kind == .topic || c.kind == .group {
          PaperBlock(note: L("ข้อความเดิมยังอยู่ในคอมของคุณ", "Its messages stay on your computer")) {
            PaperButton("eye.slash", c.kind == .group ? L("ซ่อนกลุ่มนี้จากรายชื่อ", "Hide this group from the list") : L("ซ่อนเรื่องนี้จากรายชื่อ", "Hide this topic from the list")) { nav.panel = nil; ListUndo.shared.hide(c, nav) }
          }
        }
      } else { Nothing("bubble.left", L("ยังไม่ได้เปิดแชท", "No chat is open"), L("เลือกแชทจากรายชื่อก่อน", "Pick one from the list first")) }
    }.id(nav.chat)
  }
  /// the plan being worked on, or the last one with something left. A finished plan is history.
  private var plan: [Todo]? {
    guard let c = nav.conversation else { return nil }
    if let p = c.turn?.plan, !p.isEmpty { return p }
    guard let p = c.messages.last(where: { !$0.plan.isEmpty })?.plan, p.contains(where: { $0.state != .done }) else { return nil }
    return p
  }
}

/// face, name, what it does, and its state in words. The face is a button: its look can be changed.
private struct DetailsWho: View {
  let chat: Chat, nav: Nav
  var body: some View {
    VStack(spacing: 2) {
      if chat.kind == .group { HStack(spacing: -16) { ForEach(chat.members.prefix(4)) { FaceView($0.face, size: 64).padding(3).background(T.side, in: .circle) } }.padding(.bottom, 10).accessibilityHidden(true) }
      else {
        Button { nav.sheet = .look(chat.kind == .topic ? chat.parent ?? chat.id : chat.id) } label: {
          StateFace(chat: chat, size: 92, tellsNews: false).padding(8).overlay(alignment: .topTrailing) { if chat.kind != .session { Image(systemName: "paintpalette").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text).frame(width: 32, height: 32).background(T.sheet, in: .circle).overlay(Circle().strokeBorder(T.ink(0.12), lineWidth: 0.5)) } }
        }.buttonStyle(Press(shape: Circle(), fades: false)).disabled(chat.kind == .session).padding(.bottom, 6).accessibilityLabel(L("เปลี่ยนรูปและสีของ \(chat.name)", "Change the picture and colour of \(chat.name)"))
      }
      Txt(Say.name(chat), .heading, T.text).whole().accessibilityAddTraits(.isHeader)
      if let under { Txt(under, .preview, T.text2).whole() }
      if chat.kind != .group || chat.state.isWorking || chat.needsYou { state.padding(.top, 10) }
      if chat.queued > 0 { Txt(L("รอส่ง \(chat.queued) ข้อความ", chat.queued == 1 ? "1 message waits to go out" : "\(chat.queued) messages wait to go out"), .small, T.text2).padding(.top, 6) }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
  }
  private var state: some View {
    let ink = switch chat.state { case .needsYou: T.needs; case .failed: T.danger; case .awake: T.success; default: T.text2 }
    return HStack(spacing: 6) {
      Txt(Say.state(chat), .label, ink).whole()
      if case .working(_, let since) = chat.state { RunningClock(since: since).role(.label).foregroundStyle(ink).fixedSize() }
    }.padding(.horizontal, 16).padding(.vertical, 7).background(ink.opacity(0.11), in: .rect(cornerRadius: 18, style: .continuous)).accessibilityElement(children: .combine)
  }
  private var under: String? {
    let team = nav.team(chat)
    switch chat.kind {
    case .topic: return chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") }
    case .group: return nav.size(group: chat)
    case .session: return [Say.runningHere, chat.about].compactMap { $0 }.joined(separator: " · ")
    case .oracle, .bot: return [chat.about, team.map { chat.leads ? L("หัวหน้า\($0)", "Leads \($0)") : L("อยู่ใน\($0)", "In \($0)") }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
  }
}

/// The few things one does with a chat: tiles in one row, or lines where there are only one or two of them and where the words
/// are very large.
private struct DetailsActions: View {
  let chat: Chat, nav: Nav
  @State private var busy = false
  @State private var problem: String?
  @Environment(\.dynamicTypeSize) private var reader
  private struct Act: Identifiable { let id: String, symbol: String, words: String; var needsLine = false; let run: () -> Void }
  var body: some View {
    let all = acts
    Group {
      if reader.isAccessibilitySize || all.count < 3 { PaperBlock { ForEach(all) { a in PaperButton(a.symbol, a.words, run: a.run).disabled(a.needsLine && nav.store.isOff).accessibilityIdentifier(a.id) } } }
      else { HStack(spacing: 8) { ForEach(all) { a in tile(a).disabled(a.needsLine && nav.store.isOff).accessibilityIdentifier(a.id) } }.fixedSize(horizontal: false, vertical: true) }
      if let problem { Txt(Say.problem(problem), .small, T.danger).whole().padding(.horizontal, 16) }
    }.disabled(busy)
  }
  private var acts: [Act] {
    let s = nav.store, id = chat.id
    var all = [Act(id: "find", symbol: "magnifyingglass", words: L("ค้น", "Find")) { nav.closeLayers(); nav.find = "" }]
    switch chat.kind {
    case .oracle: all.append(Act(id: Mark.newTopic.rawValue, symbol: "plus.bubble", words: L("เรื่องใหม่", "Topic")) { nav.newTopic(with: id) })
    case .topic: all.append(Act(id: "rename", symbol: "pencil", words: L("เปลี่ยนชื่อ", "Rename")) { nav.sheet = .rename(id) })
    case .bot: all.append(Act(id: "job", symbol: "checklist", words: L("มอบงาน", "Task")) { nav.sheet = .newJob(id) })
    case .group: break
    case .session: return all
    }
    all.append(Act(id: "pin", symbol: chat.pinned ? "pin.slash" : "pin", words: chat.pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin")) { s.toggle(pin: id) })
    all.append(Act(id: "mute", symbol: chat.muted ? "bell" : "bell.slash", words: chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute")) { s.toggle(mute: id) })
    guard chat.session != nil, chat.kind != .group else { return all }
    if chat.state == .awake { all.append(Act(id: "sleep", symbol: "moon.zzz", words: L("ให้หลับ", "Sleep"), needsLine: true) { change { try await s.sleep(id) } }) }
    if chat.state == .asleep || chat.state == .failed { all.append(Act(id: "wake", symbol: "sunrise", words: L("ปลุกไว้", "Wake"), needsLine: true) { change { try await s.wake(id) } }) }
    return all
  }
  private func change(_ work: @escaping () async throws -> Void) {
    busy = true
    problem = nil
    Task { do { try await work() } catch { problem = error.localizedDescription }; busy = false }
  }
  private func tile(_ a: Act) -> some View {
    Button(action: a.run) {
      VStack(spacing: 6) {
        Image(systemName: a.symbol).font(.system(size: 19, weight: .medium)).foregroundStyle(T.text).frame(height: 24).contentTransition(.symbolEffect(.replace))
        Txt(a.words, .small.weight(.medium), T.text).lineLimit(2).multilineTextAlignment(.center)
      }.padding(.horizontal, 2).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 68, maxHeight: .infinity)
    }.buttonStyle(.row(T.small)).paperCard(T.small)
  }
}
