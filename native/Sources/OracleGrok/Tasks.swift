import OracleCore
import OracleKit
import SwiftUI

/// the task that is open on the page; the details panel sets it before it goes there
@MainActor @Observable final class TasksChoice { static let shared = TasksChoice(); var open: String? }

/// the page with tasks: work that oracles do on their own and report on
struct TasksPage: View {
  let nav: Nav
  /// nil = every state
  @State private var only: Job.State?
  @State private var allDone = false
  /// what runs, what went wrong, what waits to start, and then what is finished
  private static let order: [Job.State] = [.doing, .failed, .todo, .done]

  var body: some View {
    let jobs = nav.store.jobs.sorted { ($0.ended ?? $0.created) > ($1.ended ?? $1.created) }
    let count = Dictionary(grouping: jobs, by: \.state).mapValues(\.count)
    // the last task of a state may leave it while one looks at that state only
    let now = only.flatMap { count[$0] == nil ? nil : $0 }
    VStack(spacing: 0) {
      SurfaceHead(title: L("งาน", "Tasks")) {
        if !jobs.isEmpty { Button { nav.sheet = .newJob(nil) } label: { Label(L("มอบงาน", "New task"), systemImage: "plus") }.buttonStyle(Capsuled(kind: .accent)).help("⇧⌘T") }
        IconButton(symbol: "xmark", words: L("กลับไปที่แชท  Esc", "Back to the chat  Esc"), size: 28) { nav.escape() }.keyboardShortcut(.cancelAction)
      }
      if jobs.isEmpty { nothing } else {
        ScrollView {
          VStack(alignment: .leading, spacing: 18) {
            SheetsFlow(gap: 6) {
              chip(L("ทั้งหมด", "All"), jobs.count, on: now == nil) { only = nil }
              ForEach(Self.order.filter { count[$0] != nil }, id: \.self) { s in chip(Say.job(s), count[s] ?? 0, on: now == s) { only = s } }
            }
            ForEach(Self.order.filter { count[$0] != nil && (now == nil || now == $0) }, id: \.self) { s in
              let mine = jobs.filter { $0.state == s }, long = s == .done && mine.count > 25 && !allDone
              VStack(alignment: .leading, spacing: 6) {
                if now == nil { SurfaceTitle(Say.job(s), count: mine.count) }
                SurfaceBox {
                  ForEach(long ? mine.prefix(20) : mine[...]) { TasksRow(nav: nav, job: $0) }
                  if long { SurfaceLine(words: L("ดูทั้ง \(mine.count) งาน", "Show all \(mine.count)")) { allDone = true } }
                }
              }
            }
          }.padding(.horizontal, 22).padding(.vertical, 18).frame(maxWidth: 764).frame(maxWidth: .infinity).surfaceScrollers()
        }
      }
    }.background(T.page)
  }

  private func chip(_ words: String, _ n: Int, on: Bool, _ action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 6) { Txt(words, .button, on ? T.text : T.text2); Txt("\(n)", .small, T.text2).monospacedDigit() }.padding(.horizontal, 12).frame(minHeight: 30)
        .background { if on { Capsule().fill(T.selected) } }
    }.buttonStyle(SurfacePress(radius: 15, rest: 0.05)).accessibilityAddTraits(on ? .isSelected : [])
  }

  private var nothing: some View {
    let able = !nav.store.workers.isEmpty
    return VStack(spacing: 6) {
      Image(systemName: able ? "checklist" : "person.2").font(.system(size: 28, weight: .light)).foregroundStyle(T.text3).padding(.bottom, 8).accessibilityHidden(true)
      Txt(able ? L("ยังไม่มีงาน", "No tasks yet") : L("ยังไม่มี oracle ที่รับงานได้", "No oracle can take tasks yet"), .empty, T.text)
      Txt(able ? L("มอบงานให้ oracle ไปทำเอง แล้วกลับมาอ่านผลตรงนี้", "Give an oracle something to do on its own, then read the result here") : L("เฉพาะ oracle ที่อยู่ในทีมเท่านั้นที่รับงานได้ เพิ่ม oracle เข้าทีมใน purrbot ก่อน", "Only oracles in a team take tasks. Put one in a team in purrbot first."), .preview, T.text2).frame(maxWidth: 360).fixedSize(horizontal: false, vertical: true)
      if able { Button(L("มอบงานแรก", "Give the first task")) { nav.sheet = .newJob(nil) }.buttonStyle(Capsuled(kind: .accent)).help("⇧⌘T").padding(.top, 12) }
    }.multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct TasksMark: View {
  let state: Job.State
  var body: some View {
    Group {
      switch state {
      case .todo: Image(systemName: "circle").foregroundStyle(T.text3)
      case .doing: SpinArc(T.text, width: 1.8).frame(width: 14, height: 14)
      case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(T.success)
      case .failed: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(T.danger)
      }
    }.font(.system(size: 16)).frame(width: 20, height: 20).accessibilityLabel(Say.job(state))
  }
}

/// one task. A click opens it in place: what was asked, what came back, and what one can do next.
struct TasksRow: View {
  let nav: Nav, job: Job
  private var isOpen: Bool { TasksChoice.shared.open == job.id }
  private var worker: Chat? { nav.store.chat(job.bot) }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { TasksChoice.shared.open = isOpen ? nil : job.id } label: {
        HStack(spacing: 12) {
          TasksMark(state: job.state)
          VStack(alignment: .leading, spacing: 2) {
            Txt(job.title, .preview.weight(.medium), T.text).lineLimit(isOpen ? nil : 1)
            HStack(spacing: 6) {
              if let w = worker { FaceView(w.face, size: 16) }
              Txt(worker.map(Say.name) ?? "", .small, T.text2).lineLimit(1)
              if let by { Txt(L("จาก \(by)", "from \(by)"), .small, T.text2).lineLimit(1) }
            }
          }
          Spacer(minLength: 8)
          if job.state == .doing { Txt(Say.job(.doing), .small, T.text2).fixedSize() }
          Txt(Say.time(job.ended ?? job.created), .small, T.text2).monospacedDigit().fixedSize().help(job.ended.map { L("จบ ", "Ended ") + Say.day($0) } ?? L("สั่งเมื่อ ", "Given ") + Say.day(job.created))
          Chevron(open: isOpen)
        }.multilineTextAlignment(.leading).padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 58)
      }.buttonStyle(SurfacePress())
      if isOpen { opened.padding(.leading, 46).padding(.trailing, 14).padding(.bottom, 14) }
    }
    .contextMenu {
      Button(L("เปิดแชท", "Open the chat")) { nav.go(job.bot) }
      if job.canStop { Button(L("หยุดงานนี้", "Stop this task")) { nav.store.stop(job) } }
      if let words = start { Button(words) { nav.store.run(job) } }
      if let r = job.result, !r.isEmpty { Button(L("คัดลอกผล", "Copy the result")) { Mac.copy(r) } }
    }
  }
  /// another oracle may have given it; "you" needs no word
  private var by: String? { job.by.flatMap { $0 == "you" ? nil : nav.store.chat($0).map(Say.name) ?? $0 } }
  private var start: String? { switch job.state { case .todo: L("เริ่มทำ", "Start"); case .failed: L("ลองอีกครั้ง", "Try again"); default: nil } }

  private var opened: some View {
    VStack(alignment: .leading, spacing: 12) {
      if !job.detail.isEmpty { SurfaceText(text: job.detail, role: .preview, color: T.text2, lines: 8) }
      if let r = job.result, !r.isEmpty {
        VStack(alignment: .leading, spacing: 6) {
          HStack { Txt(job.state == .failed ? L("ทำไมไม่สำเร็จ", "What went wrong") : L("ผล", "Result"), .section, T.text3); Spacer(); SurfaceCopy(text: r, words: L("คัดลอกผล", "Copy the result")) }.frame(minHeight: 24)
          TasksResult(text: r)
        }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 12).background(T.raised, in: .rect(cornerRadius: 10, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.ink(0.08), lineWidth: 1))
      }
      HStack(spacing: 8) {
        if job.canStop { Button(L("หยุด", "Stop")) { nav.store.stop(job) }.buttonStyle(Capsuled(kind: .bordered)).help(L("หยุดงานนี้", "Stop this task")) }
        if let start { Button(start) { nav.store.run(job) }.buttonStyle(Capsuled(kind: .accent)) }
        Button(L("เปิดแชท", "Open the chat")) { nav.go(job.bot) }.buttonStyle(Capsuled(kind: .bordered))
      }
    }
  }
}

/// a result as Markdown; a very long one opens with "show all"
private struct TasksResult: View {
  let text: String
  @State private var open = false
  private var long: Bool { text.count > 1200 || text.count(where: { $0 == "\n" }) > 24 }
  /// cut between two paragraphs, so no table or code block is left half open where it can be helped
  private var cut: String { let head = String(text.split(separator: "\n", omittingEmptySubsequences: false).prefix(16).joined(separator: "\n").prefix(1000)); return (head.range(of: "\n\n", options: .backwards).map { String(head[..<$0.lowerBound]) } ?? head) }
  var body: some View {
    MarkdownView(long && !open ? cut : text, style: T.markdown()).equatable().frame(maxWidth: .infinity, alignment: .leading)
    if long { ShowAll(words: L("แสดงทั้งหมด", "Show all"), open: $open) }
  }
}
