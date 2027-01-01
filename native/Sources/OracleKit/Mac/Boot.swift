#if os(macOS)
import AppKit
import OracleCore
import SwiftUI

/// starts an app: the real purrbot, or a demo with `--demo`, or a scene for a screenshot (Stage.swift)
@MainActor public final class Boot {
  public private(set) static var shared: Boot!
  /// "maus", "grok", "open"
  public let app: String
  public let store: OracleStore
  /// the main window
  public let nav: Nav
  /// drawing for a picture: no notifications, nothing saved, no focus taken
  public let isStage: Bool
  let demo: DemoPurr?
  /// the app whose oracles live in many places has this in the place of one purrbot
  public let reach: Reach?
  /// in a check with `--far ADDRESS` this app is a device, and this is its way to the Mac behind that door
  public private(set) var far: FarReach?
  /// and through this one an iPad or an iPhone comes in. In a run for a picture or a check only with `--door PORT` (its key then is "stage")
  public let door: Door?
  /// what notes wish for, the open issues, and a word to the reader: Oracle One's work alone. In a check only with `--clerk FILE`, a stand-in for gh
  public let clerk: Clerk?
  /// pieces of work with a worktree of their own: Oracle One's, too, and in a check beside the clerk
  public private(set) var splitter: Splitter?
  /// what waits in a box and may go by itself
  public private(set) var post: BoxPost?
  /// gh for a card command (Oracle Desk). nil: these computers are made up, and nothing goes to GitHub
  public var gh: Clerk.Run? { if let i = arguments.firstIndex(of: "--clerk"), i + 1 < arguments.count, store.isDemo || isStage && clerk != nil { Clerk.gh(arguments[i + 1]) } else if isStage || store.isDemo { nil } else { Clerk.gh() } }
  /// false: an app that only looks at the places (Oracle Desk). Its store never starts, nobody comes in through it, and it tells nothing by itself
  public let hasChats: Bool
  /// steps of a stage that only this look has (Scenes.swift). false: not one of them
  public var ownStep: ((_ name: String, _ value: String) async -> Bool)?
  private let arguments: [String]

  /// call it first, in the App's init
  @discardableResult public static func begin(_ app: String, places: Bool = false, chats: Bool = true) -> Boot {
    // our own arguments are not files to open (AppKit would then start without a window)
    UserDefaults.standard.register(defaults: ["NSTreatUnknownArgumentsAsOpen": "NO", "ApplePersistenceIgnoreState": CommandLine.arguments.contains("--do") || CommandLine.arguments.contains("--scene")])
    shared = Boot(app, places, chats)
    return shared
  }

  /// a word for a made-up run alone: `--plugins DIR` has the plugins of this folder there from the start
  public func madeUp(_ name: String) -> String? { store.isDemo ? argument(name) : nil }
  func argument(_ name: String) -> String? { arguments.firstIndex(of: "--" + name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }

  private init(_ app: String, _ places: Bool, _ chats: Bool) {
    self.app = app
    hasChats = chats
    // (a chat that is shared goes straight from device to device where it can. A check may want to see the other way)
    if ProcessInfo.processInfo.environment["OC_NEXT_NODIRECT"] == nil { ShareLines.straight = { ShareDirect() } }
    OracleStore.ownWords = { $0 ? L("หลายข้อ หรือตอบเอง", "Several, or my own words") : L("ตอบเอง", "My own words") }
    OracleStore.stoppedWords = { $0 ? L("คุณกดหยุดงานนี้", "You stopped this task.") : L("คุณหยุดคำตอบนี้", "You stopped this answer") }
    OracleStore.longWords = Say.long
    let args = CommandLine.arguments
    arguments = args
    let scene = args.firstIndex(of: "--scene").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }, isMadeUp = StartWords.isMadeUp(args)
    isStage = StartWords.isStage(args)
    if isMadeUp { Self.staysOut() }
    if isStage || args.contains("--demo") { LastWords.listen() }
    let p = Prefs.shared
    // before the made-up chats, which are written in the language of the app. What is asked for with an argument is not kept
    if isStage || (args.contains("--demo") && args.contains("--lang")) {
      p.saves = false
      p.lang = args.firstIndex(of: "--lang").flatMap { $0 + 1 < args.count ? Lang(rawValue: args[$0 + 1]) : nil } ?? .th
    }
    func given(_ name: String) -> String? { isMadeUp ? args.firstIndex(of: name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } : nil }
    let data = ProcessInfo.processInfo.environment["OC_NEXT_DATA"].map { URL(fileURLWithPath: $0) }
    if places, let data, let u = given("--far").flatMap(URL.init(string:)) {
      // a check (scripts/far.sh, scripts/plugins/door.sh): this app as a device that comes in through another one's door, without a simulator. `--note WORDS` writes something down there
      (demo, door, clerk) = (nil, nil, nil)
      // (the views want one; nobody starts it)
      reach = Reach(shell: DemoShell(english: true), file: nil, places: Places())
      let f = Files(app: app, folder: data)
      far = FarReach(base: u, token: "stage", folder: data.appending(path: "faces"), plugins: app == "desk")
      store = OracleStore(api: far!, files: f, contacts: [], readsRows: true)
      if let words = given("--note") { f.note([Note(words)]) }
    } else if places {
      demo = nil
      let made = FileManager.default.temporaryDirectory.appending(path: "oc-next-places-\(ProcessInfo.processInfo.processIdentifier)")
      // (numbers of processes come again: what an earlier run with this one left behind is no beginning for a new one)
      if isMadeUp { try? FileManager.default.removeItem(at: made) }
      let folder = !isMadeUp ? nil : (given("--clerk") ?? given("--plugins")) != nil && data != nil ? data : made
      let f = folder.map { Files(app: app, folder: $0) } ?? Files(app: app)
      let people = isMadeUp ? DemoShell(english: p.lang == .en, crowd: !chats) : nil
      if let people, !chats { f.seed(people) }
      // (scripts/looks.sh: made-up computers whose looks are counted, each a line in this file; only there do two made-up apps hear of each other)
      let counted = given("--looks")
      if let counted { DemoShell.countsLooks(counted) }
      let part: Overheard.Part? = app == "one" ? .tells : app == "desk" ? .hears : nil
      func looks(_ beside: URL?) -> Overheard? { part.flatMap { p in beside.map { Overheard(p, beside: $0) } } }
      let r = isMadeUp ? Reach(shell: people!, file: data?.appending(path: "places.json"), notes: f.folder, places: DemoShell.places, every: counted == nil ? 1 : 4, looks: counted == nil ? nil : looks(data))
        : Reach(shell: RealShell(), file: f.folder.appending(path: "places.json"), panesOnly: !chats, looks: looks(f.folder))
      reach = r
      let s = OracleStore(api: r, files: f, demo: isMadeUp, contacts: [], readsRows: true)
      store = s
      // (only on made-up computers: its key is a word everybody can read here)
      let asked = given("--door").flatMap { UInt16($0) }
      if asked != nil { try? Data(#"{"key":"stage","isOn":true}"#.utf8).write(to: f.folder.appending(path: "door.json")) }
      // scripts/battery.sh: the real scripts in a home of its own, whose folder has a key of its own
      let own = isStage && !isMadeUp && data != nil ? args.firstIndex(of: "--door").flatMap { $0 + 1 < args.count ? UInt16(args[$0 + 1]) : nil } : nil
      door = (asked ?? own).map { Door(store: s, reach: r, port: $0, outside: $0) } ?? (isMadeUp || isStage || !chats ? nil : Door(store: s, reach: r))
      // (scripts/ignored.sh: the real scripts in a home of its own, with a stand-in for gh)
      let stand = isStage && !isMadeUp && data.map { !RealFolder.holds($0.path) } == true ? args.firstIndex(of: "--clerk").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } : nil
      clerk = (given("--clerk") ?? stand).map { Clerk(files: f, reach: r, run: Clerk.gh($0), pace: .check) { L($0, $1) } } ?? (isMadeUp || isStage || !chats ? nil : Clerk(files: f, reach: r, run: Clerk.gh()) { L($0, $1) })
    } else if isMadeUp {
      (reach, door, clerk) = (nil, nil, nil)
      let d = DemoPurr(Stage.options(scene))
      let f = Files(app: app, folder: d.folder)
      d.seed(f)
      demo = d
      store = OracleStore(api: d, files: f, demo: true, contacts: d.contacts)
      // our own oracles' pictures, when this Mac has them (read only)
      let pictures = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/oracle-chat/avatars")
      for c in d.contacts {
        let p = pictures.appending(path: "\(c.id).png")
        if FileManager.default.fileExists(atPath: p.path) { store.setFace(Face(emoji: c.emoji ?? "", color: c.color ?? "", image: p), for: c.id) }
      }
    } else {
      (reach, door, clerk) = (nil, nil, nil)
      demo = nil
      store = OracleStore(api: HTTPPurr(), files: Files(app: app))
    }
    nav = Nav(store: store, remembers: !isMadeUp && !isStage)
    if isStage { p.textSize = ["small": .small, "large": .large][argument("text") ?? ""] ?? .normal }
    door?.hello = { [nav, reach] in
      DoorHello(app: "one", machine: reach?.board.accounts.first { $0.account.isHere }?.host ?? "", version: Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, lang: p.lang.rawValue, tree: nav.asTree, jobs: nav.showsJobs)
    }
    door?.sharing = { [weak self] in self?.sharing }
    reach?.gh = gh
    if clerk != nil, let r = reach, let run = gh { splitter = Splitter(files: store.files, reach: r, run: run, pace: store.isDemo || isStage ? .check : .usual) { L($0, $1) } }
    // (in a check beside the clerk, too)
    if chats || clerk != nil && store.isDemo, let r = reach { post = BoxPost(files: store.files, reach: r, look: store.isDemo ? 0.3 : 3, calm: store.isDemo ? 1 : 8) { L($0, $1) } }
    if chats { store.start() }
    clerk?.start()
    splitter?.start()
    post?.start()
  }

  /// A made-up run has a folder and a socket of its own, or it does not begin: it would write over what the person has, and press buttons that count
  private static func staysOut() {
    let env = ProcessInfo.processInfo.environment
    guard let k = ["OC_NEXT_DATA", "OC_NEXT_ONE_SOCK", "OC_NEXT_DESK_SOCK", "TMPDIR"].first(where: { env[$0].map(RealFolder.holds) == true }) else { return }
    FileHandle.standardError.write(Data("STAGE \(k) leads into the folder of the real apps. A run with --do, --scene or --demo needs one of its own\n".utf8))
    exit(4)
  }

  fileprivate func launched() {
    let p = Prefs.shared
    // a held ⌘↩ or ⇧⌘D answers one card, never the ones that come after it
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in e.isARepeat && e.modifierFlags.contains(.command) && [36, 76, 2].contains(e.keyCode) ? nil : e }
    if isStage { NSApp.setActivationPolicy(.accessory); p.look = Look(rawValue: argument("look") ?? "") ?? .light; Task { await Stage.run(self, Stage.steps(argument("scene")) + (argument("do") ?? "")) }; return }
    NSApp.setActivationPolicy(.regular)
    p.apply()
    // (a friend's chat: a line that a sleep has cut says nothing. So it is let go before, and there again at once after)
    if !hasChats { for (n, wakes) in [(NSWorkspace.willSleepNotification, false), (NSWorkspace.didWakeNotification, true)] { NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { wakes ? Visits.shared.comesBack() : Visits.shared.goesBehind() } } } }
    guard hasChats else { return }
    nav.start()
    Notifier.shared.start(store) { [nav] in nav.go($0); Self.showMain() }
  }
  /// an app without chats shows whose it is in its own way (Oracle Desk)
  @ObservationIgnored public var ownChat: ((ChatID) -> Void)?
  /// the chats that this Mac has open to friends. It costs nothing until one is
  @ObservationIgnored public private(set) lazy var sharing: ShareKeeper? = reach.map { ShareKeeper($0) }
  /// An address of this app: `oracle-one://chat/<id>?from=oracle-desk` brings that chat to the front (Oracle Desk asks for it). Any program and any web page can
  /// open one, so it does nothing else, and a chat that is not there is not opened. Without a chat it only comes to the front
  func open(_ u: URL) {
    if !isStage { Self.showMain() }
    // (an invitation to somebody else's chat: Oracle Desk shows it. Nothing happens by itself)
    if !hasChats, Visits.shared.opens(u.absoluteString) { return }
    guard u.host() == "chat", let id = u.path(percentEncoded: true).dropFirst().removingPercentEncoding, !id.isEmpty else { return }
    if !hasChats { Visits.shared.stepsAside(); ownChat?(id); return }
    Task {
      for _ in 0..<150 where store.chat(id) == nil { try? await Task.sleep(for: .milliseconds(200)) }
      if store.chat(id) != nil { nav.go(id); nav.cameFrom = Self.back(u) }
    }
  }
  /// bring the main window back (closed, or behind)
  public static func showMain() {
    NSApp.activate()
    if let w = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) { w.makeKeyAndOrderFront(nil) }
  }
}

/// `@NSApplicationDelegateAdaptor(KitDelegate.self) var delegate` in every app
public final class KitDelegate: NSObject, NSApplicationDelegate {
  public func applicationWillFinishLaunching(_ n: Notification) { NSWindow.allowsAutomaticWindowTabbing = false }
  public func applicationDidFinishLaunching(_ n: Notification) { MainActor.assumeIsolated { Boot.shared.launched() } }
  public func application(_ a: NSApplication, open urls: [URL]) { MainActor.assumeIsolated { urls.forEach(Boot.shared.open) } }
  public func applicationDidBecomeActive(_ n: Notification) { MainActor.assumeIsolated { Boot.shared.store.isFront = true; if !Boot.shared.isStage, Boot.shared.hasChats { Notifier.shared.cameToFront() } } }
  public func applicationDidResignActive(_ n: Notification) { MainActor.assumeIsolated { if !Boot.shared.isStage { Boot.shared.store.isFront = false } } }
  /// Nobody comes back into a friend's chat after this app was closed, for nothing of it is kept: so it says goodbye, and that takes a moment
  public func applicationShouldTerminate(_ a: NSApplication) -> NSApplication.TerminateReply {
    MainActor.assumeIsolated {
      guard Visits.shared.isInside else { return .terminateNow }
      Visits.shared.leaves(); Task { try? await Task.sleep(for: .milliseconds(300)); a.reply(toApplicationShouldTerminate: true) }
      return .terminateLater
    }
  }
  /// the menu bar item keeps working when the window is closed; an app without one is over then
  public func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { MainActor.assumeIsolated { !Boot.shared.hasChats && !Boot.shared.isStage } }
  public func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { true }
}
#endif
