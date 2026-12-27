import OracleCore
import SwiftUI
import UserNotifications

/// tells the person when something waits or an answer is ready, and lets them answer right there. Also the Dock number.
@MainActor public final class Notifier: NSObject, UNUserNotificationCenterDelegate {
  public static let shared = Notifier()
  static let kinds: UNAuthorizationOptions = [.alert, .sound, .badge]
  private weak var store: OracleStore?
  var open: (ChatID) -> Void = { _ in }
  /// Oracle One: where a chat is says more than what its terminal is called
  public var place: (ChatID) -> String? = { _ in nil }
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
    #if os(macOS)
    c.requestAuthorization(options: Self.kinds) { _, _ in }
    #else
    // a phone asks when it makes sense to the person: with the first message, when there is an answer to wait for
    store.onSent = { Notices.shared.askWithFirstMessage() }
    #endif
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
    // a question has as many buttons as it has choices
    c.setNotificationCategories(Set([kind("approval", [allow, deny], waits), kind("open", [], waits), kind("answer", [], L("มีคำตอบใหม่", "A new answer"))] + (1...4).map { kind("menu\($0)", Array(choices.prefix($0)), waits) }))
    store.onNeed = { [weak self] chat, ask in self?.need(chat, ask) }
    store.onAnswer = { [weak self] chat, m in self?.answer(chat, m) }
    // what was answered or read, here or while this app was away, does not stay in the notification centre
    store.onAskGone = { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [$0]) }
    store.onRead = { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["answer:\($0)", "late:\($0)"]) }
    store.onAsks = { waits in
      UNUserNotificationCenter.current().getDeliveredNotifications { all in
        let over = all.map(\.request).filter { r in (r.content.userInfo["ask"] as? String).map { !$0.isEmpty && !waits($0) } ?? false }.map(\.identifier)
        if !over.isEmpty { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: over) }
      }
    }
  }
  #if os(iOS)
  /// this device was taken away from its computer: nothing of it waits here any more
  func stop() {
    store = nil
    guard works else { return }
    UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    UNUserNotificationCenter.current().setBadgeCount(0)
  }
  #endif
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
  /// who speaks there: in a topic its oracle
  private func who(_ c: Chat) -> String { c.kind == .topic ? c.about ?? Say.name(c) : Say.speaker(c) }
  /// what one of them says
  private struct Told: Sendable { var id: String, title: String, body: String, chat: ChatID, category: String, ask = "", isSeen = false }
  private func post(_ id: String, _ chat: Chat, _ body: String, category: String, ask: String = "", again: Bool = false) {
    guard isMyTurn else { return }
    let speaker = who(chat), talk = place(chat.id) ?? Say.name(chat)
    var t = Told(id: id, title: speaker == talk ? talk : "\(speaker) · \(talk)", body: body, chat: chat.id, category: category, ask: ask)
    #if os(iOS)
    // No banner over the very thing it speaks of: the list has what waits on top, and an answer in its row. The sound does, and
    // for what was there already when somebody opened the app to look, not even that
    if !again, chat.kind != .session || !ask.isEmpty, store?.isFront == true, let nav = FrontWindow.shared.nav, ask.isEmpty ? nav.showsList : nav.showsNeeds {
      if Boot.shared.isJustOpened { return }
      t.isSeen = true
    }
    #endif
    post(t, face: chat.face.image)
  }
  private func post(_ t: Told, face: URL? = nil) {
    let n = UNMutableNotificationContent()
    n.title = t.title
    n.body = t.body
    n.threadIdentifier = t.chat
    n.categoryIdentifier = t.category
    n.userInfo = ["chat": t.chat, "ask": t.ask]
    if t.isSeen { n.userInfo["seen"] = true }
    if Prefs.shared.sound { n.sound = .default }
    if let url = face, url.isFileURL {
      // the centre moves the file it gets: give it a copy
      let copy = FileManager.default.temporaryDirectory.appending(path: "face-\(UUID().uuidString).\(url.pathExtension)")
      if (try? FileManager.default.copyItem(at: url, to: copy)) != nil, let a = try? UNNotificationAttachment(identifier: "face", url: copy) { n.attachments = [a] }
    }
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: t.id, content: n, trigger: nil))
  }
  private var unsent: String { L("คำตอบของคุณยังไปไม่ถึงคอม ลองอีกครั้ง", "Your answer did not reach the computer. Try again") + "\n" }
  private func need(_ chat: Chat, _ ask: Ask, again: Bool = false) {
    guard Prefs.shared.tellNeeds || again else { return }
    let first = again ? unsent : ""
    switch ask.kind {
    case .menu(let q, let options):
      let n = Self.buttons(q, options), short = Self.isShort(q)
      let words = short ? ([q] + options.prefix(5).map { "\($0.id). \(Transcript.oneLine($0.label, 80))" }).joined(separator: "\n") : Transcript.oneLine(q, 160)
      post(ask.id, chat, first + Say.by(ask) + words, category: n.map { "menu\($0)" } ?? "open", ask: ask.id, again: again)
    case .approval(_, _, _, let whole):
      // "Allow" only under a request that stands there in full; a longer one is read in the chat first
      post(ask.id, chat, first + Say.ask(ask), category: whole ? "approval" : "open", ask: ask.id, again: again)
    }
  }
  /// a notification shows a question of this length whole
  private static func isShort(_ q: String) -> Bool { q.count <= 160 && q.split(separator: "\n").count <= 5 }
  /// How many buttons a question gets there. None when a part of it, or of a choice, would be cut, or when "Choice 2" would not be
  /// the second line: that one is read and answered in the chat.
  private static func buttons(_ q: String, _ options: [AskOption]) -> Int? {
    let own = options.filter { !$0.takesText }
    guard isShort(q), !options.contains(where: { $0.isOn != nil }), (1...4).contains(own.count), own.map(\.id) == Array(1...own.count), options.allSatisfy({ $0.label.count <= 80 }) else { return nil }
    return own.count
  }
  private func answer(_ chat: Chat, _ m: Message) {
    guard Prefs.shared.tellAnswers else { return }
    post("answer:\(chat.id)", chat, m.failure.map { Say.failure($0, who(chat)).title } ?? Transcript.oneLine(Transcript.plain(m.text), 140), category: "answer")
  }

  // Both with a closure and not as `async` functions: those tell iOS "done" from another thread, and iOS, which then takes its
  // picture of the app in the background, ends the app for that.
  public nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler show: @escaping (UNNotificationPresentationOptions) -> Void) { show(n.request.content.userInfo["seen"] == nil ? [.banner, .list, .sound] : [.list, .sound]) }
  public nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
    let was = r.notification.request, info = was.content.userInfo, said = (r as? UNTextInputNotificationResponse)?.userText, action = r.actionIdentifier
    let told = Told(id: was.identifier, title: was.content.title, body: was.content.body, chat: info["chat"] as? String ?? "", category: was.content.categoryIdentifier, ask: info["ask"] as? String ?? "")
    nonisolated(unsafe) let done = done
    Task { @MainActor in
      await did(action, told, said: said)
      done()
    }
  }
  /// iOS wakes the app for this, or starts it, and lets it sleep again as soon as this returns: so it returns when purrbot
  /// has the answer. Whoever pressed a button there does not see the chat: an answer that did nothing, or did not arrive, is
  /// told in the same place.
  private func did(_ action: String, _ told: Told, said: String?) async {
    for _ in 0..<50 where store == nil { try? await Task.sleep(for: .seconds(0.1)) }
    guard let store else { return }
    let answer: AskAnswer? = switch action {
    case "allow": .allow
    case "deny": .deny(reason: said?.isEmpty == false ? said : nil)
    default: action.hasPrefix("pick") ? Int(action.dropFirst(4)).map { .choose($0, text: nil) } : nil
    }
    if let answer {
      #if os(iOS)
      Boot.shared.wokenBehind()
      #endif
      // just started: what waits is not known yet
      for _ in 0..<120 where store.waiting(told.ask) == nil && !store.isListed { try? await Task.sleep(for: .seconds(0.1)) }
      let at = store.waiting(told.ask), chat = at?.chat.id ?? told.chat
      var isSeen: Bool { store.isFront && store.open == chat }
      if let at, let sent = store.answer(at.ask, in: chat, answer, sure: true) {
        if await sent.value {
          #if os(iOS)
          if !store.isFront { Boot.shared.staysAwhile() }
          #endif
        } else if isSeen {
          // the chat itself says why
        } else if let still = store.waiting(told.ask) {
          // no connection: the question stands again, and is told again
          need(still.chat, still.ask, again: true)
        } else { note(told, chat, store.conversation(chat).problem ?? PurrError.late.message) }
      } else if at == nil, !store.isListed {
        // the computer could not be asked at all: the same once more, with its buttons
        post(Told(id: told.id, title: told.title, body: told.body.hasPrefix(unsent) ? told.body : unsent + told.body, chat: told.chat, category: told.category, ask: told.ask))
      } else if !isSeen { note(told, chat, PurrError.late.message) }
      return
    }
    #if os(macOS)
    NSApp.activate()
    #endif
    open(store.waiting(told.ask)?.chat.id ?? told.chat)
  }
  private func note(_ t: Told, _ chat: ChatID, _ problem: String) { post(Told(id: "late:\(chat)", title: t.title, body: Say.problem(problem), chat: chat, category: "open")) }
}
