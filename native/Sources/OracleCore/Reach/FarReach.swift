import Foundation
import Observation

/// Every place at once, seen from an iPad or an iPhone: the Oracle One of a Mac goes there, and this one asks it (Door). What the list shows
/// comes by itself, over one line that stays open; a chat is read, and words are sent, when somebody asks for it.
public final class FarReach: Reaching, @unchecked Sendable {
  /// the large files that went to the Mac: to the computer of an oracle they may need a long time
  let large = Names()
  public let board = ReachBoard()
  let line: HTTPPurr
  /// where the pictures of the oracles are kept
  private let folder: URL
  private let lock = NSLock()
  private var herd = Herd()
  private var rest: Set<String> = []
  private var asks: [WireApproval] = []
  private var works: [String: DoorWork] = [:]
  /// when the terminals that ask something were looked at last
  private var lookedAgain = Date.distantPast
  private var faces: [String: Face] = [:], pictures: [String: String] = [:]
  /// what was read of the chats that were open, so that only what is new has to come; the last one asked for is the last. size: about, in bytes
  private struct Talk { var id: String; var bytes: Int; var etag: String?; var messages: [WireMessage]; var size = 0 }
  private var talks: [Talk] = []
  /// the questions as they were read last: an answer says which one it is for
  private var menus: [String: WireMenu] = [:]
  /// what the Mac was not told yet, because it did not answer
  private var owed = DoorDone()
  /// Notes that were written or changed here, by id, and whether the reader was: the Mac does not have them yet. They are kept on the disk, because somebody may write
  /// something down without a line and end the app. The words themselves stand in notes.json
  private struct Unsent: Codable, Equatable { var notes: Set<String> = []; var reader = false; var deeds: [SlateDeed]? }
  private var unsent = Unsent() { didSet { if unsent != oldValue, let unsentFile { try? JSONEncoder().encode(unsent).write(to: unsentFile, options: .atomic) } } }
  private var unsentFile: URL?
  /// the Mac at the other end of the line knows what a note is. An older one would say yes to it and forget it
  private var takesNotes = false, isSending = false
  /// the same for what was done on a canvas
  private var takesDeeds = false, isTelling = false
  private var wants: [String: Int] = [:]
  /// the chats that the Mac has open to friends
  private let told = FarShares()
  /// this app shows plugins, and the Mac tells it when something of them is another one
  private let showsPlugins: Bool
  @MainActor private weak var store: OracleStore?

  public init(base: URL, token: String?, folder: URL, plugins: Bool = false) { line = HTTPPurr(base: base, token: token, seals: true); self.folder = folder; showsPlugins = plugins }
  /// whose lists it fills
  @MainActor public func fills(_ s: OracleStore) {
    store = s
    // read, pinned or written here: the Mac hears of it, and so does every other device
    s.files.onChange = { [weak self] old, new in
      var d = DoorDone()
      let marks = new.marks.filter { $0.key.hasPrefix("s:") && old.marks[$0.key] != $0.value }, on = Set(new.pinned), was = Set(old.pinned)
      if !marks.isEmpty { d.marks = marks }
      if on != was { d.pins = Dictionary(uniqueKeysWithValues: on.symmetricDifference(was).map { ($0, on.contains($0)) }) }
      if new.pinned != old.pinned { d.order = new.pinned }
      self?.tell(d)
    }
    s.files.onTitle = { [weak self] in self?.tell(DoorDone(titles: $0)) }
    s.files.onTalk = { [weak self] in self?.tell(DoorDone(talked: $0)) }
    s.files.onWrote = { [weak self] in self?.tell(DoorDone(written: $0)) }
    let kept = s.files.folder.appending(path: "unsent.json")
    lock.withLock { unsent = (try? JSONDecoder().decode(Unsent.self, from: Data(contentsOf: kept))) ?? Unsent(); unsentFile = kept }
    s.files.onNote = { [weak self] new, reader in
      guard let self else { return }
      lock.withLock { self.unsent.notes.formUnion(new.map(\.id)); if reader != nil { self.unsent.reader = true } }
      Task { await self.sendNotes() }
    }
    s.files.onDeed = { [weak self] d in
      guard let self else { return }
      lock.withLock { self.unsent.deeds = (self.unsent.deeds ?? []) + [d] }
      Task { await self.sendDeeds() }
    }
  }
  /// One after the other, so that an older version never arrives behind a newer one. What does not arrive goes out with the next line
  @MainActor private func sendNotes() async {
    guard let files = store?.files, lock.withLock({ let may = takesNotes && !isSending; if may { isSending = true }; return may }) else { return }
    defer { lock.withLock { isSending = false } }
    while true {
      let now = lock.withLock { unsent }
      // (the Mac takes two million bytes at once)
      let some = now.notes.compactMap { files.notes[$0] }.sorted { $0.at < $1.at }.prefix(12), reader = now.reader ? files.reader ?? "" : nil
      guard lock.withLock({ takesNotes }), !some.isEmpty || reader != nil else {
        // those that are left are not here any more, either
        if lock.withLock({ takesNotes }) { lock.withLock { unsent.notes.subtract(now.notes.filter { files.notes[$0] == nil }) } }
        return
      }
      do { try await line.post("/one/done", DoorDone(notes: some.isEmpty ? nil : Array(some), reader: reader)) } catch { return }
      // (one may have been changed again meanwhile)
      let sent = some.filter { files.notes[$0.id] == $0 }.map(\.id), isSame = reader == (files.reader ?? "")
      lock.withLock { unsent.notes.subtract(sent); if isSame { unsent.reader = false } }
    }
  }
  /// In the order in which they were done, and none before the Mac has the ones before it
  @MainActor private func sendDeeds() async {
    guard lock.withLock({ let may = takesDeeds && !isTelling; if may { isTelling = true }; return may }) else { return }
    defer { lock.withLock { isTelling = false } }
    while true {
      let some = lock.withLock { takesDeeds ? Array((unsent.deeds ?? []).prefix(50)) : [] }
      guard !some.isEmpty else { return }
      do { try await line.post("/one/done", DoorDone(deeds: some)) } catch {
        // (what the Mac does not understand it will not understand later, either)
        guard (error as? PurrError)?.status == 400 else { return }
      }
      lock.withLock { let rest = (unsent.deeds ?? []).filter { d in !some.contains { $0.id == d.id } }; unsent.deeds = rest.isEmpty ? nil : rest }
    }
  }
  /// What the Mac says of the notes counts, whatever the clock here says; only what it does not have yet waits for its turn, unless it is the older one
  @MainActor private func hear(_ n: DoorNews) {
    guard let files = store?.files else { return }
    if n.isAll == true { lock.withLock { takesNotes = n.notes != nil } }
    let mine = lock.withLock { unsent }
    let new = (n.notes ?? [:]).values.compactMap { theirs -> Note? in
      guard let ours = files.notes[theirs.id] else { return theirs }
      if mine.notes.contains(theirs.id), theirs.changed <= ours.changed { return nil }
      var t = theirs
      t.changed = ours.changed
      if t == ours { return nil }
      // (it is taken in only as the later one)
      t.changed = max(theirs.changed, ours.changed + 1)
      return t
    }
    if !new.isEmpty { files.note(new, told: true); lock.withLock { unsent.notes.subtract(new.map(\.id)) } }
    if let r = n.reader, !mine.reader { files.reads(r, told: true) }
    if let i = n.issues { files.issue(i) }
    if n.isAll == true { lock.withLock { takesDeeds = n.canvases != nil }; Task { await sendNotes(); await sendDeeds() } }
    if let c = n.canvases { files.tell(c, isNew: n.isAll == true) }
  }
  private func tell(_ d: DoorDone) { guard !d.isEmpty else { return }; lock.withLock { owed.add(d) }; Task { await pay() } }
  /// all that is owed goes out together; what does not arrive is owed again
  private func pay() async {
    let d = lock.withLock { let d = owed; owed = DoorDone(); return d }
    guard !d.isEmpty else { return }
    do { try await line.post("/one/done", d) } catch { lock.withLock { var all = d; all.add(owed); owed = all } }
  }
  /// who answers at this address, and does it take this key?
  public static func hello(_ base: URL, token: String?) async throws -> DoorHello {
    let h: DoorHello
    do { h = try await HTTPPurr(base: base, token: token, seals: true).get("/one/hello", wait: 12) } catch { throw why(error, base) }
    guard h.app == "one" else { throw PurrError(status: 404, message: "not Oracle One") }
    return h
  }
  /// a line that does not come about, with the reason a person can do something about
  private static func why(_ e: Error, _ base: URL) -> Error {
    // Tailscale stands before the Mac's app, and answers for it while it is not open
    if (e as? PurrError)?.status == 502 { return PurrError(status: 502, message: PurrError.shut) }
    if (e as? PurrError) == .noConnection, base.host()?.hasSuffix(".ts.net") == true, !hasTailnet { return PurrError(status: 0, message: PurrError.noTailnet) }
    return e
  }
  /// Tailscale is on here: a tunnel has an address of its network (100.64.0.0/10). Not just any line: some phone companies give out the same ones
  private static var hasTailnet: Bool {
    var all: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&all) == 0, let all else { return true }
    defer { freeifaddrs(all) }
    return sequence(first: all, next: { $0.pointee.ifa_next }).contains { i in
      guard String(cString: i.pointee.ifa_name).hasPrefix("utun"), let a = i.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET) else { return false }
      return a.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) & 0xFFC0_0000 == 0x6440_0000 }
    }
  }
  public func renew() { line.renew() }

  // ── what comes by itself ──
  public func events() -> AsyncThrowingStream<WireEvent, Error> {
    AsyncThrowingStream { c in
      let run = Task {
        // whoever answers after this line has ended has to prove who it is first
        defer { line.doubt(); lock.withLock { (takesNotes, takesDeeds) = (false, false) } }
        do {
          // first what was done here meanwhile: else the Mac's older word would undo it
          await pay()
          while !Task.isCancelled {
            let pace = Thrift.shared.pace
            let known = await MainActor.run { DoorKnown(lasts: store?.lasts.filter { $0.value.v == 3 }.mapValues(\.modified) ?? [:], every: pace, plugins: showsPlugins ? true : nil) }
            // the Mac says every ten seconds that it is there
            let all: AsyncThrowingStream<DoorNews, Error> = line.lines("/one/live", known, silence: 35)
            var isOver = true
            for try await n in all {
              heard()
              for e in await take(n) { c.yield(e) }
              // back in a wireless network, or out of it: the Mac is told anew how often
              if Thrift.shared.pace != pace { isOver = false; break }
            }
            if isOver { break }
          }
          ends()
          c.finish()
        } catch {
          ends()
          c.finish(throwing: Self.why(error, line.base))
        }
      }
      c.onTermination = { _ in run.cancel() }
    }
  }
  /// when the Mac said something last, and what waits to call it silent
  private var heardAt = Date.now, hush: Task<Void, Never>?
  private func heard() { lock.withLock { heardAt = .now }; stopsWaiting() }
  /// The line has come to its end: broken, or closed by ourselves. (Asked before the stream is finished: that cancels its task, and then both look the same)
  private func ends() { if Task.isCancelled { stopsWaiting() } else { fallsSilent() } }
  /// (also when nobody looks and the line was closed by ourselves: whoever comes back shall not see everybody grey for the second until the Mac answers)
  private func stopsWaiting() { lock.withLock { hush?.cancel(); hush = nil } }
  /// The line has ended. When the Mac is not back within AccountState.grace nobody knows any more who works there, so every computer counts as silent, by the rule that is there for a single one: it is shown as
  /// it was, dimmed, and nobody in it turns. (Else the rings turned on for as long as the app was open, at the full price: docs/heat.md.) The first whole news takes it back
  private func fallsSilent() {
    lock.withLock {
      guard hush == nil else { return }
      let end = Date.now
      hush = Task { [weak self] in
        try? await Task.sleep(for: .seconds(AccountState.grace))
        guard let self, !Task.isCancelled else { return }
        let last = lock.withLock { min(heardAt, end) }.timeIntervalSince1970 * 1000
        await MainActor.run {
          guard !Task.isCancelled else { return }
          board.accounts = board.accounts.map { a in var a = a; if a.silent == nil, a.answer == .ok { a.silent = last }; return a }
          board.hearsSilence()
        }
      }
    }
  }
  /// While something waits for the person its terminal is looked at again now and then: another question may stand there by now, and herdr says "blocked" of both
  private func asksOn() -> Bool {
    guard herd.all.values.contains(where: { $0.status == "blocked" }), lookedAgain.timeIntervalSinceNow < -Thrift.shared.wait(8) else { return false }
    lookedAgain = .now
    return true
  }
  private func take(_ n: DoorNews) async -> [WireEvent] {
    // (a sign of life: nothing is new but the time)
    guard n != DoorNews() else { await MainActor.run { board.hearsSilence() }; return lock.withLock { asksOn() } ? [WireEvent(type: "agents.changed")] : [] }
    let (old, now, asked, worked) = lock.withLock { () -> (Herd, Herd, Bool, Bool) in
      // (what somebody does is in `doing`: only who works, and since when, is asked for again)
      let old = herd, wasAtWork = works.mapValues(\.since)
      if n.isAll == true { herd = Herd(); works = [:] }
      for b in n.bodies ?? [] { herd.all[b.id] = b }
      for id in n.gone ?? [] { herd.all[id] = nil }
      if let v = n.names { herd.names = v }
      if let v = n.kin { herd.kin = v }
      if let v = n.rest { rest = Set(v) }
      if let v = n.asks { asks = v }
      if let v = n.works { works = v }
      if let v = n.faces { faces = v }
      if let v = n.pictures { pictures = v }
      return (old, herd, n.asks != nil, n.works != nil && works.mapValues(\.since) != wasAtWork || asksOn())
    }
    let souls = now.souls
    await MainActor.run {
      store?.take(n)
      hear(n)
      board.take(souls)
      if let a = n.accounts, board.accounts != a { board.accounts = a }
      // (that Mac tells of all of them at once)
      if n.accounts != nil, !board.knowsAll { board.knowsAll = true }
      if n.missions != nil || n.isAll == true, board.missions != n.missions ?? [:] { board.missions = n.missions ?? [:] }
      if n.oldMissions != nil || n.isAll == true, board.oldMissions != n.oldMissions ?? [:] { board.oldMissions = n.oldMissions ?? [:] }
      if let p = n.apps, board.plugins != p { board.plugins = p }
      if n.shares != nil || n.isAll == true { told.take(n.shares) }
      board.hearsSilence()
    }
    if n.faces != nil || n.pictures != nil { await show(); Task { await fetchPictures() } }
    if n.isAll == true { return [WireEvent(type: "hello")] }
    var out = now.news(since: old)
    if worked, !out.contains(where: { $0.type == "agents.changed" }) { out.append(WireEvent(type: "agents.changed")) }
    if asked { out.append(WireEvent(type: "approvals.changed")) }
    return out
  }

  // ── pictures ──
  private func file(_ soul: String, _ tag: String) -> URL { folder.appending(path: "\(People.sum(soul))-\(tag.filter { $0.isLetter || $0.isNumber || "._-".contains($0) })") }
  private func show() async {
    let all = lock.withLock { faces.map { k, f in (k, f, pictures[k].map { file(k, $0) }) } }
    let now = Dictionary(uniqueKeysWithValues: all.map { k, f, u in (k, Face(emoji: f.emoji, color: f.color, image: u.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil })) })
    await MainActor.run { if board.faces != now { board.faces = now } }
  }
  private func fetchPictures() async {
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let missing = lock.withLock { pictures.map { ($0.key, file($0.key, $0.value)) } }.filter { !FileManager.default.fileExists(atPath: $0.1.path) }
    guard !missing.isEmpty else { return }
    // a few at a time: the Mac has only so many places at its door
    await inTurn(missing, most: 4) { [line] one in
      if let d = try? await line.fetch("/one/face?id=\(line.esc(one.0))") { try? d.write(to: one.1, options: .atomic) }
      return true
    }
    await show()
  }

  // ── canvases ──
  @MainActor private var reading: Set<String> = []
  /// Somebody looks at this canvas: its rows are asked for, unless they are here as they lie there now
  @MainActor public func canvas(_ of: String) async {
    guard let files = store?.files, lock.withLock({ takesDeeds }), files.slateHeads[of] != nil, !files.isRead(of), reading.insert(of).inserted else { return }
    defer { reading.remove(of) }
    guard let got: DoorSlate = try? await line.get("/one/canvas?of=\(line.esc(of))", wait: 20) else { return }
    files.take(got.rows, of: of, mark: got.mark, again: lock.withLock { unsent.deeds ?? [] })
  }
  /// a picture that is on the screen now and was not fetched yet
  @MainActor public func slatePicture(_ sum: String, large: Bool) async -> Bool {
    guard let files = store?.files, lock.withLock({ takesDeeds }), let d = try? await line.fetch("/one/canvas/picture?sum=\(line.esc(sum))" + (large ? "&large=1" : ""), wait: 60) else { return false }
    let folder = SlatePictures.folder(files)
    return await Task.detached { SlatePictures.keep(d, sum, large: large, in: folder) }.value
  }
  /// a photo from here onto a canvas: the Mac makes the copies, and its oracle hears of it there
  public func putPicture(_ file: URL, on of: String, thai: Bool) async throws {
    let f = try await upload(file, name: file.lastPathComponent, mediaType: "image/jpeg")
    try await known { _ = try await line.post("/one/canvas/put", DoorPicture(of: of, file: f.path, thai: thai), wait: 40) }
  }

  // ── a chat for a friend ──
  // The Mac does it: it is the one that reads the chat, and it goes on when this device sleeps. What becomes of it comes with the news, and nobody asks
  @MainActor public var canShare: Bool { told.all != nil }
  @MainActor public var shares: [ShareNow] { told.all ?? [] }
  @MainActor public func start(of chat: String) async throws -> ShareStart { try await known { try await line.get("/one/share/start?id=\(line.esc(chat))", wait: 50) } }
  @MainActor public func share(_ a: ShareAsk) async throws -> ShareNow {
    let n = try await known { try JSONDecoder().decode(ShareNow.self, from: await line.post("/one/share", a, wait: 50)) }
    if !shares.contains(where: { $0.id == n.id }) { told.take(shares + [n]) }
    return n
  }
  /// (words for the oracle may take as long as any others: they go to its computer)
  @MainActor public func does(_ d: ShareDeed) async throws { told.take(try await known { try JSONDecoder().decode([ShareNow].self, from: await line.post("/one/share/do", d, wait: 40)) }) }

  // ── what the store asks ──
  private func body(_ s: String) -> Body? { lock.withLock { herd.all[s] } }
  public func sessions() async throws -> [WireSession] { lock.withLock { herd }.sessions }
  public func states() async throws -> [WireSessionState] { lock.withLock { herd.states(since: works.compactMapValues(\.since)) } }
  public func agents() async throws -> [WireAgent] { lock.withLock { herd }.agents }
  public func approvals() async throws -> [WireApproval] { lock.withLock { asks } }
  public func writer(_ s: String) async throws -> WireWriter? { lock.withLock { herd }.writer(s) }
  public func session(of b: Body) -> [Body] { lock.withLock { herd }.session(of: b) }
  public func canRest(_ s: String) -> Bool { lock.withLock { rest.contains(s) } }
  /// (an older Mac says 404 to it: there are none then)
  public func plugins(_ q: PluginAsk) async -> Data? { try? await line.post("/one/plugins", q) }

  public func transcript(_ s: String, etag: String?) async throws -> (messages: [WireMessage], etag: String?)? {
    let (bytes, had) = lock.withLock { (wants[s] ?? Reach.usual, talks.first { $0.id == s }) }, kept = had?.bytes == bytes ? had : nil
    // the newest line that has a name: what came after it is what is missing here
    let last = kept?.messages.last { $0.uuid != nil }?.uuid
    var ask = "/one/talk?id=\(line.esc(s))&bytes=\(bytes)"
    if let e = kept?.etag { ask += "&had=\(line.esc(e))" }
    if let last { ask += "&after=\(line.esc(last))" }
    let data = try await line.fetch(ask, wait: 50), got = try JSONDecoder().decode(DoorTalk.self, from: data)
    var now = kept ?? Talk(id: s, bytes: bytes, messages: [])
    if got.same != true {
      if let from = got.from, let i = now.messages.lastIndex(where: { $0.uuid == from }) { now.messages.removeSubrange((i + 1)...) } else { now.messages = [] }
      now.messages += got.messages ?? []
      (now.etag, now.size) = (got.etag, (got.from == nil ? 0 : now.size) + data.count)
    }
    // every chat that was opened and works on is read again and again: one that is not kept would come whole each time
    lock.withLock { talks.removeAll { $0.id == s }; talks.append(now); while talks.count > 3, talks.map(\.size).reduce(0, +) > 40_000_000 { talks.removeFirst() } }
    return now.etag != nil && now.etag == etag ? nil : (now.messages, now.etag)
  }
  @discardableResult public func readsMore(_ s: String) -> Bool {
    guard let b = body(s), let n = Reach.more(than: lock.withLock { wants[s] }, of: b) else { return false }
    lock.withLock { wants[s] = n }
    return true
  }
  private struct Text: Decodable { var text: String }
  public func screen(_ s: String) async throws -> String { (try await line.get("/one/screen?id=\(line.esc(s))", wait: 15) as Text).text }
  public func menu(_ s: String) async throws -> WireMenu? {
    guard body(s)?.status == "blocked" else { return nil }
    let m = (try await line.get("/one/menu?id=\(line.esc(s))", wait: 15) as WireAskAnswer).ask
    lock.withLock { menus[s] = m }
    return m
  }
  public func peeks(_ sessions: [String]) -> Bool { Task { try? await line.post("/one/peek", DoorIDs(ids: sessions)) }; return true }

  // ── what the person does ──
  public func type(_ text: String, into s: String) async throws { try await type(text, files: [], into: s) }
  /// the Mac has the files by now, and carries them to the computer of this chat
  public func type(_ text: String, files: [String], into s: String) async throws {
    do { try await line.post("/one/say", DoorWords(id: s, text: text, files: files.isEmpty ? nil : files), wait: body(s)?.slept != nil ? 280 : files.isEmpty ? 40 : files.contains(where: large.has) ? 1800 : 180) } catch let e as PurrError where [502, 503, 504].contains(e.status) {
      // the Mac's app went away while it was typed there: it may have arrived. Nobody knows, so it is not sent again by itself
      throw PurrError.noConnection
    }
  }
  public func upload(_ file: URL, name: String, mediaType: String) async throws -> WireUpload { try await upload(file, name: name, for: nil) { _ in } }
  public func upload(_ file: URL, name: String, for chat: String?, tells: @escaping @Sendable (Double) -> Void) async throws -> WireUpload {
    let size = try SentFile.size(file)
    if size > SentFile.most { let p = try await pieces(file, name, size, for: chat, tells); large.insert(p); return WireUpload(path: p, mediaType: Transcript.mediaType(p)) }
    let d = try await Task.detached { guard let d = try? Data(contentsOf: file) else { throw PurrError.unreadable }; return d }.value
    return try await line.send(d, to: "/one/file?name=\(line.esc(name))", wait: 180)
  }
  private struct Kept: Decodable { var ok: Bool }
  /// what the system wrote about this app goes to the Mac. true: it has it. (An older one does not know the word: then it stays here)
  public func diary(_ d: Data) async -> Bool { let k: Kept? = try? await line.send(d, to: "/one/diary", wait: 60); return k?.ok == true }
  public func sentPictures() async throws -> SentShelf { try await known { try await line.get("/one/sent", wait: 30) } }
  public func keepsSent(_ most: Int) async throws -> SentShelf { try await known { try JSONDecoder().decode(SentShelf.self, from: await line.post("/one/sent", DoorKeeps(most: most), wait: 30)) } }
  public func clearsSent(_ names: [String]) async throws -> SentShelf { try await known { try JSONDecoder().decode(SentShelf.self, from: await line.post("/one/sent/clear", DoorIDs(ids: names), wait: 60)) } }
  public func picture(_ path: String) async throws -> Data {
    if let (name, small) = SentRoom.asked(path) { return try await line.fetch("/one/sent/picture?name=\(line.esc(name))" + (small ? "&small=1" : ""), wait: 90) }
    if let (id, file) = SentFile.onDisk(path) { return try await line.fetch("/one/disk?id=\(line.esc(id))&path=\(line.esc(file))", wait: 90) }
    guard path.hasPrefix("shot:"), let i = path.lastIndex(of: "/") else { throw PurrError(status: 404, message: "no picture") }
    return try await line.fetch("/one/shot?id=\(line.esc(String(path[path.index(path.startIndex, offsetBy: 5)..<i])))&at=\(line.esc(String(path[path.index(after: i)...].prefix { $0 != "." })))", wait: 90)
  }
  public func choose(_ s: String, option: Int?, text: String?, cancel: Bool) async throws { try await choose(s, option: option, several: nil, text: text, cancel: cancel, of: last(s)) }
  public func choose(_ s: String, several: [Int], text: String?) async throws { try await choose(s, option: nil, several: several, text: text, cancel: false, of: last(s)) }
  public func choose(_ s: String, option: Int?, several: [Int]?, text: String?, cancel: Bool, of q: WireMenu) async throws {
    try await line.post("/one/choose", DoorChoice(id: s, menu: q, option: option, several: several, text: text, cancel: cancel), wait: 28)
  }
  /// what this device saw there last
  private func last(_ s: String) throws -> WireMenu { if let m = lock.withLock({ menus[s] }) { return m }; throw PurrError.late }
  public func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws {
    try await line.post("/one/allow", DoorVerdict(id: id, allow: allow, always: always, reason: reason), wait: 20)
    lock.withLock { asks.removeAll { $0.id == id } }
  }
  /// an app on the Mac that is older than this one does not know what is asked
  private func known<T>(_ it: () async throws -> T) async throws -> T {
    do { return try await it() } catch let e as PurrError where e.status == 404 && e.message == "not here" { throw PurrError(status: 0, message: PurrError.oldMac) }
  }
  public func skills(of a: Account) async throws -> [Skill] { try await known { try await line.get("/one/skills?account=\(line.esc(a.target))", wait: 35) } }
  public func folders(of a: Account) async throws -> [Folder] { try await known { try await line.get("/one/folders?account=\(line.esc(a.target))", wait: 30) } }
  public func branch(off s: String, called name: String) async throws -> NewPane {
    try await known { try JSONDecoder().decode(NewPane.self, from: await line.post("/one/branch", DoorWords(id: s, text: name), wait: 110)) }
  }
  public func unsaved(in s: String) async throws -> Unsaved { try await known { try await line.get("/one/unsaved?id=\(line.esc(s))", wait: 25) } }
  public func close(_ s: String) async throws { try await known { _ = try await line.post("/one/close", DoorWords(id: s), wait: 30) } }
  /// (an older Mac begins with Claude Code)
  public func ways(of a: Account) async throws -> AgentKind.Found {
    do { return try await line.get("/one/ways?account=\(line.esc(a.target))", wait: 20) } catch let e as PurrError where e.status == 404 && e.message == "not here" { return AgentKind.Found(ways: [AgentKind.ways[0].id], told: nil) }
  }
  public func open(_ f: Folder, in session: String, of a: Account, with way: String) async throws -> NewPane { try JSONDecoder().decode(NewPane.self, from: await line.post("/one/open", DoorOpen(account: a.target, session: session, folder: f.path, way: way), wait: 110)) }
  public func settle(_ r: NewPane) async throws -> Opened { try JSONDecoder().decode(Opened.self, from: await line.post("/one/settle", r, wait: 90)) }
  public func trust(_ r: NewPane) async throws { try await line.post("/one/trust", r) }
  public func take(_ r: NewPane, _ words: String) async throws { try await known { _ = try await line.post("/one/take", DoorTake(pane: r, words: words), wait: 30) } }
  public func discard(_ r: NewPane) async throws { try await line.post("/one/discard", r) }
  public func interrupt(_ s: String) async throws { try await line.post("/one/esc", DoorWords(id: s), wait: 20) }
  public func wake(_ s: String) async throws { try await line.post("/one/wake", DoorWords(id: s), wait: 240) }
  public func sleep(_ s: String) async throws { try await sleep(s, anyway: false) }
  public func sleep(_ s: String, anyway: Bool) async throws { try await line.post("/one/sleep", DoorWords(id: s, anyway: anyway ? true : nil), wait: 75) }
  /// (an older Mac says only that it was done)
  public func rouse(_ s: String) async throws -> Woken {
    let d = try await line.post("/one/wake", DoorWords(id: s), wait: 240)
    return try JSONDecoder().decode(Woken.self, from: d)
  }
  public func rouse(room ids: [String]) async throws -> Risen {
    do { return try JSONDecoder().decode(Risen.self, from: await line.post("/one/room", DoorIDs(ids: ids), wait: 240)) } catch let e as PurrError where e.status == 404 {
      // (an older Mac knows no rooms: one after the other, each to a place of its own)
      var out = Risen()
      for s in ids { do { out.up[s] = try await rouse(s) } catch { out.wrong[s] = (error as? PurrError)?.message ?? error.localizedDescription } }
      return out
    }
  }
  public func hear(_ wav: Data) async throws -> Heard { try await known { try await line.send(wav, to: "/one/hear", wait: 60) } }
  public func speak(_ text: String) async throws -> Data { try await known { try await line.post("/one/speak", DoorSpeech(text: text), wait: 60) } }
  public func recall(_ s: String, _ question: String) async throws -> Recall { try await known { try JSONDecoder().decode(Recall.self, from: await line.post("/one/recall", DoorRecall(id: s, words: question), wait: 60)) } }
  public func home(_ s: String) async throws -> OracleHome { try await known { try JSONDecoder().decode(OracleHome.self, from: await line.post("/one/home", DoorWords(id: s), wait: 60)) } }
  public func homeRead(_ s: String, _ path: String) async throws -> HomeText { try await known { try JSONDecoder().decode(HomeText.self, from: await line.post("/one/home/read", DoorWords(id: s, text: path), wait: 60)) } }
  public func homeSeek(_ s: String, _ question: String) async throws -> [HomePaper] { try await known { try JSONDecoder().decode([HomePaper].self, from: await line.post("/one/home/seek", DoorWords(id: s, text: question), wait: 60)) } }
  public func homeMean(_ s: String, _ question: String) async throws -> HomeMeant { try await known { try JSONDecoder().decode(HomeMeant.self, from: await line.post("/one/home/mean", DoorWords(id: s, text: question), wait: 90)) } }
  public func homeMap(_ s: String) async throws -> HomeMap { try await known { try JSONDecoder().decode(HomeMap.self, from: await line.post("/one/home/map", DoorWords(id: s), wait: 90)) } }
  public func homeWork(_ s: String, _ id: String) async throws -> IssueText { try await known { try JSONDecoder().decode(IssueText.self, from: await line.post("/one/home/work", DoorWords(id: s, text: id), wait: 60)) } }
  public func think(_ s: String, model: String, effort: String?) async throws -> Mind { try await known { try JSONDecoder().decode(Mind.self, from: await line.post("/one/think", DoorMind(id: s, model: model, effort: effort), wait: 60)) } }
  public func gather(_ ids: [String], called name: String) async throws { try await known { _ = try await line.post("/one/gather", DoorGather(ids: ids, name: name), wait: 80) } }
  public func part(_ ids: [String]) async throws { try await known { _ = try await line.post("/one/part", DoorIDs(ids: ids), wait: 80) } }
  public func issueText(_ id: String) async throws -> IssueText { try JSONDecoder().decode(IssueText.self, from: await line.post("/one/issue", DoorWords(id: id), wait: 40)) }
  public func tokens(_ s: String) async throws -> TokenBook { try JSONDecoder().decode(TokenBook.self, from: await line.post("/one/tokens", DoorWords(id: s), wait: 40)) }
  public func restart(_ s: String, token: String?, words: String?) async throws -> Woken { try JSONDecoder().decode(Woken.self, from: await line.post("/one/restart", DoorRestart(id: s, token: token, words: words), wait: 300)) }
  public func stirs(_ all: [String]) async throws -> [String: [Stir]] { try await known { try JSONDecoder().decode([String: [Stir]].self, from: await line.post("/one/stirs", DoorIDs(ids: all), wait: 40)) } }
  public func weights(_ all: [String]) async throws -> [String: Weight] { try JSONDecoder().decode([String: Weight].self, from: await line.post("/one/weights", DoorIDs(ids: all), wait: 45)) }
  public func turns(_ all: [String], from: Double, to: Double) async throws -> TurnDay { try await known { try JSONDecoder().decode(TurnDay.self, from: await line.post("/one/turns", DoorDay(ids: all, from: from, to: to), wait: 65)) } }
  // (a Mac that is older knows nothing of servers: then none is named, and none is ended)
  public func servers(_ all: [String]) async throws -> [String: [LeftServer]] { try await known { try JSONDecoder().decode([String: [LeftServer]].self, from: await line.post("/one/servers", DoorIDs(ids: all), wait: 30)) } }
  public func end(_ s: String, servers ids: [String]) async throws -> [LeftServer] { try await known { try JSONDecoder().decode([LeftServer].self, from: await line.post("/one/end", DoorServers(id: s, servers: ids), wait: 45)) } }
  public func sweep(_ folder: String) async throws -> Double { try JSONDecoder().decode([Double].self, from: await line.post("/one/sweep", DoorWords(id: folder), wait: 100)).first ?? 0 }
  public func stop(turn: String, session: String?) async throws { try await line.post("/one/stop", DoorStop(turn: turn, id: session)) }
  public func turn(_ r: TurnRequest) -> AsyncThrowingStream<WireTurnEvent, Error> {
    let all: AsyncThrowingStream<WireTurnEvent, Error> = line.lines("/one/turn", r)
    return AsyncThrowingStream { c in
      let run = Task {
        do {
          for try await e in all {
            // purrbot refused it, and the number says why: a busy one is waited for
            if e.type == "error", let was = e.was { throw PurrError(status: was, message: e.message ?? "") }
            c.yield(e)
          }
          c.finish()
        } catch { c.finish(throwing: error) }
      }
      c.onTermination = { _ in run.cancel() }
    }
  }
}
extension FarReach: Sharing {}
/// What the Mac said last of the chats that are open to friends. nil: nothing at all, because its app is older than that
@MainActor @Observable private final class FarShares {
  private(set) var all: [ShareNow]?
  nonisolated init() {}
  func take(_ now: [ShareNow]?) { if all != now { all = now } }
}
