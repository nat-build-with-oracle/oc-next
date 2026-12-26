import OracleCore
import OracleKit
import SwiftUI

/// the oracle's own to-do list, over the text field: where it is, and all of it on a tap
struct PlanCard: View {
  let plan: [Todo], busy: Bool
  @State private var open = false
  @State private var height: CGFloat = 0
  var body: some View {
    let done = plan.filter { $0.state == .done }.count, now = plan.first { $0.state == .doing } ?? plan.first { $0.state == .todo }
    VStack(alignment: .leading, spacing: 0) {
      Button { open.toggle() } label: {
        HStack(spacing: 10) {
          Ring(part: Double(done) / Double(max(1, plan.count))).frame(width: 18, height: 18)
          Txt("\(done)/\(plan.count)", .preview.weight(.semibold), T.text).monospacedDigit().fixedSize()
          Txt(open ? L("แผน", "Plan") : now?.text ?? L("แผน", "Plan"), .preview, T.text2).lines(1).multilineTextAlignment(.leading)
          Spacer(minLength: 0)
          Chevron(open: open)
        }.padding(.horizontal, 14).frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityLabel(L("แผน เสร็จ \(done) จาก \(plan.count)", "Plan, \(done) of \(plan.count) done") + (now.map { ", " + $0.text } ?? "")).accessibilityValue(open ? L("เปิดอยู่", "open") : L("พับอยู่", "closed"))
      if open {
        // as tall as its lines, but never so tall that the chat is gone
        ScrollView { PlanLines(plan: plan, busy: busy).padding(.horizontal, 14).padding(.bottom, 12).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 } }
          .scrollBounceBehavior(.basedOnSize).frame(maxHeight: min(260, max(1, height)))
      }
    }.card().clipShape(.rect(cornerRadius: R.card, style: .continuous)).moves(.snappy(duration: 0.22), open)
  }
  private struct Ring: View {
    let part: Double
    var body: some View { ZStack { Circle().stroke(T.ink(0.14), lineWidth: 3); Circle().trim(from: 0, to: part).stroke(T.success, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)) }.padding(1.5) }
  }
}

/// one line for each thing to do, and how far it is
struct PlanLines: View {
  let plan: [Todo]
  var busy = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(plan) { t in
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          switch t.state {
          case .done: Icon("checkmark.circle.fill", 15, T.success)
          case .doing: if busy { SpinArc(T.text2, width: 2).frame(width: 15, height: 15).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 } } else { Icon("circle.lefthalf.filled", 15, T.text2) }
          case .todo: Icon("circle", 15, T.text3)
          }
          Txt(t.text, t.state == .doing ? .preview.weight(.semibold) : .preview, t.state == .done ? T.text3 : T.text).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine).accessibilityValue(t.state == .done ? L("เสร็จ", "done") : t.state == .doing ? L("กำลังทำ", "doing") : L("รอทำ", "to do"))
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
