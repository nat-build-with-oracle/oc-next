import OracleCore
import OracleKit
import SwiftUI

// Whoever was made small stays at hand as a round face at a side of the page. There may be as many as one likes, left and right, each where one left it; a click brings its card. The
// pinned ones can stand there, too, instead of in the bar over the page.

extension Desk {
  /// one oracle has one face, in however many places it is
  func soul(_ s: Session) -> String { reach.board.soul(of: s.chat)?.id ?? s.soul }
  /// everybody with a place at a side; whoever is open keeps it
  var placed: [Watch] { watches.filter { $0.session != nil && $0.isKept } }
  /// every face there is
  var faces: [Watch] { placed.filter { $0.stand != .open } }
  /// so much of the page's end lies under a card or a face: the page scrolls that much further, and nothing stays out of reach
  func covers(_ ground: Ground) -> CGFloat {
    // (the button at its foot is always there: Idea.swift)
    if isPhone { return 88 }
    return max(ground.isOver && corner.isBeside ? Hand.card.height : 60, faces.contains { $0.stand == .small && $0.high > 0.8 } ? Hand.bubble + 56 : 0)
  }

  /// Three faces, and no more: whoever was looked at longest ago gives up the place. Pins do not count, somebody put them there
  static let most = 3
  func few() {
    let all = placed.filter { !$0.isPin && $0.stand != .open }.sorted { $0.used < $1.used }
    for w in all.dropLast(Self.most) { leave(w) }
  }
  /// a face is pressed
  func open(_ w: Watch, beside: Bool = Desk.isAside) {
    guard let s = w.session else { return }
    horn = nil
    hears(s)
    let w = card(for: s, beside: beside)
    w.stand = .open
    lastAway = nil
    evens()
    w.focus.take()
  }
  /// the card becomes a face, where it stood before, or at the foot of its side
  /// (the only card of an app for one oracle stays)
  func fold(_ w: Watch) { guard !Solo.isOn else { return }; goes(w) { w.stand = w.rest }; lastAway = w }
  /// A finger drew the card to its edge. There its face waits, half behind it and in the middle, where one finds it again; of several the last one, and the others above it. Whoever has a
  /// place of its own at that side goes back there, and a pin wherever it is
  func tuck(_ w: Watch) {
    guard !Solo.isOn else { return }
    let isOwn = w.isPin || (w.side == w.edge && w.high != 1 && w.high != Self.middle)
    if !isOwn { (w.side, w.high) = (w.edge, Self.middle) }
    goes(w) { w.stand = .away; if !isOwn { w.came = -w.used } }
    lastAway = w
  }
  static let middle: CGFloat = 0.5
  /// A finger drew the card down by its head: it is a face there, at the edge that is nearer
  func circles(_ w: Watch, at p: CGPoint) {
    (w.side, w.high) = (p.x < width / 2 ? .left : .right, Sides.high(p.y, taking.room.height))
    goes(w) { w.stand = .away }
    lastAway = w
  }
  /// The card is closed. Somebody who is pinned and stands at the sides goes back there
  func shut(_ w: Watch) {
    guard !Solo.isOn else { return }
    guard !w.isPin, let s = w.session else { goes(w) { if w.isPin { w.stand = w.rest } else { leave(w) } }; if w.isPin { lastAway = w }; return }
    let edge = w.edge, all = w.isAll
    goes(w) { leave(w) }
    lastShut = (s, edge)
    // (closed by mistake, one wants it back at once, at the side where it was. What was being written there is kept anyway)
    told = Told(face: face(s), who: names[s.id] ?? s.soul, what: L("ปิดแล้ว", "is closed"), undo: nil, yes: (L("เปิดกลับ", "Open again"), { [weak self] in guard let self else { return }; if fitsTwo { opens(s, at: edge, alone: !all) } else if all { readAll(s) } else { read(s) } }), seconds: 12)
  }
  /// a finger put it there
  func put(_ w: Watch, _ side: Watch.Side, high: CGFloat, away: Bool) { (w.side, w.high, w.stand) = (side, min(1, max(0, high)), away ? .away : .small) }
  /// it was let go over the cross. A pin goes with its face, and can be had back for a moment
  func drop(_ w: Watch) {
    if w.isPin, let s = w.session {
      let mine = pins.map(\.session).filter { soul($0) == soul(s) }, was = (side: w.side, high: w.high, away: w.rest == .away)
      for p in mine { pin(p, false) }
      told = Told(face: face(s), who: names[s.id] ?? s.soul, what: L("เลิกปักหมุดแล้ว", "is not pinned any more")) { [weak self] in
        guard let self else { return }
        for p in mine { pin(p, true) }
        setPins()
        if let w = kept.first(where: { $0.session.map(self.soul) == self.soul(s) }) { put(w, was.side, high: was.high, away: was.away) }
      }
    }
    leave(w)
  }
  func leave(_ w: Watch) { w.close(); (w.isKept, w.isPin, w.rest, w.high) = (false, false, .small, 1); kept.removeAll { $0 === w } }

  // ── the pins ──
  /// At the sides, or in the bar. New ones stand at the right from the top on, half behind the edge, where they cover nothing
  func setPins() {
    let all = pinsAside ? pins.map(\.session) : []
    var told: Set<String> = []
    for s in all where told.insert(soul(s)).inserted {
      if let w = watches.first(where: { $0.session.map(soul) == soul(s) }) { if w.isKept || w.stand != .open { w.isPin = true }; continue }
      let w = Watch(.right)
      w.look(s, opens: false)
      (w.high, w.rest, w.isPin, w.isKept, w.stand) = (min(0.8, 0.02 + 0.1 * CGFloat(faces.count { $0.side == .right && $0.high < 0.8 })), .away, true, true, .away)
      kept.append(w)
    }
    for w in watches where w.isPin && !(w.session.map { told.contains(soul($0)) } ?? false) { if w.stand == .open { w.isPin = false } else { leave(w) } }
  }

  // ── what the board says of them, and what is remembered ──
  func meets() {
    // (somebody who sleeps is still there: the card has the way to wake it)
    let all = machines.flatMap { $0.sessions + $0.asleep }
    for w in watches { w.meets(all) }
    comeBack(all)
    if pinsAside { setPins() }
    for w in faces {
      guard let s = w.session, !all.contains(where: { $0.id == s.id }) else { w.gone = nil; continue }
      // it goes on somewhere else; or it is nowhere any more, and its computer says so
      if let other = all.first(where: { soul($0) == soul(s) }) { w.look(other, opens: false); w.gone = nil } else if reach.board.accounts.contains(where: { $0.account == s.account && $0.answer == .ok && $0.quiet == nil }) {
        if let g = w.gone { if g.timeIntervalSinceNow < -60 { leave(w) } } else { w.gone = .now }
      }
    }
  }
  /// a face as it is kept from one start of the app to the next, on this device alone. last: when it was there last, ms
  struct Kept: Codable { var spot: String, side: String, high: Double, away: Bool, pin: Bool, last: Double }
  static func savedFaces() -> [Kept] { UserDefaults.standard.data(forKey: "faces").flatMap { try? JSONDecoder().decode([Kept].self, from: $0) } ?? [] }
  /// (`Sides` calls it whenever one comes, goes or moves)
  func remember() {
    guard remembers else { return }
    let now = Date.now.timeIntervalSince1970 * 1000
    let all = watches.compactMap { w in w.session.flatMap { s in w.isKept ? Kept(spot: s.spot, side: w.side.rawValue, high: w.high, away: w.rest == .away, pin: w.isPin, last: now) : nil } }
    // (a computer that has not answered yet may still have them)
    UserDefaults.standard.set(try? JSONEncoder().encode(all + waiting.filter { now - $0.last < 7 * 86_400_000 }), forKey: "faces")
    UserDefaults.standard.set(try? JSONEncoder().encode(two), forKey: "two")
  }
  private func comeBack(_ all: [Session]) {
    defer { few(); comeTwo(all) }
    for k in waiting {
      guard let s = all.first(where: { $0.spot == k.spot }) else { continue }
      waiting.removeAll { $0.spot == k.spot }
      guard k.pin ? pinsAside && isPinned(s) : true, !watches.contains(where: { $0.session.map(soul) == soul(s) }) else { continue }
      let w = Watch(Watch.Side(rawValue: k.side) ?? .right)
      w.look(s, opens: false)
      (w.high, w.rest, w.isPin, w.isKept) = (k.high, k.away ? .away : .small, k.pin, true)
      w.stand = w.rest
      kept.append(w)
    }
  }
}

/// All of these faces. A finger carries one anywhere: let go it sticks to the nearer side, and half of it goes behind the edge when it is pushed there. Over the cross it is gone
struct Sides: View {
  let desk: Desk
  @State private var carried: Carried?
  #if os(iOS)
  /// a finger is on its way with one of them. It goes back to false by itself also when the system breaks the drag off, and `onEnded` is never told then
  @GestureState private var isDrawn = false
  #endif
  /// the mouse is down on one, and has not gone anywhere yet
  @State private var pressed: UUID?
  /// it was held first: until the mouse is up again it belongs to the menu, or goes to a side of the window
  @State private var isTaken = false
  private struct Carried: Equatable { let id: UUID; var at: CGPoint, over = false, up = false }
  static let space = "sides"
  /// a face that is carried so high touches the upper edge. (None stands higher than 58 under it)
  private static let brim: CGFloat = 44
  private static let full = Hand.bubble + 20
  /// put away it is smaller, and all of it is in sight: half a face is hard to tell
  static let tucked: CGFloat = 0.72
  /// how far one that is put away reaches into the page
  static let seat = full * tucked + 5
  static func high(_ y: CGFloat, _ height: CGFloat) -> CGFloat { let s = span(CGRect(x: 0, y: 0, width: 100, height: height)); return min(1, max(0, (y - s.lowerBound) / max(1, s.upperBound - s.lowerBound))) }
  /// where the middle of a face may stand, from the top of the page to its foot
  private static func span(_ room: CGRect) -> ClosedRange<CGFloat> { let top = room.minY + 58 + full / 2; return top...max(top, room.maxY - Hand.corner - full / 2) }
  /// half: whoever was put away last, and only that one, is half behind the edge and as large as a face is elsewhere: something to take hold of, and to draw out again
  private static func rest(_ side: Watch.Side, _ away: Bool, half: Bool = false, _ room: CGRect) -> CGFloat {
    if half { return side == .left ? room.minX : room.maxX }
    let edge = side == .left ? room.minX : room.maxX, inset: CGFloat = away ? full * tucked / 2 + 5 : (room.width < 600 ? 10 : Hand.corner) + full / 2
    return side == .left ? edge + inset : edge - inset
  }
  /// Each where one left it. Two that would lie over each other make room: the upper one goes up, and where all of a side is full they close up
  static func places(_ all: [Watch], last: Watch? = nil, _ room: CGRect) -> [UUID: CGPoint] {
    let span = span(room), step = full + 6
    var out: [UUID: CGPoint] = [:]
    for side in [Watch.Side.left, .right] {
      // (whoever was put away last stands under all the others, wherever they are: a thumb finds it there without looking)
      let low = all.first { $0 === last && $0.side == side && $0.stand == .away }, rest = all.filter { $0.side == side && $0 !== low }.sorted { ($1.high, $0.came) < ($0.high, $1.came) }, own = (low.map { [$0] } ?? []) + rest
      var ys: [CGFloat] = [], under = CGFloat.infinity
      if let low { ys = [min(span.upperBound, max(span.lowerBound + low.high * (span.upperBound - span.lowerBound), (rest.first.map { span.lowerBound + $0.high * (span.upperBound - span.lowerBound) + step } ?? 0)))]; under = ys[0] }
      for w in own.dropFirst(ys.count) { let y = min(span.lowerBound + w.high * (span.upperBound - span.lowerBound), under - step); ys.append(y); under = y }
      if let top = ys.last, top < span.lowerBound {
        // from the top down again, and only as close as it has to be
        let pitch = min(step, (span.upperBound - span.lowerBound) / CGFloat(max(1, ys.count - 1)))
        var over = span.lowerBound - pitch
        for i in ys.indices.reversed() { ys[i] = max(ys[i], over + pitch); over = ys[i] }
        if let foot = ys.first, foot > span.upperBound { for i in ys.indices { ys[i] = span.upperBound - CGFloat(i) * pitch } }
      }
      for (w, y) in zip(own, ys) { out[w.id] = CGPoint(x: Self.rest(side, w.rest == .away, half: w === last && w.stand == .away, room), y: y) }
    }
    return out
  }
  var body: some View {
    GeometryReader { g in
      let ground = desk.rests(g.size.width), room = CGRect(x: ground.left, y: 0, width: g.size.width - ground.taken, height: g.size.height)
      // (on a phone they stand in the Dock)
      let all = desk.isPhone ? [] : desk.faces, places = Self.places(desk.placed, last: desk.lastAway, room), cross = CGPoint(x: room.midX, y: room.maxY - 76)
      ZStack(alignment: .topLeading) {
        Color.clear.allowsHitTesting(false)
        if let c = carried { Brim(isOver: c.up) }
        if let c = carried {
          Image(systemName: "xmark").font(.system(size: 22, weight: .bold)).foregroundStyle(c.over ? .white : T.onText).frame(width: 64, height: 64).background(c.over ? T.danger : T.text, in: .circle).scaleEffect(c.over ? 1.9 : 1).opacity(c.over ? 0.9 : 1)
            .shadow(color: .black.opacity(0.35), radius: 14, y: 5).position(cross).transition(.scale(scale: 0.4).combined(with: .opacity)).accessibilityHidden(true)
        }
        ForEach(all) { w in
          if let s = w.session, let home = places[w.id] {
            let mine = carried?.id == w.id
            SideFace(desk: desk, w: w, s: s, isHeld: mine, above: home.y, below: room.maxY - home.y).carried(by: drag(w, home, room, cross))
              .position(mine ? (carried!.over ? cross : carried!.at) : home).zIndex(mine ? 2 : w.word == nil ? 0 : 1).transition(.scale(scale: 0.4).combined(with: .opacity))
          }
        }
      }
      .coordinateSpace(.named(Self.space)).opacity(ground.isFull ? 0 : 1).allowsHitTesting(!ground.isFull).accessibilityHidden(ground.isFull)
      .moves(.spring(duration: 0.42, bounce: 0.3), "\(carried?.id.uuidString ?? "") \(carried?.over == true) \(carried?.up == true) \(ground) \(desk.lastAway?.id.uuidString ?? "") " + all.map { "\($0.id)\($0.side)\($0.stand)\($0.high)" }.joined(separator: " "))
    }
    .onChange(of: desk.reach.board.looked, initial: true) { desk.meets() }.onChange(of: desk.reach.board.souls) { desk.meets() }
    .onChange(of: desk.pins.map(\.id)) { desk.setPins() }
    .onChange(of: desk.placed.map { "\($0.id)\($0.side)\($0.rest)\($0.high)\($0.isPin)" } + desk.two.map { $0.side + $0.spot }) { desk.few(); desk.remember() }
    // (the cross stands where the button for an idea is)
    .onChange(of: carried == nil) { desk.isCarrying = carried != nil }
    .onChange(of: desk.filled == nil) { desk.comesBack() }
    .sensoryFeedback(.impact(weight: .medium), trigger: carried?.up == true) { _, new in new }
    #if os(iOS)
    .onChange(of: isDrawn) { if !isDrawn { Task { try? await Task.sleep(for: .milliseconds(80)); if !isDrawn, carried != nil { carried = nil } } } }
    #endif
  }
  private func goes(_ w: Watch, _ home: CGPoint, _ cross: CGPoint, _ d: CGSize) {
    // (held still first, its menu came up: the finger is on its way to a line of that)
    guard !desk.menu.isOpen, desk.taking.held == nil else { if carried != nil { carried = nil }; return }
    let at = CGPoint(x: home.x + d.width, y: home.y + d.height)
    carried = Carried(id: w.id, at: at, over: hypot(at.x - cross.x, at.y - cross.y) < 80, up: at.y < Self.brim)
  }
  /// more: how much further it would go by itself, flung
  private func ends(_ w: Watch, _ home: CGPoint, _ room: CGRect, _ d: CGSize, more: CGSize) {
    guard carried?.id == w.id else { return }
    let over = carried?.over == true, up = carried?.up == true, at = CGPoint(x: home.x + d.width, y: home.y + d.height), to = CGPoint(x: at.x + more.width * 0.7, y: at.y + more.height * 0.4)
    carried = nil
    if over { return desk.drop(w) }
    if up, let s = w.session { return desk.fills(with: s, alone: false) }
    let side: Watch.Side = to.x < room.midX ? .left : .right, rest = Self.rest(side, false, room), span = Self.span(room), out = side == .left ? -d.width : d.width
    let past = (side == .left ? rest - at.x : at.x - rest) > 12, pushed = side == w.side && out > 20 && out > abs(d.height)
    // behind the edge it is a tab: drawn out a little way it brings its card. (Carried further it is put somewhere)
    if w.stand == .away, side == w.side, -out > 20, -out < 220, -out > abs(d.height) { return desk.open(w) }
    desk.put(w, side, high: (to.y - span.lowerBound) / max(1, span.upperBound - span.lowerBound), away: past || pushed)
  }
  #if os(iOS)
  private func drag(_ w: Watch, _ home: CGPoint, _ room: CGRect, _ cross: CGPoint) -> some Gesture {
    DragGesture(minimumDistance: 8, coordinateSpace: .named(Self.space)).updating($isDrawn) { _, on, _ in on = true }.onChanged { goes(w, home, cross, $0.translation) }
      .onEnded { d in ends(w, home, room, d.translation, more: CGSize(width: d.predictedEndTranslation.width - d.translation.width, height: d.predictedEndTranslation.height - d.translation.height)) }
  }
  #else
  private func drag(_ w: Watch, _ home: CGPoint, _ room: CGRect, _ cross: CGPoint) -> Carry {
    Carry { state, d, at in
      let went = carried?.id == w.id || hypot(d.width, d.height) > 6
      if went || state != .changed { pressed = nil }
      // (held still first: its menu, and the way to a side of the window)
      if state == .began { isTaken = false }
      if isTaken {
        switch state {
        case .began, .changed: if !desk.takes(at) { desk.menu.drag(at) }
        case .ended: if !desk.letsGo(), let id = desk.menu.lift() { desk.chooses(id) }
        default: desk.taking.ends(); desk.menu.close()
        }
        if state != .began, state != .changed { isTaken = false }
        return
      }
      // (on its way already when it begins: that is no hold)
      if state == .began, !went {
        pressed = w.id
        Task {
          try? await Task.sleep(for: .seconds(0.32))
          guard pressed == w.id, let s = w.session else { return }
          (pressed, isTaken) = (nil, true)
          desk.holds(s, alone: false, at: at)
          desk.openMenu(s, from: .face, box: CGRect(x: home.x - Self.full / 2, y: home.y - Self.full / 2, width: Self.full, height: Self.full), at: at, look: .ring)
        }
      }
      switch state {
      case .began, .changed: if went { goes(w, home, cross, d) }
      case .ended: if went { ends(w, home, room, d, more: .zero) } else { desk.open(w) }
      default: carried = nil
      }
    }
  }
  /// The mouse takes a face along, and a click is a way of no length. AppKit's own: SwiftUI's hears nothing while another app is in front, and beside another app is where this
  /// window often stands
  private struct Carry: NSGestureRecognizerRepresentable {
    let then: (NSGestureRecognizer.State, _ far: CGSize, _ at: CGPoint) -> Void
    final class Start { var at = CGPoint.zero }
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Start { Start() }
    /// It knows where the mouse came down. It begins only when the button under it has given up, and then macOS 27.0 says where the mouse is by now, 27.3 where it came down: counted from there the face
    /// stayed behind the mouse for the whole way, by as much as that had gone before
    final class Down: NSPressGestureRecognizer {
      private var down: NSPoint?
      override func mouseDown(with e: NSEvent) { down = e.locationInWindow; super.mouseDown(with: e) }
      /// how far it has gone since, as the page counts: downwards. (Both in the window, and only the difference goes over to the page)
      var gone: CGSize { guard let down else { return .zero }; let now = location(in: nil); return CGSize(width: now.x - down.x, height: down.y - now.y) }
    }
    func makeNSGestureRecognizer(context: Context) -> Down { let r = Down(); r.minimumPressDuration = 0; r.allowableMovement = 10_000; return r }
    func handleNSGestureRecognizerAction(_ r: Down, context: Context) {
      let at = context.converter.location(in: .named(Sides.space))
      if r.state == .began { let gone = r.gone; context.coordinator.at = CGPoint(x: at.x - gone.width, y: at.y - gone.height) }
      then(r.state, CGSize(width: at.x - context.coordinator.at.x, height: at.y - context.coordinator.at.y), at)
    }
  }
  #endif
}

/// One of them: its picture in a ring in the colour of what it does. A click opens it; what it says meanwhile stands beside it for a moment, and a number stays
private struct SideFace: View {
  let desk: Desk, w: Watch, s: Session, isHeld: Bool
  /// how much of the window is over the middle of the face, and under it
  let above: CGFloat, below: CGFloat
  /// a bubble that would go over the edge of the window moves into it, and its tail stays at the face
  private var slide: CGFloat { min(0, below - 12 - w.tall / 2) + max(0, w.tall / 2 + 12 - above) }
  var body: some View {
    let mood = Mood(s), name = desk.names[s.id] ?? s.soul, size = Hand.bubble, left = w.side == .left, away = w.stand == .away
    Button { desk.open(w) } label: {
      FaceView(desk.face(s), size: size).opacity(s.isAsleep ? 0.5 : 1).padding(10)
        // (the shadow is the disc's alone: over the whole it would be blurred anew in every frame, because the ring in it turns)
        // (and at rest it is painted: the system would make it anew for whatever moves anywhere near)
        .background { if isHeld { Circle().fill(T.float).shadow(color: .black.opacity(0.45), radius: 28, y: 14) } else { Circle().fill(T.float).background { PaintedShadow(.round, radius: 14, dark: 0.28, y: 5) } } }
        .overlay { if mood == .works { Comet(T.works, width: 3.5).padding(2) } else { Circle().strokeBorder(mood == .free ? T.ink(0.18) : mood.ink, lineWidth: mood == .needs ? 3.5 : 2.5).padding(2) } }.contentShape(Circle())
    // (an ordinary button keeps the mouse from the moment it is pressed, and nobody could be carried)
    }.holdable().hand().holds(desk, s, from: .face, atSide: true).scaleEffect(isHeld ? 1.12 : away && desk.lastAway !== w ? Sides.tucked : 1)
      .overlay(alignment: left ? .topTrailing : .topLeading) {
        if w.news > 0 { Text("\(w.news)").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 7).frame(minWidth: 26, minHeight: 26).background(T.accent, in: .capsule).overlay(PillRim(T.page, lineWidth: 2.5)).allowsHitTesting(false) }
      }
      // (whoever was put away last has a bright ring, so that one finds it again without reading: the hand that sent it there by mistake goes right back)
      .overlay { if desk.lastAway === w { Circle().strokeBorder(T.text, lineWidth: 3).padding(-3).allowsHitTesting(false).transition(.opacity) } }
      // (the same number as over the page, on the side of the face that is in sight also when it is put away. Above it stands how much is new)
      .overlay(alignment: left ? .bottomTrailing : .bottomLeading) { if let heat = desk.heat(s) { HeatBadge(heat: heat, ground: T.page).offset(x: left ? 4 : -4, y: -6).allowsHitTesting(false) } }
      .overlay(alignment: .bottom) { if let e = desk.eyes[s.id] { EyeBadge(eye: e).offset(y: -1).allowsHitTesting(false) } }
      .overlay(alignment: left ? .trailing : .leading) { if !isHeld { said(name, left) } }
      .moves(.easeOut(duration: 0.22), w.word)
      .accessibilityLabel((away ? L("\(name) ซ่อนอยู่ที่ขอบ กดเพื่อเปิด", "\(name), put away at the edge. Open") : L("\(name) ย่อไว้ กดเพื่อเปิด", "\(name), made small. Open")) + (desk.heat(s).map { $0.rank <= 3 ? ", " + $0.spoken : "" } ?? ""))
      .help(L("กดเพื่อเปิด ลากไปวางที่ไหนก็ได้", "Click to open, drag it anywhere"))
      .accessibilityAction(named: L("ย้ายไปอีกฝั่ง", "Move to the other side")) { desk.put(w, left ? .right : .left, high: w.high, away: away) }
      .accessibilityAction(named: away ? L("เอาออกมาจากขอบ", "Bring it out") : L("ซ่อนไว้ที่ขอบ", "Put it away at the edge")) { desk.put(w, w.side, high: w.high, away: !away) }
      .accessibilityAction(named: L("เอาออก", "Remove")) { desk.drop(w) }
      .task(id: w.id) { await w.follow(desk.reach) { desk.isSeen } }
  }
  /// (it stands outside the face, towards the page. Up to five lines, and the more it says the longer it stays: one line cut it in the middle of the first thought)
  @ViewBuilder private func said(_ name: String, _ left: Bool) -> some View {
    if let word = w.word {
      Button { desk.open(w) } label: {
        // (who it is comes first, and a tail leads to the face: of several that stand close together nobody could tell whose words these were. Nat, 2 Jan 2027)
        VStack(alignment: .leading, spacing: 5) {
          HStack(spacing: 7) { FaceView(desk.face(s), size: 24); Txt(name, .row.weight(.bold), T.onText).lineLimit(1).layoutPriority(1); Txt(desk.at(s), .small, T.onText.opacity(0.65)).lineLimit(1) }
          Txt(word, .row, T.onText).lineLimit(5).multilineTextAlignment(.leading)
        }.padding(.horizontal, 18).padding(.vertical, 12).fixedSize(horizontal: false, vertical: true).background { Tailed(left: left, off: -slide).fill(T.text) }.contentShape(Tailed(left: left, off: -slide))
          .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if w.tall != $0 { w.tall = $0 } }
      }
        .buttonStyle(.plain).hand().shadow(color: .black.opacity(0.3), radius: 16, y: 6).transition(.opacity).task(id: word) { try? await Task.sleep(for: .seconds(7 + min(8, Double(word.count) / 30))); if !Task.isCancelled { w.hush() } }
        // (as wide as its words, and no wider than this: low down the button for an idea stands beside it)
        .frame(width: desk.isPhone ? 270 : w.high > 0.8 ? 300 : 400, alignment: left ? .leading : .trailing).fixedSize()
        // (it takes no width of its own and hangs from the edge of the face, away from the edge of the window)
        .frame(width: 0, alignment: left ? .leading : .trailing).offset(x: left ? 10 : -10, y: slide)
    }
  }
}

private extension View {
  #if os(iOS)
  func carried(by g: some Gesture) -> some View { highPriorityGesture(g) }
  #else
  func carried(by g: some NSGestureRecognizerRepresentable) -> some View { gesture(g) }
  #endif
}

/// The pins stand at the sides, or in the bar over the page: a click changes that
struct PinSwitch: View {
  let desk: Desk
  var body: some View {
    let words = desk.pinsAside ? L("เอาหมุดกลับขึ้นแถบ", "Pins back into the bar") : L("เอาหมุดไปไว้ที่ขอบ", "Pins to the sides")
    Button { desk.pinsAside.toggle() } label: { Image(systemName: desk.pinsAside ? "pin.circle.fill" : "pin.fill").font(.system(size: desk.pinsAside ? 19 : 12, weight: .medium)).foregroundStyle(T.text2).frame(width: 36, height: 36).contentShape(Rectangle()) }
      .buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
  }
}

/// a speech bubble: its tail stands out at the side of the face, and at its height. off: how far that is from the middle of the bubble
private struct Tailed: Shape {
  let left: Bool, off: CGFloat
  static let out: CGFloat = 17, half: CGFloat = 13
  func path(in r: CGRect) -> Path {
    let x = left ? r.minX : r.maxX, d: CGFloat = left ? -1 : 1, round = 24 + Self.half, y = min(max(r.midY + off, r.minY + min(round, r.height / 2)), r.maxY - min(round, r.height / 2))
    var tail = Path()
    tail.move(to: CGPoint(x: x - d * 3, y: y - Self.half))
    tail.addQuadCurve(to: CGPoint(x: x + d * Self.out, y: y), control: CGPoint(x: x + d * 4, y: y - 3))
    tail.addQuadCurve(to: CGPoint(x: x - d * 3, y: y + Self.half), control: CGPoint(x: x + d * 4, y: y + 3))
    tail.closeSubpath()
    return Path(roundedRect: r, cornerRadius: 24, style: .continuous).union(tail)
  }
}
