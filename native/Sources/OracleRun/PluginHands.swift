import Foundation
import OracleCore

// The Mac's half of a yes from a device (PluginFar.swift). A device asks once to be allowed; the person compares six figures and presses Allow in Oracle One. After that it can ask what waits, and
// say yes with a signature that its chip gives for a finger or a face.

extension PluginHost {
  /// a device that asks to be one that may
  public struct Binding: Equatable, Sendable { public var hand: FarHand, word: String, until: Date; public var code: String { FarYes.code(word, hand.key) } }
  /// one word of ours, for one yes
  struct Word { var hand: String, id: String, hash: String, until: Date }
  public static let bindsFor = 180.0, wordFor = 120.0, mostHands = 12
  private static func fresh() -> String { (0..<32).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined() }

  func hand(_ q: PluginAsk, lang: String) throws -> Data {
    let e = JSONEncoder(), now = Date.now
    e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    func no(_ n: FarNo) -> PluginRefused { PluginRefused(n.rawValue) }
    if let b = binding, b.until < now { binding = nil }
    words = words.filter { $0.value.until > now }
    switch q.do {
    case "bind":
      guard let k = q.key, let h = FarHand(key: k, name: PluginText.short(q.name ?? "iPad", most: 40), at: Int(now.timeIntervalSince1970)) else { throw PluginRefused("not understood") }
      if hands.contains(where: { $0.id == h.id }) { return try e.encode(FarBound(.yes)) }
      // (asked again by the same one: the card and its figures stay)
      if let b = binding { guard b.hand.id == h.id else { throw no(.busy) }; return try e.encode(FarBound(.asks, word: b.word)) }
      guard now > quietUntil, hands.count < Self.mostHands else { throw no(.busy) }
      let b = Binding(hand: h, word: Self.fresh(), until: now + Self.bindsFor)
      binding = b
      outside.binds()
      return try e.encode(FarBound(.asks, word: b.word))
    case "bound":
      if hands.contains(where: { $0.id == q.hand }) { return try e.encode(FarBound(.yes)) }
      return try e.encode(FarBound(binding?.hand.id == q.hand ? .asks : .no))
    case "offer":
      guard let h = hands.first(where: { $0.id == q.hand }) else { throw no(.stranger) }
      let (v, p, k) = try waits(q.id ?? "")
      let w = Self.fresh()
      if words.count > 20 { words = [:] }
      words[w] = Word(hand: h.id, id: p.id, hash: v.hash, until: now + Self.wordFor)
      let had = k.hasYes ? Set(k.granted) : isOurs(p.id) ? Set(p.about.wants.keys) : []
      return try e.encode(PluginOffer(id: p.id, hash: v.hash, number: v.number, word: w,
        asks: p.about.wants.sorted { $0.key < $1.key }.map { PluginOffer.Asked($0.key, words: outside.means($0.key, !p.about.tools.isEmpty, lang), reason: $0.value.said(lang), isOn: had.contains($0.key)) },
        tools: p.about.tools.map { PluginOffer.Tool(name: $0.name, about: $0.about) }))
    case "say":
      guard let i = hands.firstIndex(where: { $0.id == q.hand }) else { throw no(.stranger) }
      // (used up, whatever comes of it)
      guard let word = q.word, let w = words.removeValue(forKey: word), w.hand == hands[i].id, w.id == q.id, w.hash == q.hash else { throw no(.late) }
      let granted = q.granted ?? []
      guard let s = q.sign, hands[i].signed(FarYes.said(word, w.id, w.hash, granted), s) else { throw no(.stranger) }
      let (v, p, _) = try waits(w.id)
      guard v.hash == w.hash, Set(granted).isSubset(of: p.about.wants.keys) else { throw no(.changed) }
      hands[i].last = Int(now.timeIntervalSince1970)
      guard switchOn(w.id, hash: w.hash, granted: Set(granted)) else { throw no(.changed) }
      outside.agreed(w.id)
      return JSON.object(["ok": .bool(true)]).data
    default: throw PluginRefused("not understood")
    }
  }
  /// what a yes would be for: the newer one that waits, else this one when it is off. Never one that brings Swift for the Mac
  private func waits(_ id: String) throws -> (Version, Plugin, Kept) {
    guard let k = plugins[id], let v = k.next ?? (k.isOn ? nil : k.now), let p = plugin(id, v) else { throw PluginRefused(FarNo.nothing.rawValue) }
    guard GuestFiles(p) == nil else { throw PluginRefused(FarNo.mac.rawValue) }
    return (v, p, k)
  }
  // ── pressed in Oracle One ──
  /// word: the one the card was drawn with
  public func bind(_ word: String, _ yes: Bool) {
    guard isStarted, !isShut, let b = binding, b.word == word else { return }
    binding = nil
    guard yes, b.until > .now else { quietUntil = .now + 60; return }
    hands.append(b.hand); save()
  }
  public func drop(hand id: String) { hands.removeAll { $0.id == id }; words = words.filter { $0.value.hand != id }; save() }
  public func dropHands() { (hands, words, binding) = ([], [:], nil); save() }
}
