import AppKit
import OracleCore
import OracleKit
import OracleRun

/// The plugin that stands on the screen: after each look of the host at the oracles it is asked who shall be there, and each of them is told what to do. It calculates nothing while nobody can see it
@MainActor final class Mascot {
  static let shared = Mascot()
  /// by the oracle it belongs to; "" is the one that sleeps when nobody works
  private var all: [String: MascotOne] = [:], wish: [Parts.Mascot] = [], who: [PluginWho] = [], rests = Date.distantPast, isDark = false, turn = 0, asks = 0
  /// It has to hold for so long: an oracle that changes all the time does not make its kitten run in and out
  private var hold: Duration { Boot.shared.isStage ? .milliseconds(50) : .seconds(3) }
  private static let place = "mascot.home"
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
    guard !isDark else { return }
    guard let host = Plugins.host, let id = host.onScreen, rests < .now else { leave(); return }
    asks += 1
    guard let seen = try? await host.view(id, .screen, lang: Prefs.shared.lang.rawValue, sight), let parts = seen.parts?.parts else { leave(); return }
    // (it may have been switched off meanwhile)
    guard host.onScreen == id else { leave(); return }
    let new = parts.compactMap { p in if case .mascot(let m) = p { m } else { nil } }
    guard new != wish || seen.who != who else { return }
    (wish, who) = (new, seen.who)
    turn += 1
    let mine = turn
    if !all.isEmpty { try? await Task.sleep(for: hold) }
    guard mine == turn else { return }
    for m in new {
      let key = m.agent ?? "", w = seen.who.first { $0.id == m.agent }
      let one = all[key] ?? MascotOne(self, key, home: key.isEmpty && !Boot.shared.isStage ? UserDefaults.standard.object(forKey: Self.place) as? Double : nil)
      all[key] = one
      one.be(m, name: w?.name, chat: w?.chat)
    }
    let keys = Set(new.map { $0.agent ?? "" })
    for (k, o) in all where !keys.contains(k) { o.leave { [weak self] in if self?.all[k] === o { self?.all[k] = nil } } }
  }
  private func leave() { guard !all.isEmpty || !wish.isEmpty else { return }; turn += 1; for o in all.values { o.close() }; (all, wish, who) = ([:], [], []) }

  // ── from one of them ──
  /// It opens the chat of whom it belongs to, and nothing else
  func opens(_ chat: ChatID?) {
    guard let chat else { return }
    Boot.shared.nav.go(chat)
    if Boot.shared.isStage { print("MASCOT opens \(chat)") } else { Boot.showMain() }
  }
  /// only of the one that is there without an oracle the place is kept
  func put(_ x: Double, _ key: String) { if key.isEmpty, !Boot.shared.isStage { UserDefaults.standard.set(x, forKey: Self.place) } }
  func rest() { rests = .now.addingTimeInterval(3600); leave() }
  func putAway() { let id = Plugins.host.onScreen; leave(); if let id { Plugins.host.off(id) } }

  /// for a check. What is pressed or put somewhere is the one that calls
  func step(_ v: String) async {
    let sorted = all.sorted { $0.key < $1.key }.map(\.value), first = sorted.first { $0.mind.pose == .calls } ?? sorted.first
    switch v {
    case "look": await look(nil)
    case "press": first?.pressed()
    case "rest": rest()
    case "away": putAway()
    case _ where v.hasPrefix("put="): if let x = Double(v.dropFirst(4)) { first?.put(x) }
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
  init(_ of: Mascot, _ key: String, home: Double?) {
    (self.of, self.key) = (of, key)
    dice = MascotDice(key)
    let at = key.isEmpty ? 0.9 : dice.home()
    mind = MascotMind(home: min(1, max(0, home ?? at)), from: key.isEmpty || dice.roll() < 0.5 ? 1 : 0)
  }
  func be(_ m: Parts.Mascot, name: String?, chat: ChatID?) {
    guard m != wish || chat != self.chat || mind.pose == nil else { return }
    let isNew = wish == nil
    (wish, self.chat) = (m, chat)
    stop()
    if stage.follows() { mind.stands(1) }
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
      if self.stage.follows() { self.mind.stands(1); self.stage.stand(1) }
      self.play(self.mind.wanders(self.dice.leg()))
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
  func stopped(at x: Double) { mind.stands(x) }
  func put(_ x: Double) { stop(); mind.put(x); of.put(mind.home, key); stage.stand(mind.at); if let p = mind.pose { stage.show(p, wish?.say) }; goesOn() }
  func rest() { of.rest() }
  func putAway() { of.putAway() }
  func taken() { stop() }
  var told: String { "who \(stage.name ?? "-") \(stage.colour ?? "-") pose \(mind.pose?.rawValue ?? "-") shows \(stage.picture) at \(String(format: "%.2f", stage.x)) say \(stage.said ?? "-") moves \(stage.isMoving) frames \(stage.frames)" }
}
