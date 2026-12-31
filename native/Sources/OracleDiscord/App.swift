import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// with `tell` it is the command an oracle answers with, with `rules` and `vault` a check of these; none of them shows a window
@main enum Start { @MainActor static func main() {
  let a = Array(CommandLine.arguments.dropFirst())
  if a.first == "tell" { exit(Tell.run(Array(a.dropFirst()))) }
  if a.first == "rules" { exit(RulesCheck.run()) }
  if a.first == "vault" { exit(VaultCheck.run()) }
  OracleDiscordApp.main()
} }

struct OracleDiscordApp: App {
  @NSApplicationDelegateAdaptor(Delegate.self) private var delegate
  private let office: PostOffice, pages = Pages(), control: Control?
  private var ends: DispatchSourceSignal?
  init() {
    let boot = Boot.begin("discord", places: true, chats: false), pages = pages
    guard !boot.store.isDemo else {
      let m = MadeUp()
      (office, control) = (m, nil)
      boot.ownStep = { n, v in pages.step(n, v) }
      return
    }
    let e = ProcessInfo.processInfo.environment, folder = boot.store.files.folder.appending(path: "discord")
    // What stands in the surroundings counts in a check alone, and there the tokens are made up. Else whoever starts this app could name a gateway of their own, and it would be given the real ones
    let isCheck = boot.isStage, vault: Vault = isCheck ? Pocket(e["OC_NEXT_DISCORD_TOKENS"] ?? "") : Keychain()
    let script = (isCheck ? e["OC_NEXT_GATEWAY"].map { URL(fileURLWithPath: $0) } : nil) ?? Bundle.main.url(forResource: "main", withExtension: "ts", subdirectory: "gateway")
    let api = isCheck ? e["OC_NEXT_DISCORD_API"].flatMap { URL(string: $0)?.host() == "127.0.0.1" ? $0 : nil } : nil
    if isCheck, let b = e["OC_NEXT_BUN"] { Gateway.places.insert(b, at: 0) }
    if isCheck { Gateway.grace = 20 }
    let o: Office, reach = Way.reach(in: folder, notes: boot.store.files.folder)
    do { o = try Office(folder: folder, reach: reach, vault: vault, script: script, api: api, pace: boot.isStage ? .check : .usual, pictures: boot.store.files.folder.appending(path: "avatars")) } catch { fatalError("the buffer cannot be opened: \(error)") }
    (office, control) = (o, Tell.listen(folder.appending(path: "answer.sock").path, o))
    // another copy of the app has it: two would give everything twice
    guard control != nil else { print("Oracle Discord is open already"); exit(1) }
    boot.ownStep = { n, v in if await o.step(n, v) { return true }; return pages.step(n, v) }
    NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { o.stop() } }
    // asked to end by a signal it ends as it does from the menu, and takes its bots offline
    signal(SIGTERM, SIG_IGN)
    let s = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    s.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }; s.resume()
    ends = s
    // (nobody sees the window: what it shows need not be looked up)
    NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { let isSeen = NSApp.windows.contains { $0.occlusionState.contains(.visible) }; if o.isSeen != isSeen { o.isSeen = isSeen } } }
    o.start()
  }
  var body: some Scene {
    Window("Oracle Discord", id: "main") { Root(office: office, pages: pages).frame(minWidth: 560, minHeight: 480).trafficLights(x: 20, y: 26) }
      .windowStyle(.hiddenTitleBar).defaultSize(width: 860, height: 820)
      .commands {
        CommandGroup(replacing: .newItem) { MenuLine(words: L("ลงทะเบียนบอต…", "Register a bot…"), key: "n") { pages.register() } }
        CommandGroup(before: .toolbar) {
          MenuLine(words: L("ระหว่างทาง", "On the way"), key: "1") { pages.page = .way }
          MenuLine(words: L("บอต", "Bots"), key: "2") { pages.page = .bots }
          MenuLine(words: L("กติกา", "Rules"), key: "3") { pages.page = .rules }
          Divider()
        }
      }
  }
}

/// As in the other apps, but for one thing: it goes on when its window is closed. All bots would be offline with it, and nobody who closes a window means that
final class Delegate: NSObject, NSApplicationDelegate {
  private let kit = KitDelegate()
  func applicationWillFinishLaunching(_ n: Notification) { kit.applicationWillFinishLaunching(n) }
  func applicationDidFinishLaunching(_ n: Notification) { kit.applicationDidFinishLaunching(n) }
  func application(_ a: NSApplication, open urls: [URL]) { kit.application(a, open: urls) }
  func applicationDidBecomeActive(_ n: Notification) { kit.applicationDidBecomeActive(n) }
  func applicationDidResignActive(_ n: Notification) { kit.applicationDidResignActive(n) }
  func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { false }
  func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { kit.applicationShouldHandleReopen(a, hasVisibleWindows: hasVisibleWindows) }
}

extension Office {
  /// steps of a check: register=fern,FOLDER,TOKEN,PERSON (without a name the app gives it one)  holds=fern  frees=fern  now=fern  wakes=fern  hours=fern,0.001  again=fern,ID  takesOut=fern,ID  token=fern,TOKEN  retries  nap=fern  told
  func step(_ n: String, _ v: String) async -> Bool {
    let p = v.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
    switch n {
    case "register" where p.count == 4:
      let r = await act(.register(Bot(id: p[0], title: p[0].isEmpty ? "Another" : p[0].capitalized, folder: p[1]), token: p[2], people: [p[3]])) ?? "ok"
      print("REGISTER \(p[0].isEmpty ? bots.first { $0.bot.folder == p[1] }?.id ?? "-" : p[0]) \(r)")
    case "holds": _ = await act(.hold(v, true))
    case "frees": _ = await act(.hold(v, false))
    case "now": _ = await act(.now(v))
    case "wakes": var r = rule(v); r.wakes = true; _ = await act(.rule(v, r))
    case "again" where p.count == 2: _ = await act(.again(p[0], p[1]))
    case "takesOut" where p.count == 2: _ = await act(.takeOut(p[0], p[1]))
    case "hours" where p.count == 2: var r = rule(p[0]); r.hours = Double(p[1]) ?? 24; _ = await act(.rule(p[0], r))
    case "token" where p.count == 2: print("TOKEN \(await act(.token(p[0], p[1])) ?? "ok")")
    case "retries": _ = await act(.retry)
    case "told": for l in told() { print(l) }; print("TOLD")
    case "nap": print("NAP \(await nap(v))")
    default: return false
    }
    return true
  }
  /// (for a check: this app itself lets nobody sleep)
  private func nap(_ bot: String) async -> String {
    guard let b = bots.first(where: { $0.id == bot }).flatMap({ way.body($0.bot) }) else { return "not there" }
    do { try await way.reach.sleep(b.id, anyway: true); return "ok" } catch { return (error as? PurrError)?.message ?? "\(error)" }
  }
}
