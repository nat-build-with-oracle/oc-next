import OracleCore
import OracleKit
import SwiftUI

/// the oracle's own to-do list: open while it works, one line afterwards
struct PlanCard: View {
  let plan: [Todo], live: Bool
  @State private var toggled = false
  @State private var all = false
  private let few = 6
  var body: some View {
    let done = plan.filter { $0.state == .done }.count, open = live != toggled
    VStack(alignment: .leading, spacing: 0) {
      Button { toggled.toggle() } label: {
        HStack(spacing: 8) {
          Image(systemName: "checklist").font(.system(size: 12, weight: .medium)).foregroundStyle(T.text2)
          Txt(L("แผน", "Plan"), .body.weight(.medium), T.text)
          Text("\(done) / \(plan.count)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text2)
          bar(Double(done) / Double(max(1, plan.count))).frame(width: 72)
          Spacer(minLength: 8)
          Chevron(open: open)
        }.padding(.horizontal, 14).frame(minHeight: 38).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel(L("แผน เสร็จ \(done) จาก \(plan.count)", "Plan, \(done) of \(plan.count) done")).help(open ? L("ย่อแผน", "Fold the plan") : L("ดูแผน", "Show the plan"))
      if open {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(shown) { t in
            HStack(alignment: .firstTextBaseline, spacing: 9) {
              mark(t.state).frame(width: 16)
              Txt(t.text, .body, t.state == .todo ? T.text2 : T.text).fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
            }.padding(.vertical, 4)
          }
          if shown.count < plan.count { DetailsMore(L("ดูอีก \(plan.count - few) ข้อ", "\(plan.count - few) more")) { all = true }.padding(.vertical, 4) }
        }.padding(.horizontal, 14).padding(.bottom, 10)
      }
    }.frame(maxWidth: open ? 480 : 300).sheetCard(16).moves(.easeOut(duration: 0.18), open)
  }
  private var shown: ArraySlice<Todo> { all || plan.count <= few + 1 ? plan[...] : plan.prefix(few) }
  private func bar(_ part: Double) -> some View { GeometryReader { g in Capsule().fill(T.ink(0.09)); Capsule().fill(T.success).frame(width: part == 0 ? 0 : max(4, g.size.width * part)) }.frame(height: 4).accessibilityHidden(true) }
  @ViewBuilder private func mark(_ s: Todo.State) -> some View {
    switch s {
    case .done: Image(systemName: "checkmark.circle.fill").font(.system(size: 13)).foregroundStyle(T.success).accessibilityLabel(L("เสร็จ", "done"))
    case .doing: SpinArc(T.accentText, width: 2).frame(width: 13, height: 13).alignmentGuide(.firstTextBaseline) { $0.height - 2 }.accessibilityHidden(true)
    case .todo: Image(systemName: "circle").font(.system(size: 13)).foregroundStyle(T.text3).accessibilityLabel(L("รอทำ", "to do"))
    }
  }
}
