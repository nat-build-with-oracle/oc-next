import OracleCore
import OracleKit
import SwiftUI

/// the answer being made: its plan, what was done so far, its words as they come, and what it does at this moment.
/// For how long, the chat's title says; that it writes, its words do.
struct LiveRow: View {
  let nav: Nav, turn: LiveTurn, chat: Chat, width: CGFloat
  private var writes: Bool { !turn.text.isEmpty && turn.doing.kind == .write }
  /// it asks before it has done anything: its card says who it is and what it needs
  private var onlyAsks: Bool { !chat.asks.isEmpty && turn.steps.isEmpty && turn.plan.isEmpty && turn.text.isEmpty }
  var body: some View { if !onlyAsks { said } }
  @ViewBuilder private var said: some View {
    let who = turn.name.flatMap { n in chat.members.first { $0.name == n } }, face = who?.face ?? chat.face
    VStack(alignment: .leading, spacing: 8) {
      if let who { HStack(spacing: 8) { FaceView(face, size: 26); Txt(who.name, .label.weight(.semibold), Tint.of(face).name).lineLimit(1) }.accessibilityElement(children: .combine) }
      if !turn.steps.isEmpty { WorkFold(nav: nav, id: turn.id, steps: turn.steps, plan: [], words: L("ทำไปแล้ว \(turn.steps.count) ขั้น", turn.steps.count == 1 ? "1 step so far" : "\(turn.steps.count) steps so far"), live: true) }
      if !turn.plan.isEmpty { PlanCard(plan: turn.plan) }
      if !turn.text.isEmpty { Bubble(ground: T.card, mine: false, first: true, last: !chat.asks.isEmpty) { MarkdownView(turn.text, style: T.markdown).equatable() }.frame(maxWidth: min(width, 640), alignment: .leading) }
      // while it waits for the person it does nothing: its card says what it needs
      if chat.asks.isEmpty {
        Bubble(ground: T.card, mine: false, first: turn.text.isEmpty, last: true) {
          HStack(spacing: 10) {
            PulseDots(Tint.of(face).name, size: 7, gap: 4)
            if !writes { CalmStep(words: Say.doing(turn.doing), role: .preview, color: T.text2).lineLimit(2).multilineTextAlignment(.leading) }
          }.frame(minHeight: 24)
        }.accessibilityElement().accessibilityLabel(Say.doing(turn.doing)).accessibilityAddTraits(.updatesFrequently)
      }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 16)
  }
}
