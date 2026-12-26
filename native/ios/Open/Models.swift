import OracleCore
import OracleKit
import SwiftUI

/// How a chat's session is: its model, how full its memory is, limits. purrbot is asked when the chat opens and after each of
/// its turns, once for the title, the text field and the details, so that they say the same
@MainActor @Observable final class Condition {
  static let shared = Condition()
  private(set) var of: [ChatID: Health] = [:]
  func ask(_ id: ChatID, _ store: OracleStore) async { if let h = await store.health(id), !Task.isCancelled { of[id] = h } }
  /// a finished turn changes the numbers
  struct Moment: Equatable { var session: String?, busy: Bool; init(_ c: Chat) { session = c.session; busy = c.state.isWorking } }
}

/// which model answers from the next message on
struct ModelMenu: View {
  let store: OracleStore, chat: Chat
  var body: some View {
    if ModelChoices.can(chat, store) {
      let name = ModelChoices.name(of: chat, store) ?? Say.model(nil)
      Menu { ModelChoices(store: store, chat: chat) } label: {
        HStack(spacing: 5) { Txt(name, .small.weight(.medium), T.text2).lineLimit(1); Icon("chevron.down", 10, T.text3, .semibold) }.padding(.horizontal, 12).frame(minHeight: 32).background(T.ink(0.06), in: .capsule).frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).mark(.model).accessibilityLabel(L("โมเดล ", "Model ") + name).accessibilityHint(L("ใช้ตั้งแต่ข้อความถัดไป", "From the next message on"))
    }
  }
}

/// the models one can pick, with a tick at the one in use. then: what follows (try again)
struct ModelChoices: View {
  let store: OracleStore, chat: Chat
  var then: () -> Void = {}
  /// words typed into a herdr pane reach the model that runs there: a choice would do nothing
  static func can(_ c: Chat, _ store: OracleStore) -> Bool { c.kind != .group && c.place?.pane == nil && !store.models.isEmpty }
  /// the one somebody chose, else the one that runs; nil: nothing has run yet
  static func name(of c: Chat, _ store: OracleStore) -> String? {
    guard let id = store.model(of: c.id) else { return Condition.shared.of[c.id]?.model.map { Say.model($0) } }
    return store.models.first { $0.id == id }.map(name) ?? Say.model(id)
  }
  /// purrbot's own names, but "default" in the language of the app
  private static func name(_ m: ModelChoice) -> String { m.id == "default" ? Say.model(nil) : m.name }
  var body: some View {
    let now = store.model(of: chat.id) ?? "default"
    ForEach(store.models) { m in Toggle(isOn: Binding(get: { m.id == now }, set: { _ in store.setModel(m.id, for: chat.id); then() })) { Text(Self.name(m)); if let a = m.about { Text(a) } } }
  }
}
