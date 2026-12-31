import OracleCore
import OracleKit
import SwiftUI

/// Over the field of the open chat, at the right, small: with which model this one thinks, and how hard. Pressed, another one is chosen, for this one alone, as in Oracle Desk (OracleKit/MindMenu.swift).
/// The iPad app (ios/One) has this file, too
struct MindLine: View {
  let b: OracleCore.Body, c: Conversation
  @Environment(\.dynamicTypeSize) private var reader
  /// what a finger or a pointer has of it. To the eye it is one line of small words, and takes no more room than that
  #if os(iOS)
  private static let press: CGFloat = 44
  #else
  private static let press: CGFloat = 24
  #endif
  /// not for one that sleeps, for no other agent than Claude Code, and not before it has said something
  static func shows(_ b: OracleCore.Body) -> Bool { b.hasMind && Minds.shared.of[b.id] != nil }
  var body: some View {
    if b.hasMind, let m = Minds.shared.of[b.id] {
      let turn = MindTurn.of(b.id), role = Role.small.weight(.medium).scaled(reader)
      HStack(alignment: .bottom, spacing: 6) {
        Spacer(minLength: 0)
        // (why it did not work is read to its end: it takes the lines it needs)
        if let t = turn.trouble { Txt(t, .small, T.needs).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }
        MindMenu(m, turn, works: c.isBusy || b.status == "working", at: Here.home(b), font: role.font, ink: T.text2, height: Self.press) { turn.takes(b.id, Here.reach, $0, $1) }
          .padding(.vertical, (role.line - Self.press) / 2)
          // (the question before another model is of this chat, and not of the one that is opened next)
          .id(b.id)
      }
      // The field floats over the chat, and these words have no ground of their own: what runs behind them has faded out before. (Down to the edge of the window, however tall the field gets, and under
      // whatever else stands at the field)
      .background { VStack(spacing: 0) { LinearGradient(colors: [T.page.opacity(0), T.page], startPoint: .top, endPoint: .bottom).frame(height: 20); T.page }.padding(.top, -20).padding(.bottom, -400).allowsHitTesting(false) }.zIndex(-1)
    }
  }
}
