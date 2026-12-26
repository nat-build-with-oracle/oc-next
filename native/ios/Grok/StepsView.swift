import OracleCore
import OracleKit
import SwiftUI

/// what an oracle did on the way: one quiet line that opens in place, and every step of it opens again
struct StepsView: View {
  let id: String, words: String, failed: String?, steps: [Step], plan: [Todo], nav: Nav
  var body: some View {
    let open = nav.openSteps.contains(id)
    VStack(alignment: .leading, spacing: 0) {
      Button { nav.scroller.stay(); withAnimation(Motion.isLess ? nil : .easeInOut(duration: 0.2)) { if open { nav.openSteps.remove(id) } else { nav.openSteps.insert(id) } } } label: {
        HStack(spacing: 6) {
          Txt(words, Role(14, line: 19, thai: 23), T.text2).monospacedDigit().multilineTextAlignment(.leading)
          if let failed { Txt(failed, Role(14, line: 19, thai: 23), T.danger).monospacedDigit() }
          Chevron(open: open)
        }.frame(minHeight: 44).padding(.trailing, 12)
      }.buttonStyle(Dims()).accessibilityValue(open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed")).accessibilityHint(open ? L("ซ่อนขั้นตอน", "Hides the steps") : L("ดูว่าทำอะไรไปบ้าง", "Shows what was done"))
      if open { StepsList(steps: steps, plan: plan).padding(.bottom, 16) }
    }
  }
}

/// the plan, then every step, one under the other along a thin line
struct StepsList: View {
  let steps: [Step], plan: [Todo]
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if !plan.isEmpty { PlanLines(plan: plan).padding(.bottom, steps.isEmpty ? 0 : 12) }
      ForEach(steps) { StepRow(step: $0) }
    }.padding(.leading, 16).overlay(alignment: .leading) { Rectangle().fill(T.line).frame(width: 1) }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct StepRow: View {
  let step: Step
  @State private var open = false
  @Environment(\.scroller) private var scroller
  private var hasMore: Bool { ![step.input, step.text].compactMap { $0 }.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
  var body: some View {
    let s = Say.step(step), bad = step.state == .failed
    VStack(alignment: .leading, spacing: 0) {
      Button { scroller?.stay(); open.toggle() } label: {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Group {
            if step.state == .running { Beat(role: .preview, size: 8) } else { Sign(bad ? "xmark.circle" : s.symbol, 13, bad ? T.danger : T.text2) }
          }.slot(20)
          Txt(s.text, .preview, bad ? T.danger : T.text).lineLimit(open ? nil : 2).multilineTextAlignment(.leading)
          Spacer(minLength: 4)
          if hasMore { Chevron(open: open) }
        }.padding(.vertical, 6).frame(minHeight: 44)
      }.buttonStyle(Dims()).disabled(!hasMore).accessibilityValue(hasMore ? open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed") : "")
      if open {
        VStack(alignment: .leading, spacing: 10) {
          if step.kind == .tool {
            if let i = step.input, !i.isEmpty { part(L("สั่ง", "Input"), i) }
            if let o = step.text, !o.isEmpty { part(Say.outcome(step, L("ผล", "Result")), o) }
          } else if let t = step.text { LongText(text: t, role: .preview) }
        }.padding(.bottom, 12)
      }
    }
  }
  private func part(_ title: String, _ text: String) -> some View {
    VStack(alignment: .leading, spacing: 4) { SectionWord(title); LongText(text: text).well() }
  }
}

extension View {
  /// commands, code and results: on a ground of their own, read letter by letter
  func well() -> some View { padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).background(T.well, in: .rect(cornerRadius: 12, style: .continuous)) }
}

/// a long text starts short and opens in place; there is never a second scroller inside the chat
struct LongText: View {
  let text: String
  var role = Role.code
  var lines = 10
  @State private var all = false
  @Environment(\.scroller) private var scroller
  var body: some View {
    let clean = text.trimmingCharacters(in: .newlines), cut = clean.split(separator: "\n", omittingEmptySubsequences: false), long = cut.count > lines + 2 || clean.count > 700
    VStack(alignment: .leading, spacing: 4) {
      Txt(long && !all ? String(cut.prefix(lines).joined(separator: "\n").prefix(600)) + " …" : clean, role, T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
      if long { Button(all ? L("ย่อ", "Show less") : cut.count > lines ? L("แสดงทั้งหมด \(cut.count) บรรทัด", "Show all \(cut.count) lines") : L("แสดงทั้งหมด", "Show all")) { scroller?.stay(); all.toggle() }.buttonStyle(Capsuled(kind: .bare)).padding(.leading, -16) }
    }
  }
}

/// the oracle's own to-do list
struct PlanLines: View {
  let plan: [Todo]
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(plan) { t in
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Sign(t.state == .done ? "checkmark" : t.state == .doing ? "circle.fill" : "circle", t.state == .doing ? 9 : 12, t.state == .doing ? T.text : T.text2, weight: .medium).slot(20)
          Txt(t.text, .preview.weight(t.state == .doing ? .medium : .regular), t.state == .doing ? T.text : T.text2).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine).accessibilityValue(t.state == .done ? L("เสร็จ", "done") : t.state == .doing ? L("กำลังทำ", "doing") : L("รอทำ", "to do"))
      }
    }
  }
}
