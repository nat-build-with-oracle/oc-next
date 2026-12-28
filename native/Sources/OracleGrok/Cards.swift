import OracleCore
import OracleKit
import SwiftUI

/// a request that waits for the person: allow a tool, or pick from a menu. The same card in the chat, in the side panel
/// and in the menu bar, so the same question always looks and works the same.
struct AskCard: View {
  enum Place { case chat, panel, menuBar }
  let ask: Ask, chat: Chat, nav: Nav
  var place = Place.chat
  @Environment(\.openWindow) private var openWindow
  /// a long request was opened to its end; cut: a part of it is still hidden
  @State private var whole = false
  @State private var cut = false
  private var wide: Bool { place == .chat }
  /// the menu bar's shortcuts answer the last request of the open chat, the one at its end, so only its card names them
  private var hasKeys: Bool { place != .menuBar && nav.chat == chat.id && chat.asks.last?.id == ask.id }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      head
      switch ask.kind {
      case .approval:
        CardsRequest(parts: ask.parts, folder: ask.place(in: chat)?.cwd, whole: $whole).onPreferenceChange(IsCut.self) { cut = $0 }
        CardsVerdict(ask: ask, height: wide ? 30 : 26, hasKeys: hasKeys, takesKeys: wide && hasKeys && nav.cardTakesKeys, offline: isOffline, seen: !cut, read: { whole = true }, answer: answer)
      case .menu(let question, let options):
        if !question.isEmpty { SurfaceText(text: question, role: .cardTitle, lines: Asked.isLong(question: question) ? 8 : 60, whole: $whole) }
        AskClock(ask)
        // some questions are a whole plan: nobody agrees to one by its first lines
        CardsMenu(options: options, height: wide ? 30 : 26, hasKeys: hasKeys, offline: isOffline, isShut: !AskGate.shared.mayAllow(ask), answer: answer)
      }
    }
    // it has just changed under the pointer: a second click of the same hand is no answer
    .onChange(of: whole) { if whole { nav.store.holdAnswers(); AskGate.shared.finished(ask) } }
    .padding(wide ? 16 : 12).frame(maxWidth: wide ? 560 : .infinity, alignment: .leading)
    .raisedCard(wide ? 16 : 12, line: T.needs)
    .accessibilityElement(children: .contain).accessibilityLabel(Say.ask(ask))
  }

  private var isOffline: Bool { if case .offline = nav.store.connection { return true }; return false }
  private func answer(_ a: AskAnswer) {
    if nav.store.answer(ask, in: chat.id, a) != nil, wide { nav.focus.take() }
  }
  private func open() {
    nav.go(chat.id)
    if place == .menuBar { openWindow(id: "main"); Boot.showMain() }
  }

  private var title: String { if case .approval(let tool, _, _, _) = ask.kind { return Say.askTitle(tool, who) }; return L("\(who) ให้คุณเลือก", "\(who) asks you to pick") }
  private var who: String { Say.asker(ask, chat) }
  /// where it happens: the same command means another thing in another folder
  private var ground: String {
    let at = ask.place(in: chat)
    if wide { return [at?.folder, at?.branch].compactMap { $0 }.joined(separator: " · ") }
    return [Say.time(ask.at), at.map { ($0.folder as NSString).lastPathComponent }].compactMap { $0 }.joined(separator: " · ")
  }
  private var head: some View {
    HStack(spacing: 10) {
      if wide {
        Image(systemName: ask.isApproval ? "hand.raised.fill" : "list.bullet").font(.system(size: 14, weight: .semibold)).foregroundStyle(T.needs)
          .frame(width: 32, height: 32).background(T.needs.opacity(0.14), in: .circle).accessibilityHidden(true)
      } else { SurfaceFace(chat: chat, size: 28, ground: T.raised, dot: false) }
      VStack(alignment: .leading, spacing: 1) {
        Txt(title, .cardTitle, T.text).fixedSize(horizontal: false, vertical: true)
        if ask.isApproval, !ground.isEmpty { Txt(ground, .small, T.text2).lineLimit(1).truncationMode(.middle).help(ask.place(in: chat)?.cwd ?? "") }
      }
      Spacer(minLength: 4)
      if wide, ask.isApproval { Txt(Say.time(ask.at), .small, T.text2).monospacedDigit().fixedSize() }
      if place == .menuBar || nav.chat != chat.id || nav.page != .chat { IconButton(symbol: "arrow.up.forward", words: L("เปิดแชทนี้", "Open this chat"), size: 26, action: open) }
    }
  }
}

/// a turn that gave no answer: what happened in plain words, and the one thing that helps
struct FailureCard: View {
  let message: Message, chat: Chat, nav: Nav
  @State private var open = false
  @State private var copied = false

  var body: some View {
    if let f = message.failure {
      let t = Say.failure(f, Say.name(chat)), limit = f.kind == .limit
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .top, spacing: 10) {
          Image(systemName: t.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(limit || f.kind == .stopped ? T.text : T.danger)
            .frame(width: 32, height: 32).background(limit || f.kind == .stopped ? T.ink(0.08) : T.danger.opacity(0.14), in: .circle).accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 3) {
            Txt(t.title, .cardTitle, T.text)
            if limit, let to = f.resetDate, isLast { HStack(spacing: 5) { Text(L("กลับมาใช้ได้", "Ready again")); Countdown(to: to) }.font(Role.name.font).foregroundStyle(T.text).lineBox(24, size: 16) }
            Txt(t.why, .row, T.text2).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
          }.padding(.top, 5)
        }
        if open {
          SurfaceText(text: f.detail, color: T.text2).padding(10).background(CardsRequest.well, in: .rect(cornerRadius: 10, style: .continuous))
        }
        HStack(spacing: 8) {
          if hasMore(f, t.why) {
            Button { open.toggle() } label: { HStack(spacing: 6) { Chevron(open: open); Text(L("รายละเอียด", "Details")) } }.buttonStyle(Capsuled(kind: .plain)).padding(.leading, -8)
            if open { Button(copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy")) { Mac.copy(f.detail); copied = true }.buttonStyle(Capsuled(kind: .plain)) }
          }
          Spacer(minLength: 0)
          if isLast { fixes(f, t.fix) }
        }
      }
      .padding(16).frame(maxWidth: 560, alignment: .leading)
      .raisedCard(16, line: limit || f.kind == .stopped ? T.line : T.danger.opacity(0.5))
    }
  }

  /// an old failure is history: only the newest one still has something to fix
  private var isLast: Bool { let c = nav.store.conversation(chat.id); return c.messages.last?.id == message.id && !c.isBusy && c.queue.isEmpty }
  private func hasMore(_ f: Failure, _ why: String) -> Bool { !f.detail.isEmpty && !why.contains(Transcript.oneLine(f.detail)) }
  /// a chat that a herdr pane holds takes its model from there, so another model cannot be picked here
  private var hasModels: Bool { !nav.store.models.isEmpty && chat.place?.pane == nil }

  @ViewBuilder private func fixes(_ f: Failure, _ fix: Say.Fix) -> some View {
    if f.kind == .login { Button(L("คัดลอกคำสั่ง", "Copy the command")) { Mac.copy("claude /login") }.buttonStyle(Capsuled(kind: .bordered)).help("claude /login") }
    if fix == .model, hasModels {
      Button(L("ลองอีกครั้ง", "Try again")) { nav.store.retry(chat.id) }.buttonStyle(Capsuled(kind: .bordered)).help(L("ส่งข้อความล่าสุดอีกครั้ง", "Send your last message again"))
      CardsModels(nav: nav, id: chat.id) { nav.store.retry(chat.id) } label: { HStack(spacing: 6) { Text(L("ใช้โมเดลอื่น", "Use another model")); Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)) }.accessibilityElement(children: .ignore).accessibilityLabel(L("ใช้โมเดลอื่น", "Use another model")) }
        .buttonStyle(Capsuled(kind: .accent)).help(L("เลือกโมเดล แล้วส่งข้อความล่าสุดอีกครั้ง", "Pick a model and send your last message again"))
    } else if fix != .none {
      Button(L("ลองอีกครั้ง", "Try again")) { nav.store.retry(chat.id) }.buttonStyle(Capsuled(kind: .accent)).help(L("ส่งข้อความล่าสุดอีกครั้ง", "Send your last message again"))
    }
  }
}

/// the models the server offers, the chosen one with a check. `then` runs after the choice.
struct CardsModels<Words: View>: View {
  let nav: Nav, id: ChatID
  var then: () -> Void = {}
  @ViewBuilder var label: Words
  var body: some View {
    let now = nav.store.model(of: id) ?? "default"
    Menu {
      ForEach(nav.store.models) { m in
        Toggle(isOn: Binding(get: { m.id == now }, set: { _ in nav.store.setModel(m.id, for: id); then() })) { Text(m.name); if let a = m.about { Text(a) } }
      }
    } label: { label }.menuStyle(.button).menuIndicator(.hidden).fixedSize()
  }
}
