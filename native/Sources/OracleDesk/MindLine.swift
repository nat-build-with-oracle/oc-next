import OracleCore
import OracleKit
import SwiftUI

// Over the field of a chat, at the right, small: with which model this one thinks, and how hard. Pressed, another one is chosen, for this one alone. The menu is in the kit, for Oracle One has it, too
// (OracleKit/MindMenu.swift)

struct MindLine: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let mind = s.hasMind ? w.mind : nil, by = w.voice.by
    if mind != nil || by != nil || !s.isAsleep {
      HStack(spacing: 6) {
        if !s.isAsleep { AloudButton(desk: desk, w: w, s: s) }
        // (who turned into words what was said, for a moment)
        if let by { Txt(L("แปลงโดย \(by)", "Words by \(by)"), .small, T.text2).lineLimit(1).padding(.leading, 6).task(id: by) { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { w.voice.by = nil } } }
        Spacer(minLength: 0)
        if let t = w.mindTrouble { Txt(t, .small, T.needsText).lineLimit(2).multilineTextAlignment(.trailing) }
        if !s.isAsleep, s.agent == "claude" { TokenName(desk: desk, w: w, s: s) }
        if let mind { MindMenu(mind, w.mindTurn, works: Mood(s) == .works || w.isAtWork, at: desk.at(s), font: Role.small.weight(.medium).font, ink: T.text2, height: Hand.hasTouch ? 38 : 24) { w.thinks(desk.reach, $0, $1) } }
      }.padding(.trailing, 2).padding(.vertical, Hand.hasTouch ? -9 : -2)
    }
  }
}
extension Watch {
  /// of the one that hears what is written, also while all its places are read together
  var mind: Mind? { session.flatMap { Minds.shared.of[$0.id] } }
  var isThinking: Bool { mindTurn.isGoing }
  var mindTrouble: String? { mindTurn.trouble }
  /// this one alone
  func thinks(_ reach: any Reaching, _ family: String, _ effort: String?) {
    guard let id = session?.id else { return }
    mindTurn.takes(id, reach, family, effort) { [weak self] in self?.session?.id == id }
  }
}
