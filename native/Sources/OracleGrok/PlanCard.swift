import OracleCore
import OracleKit
import SwiftUI

/// the oracle's own to-do list while it works: one line, or all of it
struct PlanCard: View {
  let plan: [Todo]
  @State private var open = false
  var body: some View {
    let done = plan.filter { $0.state == .done }.count, now = plan.first { $0.state == .doing } ?? plan.first { $0.state == .todo }
    VStack(alignment: .leading, spacing: 4) {
      Button { open.toggle() } label: {
        HStack(spacing: 8) {
          Chevron(open: open)
          Txt(L("แผน \(done)/\(plan.count)", "Plan \(done)/\(plan.count)"), .button, T.text).monospacedDigit().fixedSize()
          if !open, let now { Txt(now.text, .row, T.text2).lineLimit(1) }
          Spacer(minLength: 0)
        }.frame(minHeight: 24).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().help(open ? L("ย่อแผน", "Fold the plan") : L("ดูแผนทั้งหมด", "See the whole plan"))
      if open { PlanLines(plan: plan) }
    }.padding(.horizontal, 12).padding(.vertical, 7).raisedCard(12).frame(maxWidth: 560, alignment: .leading)
  }
}

struct PlanLines: View {
  let plan: [Todo]
  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      ForEach(plan) { t in
        HStack(alignment: .top, spacing: 8) {
          Image(systemName: t.state == .done ? "checkmark.circle.fill" : t.state == .doing ? "circle.dotted" : "circle").font(.system(size: 13)).foregroundStyle(t.state == .done ? T.success : t.state == .doing ? T.text : T.text2).frame(width: 18, height: t.text.isThai ? 21 : 17)
          Txt(t.text, .row.weight(t.state == .doing ? .medium : .regular), t.state == .doing ? T.text : T.text2)
        }.padding(.vertical, 2).accessibilityElement(children: .combine).accessibilityValue(t.state == .done ? L("เสร็จ", "done") : t.state == .doing ? L("กำลังทำ", "doing") : L("รอทำ", "to do"))
      }
    }
  }
}
