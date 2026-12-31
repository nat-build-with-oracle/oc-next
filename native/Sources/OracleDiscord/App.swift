import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// with `tell` it is the command an oracle answers with, with `rules` the check of the rules; both show no window
@main enum Start { @MainActor static func main() {
  let a = Array(CommandLine.arguments.dropFirst())
  if a.first == "tell" { exit(Tell.run(Array(a.dropFirst()))) }
  if a.first == "rules" { exit(RulesCheck.run()) }
  OracleDiscordApp.main()
} }

struct OracleDiscordApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  private let office: PostOffice, pages = Pages(), control: Control?
  init() {
    let boot = Boot.begin("discord", places: true, chats: false), pages = pages
    guard let reach = boot.reach, !boot.store.isDemo else {
      let m = MadeUp()
      (office, control) = (m, nil)
      boot.ownStep = { n, v in pages.step(n, v) }
      return
    }
    let e = ProcessInfo.processInfo.environment, folder = boot.store.files.folder.appending(path: "discord")
    let script = e["OC_NEXT_GATEWAY"].map { URL(fileURLWithPath: $0) } ?? Bundle.main.url(forResource: "main", withExtension: "ts", subdirectory: "gateway")
    // (made-up tokens and a quicker pace are for a check alone)
    let vault: Vault = boot.isStage ? Pocket(e["OC_NEXT_DISCORD_TOKENS"] ?? "") : Keychain()
    let api = e["OC_NEXT_DISCORD_API"].flatMap { URL(string: $0)?.host() == "127.0.0.1" ? $0 : nil }
    let o: Office
    do { o = try Office(folder: folder, reach: reach, vault: vault, script: script, api: api, pace: boot.isStage ? .check : .usual) } catch { fatalError("the buffer cannot be opened: \(error)") }
    (office, control) = (o, Tell.listen(folder.appending(path: "answer.sock").path, o))
    // another copy of the app has it: two would give everything twice
    guard control != nil else { print("Oracle Discord is open already"); exit(1) }
    boot.ownStep = { n, v in if await o.step(n, v) { return true }; return pages.step(n, v) }
    NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { o.stop() } }
    o.start()
  }
  var body: some Scene {
    Window("Oracle Discord", id: "main") { Root(office: office, pages: pages).frame(minWidth: 560, minHeight: 480).trafficLights(x: 20, y: 26) }
      .windowStyle(.hiddenTitleBar).defaultSize(width: 860, height: 820)
      .commands { CommandGroup(replacing: .newItem) { Button(L("ลงทะเบียนบอต…", "Register a bot…")) { pages.page = .register }.keyboardShortcut("n") } }
  }
}

extension Office {
  /// steps of a check: register=fern,FOLDER,TOKEN,PERSON  hold=fern  letgo=fern  now=fern  wakes=fern  told  settled=SECONDS  nap=FOLDER
  func step(_ n: String, _ v: String) async -> Bool {
    let p = v.split(separator: ",").map(String.init)
    switch n {
    case "register" where p.count == 4: print("REGISTER \(p[0]) \(await act(.register(Bot(id: p[0], title: p[0].capitalized, folder: p[1]), token: p[2], people: [p[3]])) ?? "ok")")
    case "holds": _ = await act(.hold(v, true))
    case "frees": _ = await act(.hold(v, false))
    case "now": _ = await act(.now(v))
    case "wakes": var r = rule(v); r.wakes = true; _ = await act(.rule(v, r))
    case "told": for l in told() { print(l) }; print("TOLD")
    case "nap": print("NAP \(await nap(v))")
    default: return false
    }
    return true
  }
  /// (for a check: this app itself lets nobody sleep)
  private func nap(_ folder: String) async -> String {
    guard let b = way.body(folder) else { return "not there" }
    do { try await way.reach.sleep(b.id, anyway: true); return "ok" } catch { return (error as? PurrError)?.message ?? "\(error)" }
  }
}
