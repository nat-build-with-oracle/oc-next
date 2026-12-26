import OracleCore
import OracleKit
import SwiftUI

extension View {
  /// the chat's bar: its name and how it is, a menu under the name, and its details. The way back is the system's
  func chatBar(_ nav: Nav, _ chat: Chat) -> some View {
    navigationTitle(chat.title(nav.store)).navigationSubtitle(chat.stateLine(nav)).navigationBarTitleDisplayMode(.inline)
      .toolbarTitleMenu { ChatMenu(nav: nav, chat: chat) }
      .toolbar {
        ToolbarItem(placement: .primaryAction) { Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.toggle(.details) }.mark(.details) }
      }
  }
}

extension Chat {
  /// under the name: how it is, in a word or two
  @MainActor func stateLine(_ nav: Nav) -> String {
    switch state {
    case .working where kind == .group: return Say.state(self)
    case .working: return L("กำลังทำงาน", "Working")
    case .asleep where kind == .group: return L("\(members.count) oracle", "\(members.count) oracles")
    case .asleep: return L("หลับอยู่", "Asleep")
    default: return Say.state(self)
    }
  }
}

/// a tap on the name: which model answers, search in this chat, the details, the other topics, a new one
struct ChatMenu: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let store = nav.store, home = chat.kind == .topic ? chat.parent.flatMap { store.chat($0) } ?? chat : chat
    if let p = chat.place { Section([p.folder, p.branch ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")) { choices(home) } } else { choices(home) }
    if home.kind == .oracle {
      Section(L("เรื่องที่คุย", "Topics")) {
        let topics = store.topics(of: home.id)
        if !topics.isEmpty {
          topic(L("แชทหลัก", "Main chat"), home)
          ForEach(topics.prefix(8)) { t in topic(Say.name(t), t) }
        }
        Button(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") { nav.newTopic(with: home.id) }.mark(.newTopic)
      }
    }
  }
  @ViewBuilder private func choices(_ home: Chat) -> some View {
    // a pane keeps the model it was started with, so there it cannot be changed from here
    if chat.kind != .group, chat.place?.pane == nil, !nav.store.models.isEmpty {
      Menu { ModelChoices(nav: nav, id: chat.id) } label: { Label(L("โมเดล", "Model"), systemImage: "cpu"); Text(chat.modelName(nav.store)) }.mark(.model)
    }
    Button(L("ค้นในแชทนี้", "Find in this chat"), systemImage: "magnifyingglass") { nav.find = nav.find ?? "" }
    Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.panel = .details }
  }
  private func topic(_ words: String, _ t: Chat) -> some View {
    Button { nav.go(t.id) } label: { Label(words, systemImage: t.id == chat.id ? "checkmark" : t.unread ? "circle.fill" : "bubble.left") }
  }
}

extension Chat {
  /// the model picked for this chat, as people say it
  @MainActor func modelName(_ store: OracleStore) -> String { store.model(of: id).map { m in store.models.first { $0.id == m }?.name ?? Say.model(m) } ?? L("ค่าเริ่มต้น", "Default") }
}

/// the models purrbot offers, the chosen one with a check. `then` runs after the choice
struct ModelChoices: View {
  let nav: Nav, id: ChatID
  var then: () -> Void = {}
  var body: some View {
    let now = nav.store.model(of: id) ?? "default"
    ForEach(nav.store.models) { m in
      Toggle(isOn: Binding(get: { m.id == now }, set: { _ in nav.store.setModel(m.id, for: id); then() })) { Text(m.name); if let a = m.about { Text(a) } }
    }
  }
}
