import OracleCore
import OracleKit
import SwiftUI

/// which tasks the page shows; a row in the details panel or a new task sets it from outside
@MainActor @Observable final class TasksPlace {
  static let shared = TasksPlace()
  var open: String?
  /// nil = all
  var only: Job.State?
  func show(_ job: Job, _ nav: Nav) { only = nil; open = job.id; nav.page = .tasks }
}

/// ⇧⌘K: what the oracles were given to do on their own, and what came of it
struct TasksPage: View {
  let nav: Nav
  private var place: TasksPlace { .shared }

  var body: some View {
    let jobs = nav.store.jobs.sorted { ($0.ended ?? $0.created) > ($1.ended ?? $1.created) }
    let shown = place.only.map { s in jobs.filter { $0.state == s } } ?? jobs
    VStack(spacing: 0) {
      PageHeader(title: L("งาน", "Tasks")) { if !nav.store.workers.isEmpty, !jobs.isEmpty { new(28) }; IconButton(symbol: "xmark", words: L("กลับไปที่แชท  ⇧⌘K", "Back to the chat  ⇧⌘K")) { nav.page = .chat; nav.focus.take() } }
      if nav.store.workers.isEmpty { noWorkers } else if jobs.isEmpty { none } else {
        ViewThatFits(in: .horizontal) {
          filters(jobs); filters(jobs, 26); ScrollView(.horizontal) { filters(jobs, 26) }.scrollIndicators(.never)
        }.frame(maxWidth: 760, alignment: .leading).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 10)
        ScrollViewReader { to in
          ScrollView {
            LazyVStack(spacing: 0) {
              if shown.isEmpty, let s = place.only { Txt(L("ไม่มีงานที่ “\(Say.job(s))”", "No tasks “\(Say.job(s))”"), .preview, T.text3).padding(.vertical, 40).frame(maxWidth: .infinity) }
              ForEach(Array(shown.enumerated()), id: \.element.id) { i, j in
                TaskRow(nav: nav, job: j, open: place.open == j.id) { place.open = place.open == j.id ? nil : j.id }.background(T.ink(i % 2 == 1 ? 0.03 : 0)).id(j.id)
              }
            }
            .background(T.raised).clipShape(.rect(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1))
            .frame(maxWidth: 760).padding(.horizontal, 16).padding(.bottom, 24).frame(maxWidth: .infinity)
          }.scrollIndicators(.never).onAppear { if let o = place.open { to.scrollTo(o, anchor: .top) } }
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func new(_ height: CGFloat = 32) -> some View { Button(L("มอบงานใหม่", "New task")) { nav.sheet = .newJob(nav.chat) }.buttonStyle(SoftButton(kind: .primary, height: height)).help(L("ให้ oracle ไปทำเอง แล้วมาบอกผล  ⇧⌘T", "An oracle does it on its own and reports  ⇧⌘T")) }
  private func filters(_ jobs: [Job], _ height: CGFloat = 32) -> some View {
    HStack(spacing: 2) {
      filter(nil, L("ทั้งหมด", "All"), jobs.count, height)
      ForEach([Job.State.doing, .todo, .done, .failed], id: \.self) { s in filter(s, Say.job(s), jobs.filter { $0.state == s }.count, height) }
    }
  }
  private func filter(_ s: Job.State?, _ words: String, _ n: Int, _ height: CGFloat) -> some View {
    Button { place.only = s } label: { HStack(spacing: 5) { Text(words); Text("\(n)").monospacedDigit().opacity(0.72) } }
      .buttonStyle(SoftButton(kind: place.only == s ? .soft : .plain, height: height)).accessibilityLabel("\(words) \(n)").accessibilityAddTraits(place.only == s ? .isSelected : [])
  }
  private func empty<B: View>(_ symbol: String, _ title: String, _ words: String, @ViewBuilder _ button: () -> B) -> some View {
    VStack(spacing: 6) {
      Sign(symbol: symbol, tint: T.text3, ink: T.text2, size: 56)
      Txt(title, .empty, T.text).multilineTextAlignment(.center).padding(.top, 6)
      Txt(words, .preview, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      button().padding(.top, 10)
    }.frame(maxWidth: 360).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private var none: some View { empty("checklist", L("ยังไม่มีงาน", "No tasks yet"), L("มอบงานให้ oracle แล้วปิดไปทำอย่างอื่นได้ เสร็จแล้วผลจะอยู่ที่นี่", "Give an oracle a task and do something else. The result shows up here."), { new() }) }
  private var noWorkers: some View { empty("person.2", L("ยังไม่มีใครรับงานได้", "Nobody can take tasks yet"), L("งานมอบได้เฉพาะ oracle ที่อยู่ในทีม เพิ่ม oracle เข้าทีมใน purrbot แล้วจะเห็นที่นี่", "Only an oracle in a team can take a task. Add one to a team in purrbot and it shows up here."), { Button(L("กลับไปที่แชท", "Back to the chat")) { nav.page = .chat }.buttonStyle(SoftButton()) }) }
}

/// the state of a task as a sign: a circle to fill, a turning ring, a tick, a cross
struct JobSign: View {
  let state: Job.State
  var body: some View {
    Group {
      switch state {
      case .todo: Image(systemName: "circle").foregroundStyle(T.text3)
      case .doing: SpinArc(T.accentText).frame(width: 14, height: 14)
      case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(T.success)
      case .failed: Image(systemName: "xmark.circle.fill").foregroundStyle(T.danger)
      }
    }.font(.system(size: 15)).accessibilityLabel(Say.job(state))
  }
}
