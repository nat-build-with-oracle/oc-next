import OracleCore
import OracleKit
import SwiftUI

/// one task: what was asked and how it stands, and the whole result
struct JobView: View {
  let nav: Nav, id: String
  var body: some View {
    if let job = nav.store.jobs.first(where: { $0.id == id }) {
      let who = nav.store.chat(job.bot), state = TaskPlace.shared.state(job)
      ScrollView {
        TwoSides {
          VStack(alignment: .leading, spacing: 6) {
            Txt(job.title, .empty, T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
              JobSign(state: state)
              Txt(Say.job(state), .preview.weight(.semibold), state == .failed ? T.dangerText : T.text)
              if state == .doing { Clock(TaskPlace.shared.since(job), .preview, T.text3) } else { Txt(JobWords.when(job), .preview, T.text3).lines(1) }
            }.accessibilityElement(children: .combine)
          }.padding(.horizontal, 4)
          if let who { Box { WhoRow(nav: nav, chat: who, line: given(job)) { Icon("chevron.right", 13, T.text3, .semibold) }.accessibilityHint(L("เปิดแชทนี้", "Opens this chat")) } }
          if !job.detail.isEmpty { Txt(job.detail, .body, T.text2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
        } second: { result(job, state) }
      }
      .background(T.page).navigationTitle(L("งาน", "Task")).navigationBarTitleDisplayMode(.inline)
      .safeAreaInset(edge: .bottom, spacing: 0) { if state != .done { TwoSides(isBar: true) { JobDeeds(nav: nav, job: job) } second: {}.onPage(.bottom) } }.scrollEdgeEffectHidden(true, for: .bottom)
    } else { Nothing(symbol: "checklist", title: L("งานนี้ไม่อยู่แล้ว", "This task is gone"), words: L("อาจถูกลบใน purrbot", "It may have been removed in purrbot")).background(T.page) }
  }
  @ViewBuilder private func result(_ job: Job, _ state: Job.State) -> some View {
    let isOver = state == .done || state == .failed, words = isOver ? job.result ?? "" : ""
    VStack(alignment: .leading, spacing: 4) {
      Head(title: state == .failed ? L("ทำไม่สำเร็จเพราะ", "Why it failed") : L("ผล", "Result")) { if !words.isEmpty { CopyButton(what: words) } }
      Group {
        if words.isEmpty { Txt(isOver ? L("ไม่ได้เขียนอะไรไว้", "Nothing was written") : L("จะขึ้นตรงนี้เมื่อทำเสร็จ", "Shows up here when it is done"), .preview, T.text3) } else { MarkdownView(words, style: T.markdown()).equatable() }
      }.padding(16).frame(maxWidth: .infinity, alignment: .leading).card(line: state == .failed ? T.danger.opacity(0.4) : T.strongLine)
    }
  }
  private func given(_ j: Job) -> String {
    guard let by = j.by, by != "you" else { return L("คุณมอบให้", "Given by you") }
    let name = nav.store.chat(by)?.name ?? by
    return L("มอบโดย \(name)", "Given by \(name)")
  }
}
