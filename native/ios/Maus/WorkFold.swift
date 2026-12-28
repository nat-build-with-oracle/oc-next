import OracleCore
import OracleKit
import SwiftUI

/// "Worked 29 s · 6 steps": what was done for an answer, in one quiet line over it. Open, it is a time line; every stop of
/// it opens too.
struct WorkFold: View {
  let nav: Nav, id: String, steps: [Step], plan: [Todo], words: String
  var failed: String?
  /// the answer is still being made
  var live = false
  @State private var all = false
  private let few = 8
  var body: some View {
    // what was not allowed is no fault, but it did not happen either: no green check over it
    let open = nav.openSteps.contains(id), no = steps.contains { $0.state == .denied }
    VStack(alignment: .leading, spacing: 4) {
      Button { nav.scroller.stay(); nav.openSteps.formSymmetricDifference([id]) } label: {
        HStack(spacing: 8) {
          if !live { Image(systemName: failed != nil ? "exclamationmark" : no ? "hand.raised" : "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(failed != nil ? T.needs : no ? T.text2 : T.success).accessibilityHidden(true) }
          Txt(steps.isEmpty ? L("แผน \(plan.count) ข้อ", "Plan of \(plan.count)") : words, .small.weight(.medium), T.text2).multilineTextAlignment(.leading)
          if let failed { Txt(failed, .small.weight(.medium), T.needs) }
          Chevron(open: open)
        }.padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 34).background(T.ink(0.05), in: .rect(cornerRadius: 17, style: .continuous)).frame(minHeight: 44)
      }.buttonStyle(.plain).contentShape(.hoverEffect, .capsule).hoverEffect(.highlight).accessibilityValue(open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed")).accessibilityHint(L("ดูว่าทำอะไรไปบ้าง", "Shows what it did"))
      if open {
        VStack(alignment: .leading, spacing: 12) {
          if !plan.isEmpty, !live { PlanList(plan: plan) }
          if !steps.isEmpty { line }
        }.padding(.horizontal, 4).padding(.bottom, 8).transition(.opacity)
      }
    }.moves(.easeOut(duration: 0.18), open)
  }
  private var line: some View {
    // while it works the newest steps count; afterwards one reads from the start
    let shown = all || steps.count <= few + 1 ? steps[...] : live ? steps.suffix(few) : steps.prefix(few), hides = shown.count < steps.count
    return VStack(alignment: .leading, spacing: 0) {
      if live, hides { more }
      ForEach(shown) { s in StepStop(nav: nav, step: s, first: s.id == shown.first?.id && !(live && hides), last: s.id == shown.last?.id && !(!live && hides)) }
      if !live, hides { more }
    }
  }
  private var more: some View {
    Button { all = true } label: { Txt(L("ดูทั้ง \(steps.count) ขั้น", "Show all \(steps.count) steps"), .label, T.accentText).padding(.leading, 40).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading) }.buttonStyle(.row(T.inner))
  }
}

/// one stop on the time line
private struct StepStop: View {
  let nav: Nav, step: Step, first: Bool, last: Bool
  @State private var open = false
  private var opens: Bool { [step.input, step.text].contains { $0?.isEmpty == false } || !step.pictures.isEmpty }
  var body: some View {
    let s = Say.step(step), symbol = step.pictures.isEmpty ? s.symbol : "photo", bad = step.state == .failed
    HStack(alignment: .top, spacing: 12) {
      ZStack {
        if step.state == .running { SpinArc(T.text2, width: 2).frame(width: 26, height: 26) }
        Image(systemName: bad ? "xmark" : symbol).font(.system(size: 12, weight: bad ? .bold : .medium)).foregroundStyle(bad ? T.danger : T.text2).frame(width: 28, height: 28).background(bad ? T.danger.opacity(0.12) : T.ink(0.06), in: .circle)
      }.padding(.top, 8).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) {
        Button { open.toggle() } label: {
          HStack(spacing: 8) {
            Txt(s.text, .preview, bad ? T.danger : T.text).lineLimit(open ? 3 : 1).truncationMode(.middle).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if opens { Chevron(open: open) }
          }.padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 44)
        }.buttonStyle(.row(T.inner, fades: false)).disabled(!opens).accessibilityLabel((bad ? L("ผิดพลาด ", "Failed: ") : "") + s.text)
        if open {
          VStack(alignment: .leading, spacing: 8) {
            if step.kind == .tool {
              let seen = nav.store.pictures(of: step, in: nav.conversation?.id)
              if !seen.isEmpty { StepPictures(seen, width: 400, height: 300) }
              if let i = step.input, !i.isEmpty { StepBox(title: L("สั่งว่า", "Asked"), text: i) }
              if let t = step.text, !t.isEmpty { StepBox(title: Say.outcome(step, L("ได้ผลว่า", "Result")), text: t) }
            } else if let t = step.text { MarkdownView(t, style: small).equatable() }
          }.padding(.top, 2).padding(.bottom, 12)
        }
      }
    }
    // the line runs from stop to stop, behind the signs
    .background(alignment: .topLeading) {
      GeometryReader { g in
        let from: CGFloat = first ? 22 : 0, to = last ? 22 : g.size.height
        Rectangle().fill(T.ink(0.12)).frame(width: 1.5, height: max(0, to - from)).offset(x: 13.25, y: from)
      }.accessibilityHidden(true)
    }
  }
  private var small: MarkdownStyle { var m = T.markdown; m.size = 15; m.line = 21; m.thaiLine = 24; m.text = T.text2; return m }
}

/// what went in or came out, as it was. Long ones start short and never scroll inside the chat.
private struct StepBox: View {
  let title: String, text: String
  @State private var all = false
  @State private var copied = false
  var body: some View {
    let long = text.count > 600 || text.split(separator: "\n", omittingEmptySubsequences: false).count > 9
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 8) {
        Txt(title, .small.weight(.medium), T.text2)
        Spacer(minLength: 0)
        Button { Clip.copy(text); copied = true; Task { try? await Task.sleep(for: .seconds(1.4)); copied = false } } label: { Image(systemName: copied ? "checkmark" : "doc.on.doc").font(.system(size: 14)).foregroundStyle(T.text2).contentTransition(.symbolEffect(.replace)).touchable() }
          .buttonStyle(Press(shape: Circle())).accessibilityLabel(copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy")).padding(.trailing, -10)
      }
      Txt(all || !long ? text : String(text.prefix(1200)), .code, T.text).lineLimit(all || !long ? nil : 8).whole().frame(maxWidth: .infinity, alignment: .leading)
      if long { Button { all.toggle() } label: { Txt(all ? L("ย่อ", "Show less") : L("ดูทั้งหมด", "Show all"), .label, T.accentText).frame(minHeight: 44) }.buttonStyle(.plain).padding(.bottom, -10) }
    }.padding(.horizontal, 12).padding(.bottom, 12).background(T.ink(0.05), in: .rect(cornerRadius: T.inner, style: .continuous))
  }
}

/// the oracle's own to-do list while it works: how far it is, and what comes next
struct PlanCard: View {
  let plan: [Todo]
  @State private var open = true
  var body: some View {
    let done = plan.filter { $0.state == .done }.count
    VStack(alignment: .leading, spacing: 0) {
      Button { open.toggle() } label: {
        HStack(spacing: 10) {
          Txt(L("แผน", "Plan"), .label.weight(.semibold), T.text)
          GeometryReader { g in
            Capsule().fill(T.ink(0.1))
            Capsule().fill(T.success).frame(width: done == 0 ? 0 : max(5, g.size.width * Double(done) / Double(max(1, plan.count))))
          }.frame(width: 72, height: 5).moves(.easeOut(duration: 0.3), done)
          Text("\(done) / \(plan.count)").role(.small).monospacedDigit().foregroundStyle(T.text2)
          Spacer(minLength: 0)
          Chevron(open: open)
        }.padding(.horizontal, 16).frame(minHeight: 48)
      }.buttonStyle(.row()).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(L("แผน เสร็จ \(done) จาก \(plan.count)", "Plan, \(done) of \(plan.count) done")).accessibilityValue(open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed"))
      if open { PlanList(plan: plan, live: true).padding(.horizontal, 16).padding(.bottom, 14) }
    }.frame(maxWidth: 480, alignment: .leading).background(T.card, in: .rect(cornerRadius: T.corner, style: .continuous)).moves(.easeOut(duration: 0.18), open)
  }
}

struct PlanList: View {
  let plan: [Todo]
  /// somebody works on it now. Where an answer was stopped, the point it was at stands still.
  var live = false
  @State private var all = false
  private let few = 6
  @Environment(\.dynamicTypeSize) private var reader
  /// the signs keep to the first line, also with very large words
  private var grown: CGFloat { min(1.5, Role.factor(reader)) }
  var body: some View {
    let shown = all || plan.count <= few + 1 ? plan[...] : plan.prefix(few)
    VStack(alignment: .leading, spacing: 8) {
      ForEach(shown) { t in
        HStack(alignment: .top, spacing: 10) {
          mark(t.state).frame(width: 20 * grown, height: 22 * grown)
          Txt(t.text, .preview, t.state == .doing ? T.text : T.text2).whole().multilineTextAlignment(.leading).padding(.top, 1)
          Spacer(minLength: 0)
        }.accessibilityElement(children: .combine)
      }
      if shown.count < plan.count { Button { all = true } label: { Txt(L("ดูอีก \(plan.count - few) ข้อ", "\(plan.count - few) more"), .label, T.accentText).frame(minHeight: 44) }.buttonStyle(.plain) }
    }
  }
  @ViewBuilder private func mark(_ s: Todo.State) -> some View {
    switch s {
    case .done: Image(systemName: "checkmark.circle.fill").sign(17, .regular).foregroundStyle(T.success).accessibilityLabel(L("เสร็จ", "Done"))
    case .doing where !live: Image(systemName: "circle.lefthalf.filled").sign(17, .regular).foregroundStyle(T.text2).accessibilityLabel(L("เริ่มไว้แล้ว", "Begun"))
    case .doing: ZStack { Circle().strokeBorder(T.ink(0.15), lineWidth: 2); SpinArc(T.text, width: 2, part: 0.4) }.frame(width: 17 * grown, height: 17 * grown).accessibilityElement().accessibilityLabel(L("กำลังทำ", "Doing"))
    case .todo: Image(systemName: "circle").sign(17, .regular).foregroundStyle(T.ink(0.35)).accessibilityLabel(L("รอทำ", "To do"))
    }
  }
}
