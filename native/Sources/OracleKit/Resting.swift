import OracleCore
import SwiftUI

/// Letting one sleep, and waking it, the same in every app (Sleeping.swift in the core). A finger slips, so the first press only asks, every time, and the second one does it; where
/// something would stop that does not come back by itself the question says so
@MainActor @Observable public final class Resting {
  public static let shared = Resting()
  /// on their way to sleep, by the id of the session
  public private(set) var going: Set<String> = []
  /// they come up. (On a device the Mac tells it, too, a moment later)
  public private(set) var rousing: Set<String> = []
  /// what would stop with it: the question stands where one pressed, for a while
  public private(set) var asks: [String: [Stir]] = [:]
  /// one that comes up, and something there waits for the person first
  public private(set) var stands: [String: Woken] = [:]
  /// why it did not work
  public private(set) var trouble: [String: String] = [:]
  private init() {}

  /// true: it sleeps now. false: there is a question, or it did not work, or it is on its way already
  /// sure: the person has been asked; knows: what one sees from here that would stop
  public func sleep(_ id: String, _ reach: any Reaching, sure: Bool = false, knows: [Stir] = []) async -> Bool {
    guard !going.contains(id) else { return false }
    let asked = asks[id]
    if !sure, asked == nil { trouble[id] = nil; ask(id, knows); return false }
    // (a plain question said nothing of what stops: if there is something it is asked once more)
    let anyway = asked?.isEmpty == false
    (asks[id], trouble[id]) = (nil, nil)
    going.insert(id)
    defer { going.remove(id) }
    do { try await reach.sleep(id, anyway: anyway); return true } catch {
      if let why = Stir.read(error) { ask(id, why) } else { trouble[id] = Say.problem(error.localizedDescription) }
      return false
    }
  }
  public func ask(_ id: String, _ why: [Stir]) {
    asks[id] = why
    Task { try? await Task.sleep(for: .seconds(12)); if asks[id] == why { asks[id] = nil } }
  }
  public func leave(_ id: String) { (asks[id], trouble[id]) = (nil, nil) }
  /// true: it is awake, and its prompt is ready
  @discardableResult public func wake(_ id: String, _ reach: any Reaching) async -> Bool {
    trouble[id] = nil
    rousing.insert(id)
    defer { rousing.remove(id) }
    do {
      let w = try await reach.rouse(id)
      switch w.opened {
      case .ready, .signedOut: stands[id] = nil; return true
      case .trust, .asks: stands[id] = w; return false
      }
    } catch { trouble[id] = Say.problem(error.localizedDescription); return false }
  }
  /// A room of several, together
  public func wake(room ids: [String], _ reach: any Reaching) async {
    for i in ids { trouble[i] = nil; rousing.insert(i) }
    defer { rousing.subtract(ids) }
    do {
      let r = try await reach.rouse(room: ids)
      for (i, w) in r.up { switch w.opened { case .ready, .signedOut: stands[i] = nil; case .trust, .asks: stands[i] = w } }
      for (i, why) in r.wrong { trouble[i] = Say.problem(why) }
    } catch { for i in ids { trouble[i] = Say.problem(error.localizedDescription) } }
  }
  /// Claude Code asks whether it may trust the files there. No: its terminal goes again, and it sleeps on
  public func trust(_ id: String, _ yes: Bool, _ reach: any Reaching) async {
    guard let p = stands[id]?.pane else { return }
    stands[id] = nil
    do { if yes { try await reach.trust(p); await wake(id, reach) } else { try await reach.discard(p) } } catch { trouble[id] = Say.problem(error.localizedDescription) }
  }

  // ── words ──
  public static let moon = "moon.zzz", sun = "sun.max"
  public static var sleep: String { L("ให้หลับ", "Let it sleep") }
  public static var wake: String { L("ปลุก", "Wake") }
  public static var waking: String { L("กำลังปลุก…", "waking …") }
  public static func question(_ why: [Stir]) -> String {
    if why.isEmpty { return L("ให้หลับเลยไหม", "Let it sleep?") }
    let all = why.map { w in switch w { case .works: L("กำลังทำงานอยู่", "It is at work"); case .asks: L("กำลังรอคุณตอบ", "It asks you something"); case .bot: L("บอทของมันจะออฟไลน์", "Its bot goes offline") } }
    return (all.count > 1 ? L(all.joined(separator: " และ"), all[0] + ", and " + all.dropFirst().map { $0.prefix(1).lowercased() + $0.dropFirst() }.joined(separator: ", and ")) : all.first ?? "") + L(" ให้หลับเลยไหม", ". Let it sleep anyway?")
  }
  /// what an idle Claude Code holds, more or less: 0.37 GB (43 of them on one Mac, 31 Dec 2026). The sheet itself measures (Weigh.swift)
  public static func room(_ n: Int) -> String { let g = Double(n) * 0.37; return g < 0.95 ? L("ราว \(Int((g * 10).rounded()) * 100) MB", "about \(Int((g * 10).rounded()) * 100) MB") : L("ราว \(Int(g.rounded())) GB", "about \(Int(g.rounded())) GB") }
  /// "3 ชม."
  public static func since(_ ms: Double) -> String {
    let s = Date.now.timeIntervalSince1970 - ms / 1000
    return s < 60 ? L("เมื่อกี้", "just now") : s < 3600 ? L("\(Int(s / 60)) นาที", "\(Int(s / 60)) min") : s < 86400 ? L("\(Int(s / 3600)) ชม.", "\(Int(s / 3600)) h") : L("\(Int(s / 86400)) วัน", "\(Int(s / 86400)) d")
  }
}

extension OracleCore.Body {
  /// we let it sleep, and it can be woken. (Also one that is being woken just now)
  public var isAsleep: Bool { slept != nil && pane.isEmpty || isWaking }
  public var isWaking: Bool { status == "waking" }
}

extension OracleCore.Body {
  /// what one sees from here that would stop if it slept
  public var stirs: [Stir] { status == "blocked" ? [.asks] : status == "working" ? [.works] : [] }
  /// a message to it can take files along: also to one that we let sleep, for it wakes first
  public var takesFiles: Bool { !pane.isEmpty || slept != nil }
}

/// What a menu has for it: sleep, or awake again. The question before it sleeps stands in the menu itself
public struct RestItem: View {
  let b: OracleCore.Body, reach: any Reaching
  public init(_ b: OracleCore.Body, _ reach: any Reaching) { (self.b, self.reach) = (b, reach) }
  public var body: some View {
    if !reach.canRest(b.id) || b.isWaking { EmptyView() }
    else if b.pane.isEmpty { Button { Task { await Resting.shared.wake(b.id, reach) } } label: { Label(Resting.wake, systemImage: Resting.sun) } }
    else { Menu { Section(Resting.question(b.stirs)) { Button { Resting.shared.ask(b.id, b.stirs); Task { _ = await Resting.shared.sleep(b.id, reach, sure: true) } } label: { Label(Resting.sleep, systemImage: Resting.moon) } } } label: { Label(Resting.sleep, systemImage: Resting.moon) } }
  }
}

/// The line over the text field: the question before it sleeps, that it wakes, what it asks when it comes up, and for one that sleeps the way back. Nothing for everybody else
public struct RestNote<S: ButtonStyle>: View {
  let b: OracleCore.Body, reach: any Reaching, size: CGFloat, text: Color, soft: Color, alarm: Color, style: S
  public init(_ b: OracleCore.Body, _ reach: any Reaching, size: CGFloat, text: Color, soft: Color, alarm: Color, style: S) { (self.b, self.reach, self.size, self.text, self.soft, self.alarm, self.style) = (b, reach, size, text, soft, alarm, style) }
  public static func shows(_ b: OracleCore.Body) -> Bool { let r = Resting.shared; return b.slept != nil || b.isWaking || r.asks[b.id] != nil || r.stands[b.id] != nil || r.trouble[b.id] != nil || r.going.contains(b.id) }
  public var body: some View {
    let r = Resting.shared
    HStack(spacing: 10) {
      if b.isWaking || r.rousing.contains(b.id) { SpinArc(soft, width: 2, part: 0.7).frame(width: size, height: size); words(Resting.waking, text) }
      else if r.going.contains(b.id) { SpinArc(soft, width: 2, part: 0.7).frame(width: size, height: size); words(L("กำลังหลับ…", "falling asleep …"), text) }
      else if let w = r.stands[b.id] {
        if case .trust = w.opened {
          words(L("Claude Code ถามว่าเชื่อถือไฟล์ในโฟลเดอร์นี้ไหม", "Claude Code asks whether it may trust the files in this folder"), alarm)
          Button(L("เชื่อถือ", "Trust them")) { Task { await r.trust(b.id, true, reach) } }.buttonStyle(style); Button(L("ไม่", "No")) { Task { await r.trust(b.id, false, reach) } }.buttonStyle(style)
        } else { words(Say.problem("it did not wake"), alarm) }
      }
      else if let why = r.asks[b.id] { words(Resting.question(why), alarm); Button(Resting.sleep) { Task { _ = await r.sleep(b.id, reach) } }.buttonStyle(style) }
      else {
        if let t = r.trouble[b.id] { words(t, alarm) } else { Image(systemName: Resting.moon).font(.system(size: size - 1, weight: .medium)).foregroundStyle(soft); words(L("หลับอยู่", "It sleeps") + (b.slept.map { " · " + Resting.since($0) } ?? "") + L(" พิมพ์ถึงมันก็ตื่น", ". It wakes when you write"), text) }
        if b.pane.isEmpty { Button { Task { await r.wake(b.id, reach) } } label: { Label(Resting.wake, systemImage: Resting.sun) }.buttonStyle(style) }
      }
    }
  }
  private func words(_ s: String, _ c: Color) -> some View { Text(s).font(.system(size: size)).foregroundStyle(c).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
}
