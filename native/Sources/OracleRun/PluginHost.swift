import Foundation
import Observation
import OracleCore

// The plugins of this Mac: which there are, which are on, what each was allowed, and the versions that wait for a yes. Oracle One has it. An agent can put one in, take one out
// and switch one off; what stands under "only a press" below is called by the buttons of the app and by nothing else. How they are called is in HostCalls.swift.
// Those that come with the app (PluginOurs.swift) are read out of its own bundle at each start. One of them that wants nothing is never off: nobody has to say yes to it.
//
//   plugins/state.json                     what stands in `Kept`; a sum of it lies in the Keychain (PluginSeal.swift)
//   plugins/<id>/<first 12 of its hash>/   the files, as they were put in
//   plugins/_store/<id>.json               what it keeps; <id>.last.json: the same beside the version before
//   plugins/bells.json                     of whom the person wants to be reminded (PluginBells.swift)
//   plugins/today.json                     what each took today (PluginDays.swift)

@MainActor @Observable public final class PluginHost {
  /// which bytes, who says it put them in, and when (seconds since 1970)
  /// number: counted here, one for each program that came; nil: from before they were counted. file: it came as one file, and who that says made it
  public struct Version: Codable, Equatable, Sendable { public var hash: String, by: String, at: Int, number: Int? = nil, file: String? = nil }
  /// a call that ended badly, for the one who writes the plugin
  public struct Mistake: Codable, Equatable, Sendable { public var kind: PluginStop.Kind, why: String, trace: [String], at: Int }
  /// what the person has not looked at yet: a new one · a version that waits · one that went live by itself · switched off after its mistakes · switched off by an agent ·
  /// off because its files or its yes are not what they were
  public enum News: String, Codable, Sendable { case new, waits, changed, stopped, off, odd }
  /// one line for the person: what happened, and who did it
  public struct Line: Codable, Equatable, Sendable { public var news: News, by: String? }
  public struct Kept: Codable, Equatable, Sendable {
    public var now: Version
    public var isOn = false, granted: [Want] = []
    /// the person has said yes to `now` once
    public var hasYes = false
    /// a version that waits beside it; and the one before, for the way back, with what that was allowed
    public var next: Version?, last: Version?, lastGranted: [Want]?
    /// since when `now` is the one that works; and which version its maker was told of
    public var since: Int?, told: String?
    /// the person took a version back: from then on none goes live by itself
    public var asks = false
    /// in a row
    public var mistakes = 0, mistake: Mistake?
    /// The newest line that nobody has read, and those from before it. Each stays until the person has read it, or done something about it: so an agent cannot push one away with its next command
    public var news: News?, newsBy: String?, unread: [Line]?
    /// who called one of its tools last and changed something by it; and the number on its icon
    public var fed: PluginFed?, badge: Int?

    public var lines: [Line] {
      get { (news.map { [Line(news: $0, by: newsBy)] } ?? []) + (unread ?? []) }
      set { (news, newsBy, unread) = (newValue.first?.news, newValue.first?.by, newValue.count > 1 ? Array(newValue.dropFirst()) : nil) }
    }
    public func has(_ n: News) -> Bool { lines.contains { $0.news == n } }
    mutating func tell(_ n: News, by: String? = nil) { lines = [Line(news: n, by: by)] + lines.filter { $0.news != n } }
    mutating func read(_ all: Set<News>) { lines.removeAll { all.contains($0.news) } }
    /// the person has decided about it: only a version that still waits is left to say
    mutating func settle() { lines = lines.filter { $0.news == .waits && next != nil } }
    /// something was taken back: the number on its icon and its last sentence may have been made of that
    mutating func forget() { badge = nil; fed?.say = nil }
    /// Numbers out of a file that anybody can write, and with which something is calculated: they are what they can be
    mutating func tidy(_ now: Int) {
      func fine(_ v: inout Version) { v.number = v.number.map { min(1_000_000, max(0, $0)) } }
      fine(&self.now)
      if next != nil { fine(&next!) }
      if last != nil { fine(&last!) }
      (mistakes, badge) = (min(1000, max(0, mistakes)), badge.map { min(99, max(0, $0)) })
      if let at = fed?.at { fed!.at = min(now, max(0, at)) }
    }
  }
  /// what the app has to give: what a plugin may see, where a note goes, whose folder somebody asks from
  public struct Outside {
    public var sight: @MainActor () -> PluginSight, lang: @MainActor () -> String, maker: @MainActor (_ folder: String?) -> String
    /// written down in the name of the plugin. And how many it wrote within the last hour
    public var note: @MainActor (_ words: String, _ by: String) -> Note, notes: @MainActor (_ by: String) -> Int
    /// which symbols this Mac has; and a file that is not needed any more: to the Trash, or in a check away
    public var hasIcon: @Sendable (String) -> Bool, discard: (URL) -> Void
    /// Shows the card about one, out of the place where it was pressed (PluginAsk.at). Oracle One alone has it
    public var card: @MainActor (PluginAsk) -> PluginCard = { _ in PluginCard(up: false, why: "there is no card here") }
    /// whose card is on the screen; and whose page the person has just asked for on it
    public var carded: @MainActor () -> String? = { nil }, went: @MainActor () -> String? = { nil }
    /// how whoever put one in is called, for a file that goes to somebody else: its name, never where it lives
    public var name: @MainActor (_ by: String) -> String = { _ in "" }
    /// a device asks to be one that may say yes: show the person its card. What a wish means, in our words. And one was agreed to from a device
    public var binds: @MainActor () -> Void = {}, means: @MainActor (_ w: Want, _ passes: Bool, _ lang: String) -> String = { w, _, _ in w.rawValue }, agreed: @MainActor (_ id: String) -> Void = { _ in }
    public init(sight: @escaping @MainActor () -> PluginSight, lang: @escaping @MainActor () -> String, maker: @escaping @MainActor (String?) -> String, note: @escaping @MainActor (String, String) -> Note,
      notes: @escaping @MainActor (String) -> Int, hasIcon: @escaping @Sendable (String) -> Bool, discard: @escaping (URL) -> Void) { (self.sight, self.lang, self.maker, self.note, self.notes, self.hasIcon, self.discard) = (sight, lang, maker, note, notes, hasIcon, discard) }
  }
  /// one that is on, at work
  final class Live {
    let plugin: Plugin, seat: PluginSeat
    var kept: PluginStore, rev: Int, fed: Data?, views: [String: (at: Date, seen: PluginSeen)] = [:], calls: [Date] = []
    /// how its guest fares, as Oracle Desk said it last
    var fares: String?
    init(_ p: Plugin, _ s: PluginSeat, _ rev: Int) { (plugin, seat, kept, self.rev) = (p, s, s.store, rev) }
  }

  public private(set) var plugins: [String: Kept] = [:]
  /// may agents put one in
  public private(set) var mayAdd = true
  /// not before the socket is ours: two apps with one folder would write over each other
  public private(set) var isStarted = false
  /// the Keychain did not answer: then nothing is on, and nothing is written
  public private(set) var isShut = false
  public static let most = 30, badInARow = 3
  @ObservationIgnored public var outside: Outside
  /// the devices that may say yes, and the one that asks to be one (PluginHands.swift)
  public internal(set) var hands: [FarHand] = []
  public internal(set) var binding: Binding?
  @ObservationIgnored var words: [String: Word] = [:]
  @ObservationIgnored var quietUntil = Date.distantPast
  @ObservationIgnored var live: [String: Live] = [:]
  @ObservationIgnored private(set) var salt = ""
  /// the names of oracles and notes for each plugin (own); and what ours look like before the yes (sampled)
  @ObservationIgnored var ids: [String: String] = [:]
  @ObservationIgnored var samples: [String: (at: Date, seen: PluginSeen)] = [:]
  /// of whom the person wants to be reminded (PluginBells.swift)
  @ObservationIgnored var bells: [Bell] = []
  @ObservationIgnored private let folder: URL
  @ObservationIgnored private let seal: any PluginSeal
  @ObservationIgnored private var sealed: SealBook?
  @ObservationIgnored private var bytes: [String: Plugin] = [:]
  @ObservationIgnored private let box: URL?
  @ObservationIgnored private var ours: [String: Plugin] = [:]
  @ObservationIgnored private var days = PluginDays()
  @ObservationIgnored private var daysWritten = Date.distantPast
  @ObservationIgnored private var freshened = Date.distantPast
  @ObservationIgnored private var number = 0
  @ObservationIgnored private var isStarting = false
  @ObservationIgnored private var watch: Task<Void, Never>?
  private struct State: Codable {
    var mayAdd = true, salt = "", plugins: [String: Kept] = [:]
    init(mayAdd: Bool, salt: String, plugins: [String: Kept]) { (self.mayAdd, self.salt, self.plugins) = (mayAdd, salt, plugins) }
    /// One entry that this version cannot read, because a newer one wrote it, loses its yes and not its place: it is off, and the person is asked again
    init(from d: Decoder) throws {
      struct Now: Decodable { var now: Version }
      struct Entry: Decodable { var kept: Kept?; init(from d: Decoder) throws { kept = (try? Kept(from: d)) ?? (try? Now(from: d)).map { Kept(now: $0.now, news: .odd) } } }
      let c = try d.container(keyedBy: CodingKeys.self)
      (mayAdd, salt) = ((try? c.decode(Bool.self, forKey: .mayAdd)) ?? true, (try? c.decode(String.self, forKey: .salt)) ?? "")
      plugins = try c.decodeIfPresent([String: Entry].self, forKey: .plugins)?.compactMapValues(\.kept) ?? [:]
    }
  }

  /// ours: the folder with those that come with the app
  public init(folder: URL, seal: any PluginSeal, ours: URL? = nil, outside: Outside) { (self.folder, self.seal, self.box, self.outside) = (folder, seal, ours, outside) }

  // ── those that come with the app ──
  public func isOurs(_ id: String) -> Bool { ours[id] != nil }
  /// it came with the app and does something with nothing allowed: on from the first start, and the person can switch it off
  private func isReady(_ id: String) -> Bool { Plugin.ready.contains(id) }
  /// it came with the app and wants nothing: it is never off
  public func isFree(_ id: String) -> Bool { ours[id]?.about.wants.isEmpty == true }
  /// One of ours at the start. The bytes are ours, so a newer app brings a newer one without a question; what the person has said yes to stays that way, as long as nobody has changed it
  private func own(_ p: Plugin, _ was: Kept?, isSealed: Bool) -> Kept {
    bytes[p.hash] = p
    let now = Int(Date.now.timeIntervalSince1970), isFree = p.about.wants.isEmpty, isSame = was?.now.hash == p.hash
    var k = was ?? Kept(now: Version(hash: p.hash, by: "", at: now))
    k.now = Version(hash: p.hash, by: "", at: isSame ? k.now.at : now, number: isSame ? k.now.number ?? 1 : (k.now.number ?? 0) + 1)
    if !isSame { k.since = now }
    (k.next, k.last, k.lastGranted, k.asks) = (nil, nil, nil, false)
    if isFree { (k.isOn, k.hasYes, k.granted, k.mistakes, k.lines) = (true, true, [], 0, []) }
    // (at first, with nothing allowed. There is no yes to wait for: it can see and do as little as one that wants nothing)
    else if was == nil, isReady(p.id) { (k.isOn, k.hasYes, k.granted) = (true, true, (Plugin.given[p.id] ?? []).sorted()) }
    else if !isSealed { let hadYes = k.hasYes; k = Kept(now: k.now, news: hadYes ? .odd : nil) }
    else { k.granted = k.granted.filter { p.about.wants[$0] != nil }; k.read([.new, .waits, .changed]) }
    return k
  }

  // ── files ──
  private func files(_ id: String, _ v: Version) -> URL { folder.appending(path: "\(id)/\(v.hash.prefix(12))") }
  private func store(_ id: String, last: Bool = false) -> URL { folder.appending(path: "_store/\(id)\(last ? ".last" : "").json") }
  /// The bytes of a version. They stay in memory once they were read, and whenever they come from the disk their hash is made anew: other bytes are nobody's plugin
  public func plugin(_ id: String, _ v: Version) -> Plugin? {
    if let p = bytes[v.hash], p.id == id { return p }
    guard let p = try? Plugin.read(files(id, v), called: id), p.hash == v.hash else { return nil }
    bytes[v.hash] = p
    return p
  }
  /// where its files are, for the person
  public func place(_ id: String, _ v: Version) -> URL { isOurs(id) ? box!.appending(path: id) : files(id, v) }
  var bellFile: URL { folder.appending(path: "bells.json") }
  func write(_ d: Data, _ to: URL) {
    try? FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try? d.write(to: to, options: .atomic)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: to.path)
  }
  func keep(_ s: PluginStore, _ id: String) { write(s.data, store(id)) }
  private func stored(_ id: String) -> PluginStore { (try? JSONDecoder().decode(PluginStore.self, from: Data(contentsOf: store(id)))) ?? PluginStore() }
  /// Would what it keeps be emptied, if it were allowed only this from now on? The card says so before the press
  public func empties(_ id: String, allowed: Set<Want>) -> Bool { let s = live[id]?.kept ?? stored(id); return s.store != nil && s.allowed(allowed) != s }
  func save() {
    guard isStarted, !isShut else { return }
    let e = JSONEncoder(), book = SealBook(mayAdd: mayAdd, plugins: plugins.mapValues(SealBook.sum), hands: hands.isEmpty ? nil : hands)
    e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]
    // (what it said beside the face stands there for a moment, and is kept nowhere)
    if let d = try? e.encode(State(mayAdd: mayAdd, salt: salt, plugins: plugins.mapValues { var k = $0; k.fed?.say = nil; return k })) { write(d, folder.appending(path: "state.json")) }
    if book != sealed, let d = try? JSONEncoder().encode(book) { sealed = book; seal.write(d) }
  }
  /// versions nobody needs any more
  private func sweep(_ id: String) {
    let k = plugins[id], needed = Set([k?.now, k?.next, k?.last].compactMap { $0.map { String($0.hash.prefix(12)) } }), here = folder.appending(path: id)
    for n in (try? FileManager.default.contentsOfDirectory(atPath: here.path)) ?? [] where !needed.contains(n) { try? FileManager.default.removeItem(at: here.appending(path: n)) }
    if k?.last == nil { try? FileManager.default.removeItem(at: store(id, last: true)) }
    let hashes = Set(plugins.values.flatMap { [$0.now.hash, $0.next?.hash, $0.last?.hash].compactMap { $0 } })
    bytes = bytes.filter { hashes.contains($0.key) }
  }

  // ── the start ──
  /// Reads what was there. Only here is state.json read: whatever somebody writes into it later is written over
  public func start() async {
    guard !isStarted || isShut, !isStarting else { return }
    isStarting = true
    defer { isStarting = false }
    let (read, own) = await Task.detached { [seal, box] in (seal.read(), box.map(PluginOurs.read) ?? [:]) }.value
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let file = folder.appending(path: "state.json"), was = try? Data(contentsOf: file), s = was.flatMap { try? JSONDecoder().decode(State.self, from: $0) }
    isStarted = true
    isShut = read == .shut
    guard !isShut else { return }
    // (nothing of it could be read: it is written anew, and what was there stays beside it)
    if was != nil, s == nil { let old = folder.appending(path: "state.json.old"); try? FileManager.default.removeItem(at: old); try? FileManager.default.moveItem(at: file, to: old) }
    let book: SealBook? = if case .there(let d) = read { try? JSONDecoder().decode(SealBook.self, from: d) } else { nil }
    (sealed, salt, mayAdd, hands) = (book, s?.salt ?? "", book?.mayAdd ?? s?.mayAdd ?? true, book?.hands ?? [])
    if salt.isEmpty { salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) }).base64EncodedString() }
    number = Int(Date.now.timeIntervalSince1970)
    plugins = (s?.plugins ?? [:]).mapValues { var k = $0; k.tidy(number); return k }
    ours = own
    days = (try? Data(contentsOf: folder.appending(path: "today.json"))).flatMap { try? JSONDecoder().decode(PluginDays.self, from: $0) }.flatMap { $0.isReal ? $0 : nil } ?? PluginDays()
    for (id, p) in ours { let k = plugins[id]; plugins[id] = self.own(p, k, isSealed: k.map { book?.plugins[id] == SealBook.sum($0) } ?? true) }
    for (id, k) in plugins where ours[id] == nil {
      // (its name becomes a path)
      guard id.wholeMatch(of: /[a-z][a-z0-9-]{1,23}/) != nil, k.now.hash.wholeMatch(of: /[0-9a-f]{64}/) != nil, plugin(id, k.now) != nil else {
        if id.wholeMatch(of: /[a-z][a-z0-9-]{1,23}/) != nil, let n = k.next, plugin(id, n) != nil { plugins[id] = Kept(now: n, news: .odd) } else { plugins[id] = nil }
        continue
      }
      if book?.plugins[id] == SealBook.sum(k) { if let n = k.next, plugin(id, n) == nil { plugins[id]!.next = nil } } else { plugins[id] = Kept(now: k.now, news: k.hasYes || k.isOn ? .odd : k.news ?? .new, newsBy: k.newsBy) }
    }
    for id in plugins.keys { sweep(id); if plugins[id]!.isOn { wake(id) } }
    save()
    bells = (try? JSONDecoder().decode([Bell].self, from: Data(contentsOf: bellFile))) ?? []
    // when an oracle began to wait is known only to whoever looks at that moment, also while no page is open
    watch = Task { [weak self] in while !Task.isCancelled { guard let self else { return }; let s = !bells.isEmpty || live.values.contains(where: { $0.seat.granted.contains(.agents) }) ? outside.sight() : nil; if let s { ring(s) }; looked?(s); try? await Task.sleep(for: .seconds(5)) } }
  }
  /// After each look at the oracles, every five seconds: for the one on the screen, which so needs no look of its own. nil: nobody here may see them
  @ObservationIgnored public var looked: (@MainActor (PluginSight?) -> Void)?
  /// What those on the screen do now, by their chats (MascotEyes.swift): a device hears that something is new
  @ObservationIgnored public var glances: [ChatID: Glance] = [:] { didSet { if glances != oldValue { _ = next() } } }
  /// when somebody asked last who stands on the screen
  @ObservationIgnored public internal(set) var deviceLooked = Date.distantPast
  /// which one stands on the screen: one that came with the app and is on
  public var onScreen: String? { live.filter { isOurs($0.key) && $0.value.plugin.about.places.contains(.screen) }.keys.sorted().first }
  func next() -> Int { number += 1; return number }
  /// For a device beside this Mac: another number when there may be something else to see. Only a device asks for it, and then nobody else may be looking at the oracles: so it looks, now and then
  public var mark: Int {
    if -freshened.timeIntervalSinceNow > 5 { freshened = .now; freshen() }
    return number
  }
  // ── today ──
  public func today(_ id: String) -> PluginDay? { days.of(id) }
  public func heavy(_ id: String) -> PluginHeavy? { days.heavy(id) }
  func count(_ id: String, _ what: (inout PluginDay) -> Void) {
    days.add(id, what)
    // (it may lose a few minutes. That is better than a file written all day)
    if -daysWritten.timeIntervalSinceNow > 300 { daysWritten = .now; if let d = try? JSONEncoder().encode(days) { write(d, folder.appending(path: "today.json")) } }
  }
  /// at work, with what it was allowed now. A store that was written with more is empty from here on, on the disk, too
  private func wake(_ id: String) {
    let old = live.removeValue(forKey: id)
    old?.seat.stop()
    guard let k = plugins[id], k.isOn, let p = plugin(id, k.now) else { return }
    let was = stored(id), seat = PluginSeat(p, granted: Set(k.granted), store: was)
    seat.hasIcon = outside.hasIcon
    if seat.store != was { keep(seat.store, id) }
    live[id] = Live(p, seat, next())
  }
  private func set(_ id: String, _ k: Kept?) { _ = next(); plugins[id] = k; wake(id); sweep(id); save() }

  // ── what an agent can do ──
  /// Checked, copied and off, until the person says yes. A new version takes the place of the old one only when it says the same of itself, may see and do nothing, and the same
  /// oracle put it in; every other one waits beside it. The program is only ever read in a runner
  /// file: it came as one file, and who that says made it. calls: which version it calls itself
  public func add(_ p: Plugin, by: String, file: String? = nil, calls: Int? = nil) async throws -> String {
    func may() throws {
      guard !Plugin.ours.contains(p.id) else { throw PluginRefused("\"\(p.id)\" comes with Oracle One itself, and nobody puts another one in its place. Call yours something else") }
      guard !p.about.places.contains(.screen) else { throw PluginRefused("places: on the screen stands only what comes with Oracle One itself") }
      guard isStarted, !isShut else { throw PluginRefused("plugins do not run now: Oracle One cannot read its Keychain item") }
      guard mayAdd else { throw PluginRefused("the person does not let agents put plugins in (Oracle One, Settings, Apps)") }
      guard plugins[p.id] != nil || plugins.keys.count(where: { !isOurs($0) }) < Self.most else { throw PluginRefused("there are \(Self.most) plugins already. One has to go first") }
    }
    try may()
    _ = try await PluginSeat(p).run { try $0.look() }
    try may()
    let was = plugins[p.id], v = Version(hash: p.hash, by: by, at: Int(Date.now.timeIntervalSince1970), number: 1 + ([was?.now, was?.next, was?.last].compactMap { $0?.number }.max() ?? 0), file: file.map { PluginAbout.poses($0) == nil ? PluginText.short($0) : "" })
    let yes = "The person looks at it and says yes, or not" + (calls.flatMap { c in was?.now.number.map { c < $0 } } == true ? ". (The file calls itself version \(calls!), and version \(was!.now.number!) is there: it may be an older one)" : "")
      + (p.guestPlaces.contains(.page) ? ". Then one opens its page in Apps in Oracle Desk, and the first time macOS asks the person once more" : "")
    if let k = plugins[p.id] {
      if k.now.hash == p.hash { return "\(p.id) \(p.short) is there already, \(k.isOn ? "switched on" : k.hasYes ? "switched off" : "and waits for the person")" }
      if k.next?.hash == p.hash { return "\(p.id) \(p.short) is there already, and waits for the person" }
    }
    let to = files(p.id, v)
    try? FileManager.default.removeItem(at: to)
    do { try p.write(to) } catch { throw PluginRefused("it could not be written down: \(error.localizedDescription)") }
    bytes[p.hash] = p
    guard var k = plugins[p.id], k.hasYes else {
      var n = Kept(now: v)
      // (that the one before was changed from outside is not hidden by a newer one)
      if plugins[p.id]?.has(.odd) == true { n.tell(.odd) }
      n.tell(.new, by: by)
      set(p.id, n)
      return "\(p.id) \(p.short) is in Oracle One, switched off. \(yes)"
    }
    if k.isOn, !k.asks, let old = plugin(p.id, k.now), file == nil, p.follows(old, granted: Set(k.granted), sameMaker: !by.isEmpty && k.now.by == by) {
      keepLast(p.id, &k)
      (k.now, k.mistakes, k.mistake, k.since) = (v, 0, nil, v.at)
      k.tell(.changed, by: by)
      set(p.id, k)
      return "\(p.id) \(p.short) is live: plugin.json is the same, and it may see and do nothing. The person can take it back"
    }
    k.next = v
    k.tell(.waits, by: by)
    plugins[p.id] = k
    _ = next(); sweep(p.id); save()
    return "\(p.id) \(p.short) waits beside the one that is there\(k.asks ? ", because the person took a version back once: since then each one waits" : ""). \(yes)"
  }
  /// for a made-up run: there without a question, also under a name of ours
  func put(_ p: Plugin, by: String) async {
    guard plugins[p.id] == nil, (try? p.write(files(p.id, Version(hash: p.hash, by: by, at: 0)))) != nil else { return }
    bytes[p.hash] = p
    set(p.id, Kept(now: Version(hash: p.hash, by: by, at: Int(Date.now.timeIntervalSince1970), number: 1), news: .new, newsBy: by))
  }
  /// What works now becomes the version before: its files stay, with what it keeps and what it was allowed. Not one that went live by itself and that nobody has looked at yet: the way back
  /// leads to the one the person knows
  private func keepLast(_ id: String, _ k: inout Kept) {
    guard !k.has(.changed) || k.last == nil else { return }
    (k.last, k.lastGranted) = (k.now, k.granted)
    try? FileManager.default.removeItem(at: store(id, last: true))
    try? FileManager.default.copyItem(at: store(id), to: store(id, last: true))
  }
  /// Off at once, also for a call that runs. by: the agent that asked for it; nil: the person. One that is never off stays as it is
  public func off(_ id: String, by: String? = nil) { if !isFree(id) { off(id, .off, by) } }
  private func off(_ id: String, _ news: News, _ by: String? = nil) {
    guard var k = plugins[id], k.isOn else { return }
    k.isOn = false
    if news != .off || by != nil { k.tell(news, by: by) } else { k.read([.changed]) }
    set(id, k)
  }
  /// its files and its store go to the Trash. (Ours lie in the app, and go with it)
  public func remove(_ id: String) {
    guard plugins[id] != nil, !isOurs(id) else { return }
    days.forget(id)
    live.removeValue(forKey: id)?.seat.stop()
    for f in [folder.appending(path: id), store(id)] where FileManager.default.fileExists(atPath: f.path) { outside.discard(f) }
    try? FileManager.default.removeItem(at: store(id, last: true))
    set(id, nil)
  }

  // ── only a press ──
  /// one that was taken out a moment ago, with everything that belongs to it
  public struct Gone { public let id: String, name: PluginWords, about: PluginAbout; fileprivate let kept: Kept, versions: [Plugin], store: Data?, last: Data? }
  public func takeOut(_ id: String) -> Gone? {
    guard !isOurs(id), let k = plugins[id], let p = plugin(id, k.now) else { return nil }
    let g = Gone(id: id, name: p.about.name, about: p.about, kept: k, versions: [k.now, k.next, k.last].compactMap { $0.flatMap { plugin(id, $0) } }, store: try? Data(contentsOf: store(id)), last: try? Data(contentsOf: store(id, last: true)))
    remove(id)
    return g
  }
  /// as it was. Not when another one has come under its name meanwhile
  public func bringBack(_ g: Gone) {
    guard isStarted, !isShut, plugins[g.id] == nil else { return }
    for (v, p) in [g.kept.now, g.kept.next, g.kept.last].compactMap({ v in v.flatMap { v in g.versions.first { $0.hash == v.hash }.map { (v, $0) } } }) { try? p.write(files(g.id, v)); bytes[p.hash] = p }
    if let d = g.store { write(d, store(g.id)) }
    if let d = g.last { write(d, store(g.id, last: true)) }
    set(g.id, g.kept)
  }
  /// The yes. It carries the hash its sheet was drawn from. false: another version has come since, and nothing has happened
  public func switchOn(_ id: String, hash: String, granted: Set<Want>) -> Bool {
    guard isStarted, !isShut, var k = plugins[id] else { return false }
    guard let v = [k.next, k.now].compactMap({ $0 }).first(where: { $0.hash == hash }), let p = plugin(id, v) else { return false }
    if v != k.now || !k.hasYes { k.since = Int(Date.now.timeIntervalSince1970) }
    let isSame = v == k.now
    if !isSame { keepLast(id, &k); (k.now, k.next) = (v, nil) }
    let gone = Set(k.granted).subtracting(granted)
    (k.isOn, k.hasYes, k.granted, k.mistakes, k.mistake) = (true, true, granted.intersection(p.about.wants.keys).sorted(), 0, nil)
    if !gone.isEmpty { k.forget() }
    // (as in `allow`: what is taken back does not come again with the version before)
    if isSame, !gone.isEmpty { k.lastGranted?.removeAll(where: gone.contains); empty(id, k) }
    k.settle()
    set(id, k)
    return true
  }
  /// On again as it was, with what it was allowed: the yes to these bytes is there already. (A line that another program came by itself stays: here nobody has looked at it)
  public func resume(_ id: String, hash: String) {
    guard isStarted, !isShut, var k = plugins[id], k.hasYes, k.now.hash == hash else { return }
    (k.isOn, k.mistakes, k.mistake) = (true, 0, nil)
    k.read([.off, .stopped])
    set(id, k)
  }
  /// one permission more, or one less
  public func allow(_ id: String, hash: String, _ w: Want, _ on: Bool) {
    guard var k = plugins[id], k.hasYes, k.now.hash == hash, let p = plugin(id, k.now), p.about.wants[w] != nil else { return }
    k.granted = Set(k.granted).symmetricDifference(k.granted.contains(w) == on ? [] : [w]).sorted()
    // (what is taken back does not come again with the version before)
    if !on { k.lastGranted?.removeAll { $0 == w }; k.forget(); empty(id, k) }
    k.read([.changed])
    set(id, k)
  }
  /// the store beside the version before, when it was written with something that this one was allowed then and is not any more
  private func empty(_ id: String, _ k: Kept) {
    let f = store(id, last: true)
    guard let s = (try? Data(contentsOf: f)).flatMap({ try? JSONDecoder().decode(PluginStore.self, from: $0) }) else { return }
    let left = s.allowed(Set(k.lastGranted ?? []))
    if left != s { write(left.data, f) }
  }
  /// back to the version before, with the store it had and what it was allowed. None goes live by itself from now on
  public func takeBack(_ id: String) {
    guard var k = plugins[id], let l = k.last, plugin(id, l) != nil else { return }
    if !Set(k.granted).isSubset(of: k.lastGranted ?? []) { k.forget() }
    (k.isOn, k.granted, k.since) = (true, k.lastGranted ?? [], Int(Date.now.timeIntervalSince1970))
    (k.now, k.last, k.lastGranted, k.asks, k.mistakes, k.mistake) = (l, nil, nil, true, 0, nil)
    k.settle()
    try? FileManager.default.removeItem(at: store(id))
    try? FileManager.default.copyItem(at: store(id, last: true), to: store(id))
    set(id, k)
  }
  /// this version is not wanted. (One that came since is another one, and goes on waiting)
  public func refuse(_ id: String, hash: String) {
    guard var k = plugins[id], k.next?.hash == hash else { return }
    k.next = nil
    k.read([.waits])
    plugins[id] = k
    sweep(id); save()
  }
  /// these lines about it were read
  public func seen(_ id: String, _ all: Set<News>) {
    guard var k = plugins[id], k.lines.contains(where: { all.contains($0.news) }) else { return }
    k.read(all)
    plugins[id] = k
    save()
  }
  /// Its maker hears once of each version that it is on. true: not yet, and from now on it has
  public func tells(_ id: String) -> Bool {
    guard var k = plugins[id], k.isOn, !isOurs(id), k.told != k.now.hash else { return false }
    k.told = k.now.hash
    plugins[id] = k
    save()
    return true
  }
  public func allowAdding(_ on: Bool) { guard !isShut else { return }; mayAdd = on; save() }

  // ── mistakes ──
  /// One that broke more than itself is off at once, any other after three in a row
  func count(_ id: String, _ l: Live, _ e: PluginStop) {
    guard e.counts, live[id] === l, var k = plugins[id] else { return }
    k.mistakes += 1
    k.mistake = Mistake(kind: e.kind, why: e.why, trace: e.trace, at: Int(Date.now.timeIntervalSince1970))
    plugins[id] = k
    if e.isGrave || k.mistakes >= Self.badInARow { off(id, .stopped) } else { save() }
  }
  /// a tool changed what it keeps, or it said which number stands on its icon
  func told(_ id: String, _ fed: PluginFed?, badge: Int?) {
    guard var k = plugins[id], fed != nil || badge != nil else { return }
    if let fed { k.fed = fed }
    if let badge { k.badge = badge == 0 ? nil : badge }
    if k != plugins[id] { plugins[id] = k; _ = next(); save() }
  }
  func fine(_ id: String) { if plugins[id]?.mistakes ?? 0 > 0 { plugins[id]!.mistakes = 0; save() } }
}
