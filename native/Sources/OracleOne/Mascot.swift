import AppKit
import OracleCore
import OracleKit
import OracleRun

/// The plugin that stands on the screen: after each look of the host at the oracles it is asked for its pose, and the stage is told what to do. It calculates nothing while nobody can see it
@MainActor final class Mascot {
  static let shared = Mascot()
  private var mind = MascotMind(), stage: MascotStage?, wish: Parts.Mascot?, chat: ChatID?, walked = Date.now, rests = Date.distantPast, isDark = false, turn = 0, asks = 0
  /// A pose has to hold for so long: an oracle that changes all the time does not make it run to and fro
  private var hold: Duration { Boot.shared.isStage ? .milliseconds(50) : .seconds(3) }
  private static let place = "mascot.home", stroll = 600.0
  /// It stands where it is at once: the person wants less motion, or the Mac saves power
  static var isStill: Bool { Motion.isLess || ProcessInfo.processInfo.isLowPowerModeEnabled }

  func begin() {
    Plugins.host.looked = { [weak self] s in Task { await self?.look(s) } }
    if !Boot.shared.isStage, let x = UserDefaults.standard.object(forKey: Self.place) as? Double { mind.home = min(1, max(0, x)) }
    for (n, dark) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false), (NSWorkspace.sessionDidResignActiveNotification, true), (NSWorkspace.sessionDidBecomeActiveNotification, false)] {
      NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.isDark = dark; if dark { self?.stage?.stop() } } }
    }
    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { if let self { self.stage?.stand(self.mind.at) } } }
  }

  /// sight: what the host has just seen. Of one that asks for nothing new it keeps the last answer, so this costs nothing while nothing changes
  func look(_ sight: PluginSight?) async {
    guard !isDark else { return }
    guard let host = Plugins.host, let id = host.onScreen, rests < .now else { leave(); return }
    asks += 1
    guard let seen = try? await host.view(id, .screen, lang: Prefs.shared.lang.rawValue, sight), case .mascot(let m)? = seen.parts?.parts.first else { leave(); return }
    // (it may have been switched off meanwhile)
    guard host.onScreen == id else { leave(); return }
    let who = m.agent.flatMap { a in seen.who.first { $0.id == a }?.chat }
    if m == wish, who == chat {
      if stage != nil, !Self.isStill, -walked.timeIntervalSinceNow > Self.stroll { go(mind.strolls(), m) }
      return
    }
    (wish, chat) = (m, who)
    turn += 1
    let mine = turn
    if stage != nil { try? await Task.sleep(for: hold) }
    guard mine == turn, wish == m else { return }
    if stage == nil { stage = MascotStage(self); stage?.stand(mind.at) }
    stage?.stop()
    let steps = mind.wants(m.pose)
    // (the same pose about somebody else: only the words are others)
    if steps.isEmpty { stage?.show(m.pose, m.say) } else { go(steps, m) }
  }
  private func go(_ steps: [MascotMind.Step], _ m: Parts.Mascot) { if steps.contains(where: { if case .walk = $0 { true } else { false } }) { walked = .now }; stage?.play(steps, say: m.say) }
  private func leave() { guard stage != nil || wish != nil else { return }; turn += 1; stage?.close(); (stage, wish, chat, mind) = (nil, nil, nil, MascotMind(home: mind.home)) }

  // ── from the stage ──
  var pose: MascotMind.Pose? { mind.pose }
  var words: String? { wish?.say }
  func stopped(at x: Double) { mind.stands(x) }
  func put(_ x: Double) { mind.put(x); if !Boot.shared.isStage { UserDefaults.standard.set(mind.home, forKey: Self.place) } }
  /// It opens the chat of whom it speaks of, and nothing else
  func pressed() {
    guard let chat else { return }
    Boot.shared.nav.go(chat)
    if Boot.shared.isStage { print("MASCOT opens \(chat)") } else { Boot.showMain() }
  }
  func rest() { rests = .now.addingTimeInterval(3600); leave() }
  func putAway() { let id = Plugins.host.onScreen; leave(); if let id { Plugins.host.off(id) } }

  /// for a check
  func step(_ v: String) async {
    switch v {
    case "look": await look(nil)
    case "press": pressed()
    case "rest": rest()
    case "away": putAway()
    case "stroll": if let wish { go(mind.strolls(), wish) }
    case _ where v.hasPrefix("put="): if let x = Double(v.dropFirst(4)) { stage?.stop(); put(x); stage?.stand(mind.at) }
    case _ where v.hasPrefix("shot="): stage?.shoot(String(v.dropFirst(5)))
    default: print("MASCOT \(stage == nil ? "nobody" : "there") pose \(mind.pose?.rawValue ?? "-") shows \(stage?.picture ?? "-") at \(String(format: "%.2f", stage?.x ?? -1)) say \(stage?.said ?? "-") moves \(stage?.isMoving == true) frames \(stage?.frames ?? 0) asks \(asks)")
    }
  }
}
