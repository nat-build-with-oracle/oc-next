import OracleCore
import SwiftUI
import UserNotifications

/// tells the person when something waits or an answer is ready, and lets them answer right there. Also the Dock number.
@MainActor public final class Notifier: NSObject, UNUserNotificationCenterDelegate {
  public static let shared = Notifier()
  private weak var store: OracleStore?
  var open: (ChatID) -> Void = { _ in }
  /// a bare program (not an .app) may not talk to the notification centre: it would crash
  private var works: Bool { Bundle.main.bundleIdentifier != nil && Bundle.main.bundlePath.hasSuffix(".app") }

  /// All three apps may be open at once and each sees the same request. Only the one that was used last speaks.
  private let shared = UserDefaults(suiteName: "com.buildwithoracle.ocnext.shared")
  func cameToFront() { if works { shared?.set(Bundle.main.bundleIdentifier, forKey: "front") } }
  private var isMyTurn: Bool {
    #if os(macOS)
    guard let f = shared?.string(forKey: "front"), f != Bundle.main.bundleIdentifier else { return true }
    return NSRunningApplication.runningApplications(withBundleIdentifier: f).isEmpty
    #else
    return true
    #endif
  }

  func start(_ store: OracleStore, open: @escaping (ChatID) -> Void) {
    self.store = store
    self.open = open
    count()
    guard works else { return }
    let c = UNUserNotificationCenter.current()
    c.delegate = self
    c.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    let allow = UNNotificationAction(identifier: "allow", title: L("อนุญาต", "Allow"))
    let deny = UNTextInputNotificationAction(identifier: "deny", title: L("ไม่อนุญาต", "Deny"), options: [.destructive], textInputButtonTitle: L("ส่ง", "Send"), textInputPlaceholder: L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)"))
    let choices = (1...4).map { UNNotificationAction(identifier: "pick\($0)", title: L("ข้อ \($0)", "Choice \($0)")) }
    c.setNotificationCategories([
      UNNotificationCategory(identifier: "approval", actions: [allow, deny], intentIdentifiers: []),
      UNNotificationCategory(identifier: "menu", actions: choices, intentIdentifiers: []),
    ])
    store.onNeed = { [weak self] chat, ask in self?.need(chat, ask) }
    store.onAnswer = { [weak self] chat, m in self?.answer(chat, m) }
    store.onAskGone = { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [$0]) }
  }
  /// the Dock shows how many things wait for the person, nothing else
  private func count() {
    guard let store else { return }
    let n = withObservationTracking { store.needsYou.count } onChange: { Task { @MainActor in self.count() } }
    #if os(macOS)
    NSApp.dockTile.badgeLabel = n > 0 ? "\(n)" : nil
    #else
    if works { UNUserNotificationCenter.current().setBadgeCount(n) }
    #endif
  }
  private func post(_ id: String, _ chat: Chat, _ body: String, category: String, ask: String? = nil) {
    guard isMyTurn else { return }
    let n = UNMutableNotificationContent()
    n.title = Say.name(chat)
    n.body = body
    n.threadIdentifier = chat.id
    n.categoryIdentifier = category
    n.userInfo = ["chat": chat.id, "ask": ask ?? ""]
    if Prefs.shared.sound { n.sound = .default }
    if let url = chat.face.image, url.isFileURL {
      // the centre moves the file it gets: give it a copy
      let copy = FileManager.default.temporaryDirectory.appending(path: "face-\(UUID().uuidString).\(url.pathExtension)")
      if (try? FileManager.default.copyItem(at: url, to: copy)) != nil, let a = try? UNNotificationAttachment(identifier: "face", url: copy) { n.attachments = [a] }
    }
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: n, trigger: nil))
  }
  private func need(_ chat: Chat, _ ask: Ask) {
    guard Prefs.shared.tellNeeds else { return }
    if case .menu(let q, let options) = ask.kind {
      let list = options.prefix(4).map { "\($0.id). \($0.label)" }.joined(separator: "\n")
      post(ask.id, chat, [q, list].joined(separator: "\n"), category: options.count <= 4 && !options.contains(where: \.takesText) ? "menu" : "open", ask: ask.id)
    } else if case .approval(_, _, _, let whole) = ask.kind {
      // "Allow" only under a request that stands there in full; a longer one is read in the chat first
      post(ask.id, chat, Say.ask(ask), category: whole ? "approval" : "open", ask: ask.id)
    }
  }
  private func answer(_ chat: Chat, _ m: Message) {
    guard Prefs.shared.tellAnswers else { return }
    post("answer:\(chat.id)", chat, m.failure.map { Say.failure($0, chat.name).title } ?? Transcript.oneLine(Transcript.plain(m.text), 140), category: "answer")
  }

  public nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
  public nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    let info = r.notification.request.content.userInfo, action = r.actionIdentifier, said = (r as? UNTextInputNotificationResponse)?.userText
    let chat = info["chat"] as? String ?? "", ask = info["ask"] as? String ?? ""
    await MainActor.run {
      guard let store = self.store else { return }
      if let a = store.chat(chat)?.asks.first(where: { $0.id == ask }) {
        if action == "allow" { return store.answer(a, in: chat, .allow) }
        if action == "deny" { return store.answer(a, in: chat, .deny(reason: said?.isEmpty == false ? said : nil)) }
        if action.hasPrefix("pick"), let n = Int(action.dropFirst(4)) { return store.answer(a, in: chat, .choose(n, text: nil)) }
      }
      #if os(macOS)
      NSApp.activate()
      #endif
      self.open(chat)
    }
  }
}
