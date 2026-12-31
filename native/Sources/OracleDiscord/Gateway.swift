import Foundation

/// Keeps the gateway (channel/gateway, as it is) running for the bots in the buffer. It reads its bots only at its start: another bot means a new start, and it goes on in Discord's events
/// where it stood. The tokens go to it through pipes
@MainActor final class Gateway {
  enum Line: Equatable { case away, connecting, live, refused(String) }
  struct Door: Decodable, Equatable { var port: Int; var key: String }
  /// how each bot's line to Discord is, as the gateway's own log says it
  private(set) var lines: [String: Line] = [:]
  private(set) var trouble: String?
  var changed: () -> Void = {}

  private let folder: URL, script: URL?, api: String?, vault: Vault
  private var watch: DispatchSourceFileSystemObject?, read = 0, process: Process?, turn: Task<Void, Never>?
  private var state: URL { folder.appending(path: "gateway") }
  private var log: URL { folder.appending(path: "gateway.log") }
  private var pid: URL { folder.appending(path: "gateway.pid") }

  /// api: the stand-in for Discord. Without one nothing is connected: this prototype never switches the real Discord on
  init(folder: URL, script: URL?, api: String?, vault: Vault) { (self.folder, self.script, self.api, self.vault) = (folder, script, api, vault) }

  var door: Door? { (try? Data(contentsOf: state.appending(path: "door.json"))).flatMap { try? JSONDecoder().decode(Door.self, from: $0) } }

  /// ends the one that runs, and starts it with these bots. Two that ask for it at once get one after the other
  func start(_ bots: [Bot]) async {
    let before = turn, t = Task { await before?.value; await self.begin(bots) }
    turn = t
    await t.value
  }
  private func begin(_ bots: [Bot]) async {
    await end()
    lines = Dictionary(bots.map { ($0.id, .away) }, uniquingKeysWith: { a, _ in a }); trouble = nil
    defer { changed() }
    let ready = bots.filter { vault.token($0.id) != nil }
    for b in bots where !ready.contains(b) { lines[b.id] = .refused("no token") }
    guard !ready.isEmpty else { return }
    guard let api else { trouble = "off"; return }
    guard let script, let bun = Self.bun else { trouble = "bun"; return }
    let pipes = folder.appending(path: "pipes")
    try? FileManager.default.createDirectory(at: pipes, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    var all: [String: Any] = [:]
    for b in ready {
      let p = pipes.appending(path: b.id).path
      guard NamedPipe.make(p) else { lines[b.id] = .refused("no pipe"); continue }
      all[b.id] = ["folder": b.folder, "token": p, "access": Self.access(b.id, folder).path]
    }
    let config = folder.appending(path: "gateway.json")
    guard let d = try? JSONSerialization.data(withJSONObject: ["state": state.path, "discord": api, "bots": all], options: [.sortedKeys, .withoutEscapingSlashes]), (try? d.write(to: config, options: .atomic)) != nil else { trouble = "config"; return }
    FileManager.default.createFile(atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600])
    guard let out = try? FileHandle(forWritingTo: log) else { trouble = "log"; return }
    follow()
    let p = Process()
    (p.executableURL, p.arguments, p.standardInput, p.standardOutput, p.standardError) = (bun, [script.path, config.path], FileHandle.nullDevice, out, out)
    // (whatever stands in the surroundings of this app: the switch for the real Discord stays off, and no token of another bot goes along)
    p.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("DISCORD") && !$0.key.hasPrefix("GATEWAY") && !$0.key.hasPrefix("OC_NEXT_DISCORD") }
    p.terminationHandler = { [weak self] p in Task { @MainActor in self?.fell(p, bots) } }
    let old = (try? FileManager.default.attributesOfItem(atPath: state.appending(path: "door.json").path))?[.modificationDate] as? Date
    do { try p.run() } catch { trouble = "bun"; return }
    process = p
    try? "\(p.processIdentifier)".write(to: pid, atomically: true, encoding: .utf8)
    for b in ready { if let t = vault.token(b.id) { NamedPipe.pass(t, by: pipes.appending(path: b.id).path) } }
    // its door is there when it has read them all
    for _ in 0..<300 {
      if !p.isRunning { return }
      if let now = (try? FileManager.default.attributesOfItem(atPath: state.appending(path: "door.json").path))?[.modificationDate] as? Date, now != old { return }
      try? await Task.sleep(for: .milliseconds(50))
    }
    trouble = "silent"
  }
  private var falls = 0
  private func fell(_ p: Process, _ bots: [Bot]) {
    guard process === p else { return }
    process = nil; falls += 1
    for k in lines.keys { if case .refused = lines[k] {} else { lines[k] = .away } }
    changed()
    let n = min(falls, 6)
    Task { try? await Task.sleep(for: .seconds(1 << n)); if self.process == nil { await self.start(bots) } }
  }
  /// also one that an app before this one has left behind (it was killed): two gateways with one token would answer twice
  func end() async {
    let mine = process
    process = nil
    let n = mine?.processIdentifier ?? (try? String(contentsOf: pid, encoding: .utf8)).flatMap { Int32($0) } ?? 0
    guard n > 1, Self.command(n).contains(folder.appending(path: "gateway.json").path) else { return }
    kill(n, SIGTERM)
    for i in 0..<100 { if !Self.command(n).contains("gateway.json") { return }; if i == 80 { kill(n, SIGKILL) }; try? await Task.sleep(for: .milliseconds(50)) }
  }
  /// (the app ends: nobody waits any more)
  func drop() { if let p = process { process = nil; p.terminate() } }
  private static func command(_ pid: Int32) -> String {
    let p = Process(), out = Pipe()
    (p.executableURL, p.arguments, p.standardOutput, p.standardError) = (URL(fileURLWithPath: "/bin/ps"), ["-o", "command=", "-p", "\(pid)"], out, FileHandle.nullDevice)
    guard (try? p.run()) != nil else { return "" }
    let d = (try? out.fileHandleForReading.readToEnd()) ?? Data()
    p.waitUntilExit()
    return String(decoding: d, as: UTF8.self)
  }
  private static var bun: URL? {
    let e = ProcessInfo.processInfo.environment
    return ([e["OC_NEXT_BUN"]].compactMap { $0 } + (e["PATH"] ?? "").split(separator: ":").map { $0 + "/bun" } + [NSHomeDirectory() + "/.bun/bin/bun", "/opt/homebrew/bin/bun", "/usr/local/bin/bun"]).first { FileManager.default.isExecutableFile(atPath: $0) }.map { URL(fileURLWithPath: $0) }
  }

  // ── who may write to a bot: the gateway reads this file anew for every message ──
  static func access(_ bot: String, _ folder: URL) -> URL { folder.appending(path: "access-\(bot).json") }
  /// people: their numbers in Discord. In a room the bot has to be addressed
  static func allow(_ people: [String], for bot: String, in folder: URL) throws {
    let d = try JSONSerialization.data(withJSONObject: ["dmPolicy": "allowlist", "allowFrom": people, "groups": ["*": ["requireMention": true, "allowFrom": people] as [String: Any]]] as [String: Any], options: [.sortedKeys, .prettyPrinted])
    let f = access(bot, folder)
    try d.write(to: f, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: f.path)
  }

  // ── its log says when a bot is online: it is read when something is written, and not in between ──
  private func follow() {
    watch?.cancel(); read = 0
    let f = open(log.path, O_EVTONLY)
    guard f >= 0 else { return }
    let w = DispatchSource.makeFileSystemObjectSource(fileDescriptor: f, eventMask: [.write, .extend], queue: .main)
    w.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.hear() } }
    w.setCancelHandler { close(f) }
    w.resume(); watch = w
  }
  private func hear() {
    guard let h = try? FileHandle(forReadingFrom: log), (try? h.seek(toOffset: UInt64(read))) != nil, let d = try? h.readToEnd(), let end = d.lastIndex(of: 10) else { return }
    read += end + 1 - d.startIndex
    var isNew = false
    for l in String(decoding: d[...end], as: UTF8.self).split(separator: "\n") {
      let w = l.split(separator: " ", maxSplits: 3).map(String.init)
      guard w.count >= 3, lines[w[1]] != nil else { continue }
      let now: Line? = switch w[2] { case "live": .live; case "connecting": .connecting; case "away": .away; case "refused": .refused(w.count > 3 ? w[3] : ""); default: nil }
      if let now, now != lines[w[1]] { lines[w[1]] = now; isNew = true; if now == .live { falls = 0 } }
    }
    if isNew { changed() }
  }
}
