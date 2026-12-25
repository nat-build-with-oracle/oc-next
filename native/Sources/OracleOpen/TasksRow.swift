import OracleCore
import OracleKit
import SwiftUI

/// one task: who, what, how far. A click opens the text and the result in place.
struct TaskRow: View {
  let nav: Nav, job: Job, open: Bool, toggle: () -> Void
  @State private var over = false
  /// asked to run, and purrbot has not said so yet
  @State private var asked = false
  @State private var whole = false

  var body: some View {
    let who = nav.store.chat(job.bot)
    VStack(alignment: .leading, spacing: 0) {
      Button(action: toggle) {
        HStack(spacing: 12) {
          if let who { ChatFace(chat: who, size: 36) } else { Sign(symbol: "questionmark", tint: T.text3, ink: T.text2, size: 36) }
          VStack(alignment: .leading, spacing: 1) {
            Txt(job.title, .name, T.text).lineLimit(open ? 4 : 1).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: open)
            ViewThatFits(in: .horizontal) {
              Txt([who?.name, when].compactMap { $0 }.joined(separator: " · "), .small, T.text3).lineLimit(1)
              Txt([who?.name, Say.time(ended ?? job.created)].compactMap { $0 }.joined(separator: " · "), .small, T.text3).lineLimit(1)
            }
          }
          Spacer(minLength: 4)
          HStack(spacing: 6) { JobSign(state: asked ? .doing : job.state); Txt(Say.job(asked ? .doing : job.state), .small, job.state == .failed && !asked ? T.dangerText : T.text2) }.fixedSize()
          Chevron(open: open).frame(width: 12)
        }.padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 60).background(T.ink(over && !open ? 0.05 : 0)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(open ? L("ปิด", "Close") : L("ดูงานและผล", "See the task and its result"))
      if open { opened(who).padding(.leading, 62).padding(.trailing, 14).padding(.bottom, 14) }
    }
    .contextMenu { actions(who) }
    .onChange(of: job.state) { asked = false }
    .task(id: asked) { if asked { try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { asked = false } } }
  }
  /// a task that runs again still carries the end of its last run
  private var ended: Date? { job.state == .done || job.state == .failed ? job.ended : nil }
  /// only times purrbot gave: when it was given, when it ended
  private var when: String {
    if let e = ended { return job.state == .failed ? L("หยุดเมื่อ \(Say.day(e))", "Stopped \(Say.day(e))") : L("เสร็จ \(Say.day(e))", "Finished \(Say.day(e))") }
    return L("มอบเมื่อ \(Say.day(job.created))", "Given \(Say.day(job.created))")
  }

  private func opened(_ who: Chat?) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      if !job.detail.isEmpty { Txt(job.detail, .preview, T.text2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
      if let by = job.by, by != "you" { Txt(L("มอบโดย \(nav.store.chat(by)?.name ?? by)", "Given by \(nav.store.chat(by)?.name ?? by)"), .small, T.text3) }
      if let r = job.result, !r.isEmpty {
        let long = Foldable.isLong(r, 70, 18)
        VStack(alignment: .leading, spacing: 8) {
          Txt(job.state == .failed ? L("ทำไม่สำเร็จเพราะ", "Why it failed") : L("ผล", "Result"), .small, job.state == .failed ? T.dangerText : T.text2)
          MarkdownView(r, style: T.markdown()).equatable().frame(maxHeight: long && !whole ? 380 : nil, alignment: .top).clipped()
          if long { Button(whole ? L("ย่อ", "Show less") : L("แสดงทั้งหมด", "Show all")) { whole.toggle() }.buttonStyle(SoftButton(height: 24)) }
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(job.state == .failed ? T.danger.opacity(0.08) : T.page, in: .rect(cornerRadius: 12, style: .continuous))
      }
      HStack(spacing: 8) {
        if job.state == .todo { Button(L("เริ่มทำเลย", "Start now"), action: run).buttonStyle(SoftButton(kind: .primary)).disabled(asked) }
        if job.state == .failed { Button(L("ลองอีกครั้ง", "Try again"), action: run).buttonStyle(SoftButton(kind: .primary)).disabled(asked) }
        if job.canStop { Button(L("หยุดงานนี้", "Stop this task")) { nav.store.stop(job) }.buttonStyle(SoftButton()).help(L("จบงานด้วยสิ่งที่เขียนไว้แล้ว", "Ends it with what is written so far")) }
        if let who { Button(L("เปิดแชทกับ \(who.name)", "Open chat with \(who.name)")) { nav.go(who.id) }.buttonStyle(SoftButton()) }
        if let r = job.result, !r.isEmpty, job.state == .done { CopyIcon(what: r, words: L("คัดลอกผล", "Copy the result")) }
      }
    }
  }
  @ViewBuilder private func actions(_ who: Chat?) -> some View {
    if job.state == .todo { Button(L("เริ่มทำเลย", "Start now"), action: run) }
    if job.state == .failed { Button(L("ลองอีกครั้ง", "Try again"), action: run) }
    if job.canStop { Button(L("หยุดงานนี้", "Stop this task")) { nav.store.stop(job) } }
    if let who { Button(L("เปิดแชทกับ \(who.name)", "Open chat with \(who.name)")) { nav.go(who.id) } }
    if let r = job.result, !r.isEmpty { Button(L("คัดลอกผล", "Copy the result")) { Mac.copy(r) } }
  }
  /// the row stays in sight although its state changes: a filter for the old state would take it away
  private func run() { asked = true; TasksPlace.shared.only = nil; TasksPlace.shared.open = job.id; nav.store.run(job) }
}
