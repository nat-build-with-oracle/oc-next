import AppKit
import OracleCore
import OracleKit
import OracleRun

/// The plugin that stands on the screen: after each look of the host at the oracles it is asked who shall be there, and each of them is told what to do. It calculates nothing while nobody can see it
@MainActor final class Mascot {
  static let shared = Mascot()
  /// by the oracle it belongs to; "" is the one that sleeps when nobody works
  private var all: [String: MascotOne] = [:], wish: [Parts.Mascot] = [], who: [PluginWho] = [], eyes = MascotEyes(), rests = Date.distantPast, isDark = false, turn = 0, asks = 0
  /// It has to hold for so long: an oracle that changes all the time does not make its kitten run in and out
  private var hold: Duration { Boot.shared.isStage ? .milliseconds(50) : .seconds(3) }
  /// It stands where it is at once: the person wants less motion, or the Mac saves power
  static var isStill: Bool { Motion.isLess || ProcessInfo.processInfo.isLowPowerModeEnabled }

  func begin() {
    if let f = Boot.shared.madeUp("mascot") { Kittens.folder = URL(fileURLWithPath: f) }
    Plugins.host.looked = { [weak self] s in Task { await self?.look(s) } }
    for (n, dark) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false), (NSWorkspace.sessionDidResignActiveNotification, true), (NSWorkspace.sessionDidBecomeActiveNotification, false)] {
      NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.darkens(dark) } }
    }
    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.all.values.forEach { $0.stays() } } }
  }
  /// (a check runs also while somebody else sits at this Mac)
  private func darkens(_ dark: Bool) { guard !Boot.shared.isStage else { return }; isDark = dark; for o in all.values { if dark { o.stop() } else { o.goesOn() } } }

  /// sight: what the host has just seen. Of one that asks for nothing new it keeps the last answer, so this costs nothing while nothing changes
  func look(_ sight: PluginSight?) async {
    // (on a device somebody may look while nobody sits at this Mac)
    guard !isDark else { if let h = Plugins.host, h.deviceLooked.timeIntervalSinceNow > -90 { eyes.look(who, working: working) }; return }
    guard let host = Plugins.host, let id = host.onScreen, rests < .now else { if Plugins.host != nil, Plugins.host.onScreen == nil { Kittens.allBack() }; leave(); return }
    asks += 1
    guard let seen = try? await host.view(id, .screen, lang: Prefs.shared.lang.rawValue, sight), let parts = seen.parts?.parts else { leave(); return }
    // (it may have been switched off meanwhile)
    guard host.onScreen == id else { leave(); return }
    let new = parts.compactMap { p -> Parts.Mascot? in if case .mascot(let m) = p, !Kittens.isAway(m.agent ?? "") { m } else { nil } }
    defer { eyes.look(who, working: working) }
    // (only what they do is another thing: the words on their tags change, and nobody stops for that)
    func bare(_ w: [PluginWho]) -> [PluginWho] { w.map { var w = $0; w.glance = nil; return w } }
    for w in seen.who { all[w.id]?.stage.says(new.contains { $0.agent == w.id && $0.pose == .works } ? w.glance.map(Say.glance) : nil) }
    guard new != wish || bare(seen.who) != bare(who) else { return }
    (wish, who) = (new, seen.who)
    turn += 1
    let mine = turn
    if !all.isEmpty { try? await Task.sleep(for: hold) }
    guard mine == turn else { return }
    for m in new {
      let key = m.agent ?? "", w = seen.who.first { $0.id == m.agent }
      let one = all[key] ?? MascotOne(self, key, home: Boot.shared.isStage ? nil : Kittens.place(key))
      all[key] = one
      one.be(m, name: w?.name, chat: w?.chat)
    }
    let keys = Set(new.map { $0.agent ?? "" })
    for (k, o) in all where !keys.contains(k) { o.leave { [weak self] in if self?.all[k] === o { self?.all[k] = nil } } }
  }
  private var working: Set<String> { Set(wish.filter { $0.pose == .works }.compactMap(\.agent)) }
  private func leave() { eyes.rest(); guard !all.isEmpty || !wish.isEmpty else { return }; turn += 1; for o in all.values { o.close() }; (all, wish, who) = ([:], [], []) }

  // ── from one of them ──
  /// It opens the chat of whom it belongs to, and nothing else
  func opens(_ chat: ChatID?) {
    guard let chat else { return }
    Boot.shared.nav.go(chat)
    if Boot.shared.isStage { print("MASCOT opens \(chat)") } else { Boot.showMain() }
  }
  /// into the bin with this one alone
  func threw(_ key: String) { Kittens.throwAway(key); all[key]?.close(); all[key] = nil; wish.removeAll { ($0.agent ?? "") == key } }
  func rest() { rests = .now.addingTimeInterval(3600); leave() }
  func putAway() { let id = Plugins.host.onScreen; leave(); if let id { Plugins.host.off(id) } }

  /// for a check. What is pressed or put somewhere is the one that calls
  func step(_ v: String) async {
    let sorted = all.sorted { $0.key < $1.key }.map(\.value), first = sorted.first { $0.mind.pose == .calls } ?? sorted.first
    switch v {
    case "look": await look(nil)
    case "press": first?.pressed()
    case "rest": rest()
    case "bin": first?.threw()
    case "away": putAway()
    case _ where v.hasPrefix("put="): let p = v.dropFirst(4).split(separator: ",").compactMap { Double($0) }; if let x = p.first { first?.put(MascotSpot(x, p.count > 1 ? p[1] : 0)) }
    case _ where v.hasPrefix("shot="): first?.stage.shoot(String(v.dropFirst(5)))
    default:
      if sorted.isEmpty { print("MASCOT nobody") }
      // (all: each of them; else the one that calls)
      for o in v == "all" ? sorted : first.map({ [$0] }) ?? [] { print("MASCOT there \(o.told) asks \(asks)") }
    }
  }
}

/// One kitten: what it wants, and where it stands
@MainActor final class MascotOne {
  private unowned let of: Mascot
  private let key: String
  private(set) var mind: MascotMind
  private(set) lazy var stage = MascotStage(self)
  private var dice: MascotDice, wish: Parts.Mascot?, chat: ChatID?, later: Task<Void, Never>?
  init(_ of: Mascot, _ key: String, home: MascotSpot?) {
    (self.of, self.key) = (of, key)
    dice = MascotDice(key)
    let at = key.isEmpty ? MascotSpot(0.9) : dice.home()
    mind = MascotMind(home: home ?? at, from: MascotSpot(key.isEmpty || dice.roll() < 0.5 ? 1 : 0, at.y))
  }
  func be(_ m: Parts.Mascot, name: String?, chat: ChatID?) {
    guard m != wish || chat != self.chat || mind.pose == nil else { return }
    let isNew = wish == nil
    (wish, self.chat) = (m, chat)
    stop()
    if stage.follows() { mind.stands(MascotSpot(1, mind.at.y)) }
    stage.dress(name: name, colour: chat.flatMap { Here.board.soul(of: $0) }.map { Here.face($0).color })
    if isNew { stage.stand(mind.at) }
    let steps = mind.wants(m.pose)
    // (the same pose: only the words are others)
    if steps.isEmpty { stage.show(m.pose, m.say); goesOn() } else { play(steps) }
  }
  private func play(_ steps: [MascotMind.Step]) { stage.play(steps, say: wish?.say, isSlow: mind.pose == .works) { [weak self] in self?.goesOn() } }
  /// who works sets out again after a rest
  func goesOn() {
    later?.cancel()
    guard mind.pose == .works else { return }
    let pause = Boot.shared.isStage ? 0.3 : dice.rest()
    later = Task { [weak self] in
      try? await Task.sleep(for: .seconds(pause))
      guard let self, !Task.isCancelled else { return }
      if Mascot.isStill { self.goesOn(); return }
      if self.stage.follows() { self.mind.stands(MascotSpot(1, self.mind.at.y)); self.stage.stand(self.mind.at) }
      self.play(self.mind.wanders(to: self.dice.next(from: self.mind.at.x)))
    }
  }
  func stop() { later?.cancel(); stage.stop() }
  /// the screen is another one
  func stays() { stop(); stage.follows(); stage.stand(mind.at); goesOn() }
  /// its work is done: it walks out
  func leave(_ then: @escaping () -> Void) { guard mind.pose != nil else { return }; stop(); wish = nil; stage.hush(); stage.play(mind.leaves(), say: nil, isSlow: false) { [weak self] in self?.stage.close(); then() } }
  func close() { later?.cancel(); stage.close() }

  // ── from the stage ──
  func pressed() { of.opens(chat) }
  func stopped(at s: MascotSpot) { mind.stands(s) }
  func put(_ s: MascotSpot) { stop(); mind.put(s); Kittens.keep(mind.home, key); stage.stand(mind.at); if let p = mind.pose { stage.show(p, wish?.say) }; goesOn() }
  func threw() { of.threw(key) }
  func rest() { of.rest() }
  func putAway() { of.putAway() }
  func taken() { stop() }
  var told: String { "who \(stage.name ?? "-") \(stage.colour ?? "-") pose \(mind.pose?.rawValue ?? "-") shows \(stage.picture) at \(String(format: "%.2f", stage.at.x)) high \(String(format: "%.2f", stage.at.y)) does [\(stage.does ?? "-")] say \(stage.said ?? "-") moves \(stage.isMoving) frames \(stage.frames)" }
}
