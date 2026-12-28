import OracleCore
import OracleKit
import SwiftUI

/// "ทำงาน 29 วินาที · 6 ขั้น": one quiet capsule; opened, every step is a line, and every line opens too
struct StepsFold: View {
  let nav: Nav, id: String, steps: [Step], words: String
  var failed: String?
  var live = false
  @State private var all = false
  private let few = 8
  var body: some View {
    let open = nav.openSteps.contains(id)
    VStack(alignment: .leading, spacing: 6) {
      Button { nav.openSteps.formSymmetricDifference([id]) } label: {
        HStack(spacing: 7) {
          // what was not allowed is no fault, but it did not happen either: no green check over it
          let no = steps.contains { $0.state == .denied }
          if !live { Image(systemName: failed != nil ? "exclamationmark" : no ? "hand.raised" : "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(failed != nil ? T.needs : no ? T.text2 : T.success) }
          Txt(words, .small.weight(.medium), T.text2)
          if let failed { Txt("· " + failed, .small, T.needs) }
          Chevron(open: open)
        }.padding(.horizontal, 11).frame(minHeight: 28).background(T.ink(0.04), in: .capsule).contentShape(Capsule())
      }.buttonStyle(.plain).hand().help(open ? L("ปิดขั้นตอน", "Hide steps") : L("ดูว่าทำอะไรไปบ้าง", "See what it did"))
      if open {
        // while it works the newest steps count; afterwards one reads from the start
        let shown = all || steps.count <= few + 1 ? steps[...] : live ? steps.suffix(few) : steps.prefix(few)
        VStack(spacing: 0) {
          if live, shown.count < steps.count { more }
          ForEach(Array(shown.enumerated()), id: \.element.id) { i, s in StepLine(nav: nav, step: s).background(T.ink(i % 2 == 1 ? 0.03 : 0)) }
          if !live, shown.count < steps.count { more }
        }.background(T.ink(0.025)).clipShape(.rect(cornerRadius: 12, style: .continuous)).frame(maxWidth: 680, alignment: .leading).transition(.opacity)
      }
    }.moves(.easeOut(duration: 0.16), open)
  }
  private var more: some View {
    DetailsMore(L("ดูทั้ง \(steps.count) ขั้น", "Show all \(steps.count) steps")) { all = true }.frame(maxWidth: .infinity, minHeight: 36)
  }
}

private struct StepLine: View {
  let nav: Nav, step: Step
  @State private var open = false
  private var opens: Bool { [step.input, step.text].contains { $0?.isEmpty == false } || !step.pictures.isEmpty }
  var body: some View {
    let s = Say.step(step), symbol = step.pictures.isEmpty ? s.symbol : "photo"
    VStack(alignment: .leading, spacing: 0) {
      Button { open.toggle() } label: {
        HStack(spacing: 9) {
          Image(systemName: step.state == .failed ? "xmark" : symbol).font(.system(size: 11, weight: step.state == .failed ? .bold : .medium)).foregroundStyle(step.state == .failed ? T.danger : T.text2)
            .frame(width: 22, height: 22).background(T.ink(0.06), in: .rect(cornerRadius: 6, style: .continuous))
          Txt(s.text, .body, step.state == .failed ? T.danger : T.text).lineLimit(1).truncationMode(.middle)
          Spacer(minLength: 4)
          if step.state == .running { PulseDots(T.text3, size: 4) } else if opens { Chevron(open: open) }
        }.padding(.horizontal, 10).frame(minHeight: 34).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().disabled(!opens).help(opens ? (open ? L("ปิด", "Close") : L("ดูข้างใน", "Look inside")) : "")
      if open {
        VStack(alignment: .leading, spacing: 8) {
          if step.kind == .tool {
            let seen = nav.store.pictures(of: step, in: nav.conversation?.id)
            if !seen.isEmpty { StepPictures(seen, width: 420, height: 240) }
            if let i = step.input, !i.isEmpty { StepBox(title: L("สั่งว่า", "Asked"), text: i) }
            if let t = step.text, !t.isEmpty { StepBox(title: Say.outcome(step, L("ได้ผลว่า", "Result")), text: t) }
          } else if let t = step.text { MarkdownView(t, style: small).equatable().padding(.bottom, 2) }
        }.padding(.leading, 41).padding(.trailing, 12).padding(.top, 2).padding(.bottom, 10).frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
  private var small: MarkdownStyle { var m = T.markdown; m.size = 13; m.line = 19; m.thaiLine = 21; m.text = T.text2; return m }
}

/// what went in or came out, as it was. Long ones start short and never scroll inside the chat.
struct StepBox: View {
  let title: String, text: String
  @State private var all = false
  var body: some View {
    let long = text.count > 600 || text.split(separator: "\n", omittingEmptySubsequences: false).count > 9
    VStack(alignment: .leading, spacing: 3) {
      HStack { Txt(title, .small, T.text2); Spacer(); CardsCopy(text: text) }
      Text(all || !long ? text : String(text.prefix(1200))).font(.system(size: 12, design: .monospaced)).foregroundStyle(T.text).lineBox(text.isThai ? 20 : 17, size: 12)
        .lineLimit(all || !long ? nil : 8).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
      if long { DetailsMore(all ? L("ย่อ", "Show less") : L("ดูทั้งหมด", "Show all")) { all.toggle() }.padding(.top, 4) }
    }.padding(.leading, 12).padding(.trailing, 8).padding(.top, 5).padding(.bottom, 9).background(T.ink(0.045), in: .rect(cornerRadius: 10, style: .continuous))
  }
}
