import OracleCore
import OracleKit
import SwiftUI

// Those who sleep, and how they get there: a press, and a yes to one question, because a finger slips; one press or a word wakes it (Resting in the kit, Sleeping.swift in the core). They
// stand quietly at the end of the lists, and nowhere among those at work.

/// The question before one sleeps, in the middle of the window, wherever it was said. It knows at once what one sees from here, and a moment later what runs there in the background
@MainActor @Observable final class SleepAsk: Identifiable {
  let s: Session, who: String, since = Date.now
  var why: [Stir]
  init(_ s: Session, _ who: String, _ why: [Stir]) { (self.s, self.who, self.why) = (s, who, why) }
  /// (it came up under a finger that may still be on its way: the first moment takes no yes)
  var isReady: Bool { -since.timeIntervalSinceNow > 0.3 }
}

extension Desk {
  private var resting: Resting { .shared }
  func canSleep(_ s: Session) -> Bool { !s.isAsleep && s.agent == "claude" && reach.canRest(s.id) }
  /// (of somebody in several places: which one)
  private func called(_ s: Session) -> String { let name = names[s.id] ?? s.soul; return place(of: s).map { L("\(name) ที่ \($0)", "\(name) on \($0)") } ?? name }
  /// nil: it is in one place only
  func place(of s: Session) -> String? { let all = spots(of: s); return all.count > 1 ? all.first { $0.id == s.id }.map { called($0, among: all) } : nil }
  /// sure: the person was asked already. Else nothing happens yet but the question
  func letSleep(_ s: Session, sure: Bool = false) {
    guard sure else { return asksToSleep(s, s.stirs) }
    // (asked now: once it sleeps it is none of its places any more)
    let who = called(s)
    Task {
      if await resting.sleep(s.id, reach, sure: true) { slept(s, who) }
      // (something runs there that nobody could see from here: once more, with that)
      else if let why = resting.asks[s.id] { asksToSleep(s, why, resting.serves[s.id]) }
      else if looked(s) == nil, let t = resting.trouble[s.id] { told = Told(face: face(s), who: called(s), what: "· " + t, undo: nil) }
    }
  }
  /// knows: its servers, where somebody has looked already
  private func asksToSleep(_ s: Session, _ why: [Stir], _ knows: Resting.Serves? = nil) {
    guard !resting.going.contains(s.id) else { return }
    resting.leave(s.id)
    resting.knows(s.id, knows)
    if knows == nil { Task { await resting.looks(s.id, reach) } }
    let a = SleepAsk(s, called(s), why)
    asksSleep = a
    Task { if let more = (try? await reach.stirs([s.id]))?[s.id], asksSleep === a { a.why = why + more.filter { !why.contains($0) } } }
  }
  /// the yes
  func sleeps(_ a: SleepAsk) {
    guard a.isReady else { return }
    asksSleep = nil
    if !a.why.isEmpty { resting.ask(a.s.id, a.why) }
    letSleep(a.s, sure: true)
  }
  /// for ten seconds it can be had back
  private func slept(_ s: Session, _ who: String) { let id = s.session; told = Told(face: face(s), who: who, what: Self.sleeps(1) + left([s]), undo: { [weak self] in self?.wakeUp(id) }, seconds: 10) }
  /// and what did not go with them
  private func left(_ all: [Session]) -> String { all.compactMap { resting.trouble[$0.id] }.first.map { ". " + $0 } ?? "" }
  func wake(_ s: Session, shown: Bool = false) { wakeUp(s.session, shown: shown) }
  private func wakeUp(_ id: String, shown: Bool = false) {
    Task {
      if await resting.wake(id, reach) || shown { return }
      guard let s = machines.flatMap({ $0.sessions + $0.asleep }).first(where: { $0.id == id }) else { return }
      // (what it asks is answered on its card)
      if resting.stands[id] != nil { read(s) } else if let t = resting.trouble[id] { told = Told(face: face(s), who: called(s), what: "· " + t, undo: nil) }
    }
  }

  // ── many at once ──
  func free(_ all: [Session]) -> [Session] { all.filter { [.done, .free].contains(Mood($0)) && canSleep($0) } }
  static func words(_ free: Int) -> String { L("ให้ตัวที่ว่างหลับ (\(free) ตัว \(Resting.room(free)))", "Let the free ones sleep (\(free), \(Resting.room(free)))") }
  /// only: these have a tick at first, and not everybody who is free
  func ask(many all: [Session], _ title: String, only: Set<String>? = nil) {
    horn = nil
    // Opened for one team or one computer it has everybody all the same, and that one is chosen in the filters: one press more, and the others are there, too. (Nobody of them has a tick then but who may well sleep)
    let some = all, everybody = machines.filter { !$0.isLost }.flatMap(\.sessions), here = Set(some.map(\.id)), hosts = Set(some.map(\.host)), crews = Set(some.map(Many.crew))
    let isPart = !some.isEmpty && some.count < everybody.count && here.isSubset(of: Set(everybody.map(\.id))), all = isPart ? everybody : some
    let a = Advisor(self), order = all.map { ($0, a.advice($0).rawValue, heard($0)) }.sorted { ($0.1, $0.2, $0.0.id) < ($1.1, $1.2, $1.0.id) }.map(\.0)
    many = Many(title, order, free: only ?? Set(free(some).filter { !isOften($0) }.map(\.id)).union(isPart ? free(all).filter { !here.contains($0.id) && !isOften($0) && a.advice($0) == Advice.allCases[0] }.map(\.id) : []))
    if isPart { many?.begins(hosts, crews.count < Set(everybody.filter { hosts.contains($0.host) }.map(Many.crew)).count ? crews : []) }
    if let m = many { Task { await m.look(reach) }; Task { await m.weigh(reach) } }
  }
  func go(_ m: Many) {
    let who = m.goers, clears = m.sweeps ? m.places(who) : [:], folders = who.reduce(into: [String: Set<String>]()) { if let f = m.weights[$1.id]?.folder { $0[f, default: []].insert($1.id) } }, names = Dictionary(who.map { ($0.id, called($0)) }) { a, _ in a }
    many = nil
    Task {
      let b = Bedtime()
      // (from the first one on they can be had back; one that takes long holds up nobody)
      @MainActor func tell(_ left: Int = 0) {
        guard !b.back, !b.done.isEmpty else { return }
        let ids = b.done.map(\.session), undo: () -> Void = { [weak self] in b.back = true; for id in ids { self?.wakeUp(id) } }
        let t = Told(face: face(b.done[0]), who: names[b.done[0].id] ?? "", what: Self.sleeps(b.done.count) + (left > 0 ? L(". อีก \(left) ตัวยังตื่นอยู่", ". \(left) stay awake, they are at work by now") : "") + self.left(b.done), undo: undo, seconds: 10 + Double(who.count) / 2)
        if b.bar != nil, told?.id == b.bar { told?.what = t.what; told?.undo = undo } else if b.bar == nil || left > 0 { told = t; b.bar = t.id }
      }
      // (each looks for itself once more: somebody may have begun to work meanwhile, and nobody said yes to that)
      await inTurn(who, most: 3) { @MainActor s in
        if let why = m.stirs[s.id], !why.isEmpty { Resting.shared.ask(s.id, why) }
        Resting.shared.knows(s.id, m.serves[s.id] ?? Resting.Serves([]))
        if await Resting.shared.sleep(s.id, self.reach, sure: true) { b.done.append(s); if b.back { self.wakeUp(s.session) } else { tell() } }
        return !b.back
      }
      // (what they built: only where all of them sleep now, and nobody was taken back. The computer itself looks once more whether anything runs there)
      let sleep = Set(b.done.map(\.id)); var freed = 0.0
      for f in clears.keys.sorted() where !b.back && folders[f]?.isSubset(of: sleep) == true { freed += (try? await reach.sweep(f)) ?? 0 }
      if freed > 0, b.bar != nil, told?.id == b.bar { told?.what += L(" ล้างดิสก์ \(Claim.words(freed))", ". \(Claim.words(freed)) of disk cleared") }
      if b.done.isEmpty { told = who.first.map { Told(face: face($0), who: called($0), what: L("ยังตื่นอยู่", "is still awake"), undo: nil) } } else if who.count > b.done.count { tell(who.count - b.done.count) }
    }
  }
  private static func sleeps(_ n: Int) -> String { n == 1 ? L("หลับแล้ว", "sleeps") : L("และอีก \(n - 1) ตัวหลับแล้ว", "and \(n - 1) more sleep") }
}

/// who sleeps by now of several that were sent to bed together, the line that says so, and whether the person took it back
@MainActor private final class Bedtime { var done: [Session] = [], bar: UUID?, back = false }

/// a computer or a team of which some shall sleep: who is there, and who of them would stop with something
@MainActor @Observable final class Many: Identifiable {
  let title: String, all: [Session]
  var picked: Set<String>
  private(set) var stirs: [String: [Stir]] = [:]
  /// what they leave behind, and what of it shall end
  private(set) var serves: [String: Resting.Serves] = [:]
  func tick(_ id: String, _ s: LeftServer) { serves[id]?.ends.formSymmetricDifference([s.id]) }
  /// (only of those who go)
  func servers(_ s: Session) -> Resting.Serves? { picked.contains(s.id) ? serves[s.id].flatMap { $0.all.isEmpty ? nil : $0 } : nil }
  /// What goes on without them, for the foot of the sheet: whoever has a server may stand far down in the list
  func runsOn(_ name: (Session) -> String) -> String? {
    let all = goers.compactMap { s in servers(s).map { v in (name(s), v.all.filter { !v.ends.contains($0.id) }.count) } }.filter { $0.1 > 0 }, n = all.reduce(0) { $0 + $1.1 }
    return n == 0 ? nil : L("เซิร์ฟเวอร์ \(n) ตัวยังเปิดต่อ: ", n == 1 ? "1 server runs on: " : "\(n) servers run on: ") + all.map(\.0).joined(separator: ", ")
  }
  /// asked so far: those on the page first, the others behind them
  private var asked: Set<String> = []
  private var weighed: Set<String> = []
  var isRead: Bool { goers.allSatisfy { asked.contains($0.id) } }
  func isAsked(_ s: Session) -> Bool { asked.contains(s.id) }
  /// Only those on these computers, and in these herdr sessions ("m5 laris-co"); none chosen: all of them. Whoever is not shown does not sleep either, ticked or not
  private(set) var hosts: Set<String> = []
  private(set) var crews: Set<String> = []
  static func crew(_ s: Session) -> String { s.host + " " + s.hsession }
  func turns(host h: String) { hosts.formSymmetricDifference([h]); if !hosts.isEmpty { crews = crews.filter { c in all.contains { Self.crew($0) == c && hosts.contains($0.host) } } } }
  func turns(crew c: String) { crews.formSymmetricDifference([c]) }
  /// what is chosen, in words
  var said: String { crews.isEmpty ? hosts.isEmpty ? L("ทุกเครื่อง", "All computers") : hosts.sorted().joined(separator: ", ") : crews.sorted().map { c in let p = c.split(separator: " ", maxSplits: 1); return p.count == 2 ? L("\(p[1]) บน \(p[0])", "\(p[1]) on \(p[0])") : c }.joined(separator: ", ") }
  func begins(_ h: Set<String>, _ c: Set<String>) { (hosts, crews) = (h, c) }
  func showsAll() { (hosts, crews) = ([], []) }
  var shown: [Session] { all.filter { (hosts.isEmpty || hosts.contains($0.host)) && (crews.isEmpty || crews.contains(Self.crew($0))) } }
  /// who sleeps when one presses the button
  var goers: [Session] { shown.filter { picked.contains($0.id) } }
  init(_ title: String, _ all: [Session], free: Set<String>) { (self.title, picked, self.all) = (title, free, all) }
  /// what each gives back, measured when the sheet comes up. Until then, and for whoever does not answer, what is usual
  private(set) var weights: [String: Weight] = [:]
  var isWeighed: Bool { shown.allSatisfy { weighed.contains($0.id) } }
  /// and what they built is cleared, too. Nobody does that unasked
  var sweeps = false
  /// the numbers computer by computer
  var isSplit = false
  /// as a page of its own, with what each said last (Bucket.swift), and not as a sheet of names
  var isFull = false
  var heard: [String: Murmur] = [:]
  static let usual = 0.37 * 1_073_741_824
  func ram(_ all: [Session]) -> Double { all.reduce(0) { $0 + (weights[$1.id]?.ram ?? Self.usual) } }
  /// each place once, and only where everybody who stands in it goes to sleep
  func places(_ all: [Session]) -> [String: Double] {
    let goes = Set(all.map(\.id)), stays = Set(self.all.filter { !goes.contains($0.id) }.compactMap { weights[$0.id]?.folder })
    return Dictionary(all.compactMap { s in weights[s.id].flatMap { w in w.folder.flatMap { f in w.disk > 0 && !stays.contains(f) ? (f, w.disk) : nil } } }) { a, _ in a }
  }
  func disk(_ all: [Session]) -> Double { places(all).values.reduce(0, +) }
  private var turns: [[Session]] { let first = shown, there = Set(first.map(\.id)); return [first, all.filter { !there.contains($0.id) }].filter { !$0.isEmpty } }
  func weigh(_ reach: any Reaching) async {
    for some in turns { let r = (try? await reach.weights(some.filter { $0.agent == "claude" }.map(\.id))) ?? [:]; weights.merge(r) { $1 }; weighed.formUnion(some.map(\.id)) }
  }
  func look(_ reach: any Reaching) async {
    for some in turns {
      let who = some.filter { $0.agent == "claude" }.map(\.id)
      async let left = try? reach.servers(who)
      let r = (try? await reach.stirs(who)) ?? [:], servers = await left ?? [:], ids = Set(some.map(\.id))
      serves.merge(servers.mapValues { Resting.Serves($0) }) { $1 }; stirs.merge(r) { $1 }; asked.formUnion(ids)
      // who has a bot, or something that runs, stands there without a tick
      picked = picked.filter { !ids.contains($0) || r[$0]?.isEmpty == true }
    }
  }
}

/// "3 asleep", the last line of a list, and those three when it is pressed
struct AsleepLine: View {
  let desk: Desk, key: String, all: [Session]
  /// where, if nothing above says so
  var at = false
  var body: some View {
    let id = "asleep:" + key, open = desk.turned.contains(id), words = L("หลับอยู่ \(all.count)", "\(all.count) asleep")
    if !all.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.turn(id) } } label: {
          HStack(spacing: 9) {
            Image(systemName: Resting.moon).font(.system(size: 12, weight: .medium)).foregroundStyle(T.text3).frame(width: 20)
            Txt(words, .small, T.text2).fixedSize()
            if !open { HStack(spacing: -6) { ForEach(all.prefix(Faces.most)) { FaceView(desk.face($0), size: Hand.tiny - 2).opacity(0.45) } } }
            Spacer(minLength: 0)
            Chevron(open: open)
          }.padding(.horizontal, 6).frame(minHeight: Hand.level + 8).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().accessibilityLabel(words).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
        if open { Tiles(least: Lane.tile + 60, gap: 8) { ForEach(all) { SleepTile(desk: desk, s: $0, at: at ? desk.at($0) : nil).id("asleep " + key + $0.id) } } }
      }
    }
  }
}

/// one that sleeps: a press reads what was said, the sun wakes it
struct SleepTile: View {
  let desk: Desk, s: Session
  var at: String? = nil
  var body: some View {
    let name = desk.names[s.id] ?? s.soul, looked = desk.isLooked(s), side = Hand.level + 10
    Hover("asleep:" + s.id) { over in
      Button { desk.look(s) } label: {
        HStack(spacing: 11) {
          SleepFace(face: desk.face(s), size: Lane.face, ground: T.tile, isWaking: s.isWaking)
          VStack(alignment: .leading, spacing: 0) {
            Txt(name, .row, T.text2).lineLimit(1).truncationMode(.middle)
            Txt(Resting.shared.trouble[s.id] ?? line, .small, Resting.shared.trouble[s.id] != nil ? T.danger : s.isWaking ? T.worksText : T.text3).lineLimit(1)
          }
          Spacer(minLength: 0)
          if let at { Txt(at, .small, T.text3).lineLimit(1).fixedSize() }
          Color.clear.frame(width: side - 12, height: 1)
        }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: Hand.tile, alignment: .leading).background(T.tile.opacity(0.55), in: .rect(cornerRadius: 13, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(T.ink(over ? 0.05 : 0)).strokeBorder(T.ink(looked ? 0.3 : 0), lineWidth: 1.5)).contentShape(.rect(cornerRadius: 13, style: .continuous))
      }.buttonStyle(.plain).hand().accessibilityLabel([name, s.isWaking ? Resting.waking : L("หลับ", "asleep"), line, at ?? ""].joined(separator: ", "))
        .overlay(alignment: .trailing) { if !s.isWaking { WakeRound(desk: desk, s: s, size: side).padding(.trailing, 8) } }
    }
  }
  /// what it was about, and since when it sleeps
  private var line: String { s.isWaking ? Resting.waking : [s.about(desk.me), s.slept.map(Resting.since) ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }
}

/// a pale face with a small moon; a ring turns round it while it wakes
struct SleepFace: View {
  let face: Face, size: CGFloat, ground: Color, isWaking: Bool
  var body: some View {
    FaceView(face, size: size).opacity(isWaking ? 0.8 : 0.45)
      .overlay { if isWaking { SpinArc(T.works, width: 2, part: 0.35, seconds: 1.6).padding(-4) } }
      .overlay(alignment: .bottomTrailing) { if !isWaking { Image(systemName: "moon.fill").font(.system(size: size * 0.24, weight: .bold)).foregroundStyle(T.text2).padding(2.5).background(ground, in: .circle).offset(x: 3, y: 3) } }
  }
}
struct WakeRound: View {
  let desk: Desk, s: Session, size: CGFloat
  var body: some View {
    Button { desk.wake(s) } label: { Image(systemName: Resting.sun).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(T.text).frame(width: size, height: size).background(T.ink(0.09), in: .circle).contentShape(Circle()) }
      .buttonStyle(.plain).hand().help(Resting.wake).accessibilityLabel(L("ปลุก \(desk.names[s.id] ?? "")", "Wake \(desk.names[s.id] ?? "")"))
  }
}

// ── on the card ──

/// Shall it sleep? Like an alert of the system, over everything, with its face: the way back is as near as the yes, a press beside it and Esc are a no, Return is a yes
struct SleepAlert: View {
  let desk: Desk
  var body: some View {
    ZStack {
      if let a = desk.asksSleep {
        Button { desk.asksSleep = nil } label: { Rectangle().fill(T.shade).ignoresSafeArea() }.buttonStyle(.plain).accessibilityHidden(true).transition(.opacity)
        card(a).transition(Motion.isLess ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
      }
    }.moves(.easeOut(duration: 0.16), desk.asksSleep?.id)
  }
  private func card(_ a: SleepAsk) -> some View {
    let tall: CGFloat = Hand.hasTouch ? 50 : 40
    return VStack(spacing: 0) {
      FaceView(desk.face(a.s), size: 60).overlay(alignment: .bottomTrailing) { Image(systemName: Resting.moon).font(.system(size: 13, weight: .bold)).foregroundStyle(T.onText).frame(width: 27, height: 27).background(T.text, in: .circle).overlay(Circle().strokeBorder(T.bar, lineWidth: 2.5).padding(-2)).offset(x: 6, y: 4) }.accessibilityHidden(true)
      Txt(L("ให้ \(a.who) หลับไหม", "Let \(a.who) sleep?"), .beside, T.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 14)
      Txt(Self.what(a.why), .body, a.why.isEmpty ? T.text2 : T.needsText).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
      if let s = Resting.shared.serves[a.s.id], !s.all.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          Txt(Resting.servers(s.all.count), .small.weight(.semibold), T.text).fixedSize(horizontal: false, vertical: true)
          ServerTicks(s, size: Role.body.size, text: T.text, soft: T.text2, on: T.accent) { Resting.shared.tick(a.s.id, $0) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 9).background(T.ink(0.06), in: .rect(cornerRadius: 14, style: .continuous)).padding(.top, 14)
      }
      HStack(spacing: 10) {
        Button { desk.asksSleep = nil } label: { Text(L("ยกเลิก", "Cancel")).frame(maxWidth: .infinity) }.buttonStyle(Wide(isYes: false, height: tall))
        Button { desk.sleeps(a) } label: { Text(Resting.sleep).frame(maxWidth: .infinity) }.buttonStyle(Wide(isYes: true, height: tall))
      }.padding(.top, 20)
    }.padding(20).frame(width: 330).background(T.bar, in: .rect(cornerRadius: 26, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(T.ink(0.16), lineWidth: 0.5).allowsHitTesting(false)).shadow(color: .black.opacity(0.45), radius: 30, y: 14)
      .background { MenuKeys(isOn: true) { k in if k == .take { desk.sleeps(a) } else if k == .escape { desk.asksSleep = nil }; return true } }
      .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityLabel(L("ให้ \(a.who) หลับไหม", "Let \(a.who) sleep?"))
      .sensoryFeedback(.warning, trigger: a.id)
  }
  /// what stops with it, or that nothing does
  static func what(_ why: [Stir]) -> String {
    let all = why.map { w in switch w { case .works: L("กำลังทำงานอยู่ งานที่ค้างจะหยุด", "It is at work, and that stops"); case .asks: L("กำลังรอคุณตอบอยู่", "It waits for your answer"); case .bot: L("บอทของมันจะออฟไลน์", "Its bot goes offline") } }
    return all.isEmpty ? L("ที่คุยไว้ไม่หาย ปลุกเมื่อไหร่ก็คุยต่อได้", "Nothing you said is lost. Wake it, and you go on") : all.joined(separator: "\n")
  }
  private struct Wide: ButtonStyle {
    let isYes: Bool, height: CGFloat
    func makeBody(configuration c: Configuration) -> some View {
      c.label.font(.system(size: Role.row.size, weight: .semibold)).lineLimit(1).foregroundStyle(isYes ? T.onText : T.text).frame(height: height).background(isYes ? T.text : T.ink(0.1), in: .capsule).opacity(c.isPressed ? 0.8 : 1).contentShape(Capsule()).hand()
    }
  }
}

/// why it did not work, under the buttons of the card, where the moon was pressed
struct RestTrouble: View {
  let desk: Desk, s: Session
  var body: some View {
    let r = Resting.shared
    if let t = r.trouble[s.id], !s.isAsleep {
      Txt(t, .small.weight(.semibold), .white).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 14).padding(.vertical, 9).background(.black.opacity(0.72), in: .rect(cornerRadius: 16, style: .continuous)).onTapGesture { r.leave(s.id) }
    }
  }
}

/// over the field of one that sleeps: a press wakes it, and so does a word
struct WakeStrip: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let r = Resting.shared
    VStack(alignment: .leading, spacing: 8) {
      if let w = r.stands[s.id] {
        if case .trust = w.opened {
          Txt(L("Claude Code ถามว่าเชื่อถือไฟล์ในโฟลเดอร์นี้ไหม", "Claude Code asks whether it may trust the files in this folder"), .body.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 8) { Button(L("เชื่อถือ", "Trust them")) { Task { await r.trust(s.id, true, desk.reach) } }.buttonStyle(Pill(kind: .primary, height: 36)); Button(L("ไม่ ให้หลับต่อ", "No, let it sleep on")) { Task { await r.trust(s.id, false, desk.reach) } }.buttonStyle(Pill(height: 36)) }
        } else { Txt(Say.problem("it did not wake"), .body, T.needsText).fixedSize(horizontal: false, vertical: true) }
      } else if let t = r.trouble[s.id] { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true) }
      if s.isWaking {
        HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(Resting.waking, .body.weight(.semibold), T.worksText) }.frame(maxWidth: .infinity, minHeight: 40)
      } else {
        // (with words in the field there are two ways: to wake it, or to look for them in what was talked about)
        HStack(spacing: 8) {
          if s.agent != nil, !w.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { RecallButton(desk: desk, w: w) }
          Button { desk.wake(s, shown: true) } label: { HStack(spacing: 8) { Image(systemName: Resting.sun).font(.system(size: 15, weight: .semibold)); Text(Resting.wake) }.frame(maxWidth: .infinity) }.buttonStyle(Pill(kind: .primary, height: 40)).accessibilityLabel(Resting.wake)
        }
        if let t = w.recallTrouble { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true) }
      }
    }.padding(.horizontal, 12).padding(.top, 11)
  }
}

// ── the menus ──

/// in the line of a computer or a team: how many of it are free. A press shows them ticked, one more lets them sleep. Its room stays, so that all lines have their numbers under each other
struct FreeMoon: View {
  let desk: Desk, all: [Session], title: String
  @Environment(\.isNarrow) private var narrow
  @Environment(\.isPhone) private var phone
  var body: some View {
    let n = desk.free(all).count
    Hover("free:" + title) { over in
      Button { desk.ask(many: all, title) } label: {
        HStack(spacing: 4) { Image(systemName: Resting.moon).font(.system(size: 12, weight: .medium)); Text("\(n)").font(Role.small.font).monospacedDigit() }.foregroundStyle(over ? T.text : T.text2).fixedSize()
          .frame(width: narrow ? 44 : 50, height: phone ? 44 : 40).background(T.ink(over ? 0.08 : 0), in: .capsule).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().help(Desk.words(n)).accessibilityLabel(Desk.words(n) + ", " + title)
    }.opacity(n > 1 ? 1 : 0).disabled(n < 2).accessibilityHidden(n < 2).padding(.leading, narrow ? 2 : 8)
  }
}

/// what one can do with everybody on a computer, in a team, or on a work
struct CallMenu: View {
  let desk: Desk, all: [Session], title: String, call: () -> Void
  var body: some View {
    let free = desk.free(all).count
    Button { call() } label: { Label(L("ส่งถึงทุกคนที่นี่…", "Message everybody here…"), systemImage: "megaphone") }
    Button { desk.ask(many: all, title) } label: { Label(Desk.words(free), systemImage: Resting.moon) }.disabled(free == 0)
  }
}
/// what a line of the finder has: for somebody in several places a line for each
struct RestMenu: View {
  let desk: Desk, spots: [Spot]
  var body: some View {
    let can = spots.filter { desk.canSleep($0.session) }
    if can.count == 1 { one(can[0], Resting.sleep) } else if can.count > 1 { Menu { ForEach(can) { one($0, $0.words) } } label: { Label(Resting.sleep, systemImage: Resting.moon) } }
  }
  private func one(_ p: Spot, _ words: String) -> some View { Button { desk.letSleep(p.session) } label: { Label(words, systemImage: Resting.moon) } }
}

/// who of a computer or a team shall sleep: everybody by name, the free ones with a tick. One press, and no second question
/// Which computers, and under them which herdr sessions there. A press shows these alone, a second one lets them go again
private struct ManyChips: View {
  let m: Many
  var body: some View {
    let hosts = Dictionary(grouping: m.all, by: \.host).mapValues(\.count).sorted { ($1.value, $0.key) < ($0.value, $1.key) }
    let crews = Dictionary(grouping: m.all.filter { m.hosts.isEmpty || m.hosts.contains($0.host) }, by: Many.crew).sorted { ($1.value.count, $0.key) < ($0.value.count, $1.key) }, many = Set(crews.map { $0.value[0].host }).count > 1
    VStack(alignment: .leading, spacing: 8) {
      if hosts.count > 1 {
        row { chip(L("ทุกเครื่อง", "All"), m.all.count, m.hosts.isEmpty && m.crews.isEmpty) { m.showsAll() }; ForEach(hosts, id: \.key) { h in chip(h.key, h.value, m.hosts.contains(h.key), "desktopcomputer") { m.turns(host: h.key) } } }
      }
      if crews.count > 1 { row { ForEach(crews, id: \.key) { c in let s = c.value[0]; chip(many ? "\(s.hsession) · \(s.host)" : s.hsession, c.value.count, m.crews.contains(c.key), "person.2") { m.turns(crew: c.key) } } } }
    }
  }
  private func row(@ViewBuilder _ all: () -> some View) -> some View { ScrollView(.horizontal) { HStack(spacing: 7) { all() }.padding(.horizontal, 18).thinScrollers() }.scrollIndicators(.hidden) }
  private func chip(_ words: String, _ n: Int, _ on: Bool, _ symbol: String? = nil, _ then: @escaping () -> Void) -> some View {
    Button(action: then) {
      HStack(spacing: 6) { if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }; Text(words).font(.system(size: 14, weight: .semibold)).lineLimit(1); Text("\(n)").font(.system(size: 13)).monospacedDigit().opacity(0.65) }
        .foregroundStyle(on ? T.onText : T.text).padding(.horizontal, 12).frame(height: Hand.hasTouch ? 38 : 30).background(on ? T.text : T.ink(0.08), in: .capsule).contentShape(Capsule())
    }.buttonStyle(.plain).hand().accessibilityLabel("\(words), \(n)").accessibilityAddTraits(on ? .isSelected : [])
  }
}
struct ManySheet: View {
  let desk: Desk, m: Many
  var body: some View {
    GeometryReader { g in
      let narrow = g.size.width < 600, n = m.goers.count, row = Hand.tile - 2, shown = m.shown, hasChips = Set(m.all.map(Many.crew)).count > 1, most = g.size.height - (narrow ? 230 : 290) - Claim.high(m) - (hasChips ? 104 : 0), advisor = Advisor(desk), parts = Dictionary(grouping: shown) { advisor.advice($0, m.stirs[$0.id] ?? []) }, title: CGFloat = 46, said: CGFloat = 22, left = shown.compactMap(m.servers).reduce(0) { $0 + said + ServerTicks.row * min(4.5, CGFloat($1.all.count)) }
      ZStack(alignment: .top) {
        Veil { desk.many = nil }
        VStack(spacing: 0) {
          HStack(spacing: 13) {
            Image(systemName: Resting.moon).font(.system(size: 19, weight: .semibold)).foregroundStyle(T.onText).frame(width: 46, height: 46).background(T.text, in: .circle)
            VStack(alignment: .leading, spacing: 0) { Txt(L("ให้ใครหลับบ้าง", "Who shall sleep?"), .crew, T.text); Txt(m.said, .small, T.text2).lineLimit(1) }
            Spacer(minLength: 0)
            Button { m.isFull = true } label: { Image(systemName: "square.grid.2x2").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 8, height: Hand.level + 8).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("ดูคำสุดท้ายของแต่ละตัว", "See what each said last")).accessibilityLabel(L("ดูคำสุดท้ายของแต่ละตัว", "See what each said last"))
            Button { desk.many = nil } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 8, height: Hand.level + 8).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ปิด", "Close"))
          }.padding(.horizontal, 18).padding(.vertical, 14)
          if hasChips { ManyChips(m: m).padding(.bottom, 12) }
          Claim(desk: desk, m: m, narrow: narrow).padding(.horizontal, 18).padding(.bottom, 12)
          Rectangle().fill(T.line).frame(height: 1)
          ScrollView {
            LazyVStack(spacing: 0) {
              ForEach(Advice.allCases, id: \.self) { a in
                if let some = parts[a] {
                  HStack(alignment: .firstTextBaseline, spacing: 8) { Txt("\(a.words) \(some.count)", .small.weight(.semibold), T.text).fixedSize(); Txt(a.why, .small, T.text2).lineLimit(1); Spacer(minLength: 0) }.padding(.horizontal, 18).padding(.bottom, 5).frame(height: title, alignment: .bottom).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                  ForEach(some) { s in
                    line(s).frame(height: row)
                    if let v = m.servers(s) {
                      VStack(alignment: .leading, spacing: 0) {
                        Txt(Resting.servers(v.all.count), .small, T.text2).lineLimit(1).frame(height: said)
                        ServerTicks(v, size: Role.small.size, text: T.text, soft: T.text2, on: T.accent) { m.tick(s.id, $0) }
                      }.padding(.leading, 49).padding(.trailing, 18)
                    }
                  }
                }
              }
            }.padding(.bottom, 8).thinScrollers()
          }.frame(height: min(max(row * 2, most), CGFloat(shown.count) * row + CGFloat(parts.count) * title + left + 8))
          Rectangle().fill(T.line).frame(height: 1)
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
              Txt(L("บทสนทนาอยู่ครบ", "Every conversation stays"), .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
              if let on = m.runsOn({ desk.names[$0.id] ?? $0.soul }) { Txt(on, .small, T.text).lineLimit(1) }
            }
            Spacer(minLength: 0)
            Button { desk.go(m) } label: { HStack(spacing: 7) { Image(systemName: Resting.moon).font(.system(size: 13, weight: .bold)); Text(L("ให้ \(n) ตัวหลับ", "Let \(n) sleep")) } }.buttonStyle(Pill(kind: .primary, height: 44)).disabled(n == 0 || !m.isRead).fixedSize()
          }.padding(.leading, 18).padding(.trailing, 14).padding(.vertical, 12)
        }
        .background(T.bar, in: .rect(cornerRadius: 24, style: .continuous)).clipShape(.rect(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: .black.opacity(0.35), radius: 26, y: 10)
        .frame(width: max(280, min(540, g.size.width - (narrow ? 20 : 80)))).padding(.top, narrow ? 10 : min(96, g.size.height * 0.11))
        .accessibilityElement(children: .contain).accessibilityLabel(L("ให้ใครหลับบ้าง", "Who shall sleep?"))
      }
    }.background { Button("") { desk.many = nil }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
  }
  private func line(_ s: Session) -> some View {
    let on = m.picked.contains(s.id), mood = Mood(s), name = desk.names[s.id] ?? s.soul, about = [Set(m.all.map(\.host)).count > 1 ? desk.at(s) : "", s.about(desk.me)].filter { !$0.isEmpty }.joined(separator: " · "), why = m.stirs[s.id] ?? [], can = desk.canSleep(s) && (!m.isAsked(s) || m.stirs[s.id] != nil)
    let says = why.contains(.bot) && mood != .works && mood != .needs ? L("มีบอท จะออฟไลน์", "has a bot: it goes offline") : mood == .needs || why.contains(.asks) ? L("รอคุณตอบ", "waits for you") : mood == .works || why.contains(.works) ? L("กำลังทำงาน", "at work") : !can ? L("ให้หลับไม่ได้", "cannot sleep") : ""
    return Button { if on { m.picked.remove(s.id) } else { m.picked.insert(s.id) } } label: {
      HStack(spacing: 11) {
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 19)).foregroundStyle(on ? T.accent : T.text3)
        FaceView(desk.face(s), size: Lane.face - 4)
        VStack(alignment: .leading, spacing: 0) { Txt(name, .row, T.text).lineLimit(1); if !about.isEmpty { Txt(about, .small, T.text2).lineLimit(1) } }
        Spacer(minLength: 6)
        // since when nobody heard of it: that is what one decides by
        if says.isEmpty, desk.isOften(s), let h = desk.heat(s) { HStack(spacing: 6) { HeatBadge(heat: h, ground: T.bar); Txt(L("คุยบ่อย", "talked to a lot"), .small, Heat.text).lineLimit(1) }.fixedSize() }
        else if says.isEmpty { HStack(spacing: 5) { if desk.isPinned(s) { Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(T.text2) }; let at = desk.heard(s); Txt(at > 0 ? Desk.quiet(at) : L("ไม่รู้ว่าเมื่อไร", "nobody knows since when"), .small, T.text2).monospacedDigit() }.lineLimit(1).fixedSize() }
        if m.isWeighed, let w = m.weights[s.id], w.ram > 0 { Txt(Claim.words(w.ram), .small.weight(.semibold), on ? T.text : T.text3).monospacedDigit().lineLimit(1).frame(width: 62, alignment: .trailing) }
        if !says.isEmpty { Txt(says, .small, mood == .needs ? T.needsText : mood == .works || why.contains(.works) ? T.worksText : T.text2).lineLimit(1).fixedSize() }
      }.padding(.horizontal, 18).frame(maxHeight: .infinity).opacity(can ? 1 : 0.5).contentShape(Rectangle())
    }.buttonStyle(.plain).hand(can).disabled(!can).accessibilityLabel([name, says.isEmpty ? desk.isOften(s) ? desk.heat(s)?.spoken ?? "" : desk.heard(s) > 0 ? Desk.quiet(desk.heard(s)) : "" : says, about].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
  }
}
