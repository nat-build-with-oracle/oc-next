import OracleCore
import OracleKit
import SwiftUI

/// what an oracle did on the way to its answer: one quiet line, open on a tap
struct StepsBlock: View {
  let nav: Nav, id: String, title: String
  var failed: String?
  let steps: [Step]
  var plan: [Todo] = []
  var body: some View {
    let open = nav.openSteps.contains(id)
    VStack(alignment: .leading, spacing: 0) {
      Button {
        // the line under the finger stays where it is; the steps open below it
        nav.scroller.stay()
        nav.openSteps.formSymmetricDifference([id])
      } label: {
        HStack(spacing: 6) {
          Icon("brain", 14, T.text3)
          Txt(title, .preview.weight(.medium), T.text3).monospacedDigit().multilineTextAlignment(.leading)
          if let failed { Txt("· " + failed, .preview.weight(.medium), T.dangerText) }
          Chevron(open: open)
        }.padding(.horizontal, 6).frame(minHeight: 44).contentShape(Rectangle()).contentShape(.hoverEffect, .capsule).hoverEffect(.highlight)
      }.buttonStyle(.plain).padding(.vertical, -6).accessibilityValue(open ? L("เปิดอยู่", "open") : L("พับอยู่", "closed"))
      if open {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(steps) { StepLine(step: $0, scroller: nav.scroller) }
          if !plan.isEmpty {
            let done = plan.filter { $0.state == .done }.count
            Txt(L("แผน \(done)/\(plan.count)", "Plan \(done)/\(plan.count)"), .small.weight(.semibold), T.text3).padding(.horizontal, 8).padding(.top, 10).padding(.bottom, 2)
            PlanLines(plan: plan).padding(.horizontal, 8)
          }
        }.padding(.bottom, 8)
      }
    }
  }
}

/// one step: a tap shows what went in and what came back
private struct StepLine: View {
  let step: Step, scroller: ChatScroller
  @State private var open = false
  private var input: String { step.kind == .tool ? step.input?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" : "" }
  private var result: String { step.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
  var body: some View {
    let s = Say.step(step), has = !input.isEmpty || !result.isEmpty
    VStack(alignment: .leading, spacing: 4) {
      Button { scroller.stay(); open.toggle() } label: {
        HStack(spacing: 10) {
          Icon(s.symbol, 14, T.text3).frame(minWidth: 20)
          Txt(s.text, .preview, T.text2).lineLimit(open ? nil : 1).truncationMode(.middle).multilineTextAlignment(.leading)
          if step.state == .running { SpinArc(T.text3).frame(width: 13, height: 13) }
          if step.state == .failed { HStack(spacing: 4) { Icon("exclamationmark.circle.fill", 13, T.dangerText); Txt(L("ผิดพลาด", "Failed"), .small, T.dangerText) }.fixedSize() }
          Spacer(minLength: 0)
          if has { Chevron(open: open) }
        }.padding(.horizontal, 8).frame(minHeight: 44)
      }.buttonStyle(PressStyle(radius: R.box)).disabled(!has).accessibilityElement(children: .combine)
      if open {
        VStack(alignment: .leading, spacing: 10) {
          if step.kind == .tool {
            if !input.isEmpty { box(L("สั่ง", "Input"), input) }
            if !result.isEmpty { box(Say.outcome(step, L("ผลลัพธ์", "Result")), result, bad: step.state == .failed) }
          } else { LongText(text: result, role: .preview, scroller: scroller) }
        }.padding(12).background(T.codeBlock, in: .rect(cornerRadius: R.box, style: .continuous)).padding(.bottom, 8)
      }
    }
  }
  private func box(_ title: String, _ s: String, bad: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack { Txt(title, .small.weight(.semibold), bad ? T.dangerText : T.text2); Spacer(minLength: 8); CopyButton(what: s) }.padding(.vertical, -10)
      LongText(text: s, role: .code, scroller: scroller)
    }
  }
}

/// copies, and says so with a tick
struct CopyButton: View {
  let what: String
  @State private var done = false
  var body: some View {
    IconButton(done ? "checkmark" : "doc.on.doc", done ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"), size: 15, color: done ? T.success : T.text3) { Clip.copy(what); done = true }
      .sensoryFeedback(.success, trigger: done) { !$0 && $1 }
      .task(id: done) { if done { try? await Task.sleep(for: .seconds(1.6)); done = false } }
  }
}

/// long output: the first lines, and all of it when asked. It never scrolls inside the chat
struct LongText: View {
  let text: String, role: Role, scroller: ChatScroller
  private let lines = 10
  @State private var all = false
  var body: some View {
    let rows = text.split(separator: "\n", omittingEmptySubsequences: false), long = rows.count > lines + 2 || text.count > 900
    VStack(alignment: .leading, spacing: 4) {
      Txt(all || !long ? text : String(rows.prefix(lines).joined(separator: "\n").prefix(700)) + " …", role, T.text2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
      if long { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด \(rows.count) บรรทัด", "Show all \(rows.count) lines")) { scroller.stay(); all.toggle() }.buttonStyle(SoftButton(height: 36)) }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
