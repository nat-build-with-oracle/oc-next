import OracleCore
import OracleKit
import SwiftUI

/// The pinned ones. They stand over the page and not in it, so they stay where they are while it scrolls
struct PinBar: View {
  let desk: Desk, pins: [Placed]
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: "pin.fill").font(.system(size: 12, weight: .medium)).foregroundStyle(T.text2).accessibilityLabel(L("ปักหมุดไว้", "Pinned"))
      ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(pins) { PinChip(desk: desk, p: $0) } }.thinScrollers() }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }.padding(.leading, narrow ? 24 : 40).padding(.trailing, narrow ? 12 : 24).padding(.bottom, 12).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
  }
}

private struct PinChip: View {
  let desk: Desk, p: Placed
  @State private var over = false
  var body: some View {
    let s = p.session, mood = Mood(s), name = desk.names[s.id] ?? s.soul
    Button { desk.look(s) } label: {
      HStack(spacing: 8) {
        FaceView(desk.face(s), size: Hand.tiny + 4).overlay { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.35, seconds: 1.6).padding(-3) } }
          .overlay(alignment: .bottomTrailing) { if mood != .works { Circle().fill(mood.ink).frame(width: 8, height: 8).padding(2).background(T.card, in: .circle).offset(x: 3, y: 3) } }
        Txt(name, .small.weight(.medium), T.text).lineLimit(1)
        Txt(p.machine.id, .small, T.text2).lineLimit(1)
      }.padding(.leading, 7).padding(.trailing, 13).frame(height: Hand.pin).background(T.card, in: .capsule).overlay(Capsule().fill(T.ink(over ? 0.06 : 0))).contentShape(Capsule())
    }.holdable().hand().onHover { over = $0 }.holds(desk, s).accessibilityLabel("\(name), \(p.machine.id), \(mood.words)")
  }
}

/// Who works at this moment, large, each in a ring that turns; and before them whoever waits for the person
/// Who works at this moment, large, and behind them in the same line, in grey, who worked a while ago. It goes on to the right for as long as there is somebody within a day
struct Working: View {
  let desk: Desk, all: [Busy], before: [Busy]
  @Environment(\.isNarrow) private var narrow
  private static let most = 40
  var body: some View {
    let places = all.flatMap(\.all), needs = places.count { Mood($0.session) == .needs }, works = places.count - needs, open = desk.showsWork, side: CGFloat = narrow ? 24 : 40, one: CGFloat = narrow ? 96 : Hand.orbit, gap: CGFloat = narrow ? 6 : 10
    VStack(alignment: .leading, spacing: 14) {
      Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.showsWork.toggle() } } label: {
        HStack(spacing: 8) {
          Txt(all.isEmpty ? L("เพิ่งทำไป", "Recently") : L("กำลังทำงาน", "At work"), .crew, T.text)
          if !all.isEmpty { Txt("\(works)", .crew.weight(.regular), T.text2).monospacedDigit() }
          if needs > 0 { Txt(L("รอคุณตอบ \(needs)", "\(needs) waiting for you"), .small.weight(.semibold), T.needsText).padding(.leading, 4) }
          Spacer(minLength: 8)
          if !open { Faces(desk: desk, sessions: (all.isEmpty ? before : all).map(\.first), ground: T.page) }
          Chevron(open: open).padding(.leading, 4)
        }.contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityValue(open ? L("กางอยู่", "unfolded") : "").padding(.horizontal, side).zIndex(1)
      if open {
        ScrollView(.horizontal) {
          HStack(alignment: .top, spacing: gap) {
            ForEach(all) { Orbit(desk: desk, b: $0, one: one, gap: gap) }
            ForEach(before.prefix(Self.most)) { Rested(desk: desk, b: $0, width: one) }
          }.padding(.horizontal, side).padding(.vertical, 24).thinScrollers()
          // (moons stand higher than their face)
        }.scrollIndicators(.hidden)
          // (whoever is cut off at an edge fades there: the line goes on)
          .mask { HStack(spacing: 0) { LinearGradient(colors: [.black.opacity(0.1), .black], startPoint: .leading, endPoint: .trailing).frame(width: side * 0.7); Color.black; LinearGradient(colors: [.black, .black.opacity(0.1)], startPoint: .leading, endPoint: .trailing).frame(width: side) } }.padding(.vertical, -24)
      }
    }.padding(.top, 18).padding(.bottom, 22).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
  }
}

/// One oracle, large, in a ring that turns. One that works in several places has them beside its face, by name: a click reads there at once. Otherwise its places are only small
/// moons on the ring, in the colours of what goes on there. All of them come out when it is held
private struct Orbit: View {
  let desk: Desk, b: Busy, one: CGFloat, gap: CGFloat
  @Environment(\.isNarrow) private var narrow
  /// so many have room beside a face
  private static let most = 5
  var body: some View {
    let spots = desk.spots(of: b.first), at = Set(b.all.map(\.id)), named = b.all.count > 1 && !narrow ? Array(spots.filter { at.contains($0.id) }.prefix(Self.most)) : []
    // (its worktree; without one the computer says enough, unless it is there twice)
    let names = named.map { p in p.isJob || named.count(where: { !$0.isJob && $0.at == p.at }) > 1 ? p.what : p.at }
    // no wider than its longest name needs
    let wide = min(2 * one + gap, one / 2 + Hand.face / 2 + Hand.small + 34 + (names.map(Self.width).max() ?? 0))
    OrbitFace(desk: desk, b: b, spots: spots, small: named.isEmpty).frame(width: one).frame(width: named.isEmpty ? one : wide, alignment: .leading)
    .overlay(alignment: .topLeading) { if !named.isEmpty { moons(named, names, CGPoint(x: one / 2, y: Hand.face / 2), wide) } }
    .padding(.vertical, 6).background { if desk.isLooked(b) { RoundedRectangle(cornerRadius: 20, style: .continuous).fill(T.ink(0.08)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(T.ink(0.22), lineWidth: 1)) } }.padding(.vertical, -6)
  }
  private static func width(_ name: String) -> CGFloat {
    #if os(macOS)
    let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
    #else
    let font = UIFont.systemFont(ofSize: 14, weight: .semibold)
    #endif
    return (name as NSString).size(withAttributes: [.font: font]).width
  }
  /// in a bow round the right side of the face
  private func moons(_ all: [Spot], _ names: [String], _ c: CGPoint, _ w: CGFloat) -> some View {
    let n = CGFloat(all.count), r = Hand.face / 2 + Hand.small / 2 + 7, pitch = min(Hand.small + 14, (r * 1.7) / max(1, n - 1))
    return ForEach(Array(all.enumerated()), id: \.element.id) { i, p in
      let y = (CGFloat(i) - (n - 1) / 2) * pitch, x = (max(0, r * r - y * y)).squareRoot(), from = c.x + x - Hand.small / 2
      NamedMoon(desk: desk, p: p, name: names[i]).frame(width: max(40, w - from), height: max(pitch, Hand.small), alignment: .leading).position(x: from + max(40, w - from) / 2, y: c.y + y)
    }
  }
}

/// one place at work: a ring that turns, and what it is called
private struct NamedMoon: View {
  let desk: Desk, p: Spot, name: String
  @State private var over = false
  var body: some View {
    let mood = Mood(p.session), on = desk.corner.session?.id == p.id, size = Hand.small
    Button { if on, desk.corner.stand == .open { desk.corner.stand = .small } else { desk.corner.look(p.session) } } label: {
      HStack(spacing: 6) {
        Circle().fill(on ? T.text : T.card).overlay { Image(systemName: p.isJob ? "arrow.triangle.branch" : p.symbol).font(.system(size: size * 0.4, weight: .semibold)).foregroundStyle(on ? T.onText : T.text) }
          .overlay { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.6, seconds: 1.6).padding(-1.5) } else { Circle().strokeBorder(mood.ink, lineWidth: 2).padding(-1.5) } }.background { Circle().fill(T.page).padding(-4) }.frame(width: size, height: size)
        Txt(name, .small.weight(on ? .bold : .medium), over || on ? T.text : mood == .needs ? T.needsText : T.worksText).lineLimit(1)
        Spacer(minLength: 0)
      }.frame(maxHeight: .infinity).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help("\(p.words)\n\(p.about)").accessibilityLabel("\(p.words), \(p.about)").accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// the face of one at work, its name and where it is
private struct OrbitFace: View {
  let desk: Desk, b: Busy, spots: [Spot], small: Bool
  @State private var over = false
  var body: some View {
    let s = b.first, mood = Mood(s), name = desk.names[s.id] ?? s.soul, many = b.all.count, size = Hand.face
    let about = many == 1 ? s.about(desk.me) : spots.count > many ? L("ทำ \(many) จาก \(spots.count) ที่", "\(many) of \(spots.count) at work") : L("ทำ \(many) ที่", "\(many) at work")
    Button { desk.look(b) } label: {
      VStack(spacing: 0) {
        ZStack {
          if mood == .needs { Circle().strokeBorder(T.needs, lineWidth: 3) } else { Comet(T.works) }
          FaceView(desk.face(s), size: size - 16)
          if small, spots.count > 1 { Dots(spots: spots, r: size / 2 - 1.5) }
        }.frame(width: size, height: size).overlay(alignment: .topTrailing) { if mood == .needs { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 19)).symbolRenderingMode(.palette).foregroundStyle(.white, T.needs).background(T.page, in: .circle) } }
          .scaleEffect(over ? 1.04 : 1).animation(.easeOut(duration: 0.14), value: over)
        Txt(name, .row.weight(.semibold), T.text).lineLimit(1).truncationMode(.middle).padding(.top, 8)
        Txt(mood == .needs || about.isEmpty ? mood.words : about, .small, mood == .needs ? T.needsText : T.worksText).lineLimit(1)
        HStack(spacing: 4) { Image(systemName: b.all[0].machine.symbol).font(.system(size: 10.5)).foregroundStyle(T.text3); Txt(b.hosts, .small, T.text2).lineLimit(1) }.padding(.top, 1)
      }.frame(maxWidth: .infinity).contentShape(Rectangle())
    }.holdable().hand().onHover { over = $0 }.holds(desk, s, face: size / 2).help("\(s.place) · \(s.pane)\n\(s.title)").accessibilityLabel([name, b.hosts, mood.words, about].filter { !$0.isEmpty }.joined(separator: ", "))
  }
}

/// all the places of an oracle as small moons on the ring round its face, at the angles where they come out when it is held
private struct Dots: View {
  let spots: [Spot], r: CGFloat
  var body: some View {
    let all = Moons.angles(spots.count), apart = all.count > 1 ? 2 * r * CGFloat(sin((all[1] - all[0]) * .pi / 360)) : 99, size = max(5, min(12, r * 0.29, apart - 4))
    ForEach(Array(zip(spots, all)), id: \.0.id) { p, a in
      Circle().fill(Mood(p.session).ink).frame(width: size, height: size).padding(2.5).background(T.page, in: .circle).offset(x: r * CGFloat(cos(a * .pi / 180)), y: r * CGFloat(sin(a * .pi / 180)))
    }.accessibilityHidden(true)
  }
}

/// One that worked a while ago: grey and a little smaller, as if it stood behind the others, with what it did last and how long ago. In colour while it is looked at
private struct Rested: View {
  let desk: Desk, b: Busy, width: CGFloat
  @State private var over = false
  var body: some View {
    let s = b.first, name = desk.names[s.id] ?? s.soul, spots = desk.spots(of: s), size = Hand.rested, what = s.job(desk.me) ?? s.says(desk.me), ago = Desk.ago(desk.said(s)), looked = desk.isLooked(b)
    Button { desk.look(b) } label: {
      VStack(spacing: 0) {
        ZStack {
          Circle().strokeBorder(T.ink(0.18), lineWidth: 2)
          FaceView(desk.face(s), size: size - 13)
          if spots.count > 1 { Dots(spots: spots, r: size / 2 - 1) }
        }.frame(width: size, height: size).saturation(looked || over ? 1 : 0).opacity(looked || over ? 1 : 0.5).scaleEffect(over ? 1.04 : 1).animation(.easeOut(duration: 0.14), value: over).frame(height: Hand.face)
        Txt(name, .row, looked ? T.text : T.text2).lineLimit(1).truncationMode(.middle).padding(.top, 8)
        Txt(what ?? Mood(s).words, .small, T.text3).lineLimit(1)
        Txt("\(ago) · \(b.all[0].machine.id)", .small, T.text3).lineLimit(1).padding(.top, 1)
      }.frame(width: width).padding(.vertical, 6).background { if looked { RoundedRectangle(cornerRadius: 20, style: .continuous).fill(T.ink(0.08)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(T.ink(0.22), lineWidth: 1)) } }.padding(.vertical, -6).contentShape(Rectangle())
    }.holdable().hand().onHover { over = $0 }.holds(desk, s, face: Hand.face / 2).help("\(s.place) · \(s.pane)\n\(s.title)").accessibilityLabel([name, b.all[0].machine.id, Mood(s).words, what ?? "", ago].filter { !$0.isEmpty }.joined(separator: ", "))
  }
}

/// what an AI did here a moment ago. It goes by itself, and one can take back what it did
struct ToldBar: View {
  let desk: Desk
  var body: some View {
    // (at the foot of a new session stand its buttons)
    let top = desk.opener != nil
    ZStack(alignment: top ? .top : .bottom) {
      Color.clear.allowsHitTesting(false)
      if let t = desk.told {
        HStack(spacing: 11) {
          FaceView(t.face, size: 28)
          Text("\(Text(t.who).fontWeight(.semibold)) \(t.what)").font(Role.body.font).foregroundStyle(T.text).lineLimit(2)
          if let undo = t.undo { Button(L("ย้อน", "Undo")) { undo(); desk.told = nil }.buttonStyle(Pill(height: 32)).padding(.leading, 6) }
          Button { desk.told = nil } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2).frame(width: 30, height: 32).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ปิด", "Close"))
        }.padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 9).background(T.bar, in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: .black.opacity(0.25), radius: 18, y: 6)
          .padding(.horizontal, 20).padding(top ? .top : .bottom, top ? 12 : 22).transition(.move(edge: top ? .top : .bottom).combined(with: .opacity)).id(t.id)
          .task(id: t.id) { try? await Task.sleep(for: .seconds(9)); if !Task.isCancelled, desk.told?.id == t.id { desk.told = nil } }
      }
    }.moves(.easeOut(duration: 0.22), desk.told?.id)
  }
}
