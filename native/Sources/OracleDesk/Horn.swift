import OracleCore
import OracleKit
import SwiftUI

/// The megaphone: one message to everybody on a computer, in a team, or on a work, to one oracle in every place it is, or to all there are. One that is held opens it, in the place of the sidebar
@MainActor @Observable final class Horn {
  /// waits: its wave has not come yet
  enum Way: Equatable { case waits, going, there, failed(String) }
  /// machine: "" for a work and for an oracle, which may be on several. soul: that oracle
  let machine: String, crew: String?, work: String?, soul: String?
  /// who gets it
  var picked: Set<String> { didSet { isAsked = false } }
  var draft = "" { didSet { if draft != oldValue { isAsked = false; slash.index = 0 } } }
  /// A command does something at once, and in many terminals: it goes out with the second click only
  private(set) var isAsked = false
  /// the words that went out last, and what became of them in each terminal
  private(set) var said: String?
  private(set) var ways: [String: Way] = [:]
  let focus = ComposerFocus(), slash = Slash()
  init(_ m: Machine, _ c: Crew?) {
    (machine, crew, work, soul) = (m.id, c?.id, nil, nil)
    // whoever asks something takes no words now
    picked = Set((c?.sessions ?? m.sessions).filter { Mood($0) != .needs }.map(\.id))
  }
  init(_ w: Work) { (machine, crew, work, soul) = ("", nil, w.id, nil); picked = Set(w.sessions.filter { Mood($0) != .needs }.map(\.id)) }
  /// one oracle, in every place it is
  init(_ soul: String, in all: [Session]) { (machine, crew, work, self.soul) = ("", nil, nil, soul); picked = Set(all.filter { Mood($0) != .needs }.map(\.id)) }
  /// all there are, on every computer: the large number on the page has been pressed
  init(everybody all: [Session]) { (machine, crew, work, soul) = ("", nil, nil, nil); picked = Set(all.filter { Mood($0) != .needs }.map(\.id)) }
  var isEverywhere: Bool { machine.isEmpty && work == nil && soul == nil }
  var isGoing: Bool { ways.values.contains(.going) || isWaiting }
  var isWaiting: Bool { ways.values.contains(.waits) }

  // ── waves ──
  // Eighty who all begin to think in the same second are eighty requests on one or two accounts, and that is what a provider slows down or shuts out. So more than a handful are told
  // one wave after the other, and the next one also waits a while for those before it, when many of them are still at it.
  static let wave = 5, crowd = 10, patience: Double = 120
  /// seconds between two waves
  static let pause: Double = ProcessInfo.processInfo.environment["OC_NEXT_WAVE"].flatMap(Double.init) ?? 20
  /// so long it takes until the last one has it, about
  static func lasts(_ n: Int) -> Double { Double((n - 1) / wave) * pause }
  /// when the next one goes; nil: none waits
  private(set) var next: Date?
  /// it waits for those who are at work, longer than the pause
  private(set) var isPatient = false
  @ObservationIgnored private var hurries = false
  /// the rest at once: the person has said so
  func hurry() { hurries = true }
  /// Whoever does not have it yet does not get it
  func stop() { for (id, w) in ways where w == .waits { ways[id] = nil }; (next, isPatient) = (nil, false) }
  static func isCommand(_ s: String) -> Bool { s.hasPrefix("/") && s.dropFirst().first?.isLetter == true }

  func send(_ desk: Desk) {
    let text = draft.trimmingCharacters(in: .whitespacesAndNewlines), to = desk.sessions(of: self).filter { picked.contains($0.id) }
    guard !text.isEmpty, !to.isEmpty, !isGoing else { return }
    if Self.isCommand(text), !isAsked { isAsked = true; return }
    // (a command has to arrive bare to be one. Words say that they went to many: an oracle need not answer as if it were the only one)
    let words = Self.isCommand(text) ? text : "[⌘J from Oracle Desk → \(isEverywhere ? "all computers" : (soul == nil ? "" : "all ") + desk.called(self))] \(text)", reach = desk.reach
    // (what goes to many is no talk with any of them; this is one with one)
    if soul != nil { for s in to { Boot.shared.store.files.wrote(to: s) } }
    (said, draft) = (text, "")
    ways = Dictionary(uniqueKeysWithValues: to.map { ($0.id, .waits) })
    hurries = false
    // (a handful goes at once. A second message to many stands in line behind the first)
    let isMany = to.count > Self.wave
    Task {
      while isMany, isWaiting, let o = desk.sounding, o !== self, o.isGoing { try? await Task.sleep(for: .milliseconds(300)) }
      if isMany, isWaiting { desk.sounding = self }
      var rest = to[...], told: [String] = []
      while !rest.isEmpty {
        let some = Array(rest.prefix(hurries ? rest.count : Self.wave)); rest = rest.dropFirst(some.count)
        // (somebody may have asked something meanwhile, or is gone, or the person has stopped it)
        let now = Dictionary(desk.machines.flatMap(\.sessions).map { ($0.id, $0) }) { a, _ in a }
        var go: [Session] = []
        for s in some where ways[s.id] == .waits { if let t = now[s.id], Mood(t) == .needs { ways[s.id] = .failed(L("รอคำตอบของคุณอยู่ เลยข้ามไป", "It waits for your answer, so it was left out")) } else { go.append(s) } }
        await tells(go, words, reach); told += go.map(\.id)
        guard !rest.isEmpty, isWaiting else { break }
        await rests(told, desk)
      }
      (next, isPatient) = (nil, false)
      if desk.sounding === self { desk.sounding = nil }
    }
  }
  /// four at a time in each account: ssh lets only so many share one connection
  private func tells(_ to: [Session], _ words: String, _ reach: any Reaching) async {
    for s in to { ways[s.id] = .going }
    await withTaskGroup(of: Void.self) { all in
      for some in Dictionary(grouping: to, by: \.account).values {
        all.addTask { @MainActor in
          await withTaskGroup(of: (String, Way).self) { g in
            var rest = some.map(\.id).makeIterator()
            func next() { if let id = rest.next() { g.addTask { do { try await reach.type(words, into: id); return (id, .there) } catch { return (id, .failed(await Say.problem(error.localizedDescription))) } } } }
            for _ in 0..<4 { next() }
            for await (id, way) in g { self.ways[id] = way; next() }
          }
        }
      }
    }
  }
  private func rests(_ told: [String], _ desk: Desk) async {
    let from = Date.now
    next = from + Self.pause
    while isWaiting, !hurries {
      let gone = -from.timeIntervalSinceNow
      if gone >= Self.pause {
        let ids = Set(told), busy = desk.machines.flatMap(\.sessions).count { ids.contains($0.id) && Mood($0) == .works }
        if busy < Self.crowd || gone >= Self.pause + Self.patience { break }
        if !isPatient { isPatient = true }
      }
      try? await Task.sleep(for: .milliseconds(200))
    }
    isPatient = false
  }
}

extension Desk {
  func machine(of h: Horn) -> Machine? { machines.first { $0.id == h.machine } }
  func work(of h: Horn) -> Work? { h.work.flatMap { id in works.first { $0.id == id } } }
  func sessions(of h: Horn) -> [Session] { if h.isEverywhere { return machines.flatMap(\.sessions) }; if let k = h.soul { return (reach.board.souls.first { $0.id == k }?.bodies.first).map { spots(of: $0).map(\.session) } ?? [] }; if h.work != nil { return work(of: h)?.sessions ?? [] }; return machine(of: h).map { m in h.crew.flatMap { c in m.crews.first { $0.id == c }?.sessions } ?? m.sessions } ?? [] }
  /// "black", "library on attic"
  func called(_ h: Horn) -> String { if h.isEverywhere { return Self.everywhere }; if let k = h.soul { return reach.board.souls.first { $0.id == k }?.name ?? "" }; if h.work != nil { return work(of: h)?.name ?? "" }; return h.crew.flatMap { c in machine(of: h)?.crews.first { $0.id == c }?.session }.map { "\($0) on \(h.machine)" } ?? h.machine }

  // ── skills ──
  func isSkill(_ accounts: [Account], _ name: String) -> Bool { accounts.contains { skills[$0]?.contains { $0.name == name } ?? false } }
  /// asked for when somebody begins with a "/", and again after ten minutes
  func learnSkills(_ all: [Account]) async {
    for a in all where (learned[a] ?? .distantPast).timeIntervalSinceNow < -600 {
      learned[a] = .now
      if let s = try? await reach.skills(of: a) { skills[a] = s } else { learned[a] = nil }
    }
  }
  /// Those that begin like this, then those that have it in their name, then those that speak of it; of each the one used most first.
  /// With its whole name written there is nothing left to choose
  func skills(_ accounts: [Account], _ asked: String) -> [Skill] {
    let q = asked.lowercased()
    var seen: Set<String> = []
    let all = accounts.flatMap { skills[$0] ?? [] }.sorted { $0.used > $1.used }.filter { seen.insert($0.name).inserted }
    func rank(_ s: Skill) -> Int? { let n = s.name.lowercased(); return n.hasPrefix(q) ? 0 : n.contains(q) ? 1 : q.count > 2 && s.about.lowercased().contains(q) ? 2 : nil }
    let fit = all.compactMap { s in rank(s).map { ($0, s) } }.sorted { ($0.0, $1.1.used, $0.1.name) < ($1.0, $0.1.used, $1.1.name) }.map(\.1)
    return fit.first?.name == asked ? [] : Array(fit.prefix(7))
  }
}

/// which line of the list of skills is chosen
@MainActor @Observable final class Slash {
  var index = 0
  /// what follows the "/"; nil: it is no command, or its name is complete
  static func asked(_ s: String) -> String? { s.hasPrefix("/") && !s.dropFirst().contains(where: \.isWhitespace) ? String(s.dropFirst()) : nil }
  /// ↑ ↓ and Return in a field over which the list stands
  static func into(_ k: inout ComposerKeys, _ desk: Desk, _ accounts: [Account], _ slash: Slash, _ words: Binding<String>) {
    func open() -> [Skill] { asked(words.wrappedValue).map { desk.skills(accounts, $0) } ?? [] }
    k.lists = { !open().isEmpty }
    k.pick = { p in
      let all = open()
      guard !all.isEmpty else { return false }
      switch p {
      case .up: slash.index = max(0, slash.index - 1)
      case .down: slash.index = min(all.count - 1, slash.index + 1)
      case .take: words.wrappedValue = "/\(all[min(slash.index, all.count - 1)].name) "
      }
      return true
    }
  }
}

/// the skills of those computers, over the field, while a "/" begins what is written in it
struct SlashList: View {
  let desk: Desk, accounts: [Account], slash: Slash, focus: ComposerFocus
  @Binding var words: String
  var body: some View {
    let knows = accounts.contains { desk.skills[$0] != nil }
    if let q = Slash.asked(words), !knows || !desk.isSkill(accounts, q) {
      let all = desk.skills(accounts, q)
      VStack(alignment: .leading, spacing: 0) {
        if all.isEmpty { HStack(spacing: 9) { if !knows { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 13, height: 13) }; Txt(knows ? L("ไม่มีสกิลชื่อนี้", "No skill of this name") : L("กำลังโหลดสกิล", "Loading the skills"), .small, T.text2) }.padding(.horizontal, 12).frame(height: 40) }
        ForEach(Array(all.enumerated()), id: \.element.id) { i, s in
          Button { words = "/\(s.name) "; focus.call() } label: {
            VStack(alignment: .leading, spacing: 0) { Txt("/\(s.name)", .row, T.text).lineLimit(1); if !s.about.isEmpty { Txt(s.about, .small, T.text2).lineLimit(1) } }
              .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).background(T.ink(i == min(slash.index, all.count - 1) ? 0.09 : 0), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
          }.buttonStyle(.plain).hand().accessibilityLabel("/\(s.name), \(s.about)")
        }
      }.padding(4).background(T.ink(0.05), in: .rect(cornerRadius: 16, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.ink(0.1), lineWidth: 1))
        .task { await desk.learnSkills(accounts) }
    }
  }
}

/// when the next wave goes, and the two things one can do about it
struct WaveLine: View {
  let h: Horn
  static func about(_ s: Double) -> String { s < 90 ? L("ราว \(Int(s)) วินาที", "about \(Int(s)) s") : L("ราว \(Int((s / 60).rounded(.up))) นาที", "about \(Int((s / 60).rounded(.up))) min") }
  var body: some View {
    HStack(spacing: 8) {
      TimelineView(.periodic(from: .now, by: 1)) { t in
        let s = Int(max(0, h.next?.timeIntervalSince(t.date) ?? 0).rounded(.up))
        Txt(h.isPatient ? L("รอให้ชุดก่อนทำเสร็จบ้าง", "Waits for some of them to finish") : h.next == nil || s == 0 ? L("กำลังส่ง", "Sending") : L("ชุดถัดไปในอีก \(s) วินาที", "The next ones in \(s) s"), .small, T.text2).monospacedDigit().lineLimit(2)
      }
      Spacer(minLength: 4)
      Button(L("หยุด", "Stop")) { h.stop() }.buttonStyle(Pill(height: 32)).fixedSize().accessibilityLabel(L("ไม่ส่งที่เหลือ", "Do not send the rest"))
      Button(L("ส่งเลย", "Send now")) { h.hurry() }.buttonStyle(Pill(height: 32)).fixedSize().accessibilityLabel(L("ส่งที่เหลือทั้งหมดเลย", "Send the rest at once"))
    }
  }
}
/// The card is closed, and some still wait for their wave: it says so on the page, and a press opens the card again
struct SoundingLine: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    if let h = desk.sounding, desk.horn !== h, h.isGoing {
      let there = h.ways.values.count { $0 == .there }
      VStack(alignment: .leading, spacing: 6) {
        Button { desk.horn = h } label: { HStack(spacing: 10) { Image(systemName: "megaphone.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.onText).frame(width: 32, height: 32).background(T.text, in: .circle); Txt(L("บอก \(desk.called(h)) ถึงแล้ว \(there) จาก \(h.ways.count)", "Telling \(desk.called(h)): \(there) of \(h.ways.count) have it"), .row, T.text).lineLimit(1); Spacer(minLength: 0) }.contentShape(Rectangle()) }.buttonStyle(.plain).hand()
        if h.isWaiting { WaveLine(h: h) }
      }.padding(12).background(T.well, in: .rect(cornerRadius: 18, style: .continuous)).padding(.horizontal, narrow ? 12 : 24).padding(.bottom, 16)
    }
  }
}

struct HornCard: View {
  let desk: Desk, h: Horn, isBar: Bool
  var body: some View {
    @Bindable var h = h
    let all = desk.sessions(of: h), to = all.filter { h.picked.contains($0.id) }, m = desk.machine(of: h), there = h.ways.values.count { $0 == .there }, lost = h.ways.values.count { if case .failed = $0 { true } else { false } }
    VStack(spacing: 0) {
      HStack(alignment: .top, spacing: 14) {
        if h.soul != nil, let s = all.first {
          FaceView(desk.face(s), size: 54).overlay(alignment: .bottomTrailing) { Image(systemName: "megaphone.fill").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.onText).frame(width: 24, height: 24).background(T.text, in: .circle).overlay(Circle().strokeBorder(T.float, lineWidth: 2)).offset(x: 5, y: 3) }
        } else { Image(systemName: "megaphone.fill").font(.system(size: 22, weight: .medium)).foregroundStyle(T.onText).frame(width: 54, height: 54).background(T.text, in: .circle) }
        VStack(alignment: .leading, spacing: 1) {
          Txt(h.soul == nil ? L("ถึงทุกคน", "To everybody") : L("ถึงทุกที่ของ", "To every place of"), .small, T.text2)
          HStack(spacing: 7) { Txt(h.machine.isEmpty ? desk.called(h) : h.machine, .title, T.text).lineLimit(1).minimumScaleFactor(0.7); if let m { Image(systemName: m.symbol).font(.system(size: 14)).foregroundStyle(T.text2) } }
          if h.soul != nil { var seen: Set<String> = []; Txt(all.map(desk.at).filter { seen.insert($0).inserted }.joined(separator: ", "), .small, T.text2).lineLimit(1) }
          if let w = desk.work(of: h) { Txt(w.hosts.joined(separator: ", "), .small, T.text2).lineLimit(1) }
          if h.isEverywhere { Txt(desk.machines.filter { !$0.sessions.isEmpty }.map(\.id).joined(separator: ", "), .small, T.text2).lineLimit(1) }
          if let c = h.crew.flatMap({ id in m?.crews.first { $0.id == id } }) { Txt(L("ทีม \(c.session)", "team \(c.session)"), .small, T.text2) }
        }
        Spacer(minLength: 0)
        if isBar { let left = desk.hornEdge == .left; round(left ? "sidebar.right" : "sidebar.left", left ? L("ย้ายไปด้านขวา", "Move it to the right") : L("ย้ายไปด้านซ้าย", "Move it to the left")) { desk.shift(nil) } }
        round("xmark", L("ปิด", "Close")) { desk.horn = nil }
      }.padding(.leading, 18).padding(.trailing, 14).padding(.top, 16).padding(.bottom, 12)
      HStack(spacing: 7) {
        some(L("ทุกคน", "All"), all.filter { Mood($0) != .needs }, isAll: true); some(L("ทำงานอยู่", "At work"), all.filter { Mood($0) == .works }); some(L("ว่าง", "At rest"), all.filter { [.done, .free].contains(Mood($0)) })
        Spacer(minLength: 0)
      }.padding(.horizontal, 16).padding(.bottom, 10)
      let free = desk.free(all).count
      if h.soul == nil, free > 0 {
        Button { desk.ask(many: all, desk.called(h)) } label: { HStack(spacing: 9) { Image(systemName: Resting.moon).font(.system(size: 13, weight: .semibold)); Txt(Desk.words(free), .small.weight(.semibold), T.text).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0) }.foregroundStyle(T.text).padding(.horizontal, 14).frame(height: Hand.level + 10).background(T.ink(0.06), in: .capsule).contentShape(Capsule()) }
          .buttonStyle(.plain).hand().padding(.horizontal, 16).padding(.bottom, 10)
      }
      Rectangle().fill(T.line).frame(height: 1)
      // (a hundred of them: only those in sight are drawn)
      ScrollView { LazyVStack(spacing: 0) { ForEach(all) { row($0) } }.padding(.vertical, 6).thinScrollers() }.frame(maxHeight: .infinity)
      Rectangle().fill(T.line).frame(height: 1)
      VStack(alignment: .leading, spacing: 9) {
        if let said = h.said, h.draft.isEmpty {
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            if h.isGoing, !h.isWaiting { SpinArc(T.works, width: 2, part: 0.7).frame(width: 12, height: 12) } else { Image(systemName: lost == 0 ? "checkmark.circle.fill" : "exclamationmark.circle.fill").font(.system(size: 14)).foregroundStyle(lost == 0 ? T.done : T.needs) }
            Txt((lost == 0 ? L("ถึงแล้ว \(there) จาก \(h.ways.count)", "\(there) of \(h.ways.count) have it") : L("ถึงแล้ว \(there) ไม่ถึง \(lost)", "\(there) have it, \(lost) do not")) + " · " + said, .small, T.text2).lineLimit(2)
          }.padding(.horizontal, 6)
          if h.isWaiting { WaveLine(h: h).padding(.horizontal, 6) }
        } else if to.count > Horn.wave { Txt(L("ส่งทีละ \(Horn.wave) ตัว ครบใน\(WaveLine.about(Horn.lasts(to.count))) บัญชีจะได้ไม่ถูกจำกัด", "Goes to \(Horn.wave) at a time, all of them within \(WaveLine.about(Horn.lasts(to.count))), so that no account is held back"), .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6) }
        if h.isAsked { Txt(L("คำสั่งนี้จะทำทันทีใน \(to.count) เทอร์มินัล กดส่งอีกครั้งเพื่อยืนยัน", "This runs at once in \(to.count) terminals. Send it once more to be sure"), .small.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6) }
        SlashList(desk: desk, accounts: accounts(all), slash: h.slash, focus: h.focus, words: $h.draft)
        field(to)
      }.padding(.horizontal, 12).padding(.vertical, 11)
    }
    .background(T.float).clipShape(.rect(cornerRadius: 34, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(T.ink(0.16), lineWidth: 1)).shadow(color: .black.opacity(isBar ? 0.18 : 0.45), radius: isBar ? 14 : 36, y: isBar ? 4 : 16)
    .drawnAway(desk.hornEdge, now: { desk.hornEdge }, desk, wide: isBar ? Hand.bar : Hand.card.width, crosses: { desk.shift(nil) }) { desk.horn = nil }
    .background { if desk.seek == nil, desk.active == nil { Button("") { desk.horn = nil }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) } }
    .accessibilityElement(children: .contain).accessibilityLabel(L("โทรโข่งถึง \(desk.called(h))", "Megaphone to \(desk.called(h))"))
  }
  private func accounts(_ to: [Session]) -> [Account] { var seen: Set<Account> = []; return to.map(\.account).filter { seen.insert($0).inserted } }
  private func round(_ symbol: String, _ words: String, _ then: @escaping () -> Void) -> some View {
    Button(action: then) { Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 4, height: Hand.level + 4).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
  }
  private func some(_ words: String, _ who: [Session], isAll: Bool = false) -> some View {
    let ids = Set(who.map(\.id)), all = Set(desk.sessions(of: h).filter { Mood($0) != .needs }.map(\.id)), on = h.picked == ids && !ids.isEmpty && (ids != all || isAll)
    // once more on the same one: nobody, to choose one by one
    return Button { h.picked = on ? [] : ids } label: { HStack(spacing: 5) { Txt(words, .small.weight(.semibold), on ? T.onText : T.text).lineLimit(1).fixedSize(); Txt("\(ids.count)", .small, on ? T.onText.opacity(0.7) : T.text2).fixedSize() }.padding(.horizontal, 11).frame(height: Hand.level).background(on ? T.text : T.ink(0.08), in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand().accessibilityAddTraits(on ? .isSelected : [])
  }
  private func row(_ s: Session) -> some View {
    let mood = Mood(s), on = h.picked.contains(s.id), name = desk.names[s.id] ?? s.soul, about = s.about(desk.me)
    return Button { if on { h.picked.remove(s.id) } else if mood != .needs { h.picked.insert(s.id) } } label: {
      HStack(spacing: 11) {
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 19)).foregroundStyle(on ? T.accent : T.text3)
        // (one oracle has one face: there its places are told apart by their computers and by what goes on there)
        if h.soul == nil { FaceView(desk.face(s), size: Lane.face - 4) } else { Image(systemName: desk.symbol(of: s)).font(.system(size: 14)).foregroundStyle(T.text).frame(width: Lane.face - 4, height: Lane.face - 4).background(T.ink(0.08), in: .circle).overlay(Circle().strokeBorder(mood.ink, lineWidth: 2)) }
        VStack(alignment: .leading, spacing: 0) {
          Txt(h.soul == nil ? name : s.job(desk.me) ?? s.says(desk.me) ?? L("แชทหลัก", "main chat"), .row, T.text).lineLimit(1)
          if case .failed(let why)? = h.ways[s.id] { Txt(why, .small, T.danger).lineLimit(2) } else { Txt([h.machine.isEmpty ? "\(desk.at(s)) \(s.hsession)" : nil, h.soul != nil || mood == .needs || about.isEmpty ? mood.words : about].compactMap { $0 }.joined(separator: " · "), .small, mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1) }
        }
        Spacer(minLength: 0)
        switch h.ways[s.id] {
        case .waits?: Image(systemName: "clock").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2)
        case .going?: SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14)
        case .there?: Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(T.done)
        case .failed?: Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 13)).foregroundStyle(T.needs)
        case nil: Circle().fill(mood.ink).frame(width: 8, height: 8)
        }
      }.padding(.horizontal, 18).frame(minHeight: Hand.tile - 6).opacity(on || h.ways[s.id] != nil ? 1 : 0.55).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().accessibilityLabel([name, h.machine.isEmpty ? desk.at(s) : "", mood.words, about].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func field(_ to: [Session]) -> some View {
    @Bindable var h = h
    let size = Role.chat.size, line = ComposerField.line(size), off = h.draft.allSatisfy(\.isWhitespace) || to.isEmpty || h.isGoing, tall: CGFloat = 44
    var keys: ComposerKeys { var k = ComposerKeys { h.send(desk) }; k.escape = { desk.horn = nil; return true }; Slash.into(&k, desk, accounts(desk.sessions(of: h)), h.slash, $h.draft); return k }
    return HStack(alignment: .bottom, spacing: 8) {
      Button { h.draft = h.draft.hasPrefix("/") ? "" : "/"; h.focus.take() } label: { Text("/").font(.system(size: 19, weight: .semibold)).foregroundStyle(T.text).frame(width: tall, height: tall).background(T.ink(0.08), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("เลือกสกิล", "Choose a skill")).accessibilityLabel(L("เลือกสกิล", "Choose a skill"))
      HStack(alignment: .bottom, spacing: 6) {
        ComposerField(text: $h.draft, focus: h.focus, placeholder: L("บอกทุกคน", "Say it to all"), size: size, color: T.text, hint: T.text3, maxHeight: line * 6, keys: keys, onFiles: { _ in }).padding(.vertical, (tall - line) / 2)
        Button { h.send(desk) } label: { HStack(spacing: 5) { Image(systemName: "megaphone.fill").font(.system(size: 12, weight: .bold)); Text("\(to.count)").font(.system(size: 14, weight: .bold)).monospacedDigit() }.foregroundStyle(off ? T.text3 : h.isAsked ? .white : T.onText).padding(.horizontal, 12).frame(height: 34).background(off ? T.ink(0.1) : h.isAsked ? T.needs : T.text, in: .capsule).contentShape(Capsule()) }
          .buttonStyle(.plain).hand(!off).disabled(off).padding(.bottom, 5).accessibilityLabel(L("ส่งถึง \(to.count) คน", "Send to \(to.count)"))
      }.padding(.leading, 15).padding(.trailing, 5).frame(minHeight: tall).fixedSize(horizontal: false, vertical: true).background(T.ink(0.06), in: .rect(cornerRadius: tall / 2, style: .continuous)).overlay(PillRim(T.ink(0.14), lineWidth: 1, corner: tall / 2))
    }
  }
}
