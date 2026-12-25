import OracleCore
import OracleKit
import SwiftUI

/// what the page shows, kept while one goes to a chat and back
@MainActor @Observable final class TasksState {
  static let shared = TasksState()
  var only: Job.State?
  var open: Set<String> = []
  func show(_ j: Job) { only = nil; open = [j.id] }
  /// what runs, what went wrong, what waits, then what is done; the newest first in each
  nonisolated static func before(_ a: Job, _ b: Job) -> Bool {
    let order: [Job.State] = [.doing, .failed, .todo, .done]
    let x = order.firstIndex(of: a.state) ?? 0, y = order.firstIndex(of: b.state) ?? 0
    return x == y ? time(a) > time(b) : x < y
  }
  /// when it ended, else when it was given. A task that runs again still carries the end of its last run: that is not shown.
  nonisolated static func ended(_ j: Job) -> Date? { j.state == .done || j.state == .failed ? j.ended : nil }
  nonisolated static func time(_ j: Job) -> Date { ended(j) ?? j.created }
}

/// the page with tasks: what the oracles were given to do on their own
struct TasksPage: View {
  let nav: Nav
  @Bindable private var state = TasksState.shared
  var body: some View {
    let jobs = nav.store.jobs, shown = jobs.filter { state.only == nil || $0.state == state.only }.sorted(by: TasksState.before)
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Txt(L("งาน", "Tasks"), .title, T.text)
        Spacer(minLength: 0)
        if !nav.store.workers.isEmpty { Button { nav.sheet = .newJob(nav.chat) } label: { Label(L("มอบงานใหม่", "New task"), systemImage: "plus") }.buttonStyle(Pill(kind: .primary, height: 28)).help(L("ให้ไปทำแล้วมาบอกผล ⇧⌘T", "Done on its own, then reported ⇧⌘T")) }
        RoundButton(symbol: "xmark", words: L("กลับไปที่แชท Esc หรือ ⇧⌘K", "Back to the chat Esc or ⇧⌘K"), size: 28) { nav.escape() }
      }.frame(maxWidth: 720).frame(height: 52).padding(.horizontal, 24).frame(maxWidth: .infinity).dragsWindow()
      if jobs.isEmpty { nothing.frame(maxHeight: .infinity) }
      else {
        SettingsChoice(picked: state.only, all: [(nil, L("ทั้งหมด", "All"), jobs.count)] + [Job.State.doing, .failed, .todo, .done].map { s in (s, Say.job(s), jobs.filter { $0.state == s }.count) }) { state.only = $0 }
          .frame(maxWidth: 720, alignment: .leading).padding(.horizontal, 24).padding(.vertical, 8)
        ScrollView {
          Group {
            if shown.isEmpty { DetailsEmpty("checkmark", L("ไม่มีงานในกลุ่มนี้", "Nothing here"), L("ลองดูกลุ่มอื่น หรือดูทั้งหมด", "Look at another group, or at all of them")).frame(maxWidth: .infinity).padding(.top, 60) }
            else { DetailsRows(shown.map { $0 }, ground: T.card) { _, j in TasksRow(job: j, nav: nav, isOpen: state.open.contains(j.id)) { if state.open.contains(j.id) { state.open.remove(j.id) } else { state.open.insert(j.id) } }.id(j.id) } }
          }.frame(maxWidth: 720).padding(.horizontal, 24).padding(.top, 4).padding(.bottom, 32).frame(maxWidth: .infinity)
        }
      }
    }.background(T.page).background { Button("") { nav.escape() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
  }
  @ViewBuilder private var nothing: some View {
    if nav.store.workers.isEmpty { DetailsEmpty("person.3", L("ยังมอบงานไม่ได้", "No one can take tasks yet"), L("มอบงานได้เฉพาะ oracle ที่อยู่ในทีม จัดทีมใน purrbot ก่อน แล้วรายชื่อจะขึ้นเอง", "Only oracles in a team can take a task. Make a team in purrbot, and they show up here.")) }
    else { DetailsEmpty("checklist", L("ยังไม่มีงาน", "No tasks yet"), L("มอบงานให้ oracle ไปทำเอง เสร็จแล้วผลจะอยู่ตรงนี้", "Give an oracle something to do on its own. The result shows up here.")) { Button(L("มอบงานใหม่", "New task")) { nav.sheet = .newJob(nav.chat) }.buttonStyle(Pill(kind: .quiet, height: 36)).help("⇧⌘T") } }
  }
}

/// a task's state as a sign
struct TasksMark: View {
  let state: Job.State
  var size: CGFloat = 20
  var body: some View {
    Group {
      switch state {
      case .todo: Circle().strokeBorder(T.text3, lineWidth: 1.5).padding(1.5)
      case .doing: SpinArc(T.accentText, width: 2).padding(1.5)
      case .done: Image(systemName: "checkmark.circle.fill").resizable().foregroundStyle(T.success)
      case .failed: Image(systemName: "exclamationmark.circle.fill").resizable().foregroundStyle(T.danger)
      }
    }.frame(width: size, height: size).accessibilityLabel(Say.job(state))
  }
}

private struct TasksRow: View {
  let job: Job, nav: Nav, isOpen: Bool, toggle: () -> Void
  private var who: Chat? { nav.store.chat(job.bot) }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button(action: toggle) {
        HStack(spacing: 12) {
          TasksMark(state: job.state)
          VStack(alignment: .leading, spacing: 1) {
            Txt(job.title, Role(14, .medium, line: 19, thai: 22), T.text).lineLimit(isOpen ? nil : 1).multilineTextAlignment(.leading)
            HStack(spacing: 5) {
              if let w = who { FaceView(w.face, size: 16) }
              Txt([who.map(Say.name) ?? String(job.bot.split(separator: "/").last ?? ""), Say.job(job.state)].joined(separator: " · "), .small, job.state == .failed ? T.danger : T.text2).lineLimit(1)
            }
          }
          Spacer(minLength: 8)
          Txt(Say.time(TasksState.time(job)), .time, T.text3).fixedSize()
          Chevron(open: isOpen)
        }.padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 56)
      }.buttonStyle(DetailsPress()).help(isOpen ? L("ปิด", "Close") : L("ดูรายละเอียดและผล", "Look at the text and the result")).accessibilityLabel("\(job.title), \(Say.job(job.state))")
      if isOpen { inside.padding(.leading, 46).padding(.trailing, 14).padding(.top, 2).padding(.bottom, 14) }
    }.contextMenu { chat; stop; again }
  }
  private var inside: some View {
    VStack(alignment: .leading, spacing: 12) {
      if !job.detail.isEmpty { Txt(job.detail, Role(14, line: 20, thai: 23), T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
      if let r = job.result, !r.isEmpty {
        VStack(alignment: .leading, spacing: 6) {
          HStack { Txt(job.state == .failed ? L("ทำไม่สำเร็จเพราะ", "Why it failed") : L("ผล", "Result"), .small, job.state == .failed ? T.danger : T.text2); Spacer(); CardsCopy(text: r, words: L("คัดลอกผล", "Copy the result")) }
          MarkdownView(r, style: T.markdown).equatable().frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 14).padding(.vertical, 10).background(job.state == .failed ? T.danger.opacity(0.08) : T.sheet, in: .rect(cornerRadius: 12, style: .continuous))
      }
      HStack(spacing: 8) {
        Txt(when, .small, T.text2).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        chat.buttonStyle(Pill(height: 28))
        stop.buttonStyle(Pill(height: 28))
        again.buttonStyle(Pill(kind: .primary, height: 28))
      }
    }
  }
  private var when: String {
    let by = job.by == "you" ? L("คุณสั่ง", "You asked") : job.by.map { L("\($0) สั่ง", "\($0) asked") } ?? L("สั่ง", "Asked")
    return "\(by) \(Say.day(job.created))" + (TasksState.ended(job).map { " · " + (job.state == .failed ? L("หยุด ", "stopped ") : L("เสร็จ ", "done ")) + Say.day($0) } ?? "")
  }
  /// the chat the work was done in, when it still is one
  @ViewBuilder private var chat: some View {
    let id = job.session.flatMap { s in nav.store.chats.values.first { $0.session == s }?.id } ?? who?.id
    if let id { Button(L("เปิดแชท", "Open the chat")) { nav.go(id) }.help(L("ไปที่แชทของ \(who.map(Say.name) ?? "")", "Go to the chat with \(who.map(Say.name) ?? "")")) }
  }
  /// it ends as done, with what is written so far
  @ViewBuilder private var stop: some View {
    if job.canStop { Button(L("หยุดงานนี้", "Stop this task")) { nav.store.stop(job) }.help(L("จบงานด้วยสิ่งที่เขียนไว้แล้ว", "Ends it with what is written so far")) }
  }
  @ViewBuilder private var again: some View {
    switch job.state {
    case .todo: Button(L("เริ่มทำ", "Start")) { nav.store.run(job) }.help(L("ให้เริ่มทำงานนี้ตอนนี้", "Let it begin now"))
    case .failed: Button(L("ลองอีกครั้ง", "Try again")) { nav.store.run(job) }.help(L("ให้ทำงานนี้ใหม่", "Do it once more"))
    case .doing, .done: EmptyView()
    }
  }
}
