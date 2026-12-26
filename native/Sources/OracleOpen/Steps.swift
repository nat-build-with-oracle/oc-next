import OracleCore
import OracleKit
import SwiftUI

/// what an oracle did on the way to its answer: one quiet line, open on a click
struct StepsBlock: View {
  let nav: Nav, id: String, title: String
  var failed: String?
  let steps: [Step]
  var plan: [Todo] = []
  @State private var over = false
  var body: some View {
    let open = nav.openSteps.contains(id)
    VStack(alignment: .leading, spacing: 0) {
      Button {
        // the line under the pointer stays where it is; the steps open below it
        nav.scroller.move(by: 0)
        nav.openSteps.formSymmetricDifference([id])
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "brain").font(.system(size: 12)).foregroundStyle(over ? T.text : T.text3)
          Txt(title, .button, over ? T.text : T.text3).monospacedDigit()
          if let failed { Txt("· " + failed, .button, T.dangerText) }
          Chevron(open: open)
        }.padding(.horizontal, 4).frame(minHeight: 26).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(open ? L("ซ่อนขั้นตอน", "Hide the steps") : L("ดูว่าทำอะไรไปบ้าง", "See what it did"))
      if open {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(steps) { StepLine(step: $0) }
          if !plan.isEmpty {
            Txt(L("แผน \(plan.filter { $0.state == .done }.count)/\(plan.count)", "Plan \(plan.filter { $0.state == .done }.count)/\(plan.count)"), .small.weight(.medium), T.text3).padding(.horizontal, 8).padding(.top, 6).frame(minHeight: 26)
            PlanLines(plan: plan).padding(.horizontal, 8)
          }
        }.padding(.leading, 14).padding(.bottom, 6)
      }
    }
  }
}

/// one step: a click shows what went in and what came back
struct StepLine: View {
  let step: Step
  @State private var open = false
  @State private var over = false
  private var input: String { step.kind == .tool ? step.input?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" : "" }
  private var result: String { step.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
  var body: some View {
    let s = Say.step(step), has = !input.isEmpty || !result.isEmpty
    VStack(alignment: .leading, spacing: 4) {
      Button { open.toggle() } label: {
        HStack(spacing: 8) {
          Image(systemName: s.symbol).font(.system(size: 12)).foregroundStyle(T.text3).frame(width: 16)
          Txt(s.text, .preview, over && has ? T.text : T.text2).lineLimit(1)
          if step.state == .running { SpinArc(T.text3).frame(width: 11, height: 11) }
          if step.state == .failed { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 11)).foregroundStyle(T.dangerText); Txt(L("ผิดพลาด", "Failed"), .small, T.dangerText).fixedSize() }
          if has { Chevron(open: open) }
        }.padding(.horizontal, 8).frame(minHeight: 26).background(over && has ? T.hover : .clear, in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).disabled(!has).hand().onHover { over = $0 }
      if open {
        VStack(alignment: .leading, spacing: 8) {
          if step.kind == .tool {
            if !input.isEmpty { box(L("สั่ง", "Input"), input) }
            if !result.isEmpty { box(Say.outcome(step, L("ผลลัพธ์", "Result")), result, bad: step.state == .failed) }
          } else { LongText(text: result, mono: false) }
        }.padding(10).frame(maxWidth: 620, alignment: .leading).background(T.codeBlock, in: .rect(cornerRadius: 8, style: .continuous)).padding(.leading, 32).padding(.bottom, 6)
      }
    }
  }
  private func box(_ title: String, _ s: String, bad: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack { Txt(title, .headerSub.weight(.medium), bad ? T.dangerText : T.text2); Spacer(); CopyIcon(what: s, words: L("คัดลอก", "Copy")) }
      LongText(text: s, mono: true)
    }
  }
}

/// long output: the first lines, and all of it when asked. It never scrolls inside the chat
struct LongText: View {
  let text: String, mono: Bool
  var lines = 12
  @State private var all = false
  var body: some View {
    let rows = text.split(separator: "\n", omittingEmptySubsequences: false)
    let long = rows.count > lines + 2 || text.count > 1400
    let shown = all || !long ? text : String(rows.prefix(lines).joined(separator: "\n").prefix(1100))
    let role: Role = mono ? .code : .preview
    VStack(alignment: .leading, spacing: 6) {
      Text(shown + (long && !all ? " …" : "")).font(mono ? .system(size: 12, design: .monospaced) : role.font).foregroundStyle(T.text2).lineBox(text.isThai ? role.thai : 18, size: mono ? 12 : role.size).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
      if long { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด \(rows.count) บรรทัด", "Show all \(rows.count) lines")) { all.toggle() }.buttonStyle(SoftButton(height: 24)) }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
