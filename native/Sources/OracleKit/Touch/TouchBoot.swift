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
  /// "maus", "grok", "open"
  @ObservationIgnored public let app: String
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
  @discardableResult public static func begin(_ app: String) -> Boot { shared = Boot(app); return shared }

  func argument(_ name: String) -> String? { arguments.firstIndex(of: "--" + name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }

  private init(_ app: String) {
    self.app = app
    let args = CommandLine.arguments
    arguments = args
    func value(_ name: String) -> String? { args.firstIndex(of: "--" + name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
    isStage = value("scene") != nil || value("do") != nil
    if isStage || args.contains("--demo") || value("server") != nil { LastWords.listen() }
    let p = Prefs.shared
    if isStage {
      p.saves = false
      p.lang = Lang(rawValue: value("lang") ?? "") ?? .th
      p.textSize = ["small": .small, "large": .large][value("text") ?? ""] ?? .normal
    }
    let connects = value("scene") == "connect", made = args.contains("--demo") || (isStage && !connects)
    let asked = value("server").flatMap(Server.read) ?? (made || isStage ? nil : Server.saved)
    let first: OracleStore
    if let asked {
      server = asked
      first = Self.store(app, asked)
    } else if made {
      let (d, s) = Self.demo(app, value("scene"))
      demo = d
      first = s
      isDemo = true
    } else { first = Self.nobody(app) }
    store = first
    nav = Nav(store: first, remembers: asked != nil && !isStage)
    if isOpen { store.start() }
  }
  private static func demo(_ app: String, _ scene: String?) -> (DemoPurr, OracleStore) {
    let d = DemoPurr(Stage.options(scene))
    let f = Files(app: app, folder: d.folder)
    d.seed(f)
    return (d, OracleStore(api: d, files: f, demo: true, contacts: d.contacts))
  }
  /// marks, drafts and the waiting line of messages are kept for each computer apart
  private static func store(_ app: String, _ s: Server) -> OracleStore {
    OracleStore(api: HTTPPurr(base: s.address, token: s.token), files: Files(app: app, folder: URL.applicationSupportDirectory.appending(path: "oc-next/\(s.folder)")))
  }
  /// not started, so it asks nothing
  private static func nobody(_ app: String) -> OracleStore { OracleStore(api: HTTPPurr(), files: Files(app: app, folder: FileManager.default.temporaryDirectory.appending(path: "nobody")), contacts: []) }

  // ── whom to talk to ──
  public func connect(_ s: Server) {
    if !isStage { s.save() }
    refused = nil
    server = s
    isDemo = false
    demo = nil
    swap(Self.store(app, s), remembers: !isStage)
  }
  /// made-up chats that answer: everything can be tried, nothing leaves the device
  public func tryDemo() {
    let (d, s) = Self.demo(app, nil)
    server = nil
    isDemo = true
    demo = d
    swap(s, remembers: false)
  }
  /// purrbot no longer takes this device's key (`purrbot pair --new` on the computer): back to the first screen, which
  /// already has the address and says what to do. What was written and waits stays kept for that computer.
  public func pairAgain() { refused = server; leave() }
  /// the computer that wants to be paired again
  @ObservationIgnored private(set) var refused: Server?
  /// away from this computer (or the demo), back to the first screen
  public func leave() {
    if server != nil, !isStage { Server.forget() }
    server = nil
    isDemo = false
    demo = nil
    swap(Self.nobody(app), remembers: false)
  }
  private func swap(_ s: OracleStore, remembers: Bool) {
    store.stop()
    store = s
    nav = Nav(store: s, remembers: remembers)
    round += 1
    guard isOpen else { return }
    s.start()
    nav.start(inFront: startsInChat)
    // nobody who only looks around is asked for anything
    if !isStage, !isDemo { Notifier.shared.start(s) { [nav] in nav.go($0) } }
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
    if !isDemo { Notifier.shared.start(store) { [weak self] in self?.nav.go($0) } }
  }
  func cameToFront() {
    store.isFront = true
    guard !isPicture, isOpen, let since = left else { return }
    left = nil
    // iOS lets a line sleep and then die without a word: after a moment away a new one is quicker than finding out
    if since.timeIntervalSinceNow < -5 || !store.connection.isOnline { store.comeBack() }
  }
  func wentAway() { if !isPicture { store.isFront = false } }
  /// in the background iOS gives about half a minute: an answer that ends in it is still told. After that purrbot goes on
  /// alone and the app reads what it missed when it is opened again.
  func isBehind() {
    guard !isPicture else { return }
    left = .now
    guard isOpen, !store.working.isEmpty, finishing == .invalid else { return }
    finishing = UIApplication.shared.beginBackgroundTask { [weak self] in MainActor.assumeIsolated { self?.finished() } }
    Task { while finishing != .invalid, !store.working.isEmpty { try? await Task.sleep(for: .seconds(1)) }; finished() }
  }
  private func finished() { if finishing != .invalid { UIApplication.shared.endBackgroundTask(finishing); finishing = .invalid } }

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
    on(UIApplication.didBecomeActiveNotification) { $0.cameToFront() }
    on(UIApplication.willResignActiveNotification) { $0.wentAway() }
    on(UIApplication.didEnterBackgroundNotification) { $0.isBehind() }
    // iOS may start the app without a window, only to hand it what somebody answered to a notification
    UNUserNotificationCenter.current().delegate = Notifier.shared
    if !Boot.shared.isStage { Boot.shared.launched() }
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
    .onAppear { boot.launched(); Prefs.shared.apply() }
  }
}

extension View {
  /// on a window's root: the chat of the window one touches is the one the menus act on
  public func followsWindow(_ nav: Nav) -> some View { background(KeyWatcher { FrontWindow.shared.nav = nav }.frame(width: 0, height: 0).accessibilityHidden(true)) }
}

/// a chat in a window of its own (iPad), with its own state
public struct OwnWindow<Content: View>: View {
  let id: ChatID?, content: (Nav) -> Content
  @State private var nav = Nav(store: Boot.shared.store)
  public init(_ id: ChatID?, @ViewBuilder content: @escaping (Nav) -> Content) { self.id = id; self.content = content }
  public var body: some View {
    content(nav).followsWindow(nav).onAppear { Prefs.shared.apply(); if let id { nav.go(id) } }
  }
}

private struct KeyWatcher: UIViewRepresentable {
  let then: () -> Void
  final class Watcher: UIView {
    var then: () -> Void = {}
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
