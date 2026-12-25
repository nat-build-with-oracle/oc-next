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
    // an answer goes to a computer that then does something: the one who gives it has to unlock this device first. A "no" too,
    // because its reason is read by the oracle as the person's own words
    let own: UNNotificationActionOptions = [.authenticationRequired]
    let allow = UNNotificationAction(identifier: "allow", title: L("อนุญาต", "Allow"), options: own)
    let deny = UNTextInputNotificationAction(identifier: "deny", title: L("ไม่อนุญาต", "Deny"), options: [.authenticationRequired, .destructive], textInputButtonTitle: L("ส่ง", "Send"), textInputPlaceholder: L("เหตุผล (ไม่ใส่ก็ได้)", "Why (you may leave it empty)"))
    let choices = (1...4).map { UNNotificationAction(identifier: "pick\($0)", title: L("ข้อ \($0)", "Choice \($0)"), options: own) }
    // what a locked device shows to somebody who keeps previews hidden
    func kind(_ id: String, _ actions: [UNNotificationAction], _ hidden: String) -> UNNotificationCategory {
      UNNotificationCategory(identifier: id, actions: actions, intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: hidden, options: [])
    }
    let waits = L("มีเรื่องรอคุณ", "Something waits for you")
    c.setNotificationCategories([kind("approval", [allow, deny], waits), kind("menu", choices, waits), kind("open", [], waits), kind("answer", [], L("มีคำตอบใหม่", "A new answer"))])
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
  private func need(_ chat: Chat, _ ask: Ask, again: Bool = false) {
    guard Prefs.shared.tellNeeds || again else { return }
    let first = again ? L("คำตอบของคุณยังไปไม่ถึงคอม ลองอีกครั้ง", "Your answer did not reach the computer. Try again") + "\n" : ""
    if case .menu(let q, let options) = ask.kind {
      let list = options.prefix(4).map { "\($0.id). \($0.label)" }.joined(separator: "\n")
      post(ask.id, chat, first + [q, list].joined(separator: "\n"), category: options.count <= 4 && !options.contains(where: \.takesText) ? "menu" : "open", ask: ask.id)
    } else if case .approval(_, _, _, let whole) = ask.kind {
      // "Allow" only under a request that stands there in full; a longer one is read in the chat first
      post(ask.id, chat, first + Say.ask(ask), category: whole ? "approval" : "open", ask: ask.id)
    }
  }
  private func answer(_ chat: Chat, _ m: Message) {
    guard Prefs.shared.tellAnswers else { return }
    post("answer:\(chat.id)", chat, m.failure.map { Say.failure($0, chat.name).title } ?? Transcript.oneLine(Transcript.plain(m.text), 140), category: "answer")
  }

  public nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
  public nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    let info = r.notification.request.content.userInfo, said = (r as? UNTextInputNotificationResponse)?.userText
    await did(r.actionIdentifier, chat: info["chat"] as? String ?? "", ask: info["ask"] as? String ?? "", said: said)
  }
  /// iOS wakes the app for this, or starts it, and lets it sleep again as soon as this returns: so it returns when purrbot
  /// has the answer
  private func did(_ action: String, chat: ChatID, ask: String, said: String?) async {
    for _ in 0..<50 where store == nil { try? await Task.sleep(for: .seconds(0.1)) }
    guard let store else { return }
    var waiting: Ask? { store.chat(chat)?.asks.first { $0.id == ask } }
    let answer: AskAnswer? = switch action {
    case "allow": .allow
    case "deny": .deny(reason: said?.isEmpty == false ? said : nil)
    default: action.hasPrefix("pick") ? Int(action.dropFirst(4)).map { .choose($0, text: nil) } : nil
    }
    if let answer {
      // just started: what waits is not known yet
      for _ in 0..<150 where waiting == nil && !store.isListed { try? await Task.sleep(for: .seconds(0.1)) }
      if let a = waiting {
        await store.answer(a, in: chat, answer)?.value
        // no connection: the question stands again, and is told again, with why
        if waiting != nil, !store.isFront, let c = store.chat(chat) { need(c, a, again: true) }
        return
      }
    }
    #if os(macOS)
    NSApp.activate()
    #endif
    open(chat)
  }
}
