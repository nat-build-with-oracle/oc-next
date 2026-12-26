import OracleCore
import OracleKit
import SwiftUI

/// Under the name, and only when there is something to know: another chat waits for you, or the way back after one went to
/// answer it. One starts in a chat here, so what waits elsewhere has to be seen from it.
struct ChatNotice: View {
  let nav: Nav, chat: Chat
  @Environment(Errand.self) private var errand
  @Environment(\.verticalSizeClass) private var height
  var body: some View {
    let others = nav.store.needsYou.filter { $0.id != chat.id }, away = errand.to == chat.id ? errand.from.flatMap { nav.store.chat($0) } : nil
    Group {
      if let away {
        // answered: back to where one was, with a moment to see that it was taken
        note(L("กลับไปหา \(away.called(nav.store))", "Back to \(away.called(nav.store))"), short: L("กลับ", "Back"), "arrow.uturn.backward", ink: T.text, ground: T.raised) { errand.back(nav) }
          .onChange(of: chat.needsYou) { _, waits in if !waits { Task { try? await Task.sleep(for: .seconds(0.9)); if errand.to == nav.chat { errand.back(nav) } } } }
      } else if let first = others.first, !nav.isSplit || nav.listHidden, !nav.isCramped(height) {
        let n = others.count, name = first.called(nav.store)
        note(n > 1 ? L("\(name) และอีก \(n - 1) รอคุณอยู่", "\(name) and \(n - 1) more are waiting") : L("\(name) รอคุณอยู่", "\(name) is waiting"), short: L("รอคุณอยู่ \(n)", "\(n) waiting"), "hand.raised.fill", ink: T.onNeeds, ground: T.needsFill) { errand.go(to: first.id, nav) }
      }
    }
    .frame(maxWidth: .infinity)
    // opened some other way: the errand is over
    .onChange(of: nav.chat) { _, now in if now != errand.to { errand.end() } }
  }
  /// short: for very large text, where the sentence would be cut in the middle of what matters
  private func note(_ words: String, short: String, _ symbol: String, ink: Color, ground: Color, _ run: @escaping () -> Void) -> some View {
    func capsule(_ words: String) -> some View {
      HStack(spacing: 7) { Sign(symbol, 12, ink, weight: .semibold); Txt(words, Role(14, .medium, line: 19, thai: 23), ink).lineLimit(1) }
        .padding(.horizontal, 14).frame(minHeight: 32).background(ground, in: .capsule).overlay { if ground == T.raised { Capsule().strokeBorder(T.line) } }
        .padding(.vertical, 6).contentShape(Rectangle())
    }
    return Button(action: run) { ViewThatFits(in: .horizontal) { capsule(words); capsule(short) } }.buttonStyle(Dims()).accessibilityLabel(words).padding(.horizontal, T.edge)
  }
}

extension Nav {
  /// a phone on its side with the keyboard up: there is just enough room for what one writes, and nothing else comes up
  func isCramped(_ height: UserInterfaceSizeClass?) -> Bool { height == .compact && focus.isOn }
}

/// while one reads further up: back to the newest, or to the question that waits
struct NewestButton: View {
  let nav: Nav, c: Conversation, chat: Chat
  @Environment(\.verticalSizeClass) private var height
  /// the newest answer when one left the end: what came later is new. An answer, for one's own message changes its id once sent
  @State private var left: String?
  var body: some View {
    let away = !nav.scroller.atBottom && nav.scroller.below > 60 && c.phase == .ready && !c.isEmpty && nav.find == nil && !nav.isCramped(height)
    ZStack {
      if away {
        let waits = !chat.asks.isEmpty, words = waits ? L("รอคุณตอบ", "Waiting for you") : news > 0 ? L("ใหม่ \(news)", "\(news) new") : ""
        Button { nav.scroller.jump() } label: {
          HStack(spacing: 6) { Sign("arrow.down", 15, waits ? T.onNeeds : T.text, weight: .semibold); if !words.isEmpty { Txt(words, .preview.weight(.medium), waits ? T.onNeeds : T.text) } }
            .padding(.horizontal, words.isEmpty ? 0 : 16).frame(minWidth: 44, minHeight: 44).background(waits ? T.needsFill : T.raised, in: .capsule).overlay { if !waits { Capsule().strokeBorder(T.line) } }.contentShape(Capsule())
        }.buttonStyle(Dims()).mark(.newest).accessibilityLabel(words.isEmpty ? L("ไปข้อความล่าสุด", "To the newest message") : words).transition(.opacity)
      }
    }
    .animation(Motion.isLess ? nil : .easeOut(duration: 0.18), value: away)
    .onChange(of: nav.scroller.atBottom) { _, end in left = end ? nil : c.messages.last { $0.author == .oracle }?.id }
  }
  private var news: Int {
    guard let left, let i = c.messages.lastIndex(where: { $0.id == left }) else { return 0 }
    return c.messages[(i + 1)...].count { $0.author == .oracle }
  }
}
