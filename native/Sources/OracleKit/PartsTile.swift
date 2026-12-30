import OracleCore
import SwiftUI

// A plugin as a tile, in one of three sizes, or round. What stands where says PartsRoom (OracleCore), how a part looks PartsMarks. The name over it, the mark at its foot, the face of whoever
// fed it and every word about how it stands are ours: a plugin has no say in them.

/// who brought something last, and what they said of it
public struct PartsFed { public var face: Face?, name: String, at: Date, say: String?; public init(face: Face?, name: String, at: Date, say: String? = nil) { (self.face, self.name, self.at, self.say) = (face, name, at, say) } }

/// For one that only one thing in the world can feed: which, and a button that brings what is needed for it (none in a picture of the tile)
public struct PartsFeeder { public var words: String, button: String?, does: () -> Void; public init(words: String, button: String? = nil, does: @escaping () -> Void = {}) { (self.words, self.button, self.does) = (words, button, does) } }

/// What a plugin shows, small, wide or tall: its icon and name, its parts, and at its foot the mark that says what it is, drawn by us
public struct PartsTile: View {
  /// nothing: it has nothing to say now, and keeps its place. unfed: nobody has called a tool of it yet. asking: the first answer is on its way. off: it stopped so often that it was
  /// switched off. waits: it is new, and the person has not said yes; who made it (nil: nobody we know). onMac: the yes is said on another device
  public enum State: Equatable { case shows(Parts), nothing, unfed, stopped(PluginStop.Kind), asking, off(PluginStop.Kind), waits(Face?, String?, onMac: Bool) }
  let id: String, name: String, icon: String, size: PackSize, state: State, fed: PartsFed?, isNews: Bool, isOld: Bool, isMadeUp: Bool, look: PartsLook, now: Date?, agent: (String) -> PartsAgent?, again: () -> Void, does: (PartsDeed) -> Void
  /// isNews: it was fed just now, and the face with its sentence stands in the place of the name. isOld: nobody fed it for longer than its own `fresh`: no colour, and since when. isMadeUp: a
  /// try with its sample, all grey. now: the time for all of it, from a clock of whoever shows it, or one that stands still; nil: it has a clock itself where it counts one
  /// again: what its one button does (try again, or look at it)
  public init(id: String, name: String, icon: String, size: PackSize, state: State, fed: PartsFed? = nil, isNews: Bool = false, isOld: Bool = false, isMadeUp: Bool = false, look: PartsLook, now: Date? = nil, agent: @escaping (String) -> PartsAgent?, again: @escaping () -> Void = {}, does: @escaping (PartsDeed) -> Void) {
    (self.id, self.name, self.icon, self.size, self.state, self.fed, self.isNews, self.isOld, self.isMadeUp, self.look, self.now, self.agent, self.again, self.does) = (id, name, icon, size, state, fed, isNews, isOld, isMadeUp, look, now, agent, again, does)
  }
  /// (instead of "any oracle can bring it")
  public var feeder: PartsFeeder?
  /// It was activated or put here a moment ago: a rim that stands still, and this in the place of its name. So one sees where it went, also with less motion
  public var lit: String?
  static let corner: CGFloat = 20, side: CGFloat = 14
  private var strong: Role { look.row.weight(.semibold) }
  private var isWide: Bool { size == .wide }
  private var isWaiting: Bool { if case .waits = state { true } else { false } }
  private var parts: Parts? { if case .shows(let p) = state { p } else { nil } }
  public var body: some View {
    if let now { all(now) } else if parts?.hasClock == true || fed != nil { TimelineView(.everyMinute) { all(max($0.date, .now)) } } else { all(.now) }
  }
  private func all(_ now: Date) -> some View {
    let shape = RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
    // (as large as its cell, whatever lies in it)
    return Color.clear.overlay { VStack(alignment: .leading, spacing: 0) {
      head
      inner(now).greyed(isMadeUp || isOld).opacity(isOld ? 0.8 : 1).frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: size == .tall ? .top : .center).padding(.top, size == .tall ? 10 : 5).padding(.bottom, size == .tall ? 8 : 3)
      foot(now)
    }.padding(.horizontal, Self.side).padding(.top, 13).padding(.bottom, 12) }
      .background(isWaiting ? .clear : look.box, in: shape).clipShape(shape)
      .overlay { if isWaiting { shape.strokeBorder(look.second.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3.5])) } else if isNews { shape.strokeBorder(rim, lineWidth: 2).transition(.opacity) } else if lit != nil { shape.strokeBorder(look.accent.mark, lineWidth: 2).transition(.opacity) } }
      .contentShape(shape).accessibilityElement(children: .contain).accessibilityLabel(name)
  }

  // ── over it and under it ──
  private var nameRole: Role { look.row.weight(.semibold).plus(-1) }
  private var markRole: Role { look.small.plus(-1) }
  private var head: some View {
    ZStack(alignment: .leading) {
      if isNews, let fed {
        HStack(spacing: 7) { if let f = fed.face { FaceView(f, size: 18) }; Txt(fed.say.map { "“\($0)”" } ?? fed.name, nameRole.plus((fed.say?.count ?? 0) > (isWide ? 40 : 14) ? -1.5 : 0), look.ink(ink).words).lineLimit(1) }.transition(.opacity)
      } else if let lit {
        HStack(spacing: 6) { Image(systemName: "checkmark.circle.fill").font(.system(size: 13)).frame(width: 15).accessibilityHidden(true); Txt(lit, nameRole, look.accent.words).lineLimit(1) }.foregroundStyle(look.accent.mark).transition(.opacity)
      } else {
        HStack(spacing: 6) { PartsIcon(icon).font(.system(size: 12, weight: .medium)).foregroundStyle(look.second).frame(width: 15).accessibilityHidden(true); Txt(name, nameRole, look.text).lineLimit(1) }.transition(.opacity)
      }
    }.frame(height: nameRole.line).accessibilityAddTraits(.isHeader)
  }
  private func foot(_ now: Date) -> some View {
    // (in a narrow one there is room for the day it is from on a line of its own alone)
    VStack(alignment: .leading, spacing: 0) {
      if isOld, !isWide, let fed { Txt(Say.fromDay(fed.at, now), markRole.weight(.semibold), look.text).lineLimit(1).frame(height: markRole.line + 1) }
      HStack(spacing: 5) {
        Txt(L("ปลั๊กอิน · ", "Plugin · ") + id, markRole, look.second).lineLimit(1).truncationMode(.middle).layoutPriority(1)
        Spacer(minLength: 4)
        if let fed, !isWaiting, !isMadeUp {
          HStack(spacing: 5) {
            if let f = fed.face { FaceView(f, size: 16).greyed(isOld) }
            if isWide { Txt(isOld ? Say.fromDay(fed.at, now) : Say.ago(fed.at, now), isOld ? markRole.weight(.semibold) : markRole, isOld ? look.text : look.second).monospacedDigit().lineLimit(1).fixedSize() }
          }.help(fed.name).accessibilityElement().accessibilityLabel(L("\(fed.name) ส่งมา \(Say.ago(fed.at, now))", "brought by \(fed.name), \(Say.ago(fed.at, now))"))
        }
      }.frame(height: markRole.line)
    }
  }
  /// the ink of the whole tile: the first of its parts that has a colour
  private var ink: Parts.Ink? { parts?.parts.lazy.compactMap(\.colour).first }
  private var rim: Color { ink.map { look.ink($0).mark } ?? look.second }

  // ── in it ──
  @ViewBuilder private func inner(_ now: Date) -> some View {
    switch state {
    case .shows(let p): shown(p, PartsRoom(p, size), now)
    case .nothing: words(L("ตอนนี้ไม่มีอะไร", "Nothing now"))
    case .unfed:
      if let f = feeder { if size == .small { VStack(alignment: .leading, spacing: 9) { Txt(f.words, look.small.weight(.medium), look.text).lineLimit(3).fixedSize(horizontal: false, vertical: true); if let b = f.button { press(b, false, f.does) } }.frame(maxWidth: .infinity, alignment: .leading) } else { words(L("รอข้อมูลแรก", "Waits for its first number"), f.words, nil, f.button, f.does) } }
      else { words(L("รอข้อมูลแรก", "Waits for its first number"), L("oracle ตัวไหนส่งมาก็ได้", "any oracle can bring it")) }
    case .stopped(let k): words(L("หยุดอยู่", "Stopped"), Say.stopped(k), look.needs.words, L("ลองอีกครั้ง", "Try again"))
    case .off(let k): words(L("ถูกหยุดใช้", "Switched off"), Say.stopped(k), look.needs.words, L("ดู", "Look"))
    case .waits(let f, let who, let onMac):
      words(who.map { size == .small ? $0 : L("\($0) ทำเสร็จแล้ว", "\($0) has finished it") } ?? L("แอปใหม่", "A new app"), onMac ? L("รอคุณกดเปิดใช้บน Mac", "Say yes on your Mac") : L("รอคุณเปิดใช้", "It waits for your yes"), nil, onMac ? nil : L("ดู", "Look"), isPrimary: true, f)
    case .asking: Color.clear
    }
  }
  /// what we say where it has nothing to show
  @ViewBuilder private func words(_ a: String, _ b: String? = nil, _ ink: Color? = nil, _ button: String? = nil, _ does: (() -> Void)? = nil, isPrimary: Bool = false, _ face: Face? = nil) -> some View {
    let isSmall = size == .small, ringed = face.map { f in FaceView(f, size: isSmall ? 28 : 44).padding(4).overlay(Circle().strokeBorder(look.needs.mark, lineWidth: 2)) }
    // (with a face, a small one has one line for each)
    let first = Txt(a, strong, ink ?? look.text).lineLimit(isSmall && face != nil ? 1 : 2).truncationMode(.middle), second = b.map { Txt($0, look.small, look.second).lineLimit(2) }
    let two = VStack(alignment: .leading, spacing: 0) { first; second }.fixedSize(horizontal: false, vertical: true)
    if isWide { HStack(spacing: 14) { ringed; two; Spacer(minLength: 0); if let button { press(button, isPrimary, does ?? again) } } } else {
      Group {
        if isSmall, let ringed {
          if let button { VStack(alignment: .leading, spacing: 9) { two; HStack(spacing: 8) { press(button, isPrimary, does ?? again); ringed } } } else { VStack(alignment: .leading, spacing: 6) { HStack(spacing: 8) { ringed; first }; second } }
        } else { VStack(alignment: .leading, spacing: 9) { ringed; two; if let button { press(button, isPrimary, does ?? again) } } }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }
  private func press(_ w: String, _ isPrimary: Bool, _ does: @escaping () -> Void) -> some View { Button(w, action: does).buttonStyle(PartsPill(look: look, isPrimary: isPrimary)).accessibilityLabel("\(w), \(name)") }

  private func mark(_ p: Parts, _ i: Int, _ r: PartsRoom, _ now: Date, high: CGFloat? = nil) -> some View {
    var m = PartsMark(p.parts[i], in: .tile(size), look: look, now: now, agent: agent, does: does)
    (m.high, m.isTold, m.isBeside, m.lines) = (high, p.parts.count == 1, r.right.contains(i), r.lines[i])
    if size == .small, i == 0, r.left.count > 1 { m.isFull = switch p.parts[r.left[1]] { case .faces, .buttons: true; default: false } }
    return m
  }
  private static func isWide(_ p: Parts.Part) -> Bool { switch p { case .ring, .chart, .rows: true; default: false } }
  @ViewBuilder private func shown(_ p: Parts, _ r: PartsRoom, _ now: Date) -> some View {
    switch size {
    case .wide:
      if r.right.isEmpty { VStack(alignment: .leading, spacing: p.parts[0].kind == "steps" ? 4 : 10) { ForEach(r.left, id: \.self) { mark(p, $0, r, now) } }.frame(maxWidth: .infinity, alignment: .leading) } else {
        HStack(spacing: 18) {
          mark(p, r.left[0], r, now).frame(minWidth: r.left.first.map { if case .big = p.parts[$0] { 128 } else { 0 } }, alignment: .leading).fixedSize(horizontal: true, vertical: false)
          VStack(alignment: .leading, spacing: 9) { ForEach(r.right, id: \.self) { i in mark(p, i, r, now, high: r.right.count > 1 ? p.parts[i].isSquares ? 40 : 60 : nil) } }.frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    case .tall:
      // (what can be large takes the rest; a list stands at the foot)
      let ends = r.left.contains { Self.isWide(p.parts[$0]) }
      VStack(alignment: .leading, spacing: 0) {
        ForEach(r.left, id: \.self) { i in
          // (what is small stays with what stands over it)
          if i != r.left.first { Spacer(minLength: PartsRoom.gap).frame(maxHeight: ends && Self.isWide(p.parts[i]) ? nil : ends ? 14 : 22) }
          mark(p, i, r, now).layoutPriority(p.parts[i].kind == "chart" ? 1 : 0)
        }
        if !ends { Spacer(minLength: 0) }
      }.frame(maxWidth: .infinity, alignment: .leading)
    default:
      VStack(alignment: .leading, spacing: r.left.last.map { if case .chart = p.parts[$0] { 6 } else { 10 } }) { ForEach(r.left, id: \.self) { mark(p, $0, r, now) } }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
extension View { @ViewBuilder func greyed(_ on: Bool) -> some View { if on { saturation(0) } else { self } } }
extension Parts.Part {
  /// the first colour in it that is one
  var colour: Parts.Ink? {
    let all: [Parts.Ink?] = switch self {
    case .big(let b): [b.ink]
    case .ring(let r): r.map(\.ink)
    case .chart(let c): [c.ink]
    case .faces(let f): f.map(\.ink)
    case .steps(let s): [s.at.state == .no ? .danger : s.at.state == .now ? .works : .done]
    case .numbers(let n): n.map(\.ink)
    case .rows(let r): r.map(\.ink)
    case .ticks(let t): t.map(\.ink)
    default: []
    }
    return all.lazy.compactMap { $0 }.first { ![.text, .second, .free].contains($0) }
  }
  var isSquares: Bool { if case .chart(let c) = self { c.look == .squares } else { false } }
}
extension Say {
  /// now · 4 min · 5 h: whole hours after the first one, because it stands small in a corner
  static func ago(_ t: Date, _ now: Date) -> String {
    let m = Int(now.timeIntervalSince(t) / 60)
    return m < 1 ? L("เมื่อกี้", "now") : m < 60 ? L("\(m) นาที", "\(m) min") : m < 2880 ? L("\(m / 60) ชม.", "\(m / 60) h") : L("\(m / 1440) วัน", "\(m / 1440) days")
  }
  /// since Fri 18:00, and since 12 Dec when that is longer ago than a week
  static func fromDay(_ t: Date, _ now: Date) -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: L("th_TH", "en_GB"))
    f.dateFormat = Calendar.current.isDate(t, inSameDayAs: now) ? "HH:mm" : now.timeIntervalSince(t) < 6 * 86400 ? "EEE HH:mm" : "d MMM"
    return L("ตั้งแต่ ", "since ") + f.string(from: t)
  }
}

/// The same as a round thing: its number, its ring or its icon
public struct PartsRound: View {
  let name: String, icon: String, state: PartsTile.State, isOld: Bool, size: CGFloat, look: PartsLook, now: Date?, agent: (String) -> PartsAgent?
  public init(name: String, icon: String, state: PartsTile.State, isOld: Bool = false, size: CGFloat = 36, look: PartsLook, now: Date? = nil, agent: @escaping (String) -> PartsAgent?) {
    (self.name, self.icon, self.state, self.isOld, self.size, self.look, self.now, self.agent) = (name, icon, state, isOld, size, look, now, agent)
  }
  private var isLarge: Bool { size > 50 }
  private var line: CGFloat { isLarge ? 5 : 3.5 }
  private var parts: Parts? { if case .shows(let p) = state { p } else { nil } }
  public var body: some View {
    Group { if let now { all(now) } else if parts?.hasClock == true { TimelineView(.everyMinute) { all(max($0.date, .now)) } } else { all(.now) } }
      .frame(width: size, height: size).background(look.box, in: .circle).greyed(isOld).opacity(isOld ? 0.8 : 1).contentShape(Circle())
  }
  private func all(_ now: Date) -> some View {
    let part = parts.flatMap { p in PartsRoom.round(p).map { p.parts[$0] } }
    return ZStack { mark(part, now) }.accessibilityElement().accessibilityLabel(heard(part, now))
  }
  private var into: CGFloat { isLarge ? 4 : 0 }
  @ViewBuilder private func mark(_ part: Parts.Part?, _ now: Date) -> some View {
    switch part {
    case .big(let b): rim(b.ink.map { look.ink($0).mark }); number(Say.figure(b.value, now).number, look.ink(b.ink).words)
    case .ring(let r):
      let ink = look.ink(r[0].ink).mark, share = r[0].share(now)
      Circle().inset(by: into + line / 2).stroke(ink.opacity(0.25), lineWidth: line)
      Circle().inset(by: into + line / 2).trim(from: 0, to: max(0.0001, share)).stroke(ink, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90)).opacity(share > 0 ? 1 : 0)
      number(Self.ring(r[0], now), look.text)
    case .steps(let s):
      let n = Double(s.all.count), gap = isLarge ? 0.06 : 0.08
      ForEach(Array(s.all.enumerated()), id: \.offset) { i, x in
        Circle().inset(by: into + line / 2).trim(from: Double(i) / n + gap / 2, to: Double(i + 1) / n - gap / 2).stroke(x.state == .next ? look.free.mark : x.state == .done ? look.done.mark : x.state == .no ? look.danger.mark : look.works.mark, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90))
      }
      sign(icon)
    case .faces(let f):
      if let a = agent(f[0].agent) { FaceView(a.face, size: size - 2 * into - 2 * line - 1); rim(look.ink(f[0].ink).mark) } else { rim(nil); sign(icon) }
    default:
      switch state {
      case .stopped, .off: rim(look.needs.mark); sign("pause.fill")
      case .waits(let f, _, _): rim(look.needs.mark); if let f { FaceView(f, size: size - 2 * into - 2 * line - 1) } else { sign(icon) }
      default: rim(nil); sign(icon)
      }
    }
  }
  private func rim(_ c: Color?) -> some View { Circle().inset(by: into).strokeBorder(c ?? look.text.opacity(0.2), lineWidth: c == nil ? 2 : line - 1) }
  private func sign(_ s: String) -> some View { PartsIcon(s).font(.system(size: isLarge ? 18 : 12, weight: .medium)).foregroundStyle(look.text) }
  /// small, it is only as long as one reads at a glance: "18.4" is 18, "6,480" is 6k
  private func number(_ s: String, _ ink: Color) -> some View {
    let short = isLarge ? s : s.firstMatch(of: /^(\d{1,3}),\d{3}$/).map { "\($0.1)k" } ?? s.firstMatch(of: /^(\d+)[.,]\d+$/).map { String($0.1) } ?? s
    return Text(short).font(.system(size: isLarge ? short.count > 3 ? 17 : 20 : short.count > 3 ? 10.5 : 13, weight: .semibold)).tracking(-0.3).monospacedDigit().contentTransition(.numericText()).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6).frame(width: size - 2 * into - 2 * line - 3)
  }
  private static func ring(_ r: Parts.Ring, _ now: Date) -> String {
    var all = r.show ?? "\(Int((r.share(now) * 100).rounded()))"
    if r.show == nil, case .time(_, let end) = r.fill { all = Say.figure(.until(end), now).number }
    return all.hasSuffix("%") ? String(all.dropLast()) : all
  }
  private func heard(_ part: Parts.Part?, _ now: Date) -> String {
    let what: String? = switch part {
    case .big(let b): [Say.value(b.value, now), b.unit, b.about].compactMap { $0 }.joined(separator: " ")
    case .ring(let r): [r[0].show ?? "\(Int((r[0].share(now) * 100).rounded()))%", r[0].about ?? r[0].short].compactMap { $0 }.joined(separator: " ")
    case .steps(let s): [s.title, s.at.title].compactMap { $0 }.joined(separator: ", ")
    case .faces(let f): agent(f[0].agent)?.name
    default: switch state { case .stopped(let k), .off(let k): Say.stopped(k); case .nothing: L("ตอนนี้ไม่มีอะไร", "Nothing now"); case .unfed: L("รอข้อมูลแรก", "Waits for its first number"); case .waits: L("รอคุณเปิดใช้", "It waits for your yes"); default: nil }
    }
    return [name, what].compactMap { $0 }.joined(separator: ", ")
  }
}
