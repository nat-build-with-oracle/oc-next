import Foundation

/// Keeps the gateway (channel/gateway, as it is) running for the bots in the buffer. It reads its bots only at its start: another bot means a new start, and it goes on in Discord's events
/// where it stood. The tokens go to it through pipes
@MainActor final class Gateway {
  /// deaf: Discord shows it online, and its messages do not reach this app
  enum Line: Equatable { case away, connecting, live, deaf, refused(String) }
  struct Door: Decodable, Equatable { var port: Int; var key: String }
  /// how each bot's line to Discord is, as the gateway's own log says it
  private(set) var lines: [String: Line] = [:]
  private(set) var trouble: String?
  var changed: () -> Void = {}
  /// it runs and takes seats
  var isUp: () -> Void = {}

  private let folder: URL, script: URL?, api: String?, vault: Vault
  private var watch: DispatchSourceFileSystemObject?, read = 0, process: Process?, turn: Task<Void, Never>?
  private var state: URL { folder.appending(path: "gateway") }
  private var log: URL { folder.appending(path: "gateway.log") }
  private var pid: URL { folder.appending(path: "gateway.pid") }

  /// api: the stand-in for Discord. Without one nothing is connected: this prototype never switches the real Discord on
  init(folder: URL, script: URL?, api: String?, vault: Vault) { (self.folder, self.script, self.api, self.vault) = (folder, script, api, vault) }

  /// nil while it does not run: the file of the one before lies there all the same
  var door: Door? { process?.isRunning != true ? nil : (try? Data(contentsOf: state.appending(path: "door.json"))).flatMap { try? JSONDecoder().decode(Door.self, from: $0) } }

  /// ends the one that runs, and starts it with these bots. Two that ask for it at once get one after the other
  func start(_ bots: [Bot]) async {
    let before = turn, t = Task { await before?.value; await self.begin(bots) }
    turn = t
    await t.value
  }
  private func begin(_ bots: [Bot]) async {
    await end()
    // (with its key: the gateway makes a new one, and whoever listens at the old port gets nothing that is good for anything)
    try? FileManager.default.removeItem(at: state.appending(path: "door.json"))
    lines = Dictionary(bots.map { ($0.id, .away) }, uniquingKeysWith: { a, _ in a }); trouble = nil
    defer { changed() }
    // (said before there is a bot: nobody shall go for a token first and hear afterwards that it is of no use yet)
    guard let api else { trouble = "off"; return }
    guard let script, let bun = Self.bun else { trouble = "bun"; return }
    if falls > 1 { trouble = "fell" }
    let ready = bots.filter { vault.token($0.id) != nil }
    for b in bots where !ready.contains(b) { lines[b.id] = .refused("no token") }
    guard !ready.isEmpty else { return }
    let pipes = folder.appending(path: "pipes")
    for u in (try? FileManager.default.contentsOfDirectory(at: pipes, includingPropertiesForKeys: nil)) ?? [] { unlink(u.path) }
    try? FileManager.default.createDirectory(at: pipes, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    var all: [String: Any] = [:], ways: [String: String] = [:]
    for b in ready {
      let p = pipes.appending(path: "\(b.id)-\(UUID().uuidString.prefix(8))").path
      guard NamedPipe.make(p) else { lines[b.id] = .refused("no pipe"); continue }
      ways[b.id] = p
      all[b.id] = ["folder": b.folder, "token": p, "access": Self.access(b.id, folder).path]
    }
    let config = folder.appending(path: "gateway.json")
    guard let d = try? JSONSerialization.data(withJSONObject: ["state": state.path, "discord": api, "bots": all], options: [.sortedKeys, .withoutEscapingSlashes]), (try? d.write(to: config, options: .atomic)) != nil else { trouble = "config"; return }
    guard let out = opened() else { trouble = "log"; return }
    follow()
    let p = Process()
    // (in its own folder, and without what bun would read by itself in the one this app was started from: a .env, a bunfig.toml)
    p.currentDirectoryURL = folder
    (p.executableURL, p.arguments, p.standardInput, p.standardOutput, p.standardError) = (bun, ["--no-env-file", script.path, config.path], FileHandle.nullDevice, out, out)
    // (whatever stands in the surroundings of this app: the switch for the real Discord stays off, no token of another bot goes along, and nobody's code)
    p.environment = ProcessInfo.processInfo.environment.filter { k, _ in !["DISCORD", "GATEWAY", "OC_NEXT_DISCORD", "BUN_", "NODE_", "DYLD_"].contains { k.hasPrefix($0) } }
    p.terminationHandler = { [weak self] p in Task { @MainActor in self?.fell(p, bots) } }
    let old = (try? FileManager.default.attributesOfItem(atPath: state.appending(path: "door.json").path))?[.modificationDate] as? Date
    do { try p.run() } catch { trouble = "bun"; return }
    process = p
    try? "\(p.processIdentifier)".write(to: pid, atomically: true, encoding: .utf8)
    for (id, way) in ways { if let t = vault.token(id) { NamedPipe.pass(t, by: way) } }
    watchOver(p)
    if await opens(p, old, tries: 300) { return }
    // (a computer under load, or one that has just come up, may need longer. It is said, and one goes on looking)
    guard p.isRunning else { return }
    trouble = "silent"
    Task { if await opens(p, old, tries: 400, every: 1500), trouble == "silent" { trouble = nil; changed() } }
  }
  /// its door is there: seats can be taken
  private func opens(_ p: Process, _ old: Date?, tries: Int, every: Int = 50) async -> Bool {
    for _ in 0..<tries {
      guard p.isRunning, process === p else { return false }
      if let now = (try? FileManager.default.attributesOfItem(atPath: state.appending(path: "door.json").path))?[.modificationDate] as? Date, now != old { isUp(); return true }
      try? await Task.sleep(for: .milliseconds(every))
    }
    return false
  }
  /// When this app is gone without a word (it was killed, it fell), its bots would stay online for days and nobody would be there. A small program beside the gateway sees it, because its input ends then,
  /// gives the app two minutes to come back, and ends the gateway: if it is still that one
  private var warden: (Process, Pipe)?
  private func watchOver(_ p: Process) {
    let w = Process(), pipe = Pipe()
    (w.executableURL, w.arguments, w.environment) = (URL(fileURLWithPath: "/bin/sh"), ["-c", #"read -r _; sleep "$2"; case "$(ps -o command= -p "$1")" in *"$ITS"*) kill "$1";; esac"#, "sh", "\(p.processIdentifier)", "\(Self.grace)"], ["PATH": "/usr/bin:/bin", "ITS": folder.appending(path: "gateway.json").path])
    (w.standardInput, w.standardOutput, w.standardError) = (pipe, FileHandle.nullDevice, FileHandle.nullDevice)
    warden.map { try? $0.1.fileHandleForWriting.close() }
    warden = (try? w.run()).map { (w, pipe) }
  }
  /// seconds. (A check does not wait as long)
  static var grace = 120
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
  /// where bun lies. Not out of PATH: whoever starts this app could put another program there, and it would get the tokens (App.swift: a check names its own)
  static var places = [NSHomeDirectory() + "/.bun/bin/bun", NSHomeDirectory() + "/.local/bin/bun", "/opt/homebrew/bin/bun", "/usr/local/bin/bun"]
  private static var bun: URL? { places.first { FileManager.default.isExecutableFile(atPath: $0) }.map { URL(fileURLWithPath: $0) } }

  // ── who may write to a bot: the gateway reads this file anew for every message ──
  static func access(_ bot: String, _ folder: URL) -> URL { folder.appending(path: "access-\(bot).json") }
  /// people: their numbers in Discord. In a room the bot has to be addressed
  /// What a person wrote into the file by hand (a room of its own, words that call it) stays when a bot is registered again
  static func allow(_ people: [String], for bot: String, in folder: URL) throws {
    let f = access(bot, folder)
    var all = (try? Data(contentsOf: f)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? ["dmPolicy": "allowlist"]
    all["allowFrom"] = people
    var rooms = all["groups"] as? [String: Any] ?? [:], every = rooms["*"] as? [String: Any] ?? ["requireMention": true]
    every["allowFrom"] = people; rooms["*"] = every; all["groups"] = rooms
    let d = try JSONSerialization.data(withJSONObject: all, options: [.sortedKeys, .prettyPrinted])
    try d.write(to: f, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: f.path)
  }

  // ── its log says when a bot is online: it is read when something is written, and not in between ──
  /// It goes on in the same file, so that one can see afterwards what happened. One of two megabytes makes room for a new one, and the last one before it stays
  private func opened() -> FileHandle? {
    let size = (try? FileManager.default.attributesOfItem(atPath: log.path))?[.size] as? Int ?? 0
    if size > 2_000_000 { rename(log.path, log.path + ".old") }
    if !FileManager.default.fileExists(atPath: log.path) { FileManager.default.createFile(atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
    guard let h = try? FileHandle(forWritingTo: log), let end = try? h.seekToEnd() else { return nil }
    // (appended by whoever writes, also when two do for a moment)
    _ = fcntl(h.fileDescriptor, F_SETFL, fcntl(h.fileDescriptor, F_GETFL) | O_APPEND)
    try? h.write(contentsOf: Data("── \(Date.now.formatted(.iso8601)) the gateway starts\n".utf8))
    read = Int(end)
    return h
  }
  private func follow() {
    watch?.cancel()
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
      if let now, now != lines[w[1]] { lines[w[1]] = now; isNew = true; if now == .live { falls = 0; if trouble == "fell" { trouble = nil } } }
    }
    if isNew { changed() }
  }
}
