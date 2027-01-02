import OracleCore
import OracleKit
import SwiftUI

// A room: a few who sit side by side in one space of herdr (/herdr-room puts them there), and hear the same word. On the page it is one box with all their faces. Pressed, everybody has a
// seat with the whole conversation in it, and under them is one field for all. A room sleeps and wakes as one, and everybody comes back to the old place (OracleCore/Reach/Dens.swift).

struct SharedRoom: Identifiable, Equatable {
  /// the space in herdr: "kim@studio/home w26"
  let id: String
  /// as herdr calls the space
  let name: String, host: String
  /// those who are awake in the order of their panes, so they sit where they were put; then those who sleep
  let all: [Session]
  var asleep: [Session] { all.filter(\.isAsleep) }
  var isAsleep: Bool { all.allSatisfy(\.isAsleep) }
  static func space(_ s: Session) -> String? { s.isAsleep ? nil : s.pane.firstIndex(of: ":").map { s.place + " " + s.pane[..<$0] } }
  /// herdr counts p1 … p9, pA … pZ, p11 …
  static func before(_ a: Session, _ b: Session) -> Bool { let x = a.pane.split(separator: ":").last ?? "", y = b.pane.split(separator: ":").last ?? ""; return (x.count, x) < (y.count, y) }
}

/// The room that is open: for each who sits there somebody who reads the conversation, as a card does
@MainActor @Observable final class Seats {
  /// the room as it is now: woken together they are in another space of herdr
  private(set) var id: String
  let key = UUID(), name: String, host: String
  private(set) var all: [Watch] = []
  /// who does not hear what is written under them. Everybody does, until one is left out
  var out: Set<String> = []
  let both = Both()
  /// how high the field with the names over it is: what is told meanwhile stands above it
  var foot: CGFloat = 108
  /// how they sit, and who is in front (RoomShape.swift). nil: nobody has chosen
  var chosen: RoomShape? { didSet { keeps() } }
  var front: String? { didSet { keeps() } }
  private let remembers: Bool
  /// (two rooms on two computers may have one name)
  private static func key(_ name: String, _ host: String) -> String { "room " + host + " " + name }
  private func keeps() { if remembers { UserDefaults.standard.set([chosen?.rawValue ?? "", front ?? ""], forKey: Self.key(name, host)) } }
  init(_ r: SharedRoom, remembers: Bool = false) {
    (id, name, host, self.remembers) = (r.id, r.name, r.host, remembers)
    if remembers, let was = UserDefaults.standard.stringArray(forKey: Self.key(r.name, r.host)), was.count == 2 { (chosen, front) = (RoomShape(rawValue: was[0]), was[1].isEmpty ? nil : was[1]) }
    sits(r.all, [])
  }
  var mine: Set<String> { Set(all.compactMap { $0.session?.session }) }
  /// Who came sits down, and who sleeps now keeps the seat: a word wakes it there. in: the room they are in by now
  func sits(_ here: [Session], _ others: [Session], in now: String? = nil) {
    if let now, now != id { id = now }
    let there = mine, known = here + others
    for w in all { w.meets(known) }
    let stay = all.filter { w in known.contains { $0.session == w.session?.session } }, new = here.filter { !there.contains($0.session) }
    guard !new.isEmpty || stay.count != all.count else { return }
    all = stay + new.map { s in let w = Watch(.right); w.look(s, opens: false); w.stand = .open; return w }
  }
  /// whoever asks something takes no words now
  var hears: [Watch] { all.filter { w in w.asks == nil && w.session.map { Mood($0) != .needs && !out.contains($0.session) } == true } }
}

struct Aside { let seats: Seats, w: Watch, session: String, wasOpen: Bool, wasKept: Bool, before: Set<UUID> }

extension Desk {
  /// Two or more in one space, or who sat in one when they went to sleep. (One conversation that is open twice is no company)
  var rooms: [SharedRoom] {
    var by: [String: [Session]] = [:], order: [String] = [], called: [String: String] = [:]
    for s in machines.flatMap(\.sessions) { if let k = SharedRoom.space(s) { if by[k] == nil { order.append(k) }; by[k, default: []].append(s) } }
    for s in machines.flatMap(\.asleep).sorted(by: { $0.den?.seat ?? 0 < $1.den?.seat ?? 0 }) { if let d = s.den { if by[d.id] == nil { order.append(d.id) }; by[d.id, default: []].append(s); called[d.id] = d.name } }
    return order.compactMap { k in
      var seen: Set<String> = []
      let own = by[k]!.filter { seen.insert($0.session).inserted }, all = own.filter { !$0.isAsleep }.sorted(by: SharedRoom.before) + own.filter(\.isAsleep)
      guard all.count > 1, let f = all.first else { return nil }
      // (as herdr calls the space. With one or none of them awake somebody who sleeps has written it down: a room keeps its name through the night)
      return SharedRoom(id: k, name: all.lazy.compactMap(\.room).first ?? called[k] ?? f.name ?? names[f.id] ?? f.soul, host: f.host, all: all)
    }
  }
  func wake(room all: [Session]) { let ids = all.filter(\.isAsleep).map(\.id); guard !ids.isEmpty else { return }; Task { await Resting.shared.wake(room: ids, reach) } }
  func enter(_ r: SharedRoom) { (horn, seek, aside) = (nil, nil, nil); seats = Seats(r, remembers: remembers) }
  /// With one of them alone, in full screen, and the others hear nothing. The room waits as it is, with what stands in its field
  func alone(_ w: Watch) {
    guard let t = seats, let s = w.session else { return }
    let before = Set(opened.map(\.id)), faces = Set(kept.map(\.id))
    leaveRoom()
    fills(with: s, alone: true)
    if let now = filled { aside = Aside(seats: t, w: now, session: s.id, wasOpen: before.contains(now.id), wasKept: faces.contains(now.id), before: before) }
  }
  /// the room one comes back to from what fills the window now. Somebody else has come into that card: then none
  var roomBehind: Seats? { aside.flatMap { $0.w.session?.id == $0.session ? $0.seats : nil } }
  /// Made small again or closed: back in the room. Whoever has gone somewhere else meanwhile is not called back
  func comesBack() {
    guard let a = aside, filled == nil, horn == nil else { return }
    aside = nil
    guard seats == nil, opened.allSatisfy({ $0 === a.w ? $0.session?.id == a.session : a.before.contains($0.id) }) else { return }
    if a.w.stand == .open, !a.wasOpen, opened.contains(where: { $0 === a.w }) { goes(a.w) { if a.w.isPin || a.wasKept { a.w.stand = a.w.rest } else { leave(a.w) } } }
    // (that it is closed needs no word here: its seat is in sight)
    (told, seats) = (nil, a.seats)
    meetsRoom()
  }
  func leaveRoom() { seats?.both.focus.drop(); seats = nil }
  /// with every look at the computers
  func meetsRoom() {
    guard let t = seats else { return }
    let mine = t.mine, all = rooms, everybody = machines.flatMap { $0.sessions + $0.asleep }.filter { mine.contains($0.session) }
    // (woken together they are in another space: the room is where the most of them are. While they come up each stands alone for a moment, and nobody loses the seat for that)
    func own(_ r: SharedRoom) -> Int { r.all.count { mine.contains($0.session) && !$0.isAsleep } }
    let wakes = everybody.contains { Resting.shared.rousing.contains($0.id) }, best = all.max { own($0) < own($1) }
    let r = (best.map(own) ?? 0) > 1 ? best : all.first { $0.id == t.id }
    t.sits(r?.all ?? everybody, wakes || r == nil ? everybody : everybody.filter(\.isAsleep), in: wakes ? nil : r?.id)
  }
  func tellRoom() {
    guard let t = seats else { return }
    tells(t.both, t.hears) { to in
      let all = to.map(self.called).joined(separator: " + ")
      return "room \(t.name)" + (all.count + t.name.count < 52 ? ": " + all : ", \(to.count) oracles")
    }
  }
}

extension Desk {
  /// "room lamp: Solis + River", "m5", "session": as it stands before the words (Transcript.scope), in words for the person
  static func heard(by to: String) -> String {
    if let m = to.wholeMatch(of: /room ([^:,]+)([:,].*)?/) { return L("ถึงทั้งห้อง \(m.1)", "to the room \(m.1)") }
    return to == "all computers" ? L("ถึงทุกเครื่อง", "to all computers") : L("ถึง \(to)", "to \(to)")
  }
}

// ── on the page ──

struct RoomsLine: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let all = desk.rooms, side: CGFloat = narrow ? 24 : 40
    if !all.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        HStack(spacing: 8) { Txt(L("ห้อง", all.count == 1 ? "Room" : "Rooms"), .crew, T.text); if all.count > 1 { Txt("\(all.count)", .crew.weight(.regular), T.text2).monospacedDigit() }; Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(T.text2); Spacer(minLength: 0) }.contentShape(Rectangle()).onTapGesture { desk.show(.rooms) }.hand().accessibilityElement(children: .combine).accessibilityAddTraits([.isHeader, .isButton]).accessibilityAction { desk.show(.rooms) }.padding(.horizontal, side)
        ScrollView(.horizontal) { HStack(spacing: 12) { ForEach(all) { RoomTile(desk: desk, r: $0) } }.padding(.horizontal, side) }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
      }.padding(.top, 18).padding(.bottom, 22).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
    }
  }
}
private struct RoomTile: View {
  let desk: Desk, r: SharedRoom
  @State private var over = false
  private func says(_ needs: Int, _ works: Int, isDone: Bool) -> String {
    if r.isAsleep { return L("หลับอยู่ทั้งห้อง", "all of them asleep") }
    if needs > 0 { return L("\(needs) ตัวรอคุณ", needs == 1 ? "1 waits for you" : "\(needs) wait for you") }
    if works > 0 { return L("\(works) กำลังทำงาน", "\(works) working") }
    return isDone ? L("เสร็จแล้ว ยังไม่ได้อ่าน", "done, unread") : L("พร้อม", "ready")
  }
  var body: some View {
    let awake = r.all.filter { !$0.isAsleep }.map(Mood.init), needs = awake.count { $0 == .needs }, works = awake.count { $0 == .works }, sleeps = r.asleep.count, size: CGFloat = 34, shown = r.all.count > 4 ? 3 : 4
    let says = says(needs, works, isDone: awake.contains(.done))
    let about = L("\(r.all.count) ตัว · \(r.host)", "\(r.all.count) · \(r.host)") + (sleeps > 0 && !r.isAsleep ? L(" · หลับ \(sleeps)", " · \(sleeps) asleep") : "")
    Button { desk.enter(r) } label: {
      HStack(spacing: 14) {
        // (their rings stand still: eight more that turn would cost more than all they say)
        LazyVGrid(columns: [GridItem(.fixed(size), spacing: 6), GridItem(.fixed(size), spacing: 6)], spacing: 6) {
          ForEach(r.all.prefix(shown), id: \.id) { s in FaceView(desk.face(s), size: size - 5).opacity(s.isAsleep ? 0.4 : 1).padding(2.5).overlay(Circle().strokeBorder(s.isAsleep ? T.ink(0.16) : Mood(s).ink, lineWidth: 1.5)) }
          if r.all.count > 4 { Txt("+\(r.all.count - 3)", .small.weight(.semibold), T.text2).frame(width: size, height: size).background(T.ink(0.08), in: .circle) }
        }.frame(width: size * 2 + 6)
        VStack(alignment: .leading, spacing: 2) {
          Txt(r.name, .row, T.text).lineLimit(1)
          Txt(about, .small, T.text2).lineLimit(1)
          Txt(says, .small.weight(needs > 0 ? .semibold : .regular), needs > 0 ? T.needsText : works > 0 ? T.worksText : T.text2).lineLimit(1)
        }
        Spacer(minLength: 0)
        if r.isAsleep { Image(systemName: Resting.moon).font(.system(size: 15, weight: .medium)).foregroundStyle(T.text2).padding(.trailing, 4) }
      // (every box as high as one with two rows of faces)
      }.padding(12).frame(width: 264, height: size * 2 + 6 + 24).background(T.card, in: .rect(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.ink(over ? 0.05 : 0))).contentShape(.rect(cornerRadius: 24, style: .continuous))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.contextMenu { RoomDeeds(desk: desk, r: r) }.accessibilityLabel(L("ห้อง \(r.name)", "Room \(r.name)") + ", " + r.all.map { desk.names[$0.id] ?? $0.soul }.joined(separator: ", ") + ", " + says)
  }
}

// ── inside ──

struct RoomPage: View {
  let desk: Desk, t: Seats
  /// on a phone: whose seat is seen
  @State private var at: UUID?
  var body: some View {
    GeometryReader { g in
      let slim = g.size.width < 640, n = t.all.count, side: CGFloat = slim ? 12 : 20
      VStack(spacing: 0) {
        head(slim).padding(.leading, slim ? 18 : 26).padding(.trailing, side).padding(.top, Self.top).padding(.bottom, 10)
        if slim {
          // (one after the other, with a bit of the next one in sight)
          ScrollView(.horizontal) { LazyHStack(spacing: 10) { ForEach(t.all) { w in RoomSeat(desk: desk, w: w, t: t, slim: true).frame(width: g.size.width - 2 * side - (n > 1 ? 14 : 0)).id(w.id) } }.scrollTargetLayout() }
            .scrollTargetBehavior(.viewAligned).scrollPosition(id: $at).scrollIndicators(.hidden).contentMargins(.horizontal, side, for: .scrollContent)
        } else {
          GeometryReader { a in
            let plan = t.shape.seats(n, in: a.size), wide = plan.needs.width > a.size.width + 1, high = plan.needs.height > a.size.height + 1
            if wide || high { ScrollView(wide ? .horizontal : .vertical) { seats(plan).thinScrollers() } } else { seats(plan) }
          }.padding(.horizontal, side)
        }
        RoomField(desk: desk, t: t, slim: slim).padding(.horizontal, side).padding(.top, 12).padding(.bottom, slim ? 10 : 18).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { t.foot = $0 }
      }.frame(width: g.size.width, height: g.size.height)
    }.background { T.page.ignoresSafeArea() }.background { if desk.seek == nil { Button("") { desk.leaveRoom() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) } }
      .onChange(of: desk.reach.board.looked, initial: true) { desk.meetsRoom() }.accessibilityElement(children: .contain).accessibilityLabel(L("ห้อง \(t.name)", "Room \(t.name)"))
  }
  #if os(macOS)
  /// under the window's own buttons
  private static let top: CGFloat = 46
  #else
  private static let top: CGFloat = 8
  #endif
  /// (all in one layer, each at its place: whoever moves to another one keeps the conversation as far as it was read)
  private func seats(_ plan: (all: [CGRect], needs: CGSize)) -> some View {
    let order = t.seated
    return ZStack(alignment: .topLeading) {
      ForEach(t.all) { w in
        if let i = order.firstIndex(where: { $0 === w }), i < plan.all.count { let r = plan.all[i]; RoomSeat(desk: desk, w: w, t: t, slim: false).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY).accessibilitySortPriority(Double(order.count - i)) }
      }
    }.frame(width: plan.needs.width, height: plan.needs.height, alignment: .topLeading)
  }
  private func head(_ slim: Bool) -> some View {
    let moods = t.all.compactMap(\.session).map(Mood.init), works = moods.count { $0 == .works }, needs = moods.count { $0 == .needs }
    return HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 0) {
        Txt(t.name, slim ? .crew : .title, T.text).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
        HStack(spacing: 6) {
          Txt(L("\(t.all.count) ตัวในห้อง · \(t.host)", "\(t.all.count) in the room · \(t.host)"), .small, T.text2).lineLimit(1)
          if needs > 0 { Txt(L("· \(needs) รอคุณ", needs == 1 ? "· 1 waits for you" : "· \(needs) wait for you"), .small.weight(.semibold), T.needsText).lineLimit(1) } else if works > 0 { Txt(L("· \(works) กำลังทำงาน", "· \(works) working"), .small, T.worksText).lineLimit(1) }
        }
      }
      Spacer(minLength: 8)
      if !slim, t.all.count > 1 { RoomShapes(t: t) }
      let here = t.all.compactMap(\.session), all = here.filter { !$0.isAsleep }, down = here.filter(\.isAsleep), free = desk.free(all), comes = down.contains { Resting.shared.rousing.contains($0.id) }
      // (one button: whoever sleeps comes first, for nobody lets a room sleep that has just begun to)
      if !down.isEmpty {
        Button { desk.wake(room: down) } label: { HStack(spacing: 7) { if comes { SpinArc(T.onText, width: 2, part: 0.7).frame(width: 13, height: 13) } else { Image(systemName: Resting.sun).font(.system(size: 13, weight: .semibold)) }; Text(comes ? Resting.waking : down.count == here.count ? L("ปลุกทั้งห้อง", "Wake the room") : L("ปลุกอีก \(down.count)", "Wake \(down.count) more")) } }
          .buttonStyle(Pill(kind: .primary, height: Hand.level + 8)).fixedSize().disabled(comes)
      } else if !free.isEmpty { Button { desk.ask(many: all, t.name, only: Set(free.map(\.id))) } label: { HStack(spacing: 7) { Image(systemName: Resting.moon).font(.system(size: 13, weight: .semibold)); if !slim { Text(L("ให้ทั้งห้องหลับ", "Let the room sleep")) } } }.buttonStyle(Pill(height: Hand.level + 8)).fixedSize().accessibilityLabel(L("ให้ทั้งห้องหลับ", "Let the room sleep")) }
      if let r = desk.rooms.first(where: { $0.id == t.id }) {
        Menu { RoomDeeds(desk: desk, r: r, isInside: true) } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 8, height: Hand.level + 8).background(T.ink(0.09), in: .circle).contentShape(Circle()) }
          .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().accessibilityLabel(L("ทำอะไรกับห้องนี้ได้", "What one can do with this room"))
      }
      Button { desk.leaveRoom() } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 8, height: Hand.level + 8).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("ออกจากห้อง", "Leave the room")).accessibilityLabel(L("ออกจากห้อง", "Leave the room"))
    }
  }
}

/// one of them: who it is, and the whole conversation
private struct RoomSeat: View {
  let desk: Desk, w: Watch, t: Seats, slim: Bool
  var body: some View {
    VStack(spacing: 0) {
      if let s = w.session {
        let mood = Mood(s), name = desk.names[s.id] ?? s.soul, about = s.about(desk.me)
        HStack(spacing: 10) {
          FaceView(desk.face(s), size: 34).padding(2.5).overlay { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.35, seconds: 1.6) } else { Circle().strokeBorder(mood.ink, lineWidth: 2) } }
          VStack(alignment: .leading, spacing: 0) {
            Txt(name, .row, T.text).lineLimit(1)
            Txt(s.isAsleep ? Resting.shared.rousing.contains(s.id) ? Resting.waking : Resting.shared.trouble[s.id] ?? L("หลับอยู่ พิมพ์แล้วจะตื่น", "asleep, a word wakes it") : [mood.words, about].filter { !$0.isEmpty }.joined(separator: " · "), .small, mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1)
          }
          Spacer(minLength: 6)
          if !slim, t.shape == .large, t.seated.first !== w {
            Button { withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.1)) { t.fronts(w) } } label: { Image(systemName: "rectangle.leadinghalf.inset.filled").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.level + 4, height: Hand.level + 4).background(T.ink(0.07), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("ให้ตัวนี้ใหญ่", "Make this one large")).accessibilityLabel(L("ให้ \(name) ใหญ่", "Make \(name) large"))
          }
          // (on a phone its chat is as large as the screen anyway)
          if !slim { Button { desk.alone(w) } label: { Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 12, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.level + 4, height: Hand.level + 4).background(T.ink(0.07), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("คุยตัวต่อตัว เต็มจอ", "Alone with it, in full screen")).accessibilityLabel(L("คุยกับ \(name) ตัวเดียว เต็มจอ", "Alone with \(name), in full screen")) }
          Button { desk.leaveRoom(); desk.look(s) } label: { Image(systemName: "arrow.up.forward").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.level + 4, height: Hand.level + 4).background(T.ink(0.07), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("เปิดแชทของมัน", "Open its chat")).accessibilityLabel(L("เปิดแชทของ \(name)", "Open the chat of \(name)"))
        }.padding(.leading, 14).padding(.trailing, 10).padding(.vertical, 9).contentShape(Rectangle()).modifier(FillsByTwo { if !slim { desk.alone(w) } })
        Rectangle().fill(T.line).frame(height: 1)
        WatchTalk(desk: desk, w: w, s: s).opacity(s.isAsleep ? 0.6 : 1)
        if let p = w.problem { Txt(p, .small, T.danger).lineLimit(3).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading) }
      }
    }
    .background(T.float, in: .rect(cornerRadius: 24, style: .continuous)).clipShape(.rect(cornerRadius: 24, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(w.session.map { Mood($0) == .needs } == true ? T.needs.opacity(0.7) : T.ink(0.14), lineWidth: 1).allowsHitTesting(false))
    .task(id: w.id) { await w.follow(desk.reach) { desk.isSeen } }
  }
}

/// one field for all of them, and who hears it
private struct RoomField: View {
  let desk: Desk, t: Seats, slim: Bool
  var body: some View {
    @Bindable var b = t.both
    let to = t.hears, all = t.all.count, hint = to.isEmpty ? L("ไม่มีใครฟังอยู่", "Nobody hears it") : to.count == 1 ? L("ถึง \(desk.called(to[0]))", "To \(desk.called(to[0]))") : to.count == all ? L("พิมพ์ถึงทุกตัวในห้อง", "Say it to the whole room") : L("พิมพ์ถึง \(to.count) ตัว", "Say it to \(to.count) of them")
    VStack(alignment: .leading, spacing: 10) {
      ScrollView(.horizontal) { HStack(spacing: 7) { ForEach(t.all) { chip($0) } } }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
      OneField(desk: desk, b: b, to: to, hint: hint, ask: L("คำสั่งนี้จะทำทันทีใน \(to.count) เทอร์มินัล กดส่งอีกครั้งเพื่อยืนยัน", "This runs at once in \(to.count) terminals. Send it once more to be sure"), label: L("ส่งให้ทั้งห้อง", "Send to the room")) { desk.tellRoom() }
    }.frame(maxWidth: 900).frame(maxWidth: .infinity)
  }
  /// pressed it does not hear the next word, and pressed again it does
  @ViewBuilder private func chip(_ w: Watch) -> some View {
    if let s = w.session {
      let name = desk.called(w), waits = w.asks != nil || Mood(s) == .needs, on = !waits && !t.out.contains(s.session)
      Button { if t.out.contains(s.session) { t.out.remove(s.session) } else { t.out.insert(s.session) } } label: {
        HStack(spacing: 7) {
          FaceView(desk.face(s), size: 24)
          Txt(name, .small.weight(.semibold), on ? T.text : T.text2).lineLimit(1).fixedSize()
          Image(systemName: waits ? "exclamationmark" : on ? "checkmark" : "plus").font(.system(size: 10, weight: .bold)).foregroundStyle(waits ? T.needsText : on ? T.text : T.text3)
        }.padding(.leading, 6).padding(.trailing, 12).frame(height: Hand.level + 6).background(T.ink(on ? 0.12 : 0.04), in: .capsule).opacity(on || waits ? 1 : 0.7).contentShape(Capsule())
      }.buttonStyle(.plain).hand(!waits).disabled(waits).accessibilityLabel(name + (waits ? ", " + L("รอคำตอบของคุณ", "waits for your answer") : "")).accessibilityAddTraits(on ? .isSelected : [])
    }
  }
}
