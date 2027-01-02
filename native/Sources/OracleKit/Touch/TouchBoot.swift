#if os(iOS)
import OracleCore
import SwiftUI
import UIKit
import UserNotifications

/// starts an app on an iPhone or iPad: with the purrbot it was connected to, or with nobody yet (the app then shows how to
/// connect). Arguments as on the Mac: `--demo`, `--scene NAME`, `--do STEPS`, `--lang`, `--look`, `--text`; and
/// `--server ADDRESS` for one run with another purrbot.
@MainActor @Observable public final class Boot {
  public private(set) static var shared: Boot!
  /// "maus", "grok", "open", "one"
  @ObservationIgnored public let app: String
  /// its oracles live on many computers: it talks to the Oracle One of a Mac (FarReach), not to one purrbot
  @ObservationIgnored public let places: Bool
  /// false: an app that only looks at the places (Oracle Desk). It tells nothing by itself and asks for no permission to
  @ObservationIgnored public let hasChats: Bool
  /// steps of a stage that only this look has (Scenes.swift). false: not one of them
  @ObservationIgnored public var ownStep: ((_ name: String, _ value: String) async -> Bool)?
  /// all those places; an empty one while there is nobody to talk to. nil in an app that has one purrbot
  @ObservationIgnored public private(set) var reach: (any Reaching)?
  /// drawing for a picture: no notifications, nothing saved
  @ObservationIgnored public let isStage: Bool
  /// the purrbot this device talks to
  public private(set) var server: Server?
  /// made-up chats, to try the app without a computer
  public private(set) var isDemo = false
  public private(set) var store: OracleStore
  /// the first window's
  public private(set) var nav: Nav
  /// another one for every connection: a window is made anew, so nothing of the old one stays on the screen
  public private(set) var round = 0
  /// false: nobody to talk to yet, show how to connect
  public var isOpen: Bool { server != nil || isDemo }
  /// a phone opens with the chat of last time instead of the list
  @ObservationIgnored public var startsInChat = false
  @ObservationIgnored var demo: DemoPurr?
  @ObservationIgnored private let arguments: [String]
  @ObservationIgnored private var isLaunched = false
  @ObservationIgnored private var left: Date?
  /// drawn for a picture, on made-up data: it does not mind being in front or behind
  private var isPicture: Bool { isStage && server == nil }
  @ObservationIgnored private var finishing = UIBackgroundTaskIdentifier.invalid

  /// call it first, in the App's init
  @discardableResult public static func begin(_ app: String, places: Bool = false, chats: Bool = true) -> Boot { shared = Boot(app, places, chats); return shared }

  func argument(_ name: String) -> String? { arguments.firstIndex(of: "--" + name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }

  private init(_ app: String, _ places: Bool, _ chats: Bool) {
    (self.app, self.places, hasChats) = (app, places, chats)
    Server.usualPort = places ? 4749 : 4748
    OracleStore.ownWords = { $0 ? L("หลายข้อ หรือตอบเอง", "Several, or my own words") : L("ตอบเอง", "My own words") }
    OracleStore.stoppedWords = { $0 ? L("คุณกดหยุดงานนี้", "You stopped this task.") : L("คุณหยุดคำตอบนี้", "You stopped this answer") }
    OracleStore.longWords = Say.long
    let args = CommandLine.arguments
    arguments = args
    func value(_ name: String) -> String? { args.firstIndex(of: "--" + name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
    isStage = value("scene") != nil || value("do") != nil
    if isStage || args.contains("--demo") || value("server") != nil { LastWords.listen() }
    // (a chat that is shared goes straight from device to device where it can. A check may want to see the other way)
    if ProcessInfo.processInfo.environment["OC_NEXT_NODIRECT"] == nil { ShareLines.straight = { ShareDirect() } }
    let p = Prefs.shared
    // before the made-up chats, which are written in the language of the app. What is asked for with an argument is not kept
    if isStage || (args.contains("--demo") && value("lang") != nil) {
      p.saves = false
      p.lang = Lang(rawValue: value("lang") ?? "") ?? .th
      p.textSize = ["small": .small, "large": .large][value("text") ?? ""] ?? .normal
    }
    let connects = value("scene") == "connect", made = args.contains("--demo") || (isStage && !connects)
    // a link given to one start of the app is as good as a scanned one (`devicectl device process launch`, with it in the environment)
    let handed = isStage ? nil : ProcessInfo.processInfo.environment["OC_NEXT_PAIR"].flatMap(Server.read)
    let shares = places && !isStage && !made && value("server") == nil
    // (another app of ours is paired already. Whoever went away from the Mac in this one is not brought back by that)
    let given = shares && handed == nil && Server.saved == nil && !UserDefaults.standard.bool(forKey: "left") ? Server.Shared.read() : nil
    let isNew = (handed ?? given) != nil && Server.saved == nil
    (handed ?? given)?.save()
    if shares, let s = handed ?? (Server.Shared.read() == nil ? Server.saved : nil) { Server.Shared.write(s) }
    let asked = value("server").flatMap(Server.read) ?? (made || isStage ? nil : handed ?? Server.saved)
    let first: (store: OracleStore, reach: (any Reaching)?)
    if let asked {
      server = asked
      first = Self.store(app, asked, places)
    } else if made {
      let (d, s, r) = Self.demo(app, value("scene"), places, crowd: !chats)
      demo = d
      first = (s, r)
      isDemo = true
    } else { first = Self.nobody(app, places) }
    (store, reach) = first
    nav = Nav(store: first.store, remembers: asked != nil && !isStage)
    if isNew, places, let new = handed ?? given { Task { if let h = try? await FarReach.hello(new.address, token: new.token) { Connector.start(like: h, nav) } } }
    if isOpen { store.start() }
  }
  private static func demo(_ app: String, _ scene: String?, _ places: Bool, crowd: Bool) -> (DemoPurr?, OracleStore, (any Reaching)?) {
    if places {
      let r = Reach(shell: DemoShell(english: Prefs.shared.lang == .en, crowd: crowd), file: nil, places: DemoShell.places, every: 1)
      return (nil, OracleStore(api: r, files: Files(app: app, folder: FileManager.default.temporaryDirectory.appending(path: "places-\(UUID().uuidString.prefix(8))")), demo: true, contacts: [], readsRows: true), r)
    }
    let d = DemoPurr(Stage.options(scene))
    let f = Files(app: app, folder: d.folder)
    d.seed(f)
    return (d, OracleStore(api: d, files: f, demo: true, contacts: d.contacts), nil)
  }
  /// marks, drafts and the waiting line of messages are kept for each computer apart
  private static func store(_ app: String, _ s: Server, _ places: Bool) -> (OracleStore, (any Reaching)?) {
    let folder = URL.applicationSupportDirectory.appending(path: "oc-next/\(s.folder)")
    if places { return far(app, s.address, s.token, folder) }
    return (OracleStore(api: HTTPPurr(base: s.address, token: s.token), files: Files(app: app, folder: folder)), nil)
  }
  private static func far(_ app: String, _ base: URL, _ token: String?, _ folder: URL) -> (OracleStore, (any Reaching)?) {
    let r = FarReach(base: base, token: token, folder: folder.appending(path: "faces"), plugins: app == "desk")
    return (OracleStore(api: r, files: Files(app: app, folder: folder), contacts: [], readsRows: true), r)
  }
  /// not started, so it asks nothing
  private static func nobody(_ app: String, _ places: Bool) -> (OracleStore, (any Reaching)?) {
    let folder = FileManager.default.temporaryDirectory.appending(path: "nobody")
    if places { return far(app, HTTPPurr.home, nil, folder) }
    return (OracleStore(api: HTTPPurr(), files: Files(app: app, folder: folder), contacts: []), nil)
  }

  // ── whom to talk to ──
  public func connect(_ s: Server) {
    if !isStage { s.save(); UserDefaults.standard.removeObject(forKey: "left"); if places { Server.Shared.write(s) } }
    refused = nil
    server = s
    isDemo = false
    demo = nil
    swap(Self.store(app, s, places), remembers: !isStage)
  }
  /// made-up chats that answer: everything can be tried, nothing leaves the device
  public func tryDemo() {
    let (d, s, r) = Self.demo(app, nil, places, crowd: !hasChats)
    server = nil
    isDemo = true
    demo = d
    swap((s, r), remembers: false)
  }
  /// purrbot no longer takes this device's key (`purrbot pair --new` on the computer): back to the first screen, which
  /// already has the address and says what to do. What was written and waits stays kept for that computer.
  public func pairAgain() {
    let old = server
    if let old, places, !isStage {
      // (another app of ours has been paired anew in the meantime: its key is good here, too)
      if let s = Server.Shared.read(), !s.isSame(old) { return connect(s) }
      Server.Shared.forget(old)
    }
    refused = old
    leave()
    if !isStage { UserDefaults.standard.removeObject(forKey: "left") }
  }
  /// In with the login that another app of ours has on this device. asked: somebody pressed for it, so it counts also after they went away from the Mac here
  private func takesShared(asked: Bool) {
    guard places, !isOpen, !isStage, asked || !UserDefaults.standard.bool(forKey: "left"), let s = Server.Shared.read(), refused.map({ !$0.isSame(s) }) ?? true else { return }
    connect(s)
    Task { if let h = try? await FarReach.hello(s.address, token: s.token) { Connector.start(like: h, nav) } }
  }
  /// the computer that wants to be paired again
  @ObservationIgnored private(set) var refused: Server?
  /// away from this computer (or the demo), back to the first screen
  public func leave() {
    if let server, !isStage { Server.forget(); UserDefaults.standard.set(true, forKey: "left"); if places { Server.Shared.forget(server) } }
    server = nil
    isDemo = false
    demo = nil
    swap(Self.nobody(app, places), remembers: false)
  }
  private func swap(_ new: (store: OracleStore, reach: (any Reaching)?), remembers: Bool) {
    let s = new.store
    store.end()
    s.isFront = store.isFront
    (reach, store) = (new.reach, s)
    nav = Nav(store: s, remembers: remembers)
    round += 1
    if !isStage { Notifier.shared.stop() }
    guard isOpen else { return }
    s.start()
    nav.start(inFront: startsInChat)
    // nobody who only looks around is asked for anything
    if !isStage, !isDemo, hasChats { Notifier.shared.start(s) { [weak self] in self?.lookedAt.go($0) } }
  }

  // ── the app's life ──
  func launched() {
    guard !isLaunched else { return }
    isLaunched = true
    if isStage {
      Prefs.shared.look = Look(rawValue: argument("look") ?? "") ?? .light
      Task { await Stage.run(self, Stage.steps(argument("scene")) + (argument("do") ?? "")) }
      return
    }
    Prefs.shared.apply()
    guard isOpen else { return }
    nav.start(inFront: startsInChat)
    if !isDemo, hasChats { Notifier.shared.start(store) { [weak self] in self?.lookedAt.go($0) } }
  }
  /// an app without chats shows whose it is in its own way (Oracle Desk)
  @ObservationIgnored public var ownChat: ((ChatID) -> Void)?
  /// and what it has on its way by itself: words with their pictures, a session that is being opened
  @ObservationIgnored public var ownHanded: (() -> Void)?
  @ObservationIgnored public var ownWork: () -> Bool = { false }
  /// An address of this app: `oracle-one://chat/<id>?from=oracle-desk` opens that chat (Oracle Desk asks for it). Any app and any web page can open one, so it does
  /// nothing else, and a chat that is not there is not opened
  func open(_ u: URL) {
    // (an invitation to somebody else's chat, also on a device that knows no Mac. Nothing happens by itself)
    if !hasChats, Visits.shared.opens(u.absoluteString) { return }
    // (something was shared out of another app: it lies in a folder of ours, and the address says nothing about it)
    if u.host() == "handed" { takesShared(asked: false); ownHanded?(); return }
    // (from an oracle's card in Oracle Desk. The address carries no key: that lies in the keychain which our apps have in common)
    if u.host() == "in" { takesShared(asked: true); return }
    guard isOpen, u.host() == "chat", let id = u.path(percentEncoded: true).dropFirst().removingPercentEncoding, !id.isEmpty else { return }
    if !hasChats { Visits.shared.stepsAside(); ownChat?(id); return }
    Task {
      for _ in 0..<150 where store.chat(id) == nil { try? await Task.sleep(for: .milliseconds(200)) }
      if store.chat(id) != nil { let n = lookedAt; n.go(id); n.cameFrom = Self.back(u) }
    }
  }
  /// what somebody tapped in a notification opens here: in the window in front, for the first one may be closed or lie behind
  private var lookedAt: Nav { if let n = FrontWindow.shared.nav, n.store === store { n } else { nav } }
  @ObservationIgnored private var opened = Date.now
  /// what comes up now was there before somebody opened the app
  var isJustOpened: Bool { opened.timeIntervalSinceNow > -8 }
  func cameToFront() {
    Visits.shared.comesBack()
    takesShared(asked: false)
    store.isFront = true
    opened = .now
    guard !isPicture, let since = left else { return }
    left = nil
    guard isOpen else { return }
    // After a sleep every line is dead without having said a word: new ones are quicker than finding out. Without one they are
    // alive, and an answer under way goes on letter by letter
    if store.isResting || hasSlept || max(since, ticked).timeIntervalSinceNow < -4 { store.comeBack() } else if case .offline = store.connection { store.comeBack() }
  }
  /// iOS stops the app some seconds after it was left, later when work goes on, and never says so. A clock that ticks every
  /// second finds out: a hole in it is a sleep
  @ObservationIgnored private var ticked = Date.now
  @ObservationIgnored private var hasSlept = false
  private func isAway() {
    left = .now
    ticked = .now
    hasSlept = false
    Task { while left != nil { try? await Task.sleep(for: .seconds(1)); if ticked.timeIntervalSinceNow < -4 { hasSlept = true }; ticked = .now } }
  }
  /// iOS woke the app for an answer from the lock screen, or started it without a window: nobody looks at it. After a sleep its lines
  /// are dead without having said a word, and the answer would wait on one of them: new ones first
  func wokenBehind() {
    guard UIApplication.shared.applicationState == .background else { return }
    store.isFront = false
    if left == nil { isAway() } else if store.isResting || hasSlept || ticked.timeIntervalSinceNow < -4 { (hasSlept, ticked) = (false, .now); store.comeBack() }
  }
  func wentAway() { if !isPicture { store.isFront = false } }
  /// in the background iOS gives about half a minute: an answer that ends in it is still told. After that purrbot goes on
  /// alone and the app reads what it missed when it is opened again.
  func isBehind() {
    letsVisitGo()
    guard !isPicture else { return }
    isAway()
    if isBusy { staysAwhile() } else { hangUp() }
  }
  /// A friend's chat: its lines end properly, in the second that this takes, or the other side would wait for one who does not hear
  private func letsVisitGo() {
    guard Visits.shared.now != nil else { return }
    var t = UIBackgroundTaskIdentifier.invalid
    func ends() { if t != .invalid { UIApplication.shared.endBackgroundTask(t); t = .invalid } }
    t = UIApplication.shared.beginBackgroundTask { MainActor.assumeIsolated { ends() } }
    Visits.shared.goesBehind()
    Task { try? await Task.sleep(for: .seconds(1.5)); ends() }
  }
  /// The app sleeps in a moment, and its line stays open without anybody at this end. A Mac would look around for it once a second, all night
  private func hangUp() { if places, left != nil, !isDemo { store.rest() } }
  /// An oracle works, or something of the person's own is still on its way out: a file, and the message that waits for it. An app without chats has nobody to
  /// tell that an answer has ended: it only lets go what the person sent (`ownWork`), and what was sent a moment ago
  private var isBusy: Bool { store.isSending || ownWork() || (hasChats ? !store.working.isEmpty : (left ?? .distantPast).timeIntervalSinceNow > -5) }
  /// also after somebody answered a request from its notification: the work goes on, and its end is told too
  func staysAwhile() {
    guard isOpen, finishing == .invalid else { return }
    finishing = UIApplication.shared.beginBackgroundTask { [weak self] in MainActor.assumeIsolated { self?.finished() } }
    Task { repeat { try? await Task.sleep(for: .seconds(1)) } while finishing != .invalid && isBusy; finished() }
  }
  private func finished() {
    guard finishing != .invalid else { return }
    hangUp()
    UIApplication.shared.endBackgroundTask(finishing)
    finishing = .invalid
  }

  /// each window has its own open chat; the first one is the app's
  @ObservationIgnored private var taken = -1
  fileprivate func seat() -> Nav {
    if taken != round { taken = round; return nav }
    let n = Nav(store: store)
    n.start(inFront: startsInChat)
    return n
  }
}

/// `@UIApplicationDelegateAdaptor(KitDelegate.self) var delegate` in every app
public final class KitDelegate: NSObject, UIApplicationDelegate {
  public func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    let c = NotificationCenter.default
    func on(_ n: Notification.Name, _ then: @escaping @MainActor (Boot) -> Void) { c.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { then(Boot.shared) } } }
    on(UIApplication.didBecomeActiveNotification) { $0.cameToFront(); Diary.shared.tell() }
    on(UIApplication.willResignActiveNotification) { $0.wentAway() }
    on(UIApplication.didEnterBackgroundNotification) { $0.isBehind() }
    // the menu bar of an iPad comes with a "Find" for views we do not have: it does nothing here, and it keeps ⌘F and ⌘G
    let menu = UIMainMenuSystem.Configuration()
    menu.findingPreference = .removed
    UIMainMenuSystem.shared.setBuildConfiguration(menu)
    // iOS may start the app without a window, only to hand it what somebody answered to a notification
    UNUserNotificationCenter.current().delegate = Notifier.shared
    if !Boot.shared.isStage {
      Boot.shared.launched()
      let d = Diary.shared
      d.open(); d.sends = { r in guard let far = Boot.shared.reach as? FarReach else { return false }; return await far.diary(r) }; d.listens(); d.tell()
    }
    return true
  }
}

/// the root of a window: how to connect while there is nobody to talk to, else the look with this window's own `Nav`
public struct Doorway<Content: View>: View {
  let style: ConnectStyle, content: (Nav) -> Content
  /// asked once, when the window first draws
  @MainActor private final class Seat { var round = -1, nav: Nav?; func nav(_ boot: Boot) -> Nav { if round != boot.round || nav == nil { round = boot.round; nav = boot.seat() }; return nav! } }
  @State private var seat = Seat()
  public init(_ style: ConnectStyle, @ViewBuilder content: @escaping (Nav) -> Content) { self.style = style; self.content = content }
  public var body: some View {
    let boot = Boot.shared!
    Group {
      if boot.isOpen { let nav = seat.nav(boot); content(nav).followsWindow(nav).id(boot.round) } else { ConnectView(style) }
    }
    .onAppear { boot.launched(); Prefs.shared.apply() }.onOpenURL { boot.open($0) }
  }
}

extension View {
  /// on a window's root: the chat of the window one touches is the one the menus act on, and the one that is read
  public func followsWindow(_ nav: Nav) -> some View {
    background(KeyWatcher { FrontWindow.shared.nav = nav; if let c = nav.inView { nav.shows(c); nav.store.front(c) } else { nav.store.open = nil } }.frame(width: 0, height: 0).accessibilityHidden(true)).background(Follower(nav: nav))
  }
}

/// A chat in a window of its own (iPad), with its own state: the whole app with its list closed. iPadOS opens an app again in the
/// window that was last on the screen, and whoever finds only this one needs a way to the other chats
public struct OwnWindow<Content: View>: View {
  @Binding var id: ChatID?
  let content: (Nav) -> Content
  public init(_ id: Binding<ChatID?>, @ViewBuilder content: @escaping (Nav) -> Content) { _id = id; self.content = content }
  public var body: some View {
    let boot = Boot.shared!
    // another computer, or none any more: the window begins anew, and nothing of the old one stays on it
    if boot.isOpen { Inside(id: $id, content: content).id(boot.round) }
    else { ContentUnavailableView(L("ยังไม่ได้เชื่อมต่อ", "Not connected"), systemImage: "wifi.slash", description: Text(L("เชื่อมต่อกับคอมของคุณที่หน้าต่างหลักก่อน", "Connect to your computer in the main window first."))) }
  }
  private struct Inside: View {
    @Binding var id: ChatID?
    let content: (Nav) -> Content
    @State private var nav = { let n = Nav(store: Boot.shared.store); n.listHidden = true; return n }()
    var body: some View {
      content(nav).followsWindow(nav)
        .onAppear { Prefs.shared.apply(); if let id { nav.go(id) } }.onOpenURL { Boot.shared.open($0) }
        // The window is the chat's it shows now: iPadOS brings it back with that one, and the first can have a window again
        .onChange(of: nav.chat) { if let c = nav.chat { id = c } }
    }
  }
}

private struct KeyWatcher: UIViewRepresentable {
  let then: () -> Void
  final class Watcher: UIView {
    var then: () -> Void = {}
    override init(frame: CGRect) {
      super.init(frame: frame)
      // Every window of an iPad keeps a key window of its own. One that iPadOS itself brings to the front (for a notification, or
      // because the window over it was put away) says so only by how it is drawn, and ⌘↩ would answer for the one that is gone
      registerForTraitChanges([UITraitActiveAppearance.self]) { (v: Watcher, _) in
        if v.traitCollection.activeAppearance == .active, v.window?.windowScene?.activationState == .foregroundActive { v.then() }
      }
    }
    required init?(coder: NSCoder) { nil }
    override func didMoveToWindow() {
      super.didMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      if let w = window { NotificationCenter.default.addObserver(self, selector: #selector(front), name: UIWindow.didBecomeKeyNotification, object: w); if w.isKeyWindow { then() } }
    }
    @objc func front() { then() }
  }
  func makeUIView(context: Context) -> Watcher { let v = Watcher(); v.isUserInteractionEnabled = false; v.then = then; return v }
  func updateUIView(_ v: Watcher, context: Context) { v.then = then }
}
#endif
