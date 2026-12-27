import OracleCore
import OracleKit
import SwiftUI

/// A request answered from a list stays where it was for a moment and says so. Without this the next request would slide
/// under the finger that is still there, and a second tap would allow that one too.
@MainActor @Observable final class JustAnswered {
  static let shared = JustAnswered()
  /// how far an answer has come. Nothing is called allowed before the computer has it
  struct Held: Equatable {
    enum Step { case sending, done, late }
    let step: Step, words: String
  }
  /// the chats that are held, and what they say in place of their buttons
  private(set) var held: [ChatID: Held] = [:]
  /// the requests whose answer did not get through: they are back, and say so until the next try
  private(set) var lost: Set<String> = []
  /// goes up with every answer that arrived: something to feel
  private(set) var count = 0
  @ObservationIgnored private var asked: [ChatID: Date] = [:]
  @ObservationIgnored private var rounds: [ChatID: Int] = [:]

  func answer(_ ask: Ask, in chat: Chat, _ a: AskAnswer, _ store: OracleStore) {
    // too soon after the last one, or a second tap: that is no answer, and the card stays as it is
    guard let sent = store.answer(ask, in: chat.id, a) else { return }
    lost.remove(ask.id)
    asked[chat.id] = ask.at
    held[chat.id] = Held(step: .sending, words: L("กำลังส่งคำตอบ", "Sending your answer"))
    let round = (rounds[chat.id] ?? 0) + 1
    rounds[chat.id] = round
    Task {
      let arrived = await sent.value, waits = store.chat(chat.id)?.asks.contains { $0.id == ask.id } == true
      if arrived { count += 1 } else if waits { lost.insert(ask.id) }
      guard rounds[chat.id] == round else { return }
      if arrived { held[chat.id] = Held(step: .done, words: Self.said(a)) }
      else if !waits { held[chat.id] = Held(step: .late, words: store.conversation(chat.id).problem.map(Say.problem) ?? L("คำตอบนี้ไม่มีผลอะไร", "This answer changed nothing")) }
      if arrived || !waits { try? await Task.sleep(for: .seconds(arrived ? 1.6 : 5)) }
      if rounds[chat.id] == round { held[chat.id] = nil; asked[chat.id] = nil }
    }
  }
  private static func said(_ a: AskAnswer) -> String {
    switch a {
    case .allow: L("อนุญาตแล้ว", "Allowed")
    case .allowAlways: L("อนุญาตแล้ว จะไม่ถามอีก", "Allowed, and not asked again")
    case .deny: L("บอกว่าไม่อนุญาตแล้ว", "Denied")
    case .choose, .several: L("ตอบแล้ว", "Answered")
    case .cancel: L("ปิดคำถามแล้ว", "Dismissed")
    }
  }
  /// the longest wait first; one that is held keeps its place
  func order(_ chats: [Chat]) -> [Chat] { chats.sorted { (when($0), $0.id) < (when($1), $1.id) } }
  private func when(_ c: Chat) -> Date { asked[c.id] ?? c.asks.first?.at ?? .now }
}

/// what a held row or card says in place of its buttons
struct HeldNote: View {
  let held: JustAnswered.Held, role: Role, size: CGFloat
  var body: some View {
    Label { Txt(held.words, role, held.ink).fixedSize(horizontal: false, vertical: true) } icon: {
      switch held.step {
      case .sending: SpinArc(T.text3, width: 2).frame(width: size, height: size)
      case .done: Icon("checkmark.circle.fill", size, held.ink)
      case .late: Icon("exclamationmark.triangle.fill", size, held.ink)
      }
    }
  }
}
extension JustAnswered.Held { var ink: Color { switch step { case .sending: T.text2; case .done: T.success; case .late: T.dangerText } } }

/// a request that is back, because its answer did not get through
struct LostNote: View {
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) { Icon("exclamationmark.triangle.fill", 13, T.dangerText); Txt(L("คำตอบส่งไม่ถึง purrbot ลองอีกครั้ง", "Your answer did not reach purrbot. Try again."), .about, T.dangerText).fixedSize(horizontal: false, vertical: true) }.padding(.top, 2).accessibilityElement(children: .combine)
  }
}
