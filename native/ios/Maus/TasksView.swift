import OracleCore
import OracleKit
import SwiftUI

@MainActor @Observable final class TaskOrder {
  static let shared = TaskOrder()
  /// tasks whose text and result are open; kept while one goes to a chat and back
  var open: Set<String> = []
  /// what runs, what went wrong, what waits, then what is done; the newest first in each
  nonisolated static let states: [Job.State] = [.doing, .failed, .todo, .done]
  nonisolated static func before(_ a: Job, _ b: Job) -> Bool {
    let x = states.firstIndex(of: a.state) ?? 0, y = states.firstIndex(of: b.state) ?? 0
    return x == y ? time(a) > time(b) : x < y
  }
  /// when it ended, else when it was given. A task that runs again still carries the end of its last run: that is not shown.
  nonisolated static func ended(_ j: Job) -> Date? { j.state == .done || j.state == .failed ? j.ended : nil }
  nonisolated static func time(_ j: Job) -> Date { ended(j) ?? j.created }
}

/// what the oracles were given to do on their own: what runs first, then what failed, what waits, and what is done
struct TasksView: View {
  let nav: Nav
  @State private var all = false
  var body: some View {
    let jobs = nav.store.jobs.sorted(by: TaskOrder.before), few = 6
    PaperPage(L("งาน", "Tasks")) {
      if let t = LineTrouble.now(nav.store) { TroubleCard(trouble: t) }
      ForEach(TaskOrder.states, id: \.self) { s in
        let some = jobs.filter { $0.state == s }, cut = s == .done && some.count > few + 1 && !all
        if !some.isEmpty {
          PaperBlock(title(s, some.count)) {
            ForEach(cut ? Array(some.prefix(few)) : some) { TaskRow(job: $0, nav: nav) }
            if cut { Button { all = true } label: { Txt(L("ดูทั้ง \(some.count) งาน", "Show all \(some.count)"), .body, T.accentText).padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading) }.buttonStyle(Press(shape: Rectangle())) }
          }
        }
      }
      if jobs.isEmpty {
        if !nav.canGiveJob { NoWorkers() }
        else { Nothing("checklist", L("ยังไม่มีงาน", "No tasks yet"), L("มอบงานให้ oracle ไปทำเอง เสร็จแล้วผลจะอยู่ตรงนี้", "Give an oracle something to do on its own. The result shows up here.")) }
      }
    } foot: {
      if nav.canGiveJob { Button { nav.sheet = .newJob(nav.chat) } label: { Label(L("มอบงานใหม่", "New task"), systemImage: "plus") }.buttonStyle(Pill(kind: .ink, wide: true)) }
    }
  }
  private func title(_ s: Job.State, _ n: Int) -> String {
    switch s { case .doing: L("กำลังทำ \(n)", "Running \(n)"); case .failed: L("ไม่สำเร็จ \(n)", "Failed \(n)"); case .todo: L("รอเริ่ม \(n)", "Not started \(n)"); case .done: L("เสร็จแล้ว \(n)", "Done \(n)") }
  }
}

/// a task's state as a sign
struct TaskMark: View {
  let state: Job.State
  var size: CGFloat = 22
  var body: some View {
    Group {
      switch state {
      case .todo: Circle().strokeBorder(T.ink(0.35), lineWidth: 2)
      case .doing: ZStack { Circle().strokeBorder(T.ink(0.12), lineWidth: 2.5); SpinArc(T.text, width: 2.5, part: 0.35) }
      case .done: Image(systemName: "checkmark.circle.fill").resizable().foregroundStyle(T.success)
      case .failed: Image(systemName: "exclamationmark.circle.fill").resizable().foregroundStyle(T.danger)
      }
    }.frame(width: size, height: size).accessibilityElement().accessibilityLabel(Say.job(state))
  }
}

private struct TaskRow: View {
  let job: Job, nav: Nav
  @Environment(\.dynamicTypeSize) private var reader
  private var who: Chat? { nav.store.chat(job.bot) }
  private var isOpen: Bool { TaskOrder.shared.open.contains(job.id) }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { withAnimation(.snappy(duration: 0.25)) { TaskOrder.shared.open.formSymmetricDifference([job.id]) } } label: {
        HStack(alignment: .top, spacing: 12) {
          TaskMark(state: job.state).padding(.top, 1)
          VStack(alignment: .leading, spacing: 2) {
            Txt(job.title, .body.weight(.medium), T.text).lineLimit(isOpen ? nil : 2).whole().multilineTextAlignment(.leading)
            HStack(spacing: 6) {
              if let w = who { FaceView(w.face, size: 18) }
              Txt([who.map(Say.name) ?? String(job.bot.split(separator: "/").last ?? ""), Say.time(TaskOrder.time(job))].joined(separator: " · "), .small, T.text2).lineLimit(1)
            }
          }
          Spacer(minLength: 0)
          Chevron(open: isOpen).padding(.top, 6)
        }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
      }.buttonStyle(Press(shape: Rectangle())).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityValue(isOpen ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed"))
      if isOpen { inside.padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 8).transition(.opacity) }
      if let act { act.disabled(nav.store.isOff).padding(.leading, reader.isAccessibilitySize ? 16 : 50).padding(.trailing, 16).padding(.bottom, 14) }
    }
  }
  private var inside: some View {
    VStack(alignment: .leading, spacing: 12) {
      if !job.detail.isEmpty { Txt(job.detail, .body, T.text).whole() }
      if let r = job.result, !r.isEmpty {
        let bad = job.state == .failed
        VStack(alignment: .leading, spacing: 6) {
          Txt(bad ? L("ทำไม่สำเร็จเพราะ", "Why it failed") : L("ผล", "Result"), .small.weight(.medium), bad ? T.danger : T.text2)
          MarkdownView(r, style: T.markdown).equatable().frame(maxWidth: .infinity, alignment: .leading)
        }.padding(14).background(bad ? T.danger.opacity(0.08) : T.ink(0.045), in: .rect(cornerRadius: T.inner, style: .continuous))
          .contextMenu { Button(L("คัดลอกผล", "Copy the result"), systemImage: "doc.on.doc") { Clip.copy(r) }.tint(T.text) }
      }
      Txt(when, .small, T.text2).whole()
      // the chat the work was done in, when it still is one
      if let id = job.session.flatMap({ s in nav.store.chats.values.first { $0.session == s }?.id }) ?? who?.id { Button(L("เปิดแชท", "Open the chat")) { nav.go(id) }.buttonStyle(Pill()) }
    }
  }
  private var when: String {
    let by = job.by == "you" ? L("คุณสั่ง", "You asked") : job.by.map { L("\($0) สั่ง", "\($0) asked") } ?? L("สั่ง", "Asked")
    return "\(by) \(Say.day(job.created))" + (TaskOrder.ended(job).map { " · " + (job.state == .failed ? L("หยุด ", "stopped ") : L("เสร็จ ", "done ")) + Say.day($0) } ?? "")
  }
  /// the one thing a task in this state can be told, in sight without opening it
  private var act: AnyView? {
    switch job.state {
    case .doing: job.canStop ? AnyView(Button(L("หยุดงานนี้", "Stop")) { nav.store.stop(job); Touch.sent() }.buttonStyle(Pill(kind: .danger)).accessibilityHint(L("จบงานด้วยสิ่งที่เขียนไว้แล้ว", "Ends it with what is written so far"))) : nil
    case .todo: AnyView(Button(L("เริ่มทำ", "Start")) { nav.store.run(job); Touch.sent() }.buttonStyle(Pill()))
    case .failed: AnyView(Button(L("ลองอีกครั้ง", "Try again")) { nav.store.run(job); Touch.sent() }.buttonStyle(Pill()))
    case .done: nil
    }
  }
}
