import OracleCore
import OracleKit
import SwiftUI

/// what an oracle did on the way: one quiet line that opens into a list, and every step of it opens again
struct StepsFold: View {
  let id: String, title: String, failed: String?, steps: [Step], plan: [Todo], nav: Nav
  @State private var over = false
  var body: some View {
    let open = nav.openSteps.contains(id)
    VStack(alignment: .leading, spacing: 4) {
      Button { if open { nav.openSteps.remove(id) } else { nav.openSteps.insert(id) } } label: {
        HStack(spacing: 6) {
          Chevron(open: open).frame(width: 12)
          Txt(title, .small, over ? T.text : T.text2).monospacedDigit()
          if let failed { Txt(failed, .small, T.danger).monospacedDigit() }
        }.padding(.leading, 4).padding(.trailing, 8).frame(minHeight: 24).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(open ? L("ซ่อนขั้นตอน", "Hide the steps") : L("ดูว่าทำอะไรไปบ้าง", "See what was done"))
      if open {
        VStack(alignment: .leading, spacing: 0) {
          if !plan.isEmpty { PlanLines(plan: plan).padding(.horizontal, 8).padding(.vertical, 6) }
          ForEach(steps) { StepRow(step: $0) }
        }.padding(4).frame(maxWidth: 600, alignment: .leading).background(T.ink(0.04), in: .rect(cornerRadius: 12, style: .continuous)).padding(.leading, 14)
      }
    }
  }
}

struct StepRow: View {
  let step: Step
  @State private var open = false
  @State private var over = false
  private var hasMore: Bool { ![step.input, step.text].compactMap { $0 }.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
  var body: some View {
    let s = Say.step(step)
    VStack(alignment: .leading, spacing: 0) {
      Button { open.toggle() } label: {
        HStack(spacing: 8) {
          Group {
            if step.state == .running { SpinArc(T.text2).frame(width: 12, height: 12) }
            else { Image(systemName: step.state == .failed ? "xmark.circle" : s.symbol).font(.system(size: 12)).foregroundStyle(step.state == .failed ? T.danger : T.text2) }
          }.frame(width: 18)
          Txt(s.text, .row, step.state == .failed ? T.danger : T.text).lineLimit(1).truncationMode(.middle)
          if hasMore { Chevron(open: open) }
          Spacer(minLength: 0)
        }.padding(.horizontal, 8).frame(minHeight: 28).background(over && hasMore ? T.ink(0.05) : .clear, in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).disabled(!hasMore).pointerStyle(hasMore ? .link : .default).onHover { over = $0 }
        .help(hasMore ? L("ดูรายละเอียดของขั้นนี้", "See this step in full") : "")
      if open {
        VStack(alignment: .leading, spacing: 8) {
          if step.kind == .tool {
            if let i = step.input, !i.isEmpty { part(L("สั่ง", "Input"), i) }
            if let o = step.text, !o.isEmpty { part(step.state == .failed ? L("ผิดพลาด", "Error") : L("ผล", "Result"), o) }
          } else if let t = step.text { LongText(text: t, mono: false) }
        }.padding(.leading, 34).padding(.trailing, 8).padding(.top, 2).padding(.bottom, 10)
      }
    }
  }
  private func part(_ title: String, _ text: String) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Txt(title, .section, T.text2)
      LongText(text: text).padding(.horizontal, 10).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading).background(T.raised, in: .rect(cornerRadius: 8, style: .continuous))
    }
  }
}

/// a long output opens with "show all"; there is never a second scroll box inside the chat
struct LongText: View {
  let text: String
  var mono = true, lines = 8
  @State private var all = false
  var body: some View {
    let role = mono ? Role(12.5, line: 18, thai: 21, mono: true) : Role.row
    let clean = text.trimmingCharacters(in: .newlines), cut = clean.split(separator: "\n", omittingEmptySubsequences: false)
    let long = cut.count > lines || clean.count > 700
    VStack(alignment: .leading, spacing: 4) {
      Txt(long && !all ? String(cut.prefix(lines).joined(separator: "\n").prefix(700)) + "…" : clean, role, T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
      if long { ShowAll(words: L("แสดงทั้งหมด \(cut.count) บรรทัด", "Show all \(cut.count) lines"), open: $all) }
    }
  }
}
