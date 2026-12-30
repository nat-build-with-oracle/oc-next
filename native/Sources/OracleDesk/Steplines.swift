import OracleCore
import OracleKit
import SwiftUI

/// What an oracle did on the way to an answer: one quiet line over it, "7 steps". Opened, every step is a line on a rail, and every line opens too, with what it was asked and what came back
struct StepsFold: View {
  let w: Watch, m: Message, live: Bool
  private static let few = 12
  var body: some View {
    let open = w.unfolded.contains(m.id), all = w.unfolded.contains(m.id + " all"), no = m.steps.contains { $0.state == .denied }, failed = Say.failedSteps(m), n = m.steps.count
    VStack(alignment: .leading, spacing: 8) {
      Button { turn(m.id) } label: {
        HStack(spacing: 7) {
          if live { SpinArc(T.works, width: 1.5, part: 0.7).frame(width: 11, height: 11) } else { Image(systemName: failed != nil ? "exclamationmark" : no ? "hand.raised" : "checkmark").font(.system(size: 10.5, weight: .bold)).foregroundStyle(failed != nil ? T.needsText : no ? T.text2 : T.done) }
          Txt(live ? L("ทำไปแล้ว \(n) ขั้น", n == 1 ? "1 step so far" : "\(n) steps so far") : Say.folded(m), .small.weight(.medium), T.text2).lineLimit(1)
          if let failed, !live { Txt("· " + failed, .small, T.needsText).lineLimit(1) }
          Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2).rotationEffect(.degrees(open ? 180 : 0))
        }.padding(.horizontal, 12).frame(height: Hand.hasTouch ? 36 : 28).background(T.ink(0.06), in: .capsule).contentShape(Capsule())
      }.buttonStyle(.plain).hand().accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
      if open {
        // (while it works the newest count; afterwards one reads from the start)
        let shown = all || n <= Self.few + 1 ? m.steps[...] : live ? m.steps.suffix(Self.few) : m.steps.prefix(Self.few)
        VStack(alignment: .leading, spacing: 0) {
          if live, shown.count < n { more(n) }
          ForEach(shown) { s in StepLine(w: w, id: m.id + " " + s.id, step: s, isFirst: s.id == shown.first?.id, isLast: s.id == shown.last?.id) }
          if !live, shown.count < n { more(n) }
        }.transition(.opacity)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func turn(_ id: String) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { w.unfolded.formSymmetricDifference([id]) } }
  private func more(_ n: Int) -> some View { Button { turn(m.id + " all") } label: { Txt(L("ดูทั้ง \(n) ขั้น", "Show all \(n) steps"), .small.weight(.semibold), T.accentText).padding(.leading, StepLine.sign + 10).frame(maxWidth: .infinity, minHeight: Hand.hasTouch ? 40 : 30, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).hand() }
}

private struct StepLine: View {
  let w: Watch, id: String, step: Step, isFirst: Bool, isLast: Bool
  static let sign: CGFloat = Hand.hasTouch ? 28 : 24
  private static let tall: CGFloat = Hand.hasTouch ? 44 : 34
  var body: some View {
    let s = Say.step(step), open = w.unfolded.contains(id), opens = [step.input, step.text].contains { $0?.isEmpty == false }, bad = step.state == .failed
    VStack(alignment: .leading, spacing: 0) {
      Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { w.unfolded.formSymmetricDifference([id]) } } label: {
        HStack(spacing: 10) {
          Image(systemName: bad ? "xmark" : step.pictures.isEmpty ? s.symbol : "photo").font(.system(size: Hand.hasTouch ? 12 : 10.5, weight: .medium)).foregroundStyle(bad ? T.danger : T.text2).frame(width: Self.sign, height: Self.sign).background(T.float, in: .circle).background(T.ink(0.08), in: .circle).overlay(Circle().fill(T.ink(0.07)))
          Txt(s.text, .body, bad ? T.danger : T.text).lineLimit(1).truncationMode(.middle)
          Spacer(minLength: 4)
          if step.state == .running { SpinArc(T.works, width: 1.5, part: 0.7).frame(width: 11, height: 11) } else if opens { Image(systemName: "chevron.right").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(T.text3).rotationEffect(.degrees(open ? 90 : 0)) }
        }.frame(height: Self.tall).contentShape(Rectangle())
      }.buttonStyle(.plain).hand(opens).disabled(!opens).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
      if open {
        VStack(alignment: .leading, spacing: 8) {
          if step.kind == .tool {
            if let i = step.input, !i.isEmpty { box(L("สั่งว่า", "Asked"), i, " in") }
            if let t = step.text, !t.isEmpty { box(Say.outcome(step, L("ได้ผลว่า", "Result")), t, " out") }
          } else if let t = step.text { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
        }.padding(.leading, Self.sign + 10).padding(.top, 2).padding(.bottom, 10).transition(.opacity)
      }
    }
    // (the rail goes behind the signs, from the first to the last)
    .background(alignment: .topLeading) { GeometryReader { g in Rectangle().fill(T.ink(0.14)).frame(width: 1, height: isLast ? (isFirst ? 0 : Self.tall / 2) : g.size.height - (isFirst ? Self.tall / 2 : 0)).offset(x: Self.sign / 2, y: isFirst ? Self.tall / 2 : 0) } }
  }
  /// as it was, eight lines of it; the rest with a press
  private func box(_ title: String, _ text: String, _ part: String) -> some View {
    let all = w.unfolded.contains(id + part), long = text.count > 600 || text.split(separator: "\n", omittingEmptySubsequences: false).count > 9
    return VStack(alignment: .leading, spacing: 4) {
      HStack { Txt(title, .small, T.text2); Spacer(minLength: 0); StepCopy(text: text) }
      Text(all || !long ? text : String(text.prefix(1200))).font(Role.mono.font).foregroundStyle(T.text).lineLimit(all || !long ? nil : 8).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
      if long { Button { w.unfolded.formSymmetricDifference([id + part]) } label: { Txt(all ? L("ย่อ", "Show less") : L("ดูทั้งหมด", "Show all"), .small.weight(.semibold), T.accentText).frame(minHeight: Hand.hasTouch ? 34 : 24).contentShape(Rectangle()) }.buttonStyle(.plain).hand() }
    }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 10).background(T.well, in: .rect(cornerRadius: 12, style: .continuous))
  }
}

private struct StepCopy: View {
  let text: String
  @State private var done = false
  var body: some View {
    Button {
      #if os(macOS)
      NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
      #else
      UIPasteboard.general.string = text
      #endif
      done = true
      Task { try? await Task.sleep(for: .seconds(1.2)); done = false }
    } label: { Image(systemName: done ? "checkmark" : "doc.on.doc").font(.system(size: 12, weight: .medium)).foregroundStyle(done ? T.done : T.text2).frame(width: 30, height: Hand.hasTouch ? 34 : 24).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(done ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"))
  }
}
