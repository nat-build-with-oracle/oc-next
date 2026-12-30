import OracleCore
import SwiftUI

// The parts that make a tile alive: big, ring, chart, faces, steps; and the five older ones as they stand in a tile. None of them moves by itself: whoever shows new parts says whether that
// is something that happened (withAnimation), and then digits roll and rings and bars go to their new length. A minute that goes by moves nothing.

/// where a part stands: in one of the four shapes of a tile, or in a box of a page
public enum PartsShape: Equatable, Sendable { case tile(PackSize), page }

public struct PartsMark: View {
  let part: Parts.Part, shape: PartsShape, look: PartsLook, now: Date, agent: (String) -> PartsAgent?, does: (PartsDeed) -> Void
  /// (from the tile it stands in) as high as this. isTold: with what its colours mean beside it, or under it. isFull: something high stands under it. lines: so many of a list
  var high: CGFloat?, isTold = false, isBeside = false, isFull = false, lines: Int?
  public init(_ part: Parts.Part, in shape: PartsShape, look: PartsLook, now: Date, agent: @escaping (String) -> PartsAgent?, does: @escaping (PartsDeed) -> Void) {
    (self.part, self.shape, self.look, self.now, self.agent, self.does) = (part, shape, look, now, agent, does)
  }
  private var isSmall: Bool { shape == .tile(.small) }
  private var isTall: Bool { shape == .tile(.tall) }
  private var strong: Role { look.row.weight(.semibold) }
  public var body: some View {
    switch part {
    case .big(let b): big(b)
    case .ring(let r): rings(r)
    case .chart(let c): PartsChart(c: c, look: look, high: high ?? (isSmall ? 24 : isTall ? 168 : 94), hasWords: !isSmall, isPage: shape == .page)
    case .faces(let f): faces(f)
    case .steps(let s): if isSmall { stepsSmall(s) } else if isTall { stepsTall(s) } else { stepsWide(s) }
    case .numbers(let n): numbers(n)
    case .rows(let r): rows(r)
    case .text(let t, let l, let ink): text(t, l, ink)
    case .buttons(let b): FlowRow(spacing: 8) { ForEach(Array(b.prefix(isSmall ? PartsRoom.lines(b, 140)[0] : 4).enumerated()), id: \.offset) { _, x in PartsButton(b: x, look: look, does: does) } }
    case .ticks(let t): PartsTicks(all: t, look: look)
    default: PartsView(Parts([part]), look: look, isTile: true, narrow: true, now: now, agent: agent, does: does)
    }
  }

  // ── one number ──
  private func big(_ b: Parts.Big) -> some View {
    let v = Say.figure(b.value, now), unit = b.unit ?? v.unit, size: CGFloat = v.number.count > 5 ? 36 : 46, ink = look.ink(b.ink)
    return VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 5) {
        Text(v.number).font(.system(size: size, weight: .semibold)).tracking(-size * 0.025).contentTransition(.numericText()).foregroundStyle(ink.words)
        if let unit { Text(unit).font(.system(size: 17, weight: .semibold)).foregroundStyle(b.ink == nil || b.ink == .text ? look.second : ink.words) }
      }.lineLimit(1).minimumScaleFactor(0.6).frame(height: 46, alignment: .bottom)
      // (the first of the two that there is: a small tile has one line)
      if let a = b.about, !isFull, !(isSmall && b.change != nil) { Txt(a, look.small, look.second).lineLimit(1) }
      if let c = b.change, !isFull { change(c, b.good) }
    }.accessibilityElement(children: .combine)
  }
  private func change(_ c: String, _ good: Bool?) -> some View {
    let sign = c.first.flatMap { "+-−".contains($0) ? $0 : nil }, ink = good.map { ($0 ? look.done : look.danger).words } ?? look.second
    return HStack(spacing: 3) {
      if let sign { Image(systemName: sign == "+" ? "arrow.up" : "arrow.down").font(.system(size: 9, weight: .bold)).foregroundStyle(ink).accessibilityLabel(sign == "+" ? "+" : "−") }
      Txt(sign == nil ? c : String(c.dropFirst()).trimmingCharacters(in: .whitespaces), look.small.weight(.semibold), ink).lineLimit(1).contentTransition(.numericText())
    }
  }

  // ── rings ──
  /// what stands in one, and under that
  private func said(_ r: Parts.Ring) -> (words: String, under: String?) {
    if case .time(_, let end) = r.fill, r.show == nil { let v = Say.figure(.until(end), now); return (v.number, r.short ?? v.unit) }
    return (r.show ?? "\(Int((r.share(now) * 100).rounded()))%", r.short)
  }
  @ViewBuilder private func rings(_ all: [Parts.Ring]) -> some View {
    let size: CGFloat = isTall ? 134 : 94, one = PartsRing(all: all.map { ($0.share(now), look.ink($0.ink).mark) }, size: size, line: isTall ? 11 : 8, words: said(all[0]), look: look)
    let isWide = !isSmall && !isTall
    if !isTold && shape != .page || isSmall { one.frame(maxWidth: isTall || isSmall ? .infinity : nil) } else {
      let words = VStack(alignment: .leading, spacing: isTall ? 9 : 7) { ForEach(Array(all.enumerated()), id: \.offset) { _, r in means(r) } }
      if isWide { HStack(spacing: 22) { one; words } } else { VStack(alignment: .leading, spacing: 0) { one.frame(maxWidth: .infinity).padding(.top, 4); Spacer(minLength: 8); words } }
    }
  }
  private func means(_ r: Parts.Ring) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Circle().fill(look.ink(r.ink).mark).frame(width: 10, height: 10).padding(.top, 5)
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 4) { Txt(said(r).words, strong, look.text).monospacedDigit().contentTransition(.numericText()); if let a = r.about ?? r.short { Txt(a, look.row.weight(.regular), look.second) } }.lineLimit(1)
        if let s = r.sub { Txt(s, look.small, look.second).lineLimit(1) }
      }
    }.accessibilityElement(children: .combine)
  }

  // ── faces ──
  /// up to two with their names; more of them, or in a small tile, side by side
  @ViewBuilder private func faces(_ all: [Parts.Worn]) -> some View {
    let known = all.compactMap { w in agent(w.agent).map { (w, $0) } }
    if isSmall || known.count > 2 {
      let most = isSmall || isTall ? 3 : shape == .page ? 8 : 4, some = known.prefix(known.count == most + 1 ? most + 1 : most)
      HStack(spacing: 6) {
        ForEach(some, id: \.0.agent) { w, a in worn(w, a, 30) { if known.count == 1 { Txt(a.name, look.small.weight(.semibold), look.text).lineLimit(1).truncationMode(.middle).padding(.leading, 2) } } }
        if known.count > some.count { Txt("+\(known.count - some.count)", look.small, look.second).monospacedDigit() }
      }
    } else {
      VStack(alignment: .leading, spacing: 6) {
        ForEach(known, id: \.0.agent) { w, a in
          worn(w, a, 40) {
            VStack(alignment: .leading, spacing: 0) { Txt(a.name, strong, look.text).lineLimit(1).truncationMode(.middle); Txt(w.sub ?? a.computer, look.small, look.second).lineLimit(1) }.padding(.leading, 4)
            if !isTall { Spacer(minLength: 4); Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(look.second).accessibilityHidden(true) }
          }
        }
      }
    }
  }
  private func worn(_ w: Parts.Worn, _ a: PartsAgent, _ size: CGFloat, @ViewBuilder _ words: () -> some View) -> some View {
    Button { does(.open(w.agent)) } label: {
      HStack(spacing: 6) { FaceView(a.face, size: size - 8).padding(4).overlay(Circle().strokeBorder(look.ink(w.ink).mark, lineWidth: 2)); words() }
        // (44 points for a finger, without taking them from anybody)
        .contentShape(Rectangle().inset(by: size - Self.finger < 0 ? (size - Self.finger) / 2 : 0))
    }.buttonStyle(.plain).hand().help(L("เปิดแชท", "Open the chat")).accessibilityLabel([a.name, w.sub ?? a.computer].joined(separator: ", "))
  }
  #if os(iOS)
  static let finger: CGFloat = 44
  #else
  static let finger: CGFloat = 30
  #endif

  // ── a way ──
  private func ink(_ s: Parts.Steps.State) -> Color { switch s { case .now: look.works.words; case .no: look.danger.words; case .next: look.second; case .done: look.text } }
  private func mark(_ s: Parts.Steps.State) -> Color { switch s { case .now: look.works.mark; case .no: look.danger.mark; case .next: look.free.mark; case .done: look.done.mark } }
  @ViewBuilder private func ball(_ s: Parts.Steps.State, _ d: CGFloat) -> some View {
    switch s {
    case .done, .no: Image(systemName: s == .done ? "checkmark" : "xmark").font(.system(size: d * 0.42, weight: .bold)).foregroundStyle(look.onMark).frame(width: d, height: d).background(mark(s), in: .circle)
    case .now: Circle().strokeBorder(mark(s).opacity(0.25), lineWidth: 3.5).overlay(Circle().inset(by: 1.75).trim(from: 0, to: 0.5).stroke(mark(s), style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))).frame(width: d, height: d)
    case .next: Circle().strokeBorder(mark(s), lineWidth: 2).frame(width: d, height: d)
    }
  }
  private func heard(_ s: Parts.Steps) -> String { ([s.title, s.sub].compactMap { $0 } + s.all.map { "\($0.title): \(Say.step($0.state))" }).joined(separator: ", ") }
  private func stepsSmall(_ s: Parts.Steps) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if let t = s.title { Txt(t, look.small.weight(.semibold), look.text).lineLimit(1).truncationMode(.middle) }
      // (by its length: a text that shrinks by itself is cut where its line has a height of its own)
      Txt(s.at.title, Role(s.at.title.count > 11 ? 17 : s.at.title.count > 9 ? 20 : 24, .semibold, line: 32, thai: 36), s.isThrough ? look.done.words : ink(s.at.state)).lineLimit(1)
      HStack(spacing: 4) { ForEach(Array(s.all.enumerated()), id: \.offset) { _, x in Capsule().fill(x.state == .next ? look.text.opacity(0.14) : mark(x.state)).frame(height: 7) } }.padding(.top, 9)
    }.accessibilityElement().accessibilityLabel(heard(s))
  }
  private func stepsWide(_ s: Parts.Steps) -> some View {
    let n = s.all.count
    return VStack(alignment: .leading, spacing: 0) {
      if s.title != nil || s.sub != nil { HStack(alignment: .firstTextBaseline, spacing: 8) { Txt(s.title ?? "", strong, look.text).lineLimit(1).truncationMode(.middle); Spacer(minLength: 0); if let x = s.sub { Txt(x, look.small, s.at.state == .no ? look.danger.words : look.second).lineLimit(1).layoutPriority(1) } }.padding(.bottom, 7) }
      HStack(alignment: .top, spacing: 0) {
        ForEach(Array(s.all.enumerated()), id: \.offset) { i, x in
          let isLast = i == n - 1
          VStack(alignment: isLast ? .trailing : .leading, spacing: 3) {
            HStack(spacing: 0) { ball(x.state, 22); if !isLast { Capsule().fill(x.state == .done ? look.done.mark : look.free.mark).frame(height: 2).padding(.horizontal, 5) } }
            // (five and more names have no room beside each other: then one line says where it is)
            if n < 5 { Txt(x.title, look.small.weight(x.state == .now || x.state == .no ? .semibold : .regular), ink(x.state)).lineLimit(1).fixedSize(horizontal: isLast, vertical: false) }
          }.frame(maxWidth: isLast ? nil : .infinity, alignment: .leading)
        }
      }
      if n > 4 { HStack(spacing: 5) { Txt(s.at.title, look.small.weight(.semibold), ink(s.at.state)); Txt(L("ขั้นที่ \(s.place) จาก \(n)", "\(s.place) of \(n)"), look.small, look.second) }.lineLimit(1).padding(.top, 4) }
    }.accessibilityElement().accessibilityLabel(heard(s))
  }
  private func stepsTall(_ s: Parts.Steps) -> some View {
    let gap: CGFloat = s.all.count > 4 ? 8 : 18
    return VStack(alignment: .leading, spacing: 0) {
      if let t = s.title { Txt(t, strong, look.text).lineLimit(1).truncationMode(.middle).padding(.bottom, 9) }
      ForEach(Array(s.all.enumerated()), id: \.offset) { i, x in
        HStack(spacing: 11) { ball(x.state, 24); Txt(x.title, look.row.weight(x.state == .now || x.state == .no ? .semibold : .medium), ink(x.state)).lineLimit(1) }
        if i < s.all.count - 1 { Capsule().fill(x.state == .done ? look.done.mark : look.free.mark).frame(width: 2, height: gap - 6).padding(.vertical, 3).padding(.leading, 11) }
      }
    }.accessibilityElement().accessibilityLabel(heard(s))
  }

  // ── the older five, in a tile ──
  @ViewBuilder private func numbers(_ all: [Parts.Figure]) -> some View {
    let each = ForEach(Array(all.enumerated()), id: \.offset) { _, n in
      let v = Say.figure(n.value, now)
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .firstTextBaseline, spacing: 4) { Txt(v.number, look.figure, look.ink(n.ink).words).contentTransition(.numericText()); if let u = v.unit { Txt(u, look.small.weight(.semibold), look.second) } }.lineLimit(1)
        if let a = n.about { Txt(a, look.small, look.second).lineLimit(1) }
      }.accessibilityElement(children: .combine)
    }
    if isTall { VStack(alignment: .leading, spacing: 10) { each } } else { HStack(alignment: .top, spacing: isSmall ? 16 : 28) { each } }
  }
  private func text(_ t: String, _ l: Parts.Look, _ ink: Parts.Ink?) -> some View {
    let role = switch l { case .title: Role(16.5, .semibold, line: 21, thai: 25); case .body: strong; case .small: look.small; case .mono: look.mono }
    return Txt(t, role, ink.map { look.ink($0).words } ?? (l == .small ? look.second : look.text)).lineLimit(lines ?? (isFull ? 2 : isBeside ? 3 : isTall ? 6 : 4)).fixedSize(horizontal: false, vertical: true)
  }
  private func rows(_ all: [Parts.Row]) -> some View {
    let part = Parts.Part.rows(all), size: PackSize = if case .tile(let s) = shape { s } else { .wide }
    return VStack(spacing: 0) { ForEach(Array(all.prefix(lines ?? 4).enumerated()), id: \.offset) { _, r in row(r).frame(height: PartsRoom.line(part, size)) } }
  }
  /// One line: who or what, how it stands, and where there is room its button. The rest of it stands on a page
  @ViewBuilder private func row(_ r: Parts.Row) -> some View {
    let who = r.agent.flatMap(agent), name = who?.name ?? r.title ?? "", told = [who == nil ? nil : r.title, r.sub].compactMap { $0 }.joined(separator: " · "), more = told.isEmpty ? who?.computer ?? "" : told, value = r.value.map { isSmall || isTall ? Say.short($0, now) : Say.value($0, now) }
    HStack(spacing: 8) {
      let words = HStack(spacing: 7) {
        if let who { FaceView(who.face, size: 17) } else if let i = r.icon { PartsIcon(i).font(.system(size: 12.5, weight: .medium)).foregroundStyle(look.ink(r.ink).mark).frame(width: 17) }
        Txt(name, look.small.weight(.medium), who == nil && r.icon == nil && r.ink != nil ? look.ink(r.ink).words : look.text).lineLimit(1).truncationMode(.middle).layoutPriority(1)
        if !isSmall, !isTall, !more.isEmpty { Txt(more, look.small, look.second).lineLimit(1) }
        Spacer(minLength: 0)
        if let value { Txt(value, look.small, look.second).monospacedDigit().lineLimit(1).fixedSize() }
      }.accessibilityElement(children: .ignore).accessibilityLabel([name, more, value ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
      if who != nil, let id = r.agent { Button { does(.open(id)) } label: { words.contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("เปิดแชท", "Open the chat")) } else { words }
      if !isSmall, let b = r.button { PartsButton(b: b, look: look, about: name, high: 26, does: does) }
    }
  }
}
extension Parts.Steps {
  /// the number of the step it is at, from 1; and whether all of it is done
  var place: Int { (all.firstIndex(of: at) ?? 0) + 1 }
  var isThrough: Bool { all.allSatisfy { $0.state == .done } }
}

/// One or two rings, one in the other, and what the first one says in the middle
struct PartsRing: View {
  let all: [(share: Double, ink: Color)], size: CGFloat, line: CGFloat, words: (words: String, under: String?), look: PartsLook
  var body: some View {
    let two = CGFloat(all.count), free = size - 2 * two * line - 2 * (two - 1) * 2.5 - 8, isLarge = size > 110
    ZStack {
      ForEach(Array(all.enumerated()), id: \.offset) { i, r in
        let into = line / 2 + CGFloat(i) * (line + 2.5)
        Circle().inset(by: into).stroke(r.ink.opacity(0.22), lineWidth: line)
        Circle().inset(by: into).trim(from: 0, to: max(0.0001, r.share)).stroke(r.ink, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90)).opacity(r.share > 0 ? 1 : 0)
      }
      VStack(spacing: 0) {
        Text(words.words).font(.system(size: isLarge ? 30 : 22, weight: .semibold)).tracking(-0.4).monospacedDigit().contentTransition(.numericText()).foregroundStyle(look.text)
        if let u = words.under { Text(u).font(.system(size: isLarge ? 12.5 : 11)).foregroundStyle(look.second).padding(.top, -1) }
      }.lineLimit(1).minimumScaleFactor(0.5).frame(width: free)
    }.frame(width: size, height: size).accessibilityElement(children: .combine)
  }
}

/// a list of numbers that goes from one to another by itself
struct PartsVector: VectorArithmetic {
  var all: [Double]
  static var zero: PartsVector { PartsVector(all: []) }
  private static func both(_ a: PartsVector, _ b: PartsVector, _ f: (Double, Double) -> Double) -> PartsVector {
    let n = max(a.all.count, b.all.count)
    return PartsVector(all: (0..<n).map { f($0 < a.all.count ? a.all[$0] : 0, $0 < b.all.count ? b.all[$0] : 0) })
  }
  static func + (a: PartsVector, b: PartsVector) -> PartsVector { both(a, b, +) }
  static func - (a: PartsVector, b: PartsVector) -> PartsVector { both(a, b, -) }
  mutating func scale(by k: Double) { for i in all.indices { all[i] *= k } }
  var magnitudeSquared: Double { all.reduce(0) { $0 + $1 * $1 } }
}
/// heights from 0 to 1, side by side; 0: none stands there
private struct PartsBars: Shape {
  var heights: PartsVector
  var animatableData: PartsVector { get { heights } set { heights = newValue } }
  func path(in r: CGRect) -> Path {
    let n = heights.all.count, gap: CGFloat = n > 20 ? 2 : r.width < 150 ? 3 : 4, w = max(1, (r.width - gap * CGFloat(n - 1)) / CGFloat(max(1, n)))
    var p = Path()
    for (i, h) in heights.all.enumerated() where h > 0 {
      let high = max(3, r.height * h)
      p.addRoundedRect(in: CGRect(x: r.minX + CGFloat(i) * (w + gap), y: r.maxY - high, width: w, height: high), cornerSize: CGSize(width: min(3.5, w / 2, high / 2), height: min(3.5, w / 2, high / 2)), style: .continuous)
    }
    return p
  }
}
/// The points one after the other; a gap where nobody measured. isFilled: down to the ground
private struct PartsLine: Shape {
  var heights: PartsVector
  let known: [Bool], from: Int, to: Int, isFilled: Bool
  var animatableData: PartsVector { get { heights } set { heights = newValue } }
  static let side: CGFloat = 5
  static func at(_ i: Int, _ h: Double, _ n: Int, _ r: CGRect) -> CGPoint { CGPoint(x: r.minX + side + CGFloat(i) * (r.width - 2 * side) / CGFloat(max(1, n - 1)), y: r.minY + side + (r.height - 2 * side) * (1 - h)) }
  func path(in r: CGRect) -> Path {
    var p = Path(), run: [CGPoint] = []
    func close() { if run.count > 1 { p.addLines(run); if isFilled { p.addLine(to: CGPoint(x: run.last!.x, y: r.maxY)); p.addLine(to: CGPoint(x: run[0].x, y: r.maxY)); p.closeSubpath() } }; run = [] }
    if from <= to { for i in from...to { if i < heights.all.count, known[i] { run.append(Self.at(i, heights.all[i], known.count, r)) } else { close() } } }
    close()
    return p
  }
}
/// Bars, a line or squares. What stands after `now` is expected and pale; words under the first, `now` and the last
struct PartsChart: View {
  let c: Parts.Chart, look: PartsLook, high: CGFloat, hasWords: Bool
  /// on a page it stands as high as this, because a page has no height of its own; in a tile it takes what there is
  var isPage = false
  static let onPage: CGFloat = 76
  var body: some View {
    let ink = look.ink(c.ink).mark, n = c.all.count, now = c.now ?? n - 1, heights = c.all.map { p in p.value.map(c.height) }
    Group {
      if c.look == .squares { squares(ink, now) } else {
        let isTold = hasWords && c.all.contains { $0.about != nil }
        VStack(spacing: 4) {
          ZStack {
            if c.look == .bars {
              // (the smallest that was measured is still a mark)
              PartsBars(heights: PartsVector(all: heights.enumerated().map { i, h in i > now ? 0 : h.map { max(0.02, $0) } ?? 0 })).fill(ink)
              if now < n - 1 { PartsBars(heights: PartsVector(all: heights.enumerated().map { i, h in i <= now ? 0 : h.map { max(0.02, $0) } ?? 0 })).fill(ink.opacity(0.28)) }
            } else { line(ink, heights, now) }
            if let l = c.line { GeometryReader { g in let y = c.look == .line ? PartsLine.at(0, c.height(l.value), n, CGRect(origin: .zero, size: g.size)).y : g.size.height * (1 - c.height(l.value)); Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: g.size.width, y: y)) }.stroke(look.ink(l.ink ?? .danger).mark, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])) } }
          }
          if isTold { words(now) }
        }.frame(height: isPage ? Self.onPage + (isTold ? 18 : 0) : nil).frame(maxHeight: isPage ? nil : high)
          // (a few bars are no wall: they stand at the left, as wide as others)
          .frame(maxWidth: c.look == .bars ? CGFloat(n) * 48 : nil, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
      }
    }.accessibilityElement().accessibilityLabel(heard(now))
  }
  private func line(_ ink: Color, _ heights: [Double?], _ now: Int) -> some View {
    let n = heights.count, known = heights.map { $0 != nil }, v = PartsVector(all: heights.map { $0 ?? 0 })
    return ZStack {
      PartsLine(heights: v, known: known, from: 0, to: now, isFilled: true).fill(ink.opacity(0.12))
      PartsLine(heights: v, known: known, from: 0, to: now, isFilled: false).stroke(ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
      if now < n - 1 { PartsLine(heights: v, known: known, from: now, to: n - 1, isFilled: false).stroke(ink.opacity(0.6), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 5.5])) }
      if let h = heights[now] { GeometryReader { g in Circle().fill(ink).frame(width: 9, height: 9).padding(2).background(look.box, in: .circle).position(PartsLine.at(now, h, n, CGRect(origin: .zero, size: g.size))) } }
    }
  }
  private func squares(_ ink: Color, _ now: Int) -> some View {
    let n = c.all.count, g = PartsRoom.squares(n), byColumn = n > 35, gap: CGFloat = byColumn ? 3 : 4
    return Canvas { d, z in
      let q = min((z.width - gap * CGFloat(g.columns - 1)) / CGFloat(g.columns), (z.height - gap * CGFloat(g.rows - 1)) / CGFloat(g.rows))
      for (i, p) in c.all.enumerated() {
        let (x, y) = byColumn ? (i / 7, i % 7) : (i % g.columns, i / g.columns), h = p.value.map(c.height) ?? 0
        d.fill(Path(roundedRect: CGRect(x: CGFloat(x) * (q + gap), y: CGFloat(y) * (q + gap), width: q, height: q), cornerRadius: min(5, q / 4), style: .continuous), with: .color(h > 0 ? ink.opacity(i > now ? 0.2 : 0.35 + 0.65 * h) : look.text.opacity(0.09)))
      }
    }.aspectRatio((CGFloat(g.columns) * 20 - gap) / (CGFloat(g.rows) * 20 - gap), contentMode: .fit).frame(maxWidth: CGFloat(g.columns) * 26, maxHeight: isPage ? nil : high, alignment: .leading)
  }
  /// only as many as do not touch each other
  private func words(_ now: Int) -> some View {
    GeometryReader { g in
      let n = c.all.count, w = g.size.width, x = c.look == .line ? PartsLine.at(now, 0, n, CGRect(origin: .zero, size: g.size)).x : (CGFloat(now) + 0.5) * w / CGFloat(n), mine = c.now == nil ? nil : c.all[now].about, half = CGFloat(mine?.count ?? 0) * 3.4 + 2
      let at = min(max(half, x), max(half, w - half))
      if let a = c.all[0].about, now > 0 || n == 1, mine == nil || at - half > CGFloat(a.count) * 6.4 + 6 { word(a, false).frame(maxWidth: .infinity, alignment: .leading) }
      if n > 1, let a = c.all[n - 1].about, mine == nil || now < n - 1 && at + half < w - CGFloat(a.count) * 6.4 - 6 { word(a, false).frame(maxWidth: .infinity, alignment: .trailing) }
      if let mine { word(mine, true).position(x: at, y: g.size.height / 2) }
    }.frame(height: 14)
  }
  private func word(_ s: String, _ isNow: Bool) -> some View { Text(s).font(.system(size: 11, weight: isNow ? .semibold : .regular)).monospacedDigit().foregroundStyle(isNow ? look.text : look.second).lineLimit(1).fixedSize().frame(height: 14) }
  private func heard(_ now: Int) -> String {
    let known = c.all.compactMap(\.value)
    return [L("กราฟ \(c.all.count) ค่า", "A chart of \(c.all.count) values"), known.min().map { "\(Parts.said($0)) – \(Parts.said(known.max()!))" }, c.all[now].value.map { L("ตอนนี้ ", "now ") + Parts.said($0) }].compactMap { $0 }.joined(separator: ", ")
  }
}
