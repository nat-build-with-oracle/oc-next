import OracleCore
import OracleKit
import SwiftUI

/// the task that is open in the list; the details set it before they go there
@MainActor @Observable final class TaskChoice { static let shared = TaskChoice(); var open: String? }

/// work that oracles do on their own and report on: what runs, what went wrong, what waits to start, what is done
struct TasksView: View {
  let nav: Nav
  var body: some View {
    let jobs = nav.store.jobs.sorted { ($0.ended ?? $0.created) > ($1.ended ?? $1.created) }
    Sheeted(L("งาน", "Tasks"), close: { nav.closeLayers() }) {
      Group {
        if jobs.isEmpty, !nav.canGiveJob { NoWorkers() }
        else if jobs.isEmpty { Blank(L("ยังไม่มีงาน", "No tasks yet"), L("มอบงานให้ oracle ไปทำเอง แล้วกลับมาอ่านผลตรงนี้", "Give an oracle something to do on its own, then read the result here")).frame(maxWidth: .infinity, maxHeight: .infinity) }
        else {
          SheetPage {
            ForEach([Job.State.doing, .failed, .todo, .done], id: \.self) { s in
              let mine = jobs.filter { $0.state == s }
              if !mine.isEmpty { SheetPart(Say.job(s), count: mine.count) { Fewer(mine, few: s == .done ? 12 : 50) { TaskRow(nav: nav, job: $0) } } }
            }
          }
        }
      }.foot { if nav.canGiveJob { FormFoot(words: L("มอบงานใหม่", "New task")) { nav.sheet = .newJob(nav.chat) } } }
    }
  }
}

/// nobody here is in a team, and only those can take a task
struct NoWorkers: View {
  var body: some View {
    Blank(L("ยังไม่มี oracle ที่รับงานได้", "No oracle can take tasks yet"), L("เฉพาะ oracle ที่อยู่ในทีมเท่านั้นที่รับงานได้ เพิ่ม oracle เข้าทีมใน purrbot ก่อน", "Only oracles in a team take tasks. Put one in a team in purrbot first."))
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// how a task is, told by its shape: an arc that turns, a mark, an empty ring
struct TaskMark: View {
  let state: Job.State
  var body: some View {
    Group {
      switch state {
      case .todo: Sign("circle", 18, T.text3)
      case .doing: SpinArc(T.text, width: 2).slot(16, 16)
      case .done: Sign("checkmark.circle", 18, T.text2)
      case .failed: Sign("exclamationmark.circle.fill", 18, T.danger)
      }
    }.slot(28, 28)
  }
}

/// one task. A tap opens it in place: what was asked, what came back, and what one can do next
struct TaskRow: View {
  let nav: Nav, job: Job
  private var isOpen: Bool { TaskChoice.shared.open == job.id }
  private var worker: Chat? { nav.store.chat(job.bot) }
  /// another oracle may have given it; "you" needs no word
  private var by: String? { job.by.flatMap { $0 == "you" ? nil : nav.store.chat($0).map(Say.name) ?? $0 } }
  private var start: String? { switch job.state { case .todo: L("เริ่มทำ", "Start"); case .failed: L("ลองอีกครั้ง", "Try again"); default: nil } }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { withAnimation(Motion.isLess ? nil : .easeInOut(duration: 0.2)) { TaskChoice.shared.open = isOpen ? nil : job.id } } label: {
        HStack(spacing: 12) {
          TaskMark(state: job.state)
          VStack(alignment: .leading, spacing: 0) {
            Txt(job.title, .row.weight(.medium), T.text).few(isOpen ? nil : 2)
            Txt([worker.map(Say.name), by.map { L("จาก \($0)", "from \($0)") }, Say.time(job.ended ?? job.created)].compactMap { $0 }.joined(separator: " · "), .preview, T.text2).monospacedDigit()
          }
          Spacer(minLength: 4)
          Chevron(open: isOpen)
        }.multilineTextAlignment(.leading).padding(.vertical, 10).frame(minHeight: 64)
      }.buttonStyle(RowPress()).accessibilityElement(children: .combine).accessibilityLabel([job.title, Say.job(job.state), worker.map(Say.name) ?? "", Say.time(job.ended ?? job.created)].joined(separator: ", ")).accessibilityValue(isOpen ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed"))
      if isOpen { opened.padding(.leading, 40).padding(.bottom, 20) }
    }
    .contextMenu {
      Button(L("เปิดแชท", "Open the chat"), systemImage: "bubble.left") { nav.go(job.bot) }
      if job.canStop { Button(L("หยุดงานนี้", "Stop this task"), systemImage: "stop.circle") { nav.store.stop(job) } }
      if let start { Button(start, systemImage: "play") { nav.store.run(job) } }
      if let r = job.result, !r.isEmpty { Button(L("คัดลอกผล", "Copy the result"), systemImage: "doc.on.doc") { Clip.copy(r) } }
    }
  }
  private var opened: some View {
    VStack(alignment: .leading, spacing: 16) {
      if !job.detail.isEmpty { LongText(text: job.detail, role: .preview) }
      if let r = job.result, !r.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          SectionWord(job.state == .failed ? L("ทำไมไม่สำเร็จ", "What went wrong") : L("ผล", "Result"))
          MarkdownView(r, style: T.markdown).equatable().frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      Keys {
        if let start { Button(start) { nav.store.run(job) }.buttonStyle(Capsuled()) }
        if job.canStop { Button(L("หยุด", "Stop")) { nav.store.stop(job) }.buttonStyle(Capsuled()) }
        Button(L("เปิดแชท", "Open the chat")) { nav.go(job.bot) }.buttonStyle(Capsuled())
        if let r = job.result, !r.isEmpty { Button(L("คัดลอกผล", "Copy")) { Clip.copy(r) }.buttonStyle(Capsuled(kind: .bare)) }
      }
    }
  }
}
