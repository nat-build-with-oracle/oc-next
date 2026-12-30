import Foundation
import OracleCore

/// A plugin at work: its program, what it was granted, what it keeps, and the last thing it showed. `desk plugin try` and the app use the same one, so what a try says is true
/// in the app. Everything in it waits for the program: `run` calls it from an app, on a queue of its own and one call after another
public final class PluginSeat: @unchecked Sendable {
  public let plugin: Plugin
  /// written down by whoever has this seat, after each call that changed it
  public private(set) var store: PluginStore
  /// what the person said yes to. Taking one back empties a store that was written with it
  public var granted: Set<Want> { didSet { store = store.allowed(granted) } }
  /// What stands in each place now, in a tile for each size, and in each language it was asked for: a Mac and an iPad may have two. A press counts when its button stands here
  private var shown: [String: Parts] = [:]
  /// and what a face of its own may say there with a value of its own
  private var free: [String: Set<String>] = [:]
  /// (in the menu of an oracle for each of them)
  private static func key(_ p: PluginPlace, _ s: PackSize?, _ w: PluginWorld) -> String { "\(p.rawValue) \(s?.rawValue ?? "") \(w.lang)" + (p == .oracle ? " \(w.oracle?.agent.id ?? "")" : "") }
  /// which symbols this Mac has
  public var hasIcon: @Sendable (String) -> Bool = { _ in true }
  private let bench = Bench(), queue = DispatchQueue(label: "plugin", qos: .userInitiated)
  public init(_ plugin: Plugin, granted: Set<Want> = [], store: PluginStore = PluginStore()) {
    (self.plugin, self.granted) = (plugin, granted.intersection(plugin.about.wants.keys))
    self.store = store.allowed(self.granted)
  }
  public func run<T: Sendable>(_ go: @escaping @Sendable (PluginSeat) throws -> T) async throws -> T {
    try await withCheckedThrowingContinuation { c in queue.async { c.resume(with: Result { try go(self) }) } }
  }
  /// It was switched off: a call that runs is given up at once, those behind it do not begin, and this seat is never used again
  public func stop() { bench.end() }

  /// Reads the program and looks at what it imports and exports, without a call. Never in the app itself: a small file can take gigabytes to read
  @discardableResult public func look() throws -> PluginCost { try ask(Ask(limits: .look, look: true), Data()).1 }

  public func tool(_ name: String, _ input: JSON, _ world: PluginWorld) throws -> (answer: PluginAnswer, cost: PluginCost) {
    guard let t = plugin.about.tools.first(where: { $0.name == name }) else { throw PluginRefused("\(plugin.id) has no tool \(PluginText.short(name)); it has \(plugin.about.tools.isEmpty ? "none" : plugin.about.tools.map(\.name).joined(separator: ", "))") }
    if let w = PluginInput.wrong(input, t.input) { throw PluginRefused(w) }
    let (d, cost) = try call("tool", ["tool": .string(name), "input": input], .tool, world), a = try PluginAnswer(tool: d)
    try keep(a)
    return (a, cost)
  }
  /// isRow: only the word at the right of its line in the menu of an oracle, and there is nothing to press in that
  public func view(_ place: PluginPlace, _ world: PluginWorld, size: PackSize? = nil, isRow: Bool = false) throws -> (answer: PluginAnswer, cost: PluginCost) {
    try stands(place)
    let (d, cost) = try call("view", at(place, size, world, isRow: isRow), .look, world), k = Self.key(place, size, world)
    let a = try PluginAnswer(view: d, now: world.now, agents: granted.contains(.agents) ? Set(world.agents.map(\.id)) : nil, place: place, isRow: isRow, hasIcon: hasIcon)
    if isRow { return (a, cost) }
    // (whoever goes through many menus leaves their views behind)
    if shown.count > 60 { (shown, free) = ([:], [:]) }
    (shown[k], free[k]) = (a.view ?? Parts(), plugin.draws(place) ? a.presses : [])
    return (a, cost)
  }
  /// `answer.notes` are for whoever has this seat: written down in the name of the plugin, as tasks that no AI reads
  public func press(_ place: PluginPlace, _ press: String, _ value: String, _ world: PluginWorld, size: PackSize? = nil) throws -> (answer: PluginAnswer, cost: PluginCost) {
    try stands(place)
    let k = Self.key(place, size, world)
    if shown[k] == nil { _ = try view(place, world, size: size) }
    let own = free[k] ?? []
    guard let v = shown[k]?.takes(press, value) ?? (own.contains(press) && value.count <= PluginAnswer.longestValue ? value : nil) else {
      throw PluginRefused("no button \(PluginText.short(press))\(value.isEmpty ? "" : " with value \(PluginText.short(value))"); there are: \(shown[k]?.pressable ?? "none")" + (own.isEmpty ? "" : "; guest.swift may say: " + own.sorted().map { PluginText.short($0) }.joined(separator: ", ")))
    }
    let (d, cost) = try call("press", at(place, size, world).merging(["press": .string(press), "value": .string(v)]) { $1 }, .look, world), a = try PluginAnswer(press: d, granted: granted, oracle: place == .oracle && world.oracle != nil, now: world.now.timeIntervalSince1970)
    try keep(a, of: world.oracle?.agent.id)
    return (a, cost)
  }

  /// The calls of its `sample`, one after the other, on a store of their own that is thrown away with this seat: so one sees what it will look like. The numbers are made up
  public func sample(_ world: PluginWorld) throws { for s in plugin.about.sample { _ = try tool(s.tool, s.input, world) } }

  private func at(_ p: PluginPlace, _ s: PackSize?, _ w: PluginWorld, isRow: Bool = false) -> [String: JSON] {
    var o: [String: JSON] = ["place": .string(p.rawValue)]
    if p == .tile, let s { o["size"] = .string(s.rawValue) }
    if p == .oracle { o["size"] = .string(isRow ? "row" : "open"); if granted.contains(.oracle), let id = w.oracle?.agent.id, let own = store.own?[id] { o["own"] = own } }
    return o
  }
  private func stands(_ p: PluginPlace) throws { guard plugin.about.places.contains(p) else { throw PluginRefused("\(plugin.id) does not stand in \(p.rawValue); it has \(plugin.about.places.isEmpty ? "no place" : plugin.about.places.map(\.rawValue).joined(separator: ", "))") } }
  /// of: whose menu it was pressed in. All it keeps together has the room of one store
  private func keep(_ a: PluginAnswer, of: String? = nil) throws {
    var s = store
    if let new = a.store { s.store = new }
    if let new = a.own, let of { s.own = (s.own ?? [:]).filter { $0.key != of }.merging(new.map { [of: $0] } ?? [:]) { $1 } }
    guard s != store else { return }
    s = PluginStore(s.store, under: s.store == nil && (s.own ?? [:]).isEmpty ? [] : granted, own: s.own)
    guard s.data.count <= PluginStore.most + 4096 else { throw PluginStop(.answer, "what it keeps for all oracles together is larger than 256 KB") }
    store = s
  }
  private func call(_ what: String, _ more: [String: JSON], _ limits: PluginLimits, _ world: PluginWorld) throws -> (Data, PluginCost) {
    let input = world.fields(Set(plugin.about.wants.keys), granted, store.store).merging(more) { $1 }.merging(["call": .string(what)]) { $1 }
    return try ask(Ask(limits: limits), JSON.object(input).data)
  }
  private func ask(_ a: Ask, _ input: Data) throws -> (Data, PluginCost) {
    let (s, out) = try bench.run(a, plugin.wasm, input)
    // (names in it are the plugin's own words)
    if let k = s.kind { throw PluginStop(k, PluginText.short(s.why, most: 300), s.trace.map { PluginText.short($0, most: 120) }) }
    return (out, s.cost)
  }
  /// for the checks: what a runner can reach, and its process
  public func reach(_ path: String) throws -> String { String(decoding: try bench.run(Ask(limits: .look, peek: path)).1, as: UTF8.self) }
  public var process: pid_t { bench.process }
}
