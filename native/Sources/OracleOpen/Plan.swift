import OracleCore
import OracleKit
import SwiftUI

/// the oracle's own to-do list, over the text field: where it is, and all of it on a click
struct PlanCard: View {
  let plan: [Todo], busy: Bool
  @State private var open = false
  @State private var over = false
  var body: some View {
    let done = plan.filter { $0.state == .done }.count
    let now = plan.first { $0.state == .doing } ?? plan.first { $0.state == .todo }
    VStack(alignment: .leading, spacing: 0) {
      Button { open.toggle() } label: {
        HStack(spacing: 8) {
          Ring(part: Double(done) / Double(max(1, plan.count))).frame(width: 14, height: 14)
          Txt(L("แผน \(done)/\(plan.count)", "Plan \(done)/\(plan.count)"), .button, T.text).monospacedDigit().fixedSize()
          if !open, let now { Txt(now.text, .preview, T.text3).lineLimit(1) }
          Spacer(minLength: 0)
          Chevron(open: open)
        }.padding(.horizontal, 12).frame(minHeight: 34).background(over ? T.ink(0.03) : .clear).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(open ? L("ย่อแผน", "Close the plan") : L("ดูแผนทั้งหมด", "See the whole plan"))
      if open { PlanLines(plan: plan, busy: busy).padding(.horizontal, 12).padding(.bottom, 10) }
    }.raisedCard().clipShape(.rect(cornerRadius: 14, style: .continuous)).moves(.timingCurve(0.23, 1, 0.32, 1, duration: 0.2), open)
  }
  private struct Ring: View {
    let part: Double
    var body: some View { ZStack { Circle().stroke(T.ink(0.14), lineWidth: 2.5); Circle().trim(from: 0, to: part).stroke(T.success, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90)) }.padding(1.5) }
  }
}

/// the lines of a plan; a long one opens with "show all"
struct PlanLines: View {
  let plan: [Todo]
  var busy = false
  @State private var all = false
  var body: some View {
    let cut = plan.count > 8 && !all
    // the part one wants to see: from just before the current line
    let at = plan.firstIndex { $0.state != .done } ?? 0, from = cut ? max(0, min(at - 1, plan.count - 7)) : 0
    VStack(alignment: .leading, spacing: 0) {
      ForEach(cut ? Array(plan[from..<(from + 7)]) : plan) { t in
        PlanLine(todo: t, busy: busy).padding(.vertical, 2)
      }
      if plan.count > 8 { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด \(plan.count) ข้อ", "Show all \(plan.count)")) { all.toggle() }.buttonStyle(SoftButton(height: 24)).padding(.top, 4) }
    }
  }
}

/// one thing to do and how far it is
struct PlanLine: View {
  let todo: Todo, busy: Bool
  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      Group {
        switch todo.state {
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(T.success)
        case .doing: if busy { SpinArc(T.text2).frame(width: 12, height: 12) } else { Image(systemName: "circle.lefthalf.filled").foregroundStyle(T.text2) }
        case .todo: Image(systemName: "circle").foregroundStyle(T.text3)
        }
      }.font(.system(size: 13)).frame(width: 16, height: 20)
      Txt(todo.text, todo.state == .doing ? .preview.weight(.medium) : .preview, todo.state == .done ? T.text3 : T.text).fixedSize(horizontal: false, vertical: true)
    }.accessibilityElement(children: .combine).accessibilityValue(todo.state == .done ? L("เสร็จ", "done") : todo.state == .doing ? L("กำลังทำ", "doing") : L("รอทำ", "to do"))
  }
}
