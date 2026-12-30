import Foundation
import OracleCore

// A day that never was: the oracles and notes a plugin is tried on, by its maker (`desk plugin try`) and in the sheet that asks the person about it. Nobody here exists.

extension PluginWorld {
  /// (one of them has no `since`, so that whoever writes a plugin meets that case)
  private static let people: [(agent: PluginAgent, face: Face)] = [
    ("a1", "Solis", .waiting, "studio", 44, "☀️", "#C9A227"), ("a2", "Homekeeper", .working, "studio", 3, "🏠", "#2F6F6A"), ("a3", "River", .waiting, "attic", nil, "🌊", "#3B5B7A"),
    ("a4", "Petkeeper", .finished, "attic", 12, "🐾", "#B5702A"), ("a5", "Pulse", .free, "studio", 312, "💓", "#B23A48"),
  ].map { (id: String, name: String, state: PluginAgent.State, on: String, min: Int?, emoji: String, colour: String) in (PluginAgent(id: id, name: name, state: state, computer: on, since: min), Face(emoji: emoji, color: colour)) }
  public static func made(lang: String, now: Date = .now) -> PluginWorld {
    let agents = people.map { p in var a = p.agent; a.since = a.since.map { Int(now.timeIntervalSince1970) - $0 * 60 }; return a }
    let tasks = lang == "th" ? ["ซื้อสายไฟกันน้ำห้าเมตร", "ถามเพื่อนบ้านเรื่องรั้ว"] : ["Buy five metres of waterproof cable", "Ask the neighbours about the fence"]
    return PluginWorld(now: now, lang: lang, agents: agents, tasks: tasks.enumerated().map { PluginTask(id: "t\($0 + 1)", text: $1, state: "open") })
  }
  /// the same day with the menu of one of them open. nil: nobody here is called that. (In it its id is another one than among the others, as in the app)
  public func menu(of name: String) -> PluginWorld? {
    guard let a = agents.first(where: { $0.name.lowercased() == name.lowercased() }) else { return nil }
    let th = lang == "th", about = ["Solis": th ? "คาดการณ์แดดพรุ่งนี้" : "Sun forecast for tomorrow", "Homekeeper": th ? "ส่งงานขึ้น GitHub" : "Pushing the work", "River": th ? "ระดับน้ำสถานีเหนือ" : "Water level, north station", "Petkeeper": th ? "ปลอกคอของแมว" : "The cat's collar"][a.name]
    var w = self, o = a
    o.id = "o" + a.id.dropFirst()
    w.oracle = PluginOracle(o, team: "home", about: about, made: a.name == "Solis")
    return w
  }
  public static func face(_ id: String) -> Face? { people.first { $0.agent.id == id }?.face }
}

extension PluginHost {
  /// Those of the repository, for a made-up run: `deploys` is on and three agents have called it. all: who-waits and every other one is on, too, and each was fed with its own sample.
  /// Here they stand as if oracles had made them, unless the run names a folder for ours, too (--ours)
  public func seed(from folder: URL, all: Bool) async {
    guard let d = try? Plugin.read(folder.appending(path: "deploys")), let w = try? Plugin.read(folder.appending(path: "who-waits")), plugins.keys.allSatisfy(isOurs) else { return }
    let th = outside.lang() == "th"
    await put(d, by: "demo-co/homekeeper-oracle")
    guard switchOn(d.id, hash: d.hash, granted: []), let l = live[d.id] else { return }
    if !d.about.sample.isEmpty { let world = PluginWorld.made(lang: outside.lang()); try? await l.seat.run { try $0.sample(world) } }
    for (app, state, about, ago) in !d.about.sample.isEmpty ? [] : [("api", "ok", "", 190.0), ("shop", "failed", th ? "เทสต์ไม่ผ่าน 2 ข้อ" : "2 tests failed", 44), ("web", "running", "", 3)] {
      let world = PluginWorld(now: .now.addingTimeInterval(-60 * ago), lang: outside.lang()), input = JSON.object(["app": .string(app), "state": .string(state), "about": .string(about)])
      _ = try? await l.seat.run { try $0.tool("set", input, world).cost }
    }
    (l.kept, l.rev) = (l.seat.store, next())
    keep(l.kept, d.id)
    await put(w, by: "demo-co/homekeeper-oracle")
    guard all else { return }
    _ = switchOn(w.id, hash: w.hash, granted: [.agents, .note])
    let makers = ["demo-co/solis-oracle", "demo-co/ledger-oracle", "demo-co/harbor-oracle"], now = Int(Date.now.timeIntervalSince1970)
    told(d.id, PluginFed(by: makers[2], at: now - 60), badge: 1)
    let others = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted().compactMap { try? Plugin.read(folder.appending(path: $0)) }.filter { $0.id != d.id && $0.id != w.id }
    for (i, p) in others.enumerated() {
      let by = makers[i % makers.count], world = PluginWorld.made(lang: outside.lang())
      await put(p, by: by)
      guard switchOn(p.id, hash: p.hash, granted: Set(p.about.wants.keys)), let l = live[p.id], !p.about.sample.isEmpty else { continue }
      try? await l.seat.run { try $0.sample(world) }
      (l.kept, l.rev) = (l.seat.store, next())
      keep(l.kept, p.id)
      told(p.id, PluginFed(by: by, at: now - 120 * (i + 1)), badge: nil)
    }
  }
}
