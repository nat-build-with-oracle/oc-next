import OracleCore
import SwiftUI

// A canvas as it is drawn, in the look of the app it stands in: the ground with its dots, the rows where SlateLayout puts them, and the one that asks. It says nothing about whose
// it is, that stands over it. Nothing here moves by itself, no clock runs, and a picture is read once, as large as it is drawn

/// the colours and letters of an app, for this
public struct SlateLook {
  public var text = Color.primary, second = Color.secondary, onText = Color.white, page = Color.clear, well = Color.gray.opacity(0.1), tile = Color.gray.opacity(0.1), needs = Color.orange, needsText = Color.orange, accent = Color.blue, accentText = Color.blue, done = Color.teal
  public var ink: (Double) -> Color = { Color.primary.opacity($0) }
  public var name = Role(14.5, .semibold, line: 20, thai: 23), time = Role(12.5, line: 17, thai: 20), line = Role(14, line: 20, thai: 23), ask = Role(20, .semibold, line: 26, thai: 30), askSmall = Role(16, .semibold, line: 22, thai: 25), words = Role(14.5, .medium, line: 21, thai: 24), said = Role(13, .medium, line: 18, thai: 21), press = Role(12.5, .semibold, line: 17, thai: 20)
  /// how high a button is, large and in a small row; and a finger needs more room
  public var button: CGFloat = 32, buttonSmall: CGFloat = 32
  public init() {}
}
/// what one can do with it, and what it has to know
public struct SlateDoes {
  /// brings one thing near; from: where it lies in the window
  public var near: (SlateRow, SlateThing, CGRect) -> Void = { _, _, _ in }
  public var take: (SlateRow, SlateThing) -> Void = { _, _ in }
  public var none: (SlateRow, String) -> Void = { _, _ in }
  /// it was on the screen for a second
  public var seen: (SlateRow) -> Void = { _ in }
  public var down: (SlateRow) -> Void = { _ in }
  public var top: (SlateRow, Bool) -> Void = { _, _ in }
  public var visit: (String) -> Void = { _ in }
  public var picture: (_ sum: String, _ large: Bool) -> URL? = { _, _ in nil }
  public var ago: (Double) -> String = { _ in "" }
  /// a line under what has not been heard yet; nil: it was
  public var waits: (SlateRow) -> String? = { _ in nil }
  /// nobody knows whether it was: tell it once more (true), or it is all right
  public var again: (SlateRow, Bool) -> Void = { _, _ in }
  /// the endless canvas is pressed where nothing lies: there, in the window
  public var ground: ((CGPoint) -> Void)?
  /// somebody can see the window
  public var isLooked = true
  public init() {}
}

/// the pictures' tops of all rows in a line stand at one height, whatever stands over them
private extension VerticalAlignment {
  private enum Tops: AlignmentID { static func defaultValue(in d: ViewDimensions) -> CGFloat { d[.top] } }
  static let pictures = VerticalAlignment(Tops.self)
}

public struct SlateView: View {
  let rows: [SlateRow], width: CGFloat, look: SlateLook, dot: Color, pad: CGFloat, least: CGFloat, low: CGFloat, corner: CGFloat, face: Face, hasGround: Bool, does: SlateDoes
  /// width: of all of it, with its edge. least: as high at least. low: free room at its foot. face: whose it is
  public init(_ rows: [SlateRow], width: CGFloat, look: SlateLook, face: Face, pad: CGFloat = 16, least: CGFloat = 0, low: CGFloat = 26, corner: CGFloat = 26, hasGround: Bool = true, does: SlateDoes) {
    (self.rows, self.width, self.look, self.face, self.pad, self.least, self.low, self.corner, self.hasGround, self.does) = (rows, width, look, face, pad, least, low, corner, hasGround, does)
    dot = SlateDots.ink(face)
  }
  public var body: some View {
    let plan = SlateLayout.lay(rows.map(SlateLayout.Row.init), width: max(60, width - 2 * pad)), lift = plan.apart - 4
    VStack(alignment: .leading, spacing: lift) {
      // (known by their rows, not by their sizes: else what one writes there is gone when another row comes, or the window gets narrower)
      ForEach(plan.lines.map { l in (id: "\(rows[l.pieces[0].row].id) \(l.pieces[0].from)", line: l) }, id: \.id) { _, l in
        HStack(alignment: .pictures, spacing: plan.apart) {
          ForEach(l.pieces.map { p in (id: "\(rows[p.row].id) \(p.from)", piece: p) }, id: \.id) { _, p in SlateRowView(row: rows[p.row], piece: p, high: l.height, plan: plan, room: l.pieces.count == 1 ? max(60, width - 2 * pad) : 0, look: look, face: face, does: does).modifier(Lies(id: "\(rows[p.row].id) \(p.from)")) }
        }
      }
    }
    .padding(pad).padding(.bottom, low - pad).frame(width: width, alignment: .topLeading).frame(minHeight: least, alignment: .top)
    // (on the endless one the ground is under all of it: SlateBoard.swift)
    .modifier(Ground(dot: hasGround ? dot : nil, well: look.well, corner: corner))
    .moves(.easeOut(duration: 0.4), rows.map { "\($0.id)\($0.took ?? -1)\($0.mine?.none == nil)\($0.things.count)" })
  }
}

private struct Ground: ViewModifier {
  let dot: Color?, well: Color, corner: CGFloat
  func body(content: Content) -> some View { if let dot { content.background { SlateDots(ink: dot) }.background(well).clipShape(.rect(cornerRadius: corner, style: .continuous)) } else { content } }
}

/// The dots of the ground, in the colour of its face. One small picture that the system lays side by side: however large a canvas is, that costs no memory
public struct SlateDots: View {
  let ink: Color
  public init(ink: Color) { self.ink = ink }
  public init(_ face: Face) { ink = Self.ink(face) }
  static func ink(_ f: Face) -> Color { let c = RGB(f.color); return Color(light: c.mixed(RGB("#0B0B0C"), 0.26), dark: c.mixed(RGB("#F5F5F5"), 0.26), lightAlpha: 0.42, darkAlpha: 0.62) }
  public var body: some View { Ground(ink: ink).accessibilityHidden(true).allowsHitTesting(false) }
  static let step: CGFloat = 20
  private static func tile(_ c: CGContext, _ ink: CGColor) { c.setFillColor(ink); c.fillEllipse(in: CGRect(x: step / 2 - 1.15, y: step / 2 - 1.15, width: 2.3, height: 2.3)) }
  #if os(macOS)
  private struct Ground: NSViewRepresentable {
    let ink: Color
    final class Dotted: NSView {
      var ink = Color.clear { didSet { needsDisplay = true } }
      override var isFlipped: Bool { true }
      override var wantsUpdateLayer: Bool { true }
      override func hitTest(_ p: NSPoint) -> NSView? { nil }
      override func updateLayer() {
        let c = NSColor(ink), i = NSImage(size: NSSize(width: step, height: step), flipped: true) { _ in if let g = NSGraphicsContext.current?.cgContext { SlateDots.tile(g, c.cgColor) }; return true }
        layer?.backgroundColor = NSColor(patternImage: i).cgColor
      }
      override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }
    }
    func makeNSView(context: Context) -> Dotted { let v = Dotted(); v.wantsLayer = true; v.ink = ink; return v }
    func updateNSView(_ v: Dotted, context: Context) { if v.ink != ink { v.ink = ink } }
  }
  #else
  private struct Ground: UIViewRepresentable {
    let ink: Color
    final class Dotted: UIView {
      var ink = Color.clear { didSet { paint() } }
      func paint() {
        let c = UIColor(ink).resolvedColor(with: traitCollection)
        backgroundColor = UIColor(patternImage: UIGraphicsImageRenderer(size: CGSize(width: step, height: step)).image { SlateDots.tile($0.cgContext, c.cgColor) })
      }
    }
    func makeUIView(context: Context) -> Dotted { let v = Dotted(); v.isUserInteractionEnabled = false; v.ink = ink; v.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (v: Dotted, _) in v.paint() }; return v }
    func updateUIView(_ v: Dotted, context: Context) { if v.ink != ink { v.ink = ink } }
  }
  #endif
}

/// On a device the pictures of a canvas come over the line, each once: the small copy when it is on the screen, the large one when somebody looks closely. Then they are files
/// like the others. `get` brings one, and says whether it is there now
@MainActor public final class SlateFetcher {
  private let get: (String, Bool) async -> Bool, line: () -> Int
  private var going: [String: Task<Bool, Never>] = [:]
  /// line: another number when a new line has begun, and what did not come is worth another try
  public init(line: @escaping () -> Int, get: @escaping (String, Bool) async -> Bool) { (self.line, self.get) = (line, get) }
  var round: Int { line() }
  func fetch(_ sum: String, large: Bool) async -> Bool {
    let key = "\(sum) \(large)", t = going[key] ?? Task { await get(sum, large) }
    going[key] = t
    defer { going[key] = nil }
    return await t.value
  }
}
extension EnvironmentValues { @Entry public var slateFetcher: SlateFetcher? = nil }

/// a picture so and so large; nothing is cut but the foot of a very long page. Until it is read there is a quiet box
public struct SlatePicture: View {
  @Environment(\.slateZoom) private var zoom
  let sum: String, width: CGFloat, height: CGFloat, radius: CGFloat, look: SlateLook, find: (String, Bool) -> URL?, sharp: Bool?, whole: Bool
  @Environment(\.slateFetcher) private var fetcher
  /// (drawn again when it is there)
  @State private var read = ""
  /// it is held here as long as it is shown
  @State private var held: PlatformImage?
  @State private var isSeen = false
  /// sharp: it is drawn larger than it says; false: the small copy is enough, however large it is. whole: a long page, to be read
  public init(_ sum: String, width: CGFloat, height: CGFloat, radius: CGFloat? = nil, look: SlateLook, sharp: Bool? = nil, whole: Bool = false, find: @escaping (String, Bool) -> URL?) { (self.sum, self.width, self.height, self.radius, self.look, self.sharp, self.whole, self.find) = (sum, width, height, radius ?? Self.radius(height), look, sharp, whole, find) }
  static func radius(_ h: CGFloat) -> CGFloat { min(12, max(6, h * 0.045)) }
  /// in a few sizes: a window that is drawn larger does not read every picture anew
  private static let sides: [CGFloat] = [1024, 480, 256, 128, 64]
  private static func side(_ x: CGFloat) -> CGFloat { sides.last { $0 >= x - 1 } ?? 1024 }
  /// while the right one is read, one that was drawn elsewhere stands in for it
  private func ready(_ url: URL, _ side: CGFloat) -> PlatformImage? {
    if let i = Pictures.ready(url, max: side) { return i }
    guard let small = find(sum, false) else { return nil }
    return Self.sides.lazy.compactMap { Pictures.ready(small, max: $0) }.first
  }
  public var body: some View {
    let _ = read, side = whole ? min(4096, height) : sharp == true ? 1024 : sharp == false ? min(480, Self.side(max(width, height) * max(1, zoom))) : Self.side(max(width, height) * max(1, zoom)), large = side > 480, url = find(sum, large), shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    let key = "\(sum) \(side) \(url?.lastPathComponent ?? "")"
    let lacks = fetcher != nil && !sum.isEmpty && (url == nil || large && url!.lastPathComponent.contains("-s."))
    ZStack(alignment: .top) {
      look.tile
      if let url, let i = (read == key ? held : nil) ?? ready(url, side) ?? (read.hasPrefix(sum) ? held : nil) { Image(platform: i).resizable().interpolation(.high).aspectRatio(i.size, contentMode: .fill).frame(width: width, height: height, alignment: .top).transition(.opacity).id(sum) }
    }.frame(width: width, height: height).clipShape(shape).overlay(shape.strokeBorder(look.ink(0.12), lineWidth: 1)).contentShape(shape)
      .moves(.easeOut(duration: 0.3), sum)
      .modifier(OnScreen(asks: lacks, isSeen: $isSeen))
      .task(id: key) { if let url { let i = await Pictures.prepare(url, max: side, keeps: side <= 480); if !Task.isCancelled { (held, read) = (i, key) } } }
      .task(id: lacks && isSeen ? "\(sum) \(large) \(fetcher!.round)" : "") {
        guard lacks, isSeen, let fetcher else { return }
        // (first the small one: it is there in a moment)
        if url == nil, await fetcher.fetch(sum, large: false) { read = "came \(sum)" }
        if large, await fetcher.fetch(sum, large: true) { read = "came whole \(sum)" }
      }
      .accessibilityHidden(true)
  }
}
/// Is it on the screen, or nearly? Asked only while something is still to be fetched
private struct OnScreen: ViewModifier {
  let asks: Bool
  @Binding var isSeen: Bool
  @Environment(\.slateSight) private var sight
  func body(content: Content) -> some View {
    if asks, let sight { content.modifier(InSight(sight: sight, part: 0, near: 160) { isSeen = $0 }) }
    else if asks { content.onGeometryChange(for: Bool.self) { g in g.bounds(of: .scrollView).map { $0.insetBy(dx: -40, dy: -160).intersects(CGRect(origin: .zero, size: g.size)) } ?? true } action: { isSeen = $0 } } else { content }
  }
}
/// On the endless canvas: how much of it is in the window. part: so much of it, or of the window; near: so far beside it counts, too
private struct InSight: ViewModifier {
  let sight: SlateSight, part: CGFloat, near: CGFloat, then: (Bool) -> Void
  @State private var frame = CGRect.zero
  private var isIn: Bool {
    let r = sight.rect.insetBy(dx: -near, dy: -near).intersection(frame)
    guard !frame.isEmpty, !sight.rect.isEmpty, !r.isNull, !r.isEmpty else { return false }
    return r.width * r.height >= part * min(frame.width * frame.height, sight.rect.width * sight.rect.height)
  }
  func body(content: Content) -> some View {
    content.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SlateSight.space)) } action: { frame = $0 }.onChange(of: isIn, initial: true) { then(isIn) }
  }
}

/// a button on a canvas: the pointer makes it the one that stands out
public struct SlateButton: ButtonStyle {
  let look: SlateLook, height: CGFloat, isWide: Bool, isMain: Bool
  public init(_ look: SlateLook, height: CGFloat? = nil, wide: Bool = false, main: Bool = false) { (self.look, self.height, isWide, isMain) = (look, height ?? look.button, wide, main) }
  public func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, look: look, height: height, isWide: isWide, isMain: isMain) }
  private struct Drawn<V: View>: View {
    let label: V, pressed: Bool, look: SlateLook, height: CGFloat, isWide: Bool, isMain: Bool
    @State private var over = false
    @Environment(\.isEnabled) private var isOn
    var body: some View {
      let on = isMain || over && isOn
      label.font(height >= 44 ? .system(size: look.name.size, weight: .semibold) : look.press.font).lineLimit(1).fixedSize().foregroundStyle(on ? look.onText : look.text)
        .padding(.horizontal, isWide ? 0 : height >= 44 ? 20 : 14).frame(maxWidth: isWide ? .infinity : nil).frame(height: height).background(on ? look.text : look.ink(0.1), in: .capsule)
        .opacity(isOn ? isMain && over ? 0.88 : 1 : 0.4).scaleEffect(pressed ? 0.98 : 1).contentShape(Capsule()).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over)
    }
  }
}

/// one row, or as much of it as this line has: as it lies there, as a question, or after one of the drafts was taken
private struct SlateRowView: View {
  let row: SlateRow, piece: SlateLayout.Piece, high: CGFloat, plan: SlateLayout.Plan, room: CGFloat, look: SlateLook, face: Face, does: SlateDoes
  @State private var why: String?
  @State private var focus = ComposerFocus()
  private var width: CGFloat { piece.width }
  var body: some View {
    Group { if row.waits { asking } else if let k = row.took, row.ask != nil { taken(k) } else if beside { upright } else { plain } }
      .modifier(Seen(isNew: row.isNew, isLooked: does.isLooked, mark: row.changed) { does.seen(row) })
      .contextMenu { menu }.accessibilityElement(children: .contain).accessibilityLabel(row.ask.flatMap { row.waits ? $0 : nil } ?? row.title ?? L("หนึ่งแถว", "A row"))
  }
  @ViewBuilder private var menu: some View {
    if row.waits { Button { refuses() } label: { Label(L("ไม่เอาสักอัน…", "None of them…"), systemImage: "xmark") } }
    if !row.waits { let up = row.mine?.top != nil; Button { does.top(row, !up) } label: { Label(up ? L("เลิกยกไว้บนสุด", "Let it go down again") : L("ยกไว้บนสุด", "Keep it at the top"), systemImage: up ? "pin.slash" : "pin") } }
    ForEach(row.things.filter { $0.link != nil }) { t in Button { does.visit(t.link!) } label: { Label(L("เปิดหน้าเว็บ", "Open the page"), systemImage: "safari") } }
    Button(role: .destructive) { does.down(row) } label: { Label(L("เอาลง", "Take it down"), systemImage: "arrow.down.circle") }
  }

  // ── the parts ──
  /// words that stand on the ground have it bare behind them, without dots
  private func bare(_ v: some View) -> some View { v.background { RoundedRectangle(cornerRadius: 3).fill(look.well).padding(.horizontal, -3) } }
  private var news: some View { Circle().fill(look.accent).frame(width: 8, height: 8).accessibilityLabel(L("ใหม่", "New")) }
  private func name(_ width: CGFloat) -> some View {
    // (a sign, where the words have no room)
    ViewThatFits(in: .horizontal) { named(width, sign: false).fixedSize(); named(0, sign: true).fixedSize(); named(0, sign: true, lines: 2) }.frame(width: width, alignment: .leading)
  }
  private func named(_ width: CGFloat, sign: Bool, lines: Int = 1) -> some View {
    bare(HStack(alignment: .firstTextBaseline, spacing: 7) {
      if let t = row.title ?? row.ask { Txt(t, look.name, look.text).lineLimit(lines).fixedSize(horizontal: false, vertical: true) }
      if row.isMine == true, !row.of.isEmpty { if sign { Image(systemName: "person.crop.circle.fill").font(.system(size: 13)).foregroundStyle(look.accentText).accessibilityLabel(L("จากคุณ", "from you")) } else { Txt(L("จากคุณ", "from you"), look.time.weight(.semibold), look.accentText).fixedSize() } }
      if width >= 110 { Txt(does.ago(row.at), look.time, look.second).lineLimit(1).fixedSize() }
      if row.isNew { news }
    })
  }
  private func shot(_ t: SlateThing, _ w: CGFloat, _ h: CGFloat, dim: Bool = false, letter: String? = nil) -> some View {
    GeometryReader { g in
      Button { does.near(row, t, g.frame(in: .global)) } label: {
        SlatePicture(t.sum ?? "", width: w, height: h, look: look, find: does.picture)
          .overlay(alignment: .topLeading) { if let n = t.was?.count, n > 0, h >= 90 { Text("\(n + 1)").font(.system(size: 12.5, weight: .bold)).foregroundStyle(.white).frame(width: 24, height: 24).background(.black.opacity(0.55), in: .circle).padding(7).accessibilityLabel(L("แบบที่ \(n + 1)", "Version \(n + 1)")) } }
          .overlay { if let s = row.said(t), let p = s.at?.first, p.count == 2, h >= 90 { SlateMark().position(x: w * p[0], y: h * p[1]) } }
          .opacity(dim ? 0.4 : 1).saturation(dim ? 0.45 : 1).background(dim ? look.well : .clear, in: .rect(cornerRadius: SlatePicture.radius(h), style: .continuous))
      }.buttonStyle(Pressed()).hand().apart { does.near(row, t, g.frame(in: .global)) }.accessibilityLabel([L("ดูใกล้ๆ", "Look at"), letter, t.title ?? row.title].compactMap { $0 }.joined(separator: " "))
    }.frame(width: w, height: h)
  }
  private struct Pressed: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.985 : 1) } }
  @ViewBuilder private func thing(_ t: SlateThing, _ w: CGFloat) -> some View {
    if t.isPicture { shot(t, w, high) } else {
      let box = RoundedRectangle(cornerRadius: 14, style: .continuous)
      Group {
        if let l = t.list {
          VStack(alignment: .leading, spacing: 7) { ForEach(Array(l.enumerated()), id: \.offset) { _, x in
            HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: x.done == true ? "checkmark.circle.fill" : "circle").font(.system(size: 13)).foregroundStyle(x.done == true ? look.done : look.second).accessibilityLabel(x.done == true ? L("เสร็จแล้ว", "Done") : L("ยังไม่เสร็จ", "Not done")); Txt(x.words, look.words, x.done == true ? look.second : look.text).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine)
          } }
        } else { Txt(t.words ?? "", look.words, look.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
      }.padding(.horizontal, 15).padding(.vertical, 14).frame(width: w, alignment: .leading).background(look.tile, in: box).overlay(box.strokeBorder(look.ink(0.1), lineWidth: 1))
    }
  }
  @ViewBuilder private func under(_ t: SlateThing, _ w: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      if let s = t.say { HStack(alignment: .top, spacing: 7) { FaceView(face, size: 18); bare(Txt(s, look.said, look.text).fixedSize(horizontal: false, vertical: true)) } }
      if let s = row.said(t) { bare(Txt(L("คุณ: \(s.words)", "You: \(s.words)"), look.said, look.accentText).lineLimit(3).fixedSize(horizontal: false, vertical: true)) }
      if let l = t.link { Button { does.visit(l) } label: { bare(HStack(spacing: 4) { Image(systemName: "link").font(.system(size: 10.5)); ViewThatFits(in: .horizontal) { Txt(Self.plain(l), look.time, look.second).lineLimit(1).fixedSize(); Txt(Self.host(l), look.time, look.second).lineLimit(1).truncationMode(.head) } }.foregroundStyle(look.second)).contentShape(Rectangle().inset(by: -(look.button - 18) / 2)) }.buttonStyle(.plain).hand().help(l).accessibilityLabel(L("เปิดหน้าเว็บ \(l)", "Open the page \(l)")) }
      else if let n = t.title, t.isPicture { bare(Txt(n, look.time, look.second).lineLimit(w < 110 ? 1 : 2).fixedSize(horizontal: false, vertical: true)) }
    }.frame(width: w, alignment: .leading)
  }
  /// where it leads: of a name that is too long its end tells that
  static func host(_ l: String) -> String { URLComponents(string: l)?.host ?? plain(l) }
  static func plain(_ l: String) -> String { let s = l.replacing(/^https:\/\//, with: ""); return s.hasSuffix("/") ? String(s.dropLast()) : s }
  private func things() -> ArraySlice<SlateThing> { row.things.dropFirst(piece.from).prefix(piece.sizes.count) }

  // ── as it lies there ──
  private var plain: some View {
    VStack(alignment: .leading, spacing: 8) {
      VStack(alignment: .leading, spacing: 0) {
        if piece.from == 0 { let w = max(width, min(room, 560)); name(w); if let s = row.say, high > 150 || w >= 240 { bare(Txt(s, high > 150 ? look.line : look.time, look.second).lineLimit(2).fixedSize(horizontal: false, vertical: true)).frame(width: w, alignment: .leading) } }
      }
      HStack(alignment: .top, spacing: plan.gap) { ForEach(Array(zip(things(), piece.sizes)), id: \.0.id) { t, w in VStack(alignment: .leading, spacing: 7) { thing(t, w); under(t, w) }.frame(width: w) } }.alignmentGuide(.pictures) { $0[.top] }
      if let no = row.mine?.none, row.ask != nil { bare(Txt(L("คุณไม่เอาสักอัน", "You took none of them") + (no.isEmpty ? "" : ": " + no), look.time.weight(.semibold), look.accentText).lineLimit(3).fixedSize(horizontal: false, vertical: true)) }
      unheard(width)
    }.frame(width: width, alignment: .topLeading).alignmentGuide(.pictures) { $0[explicit: .pictures] ?? $0[.top] }
  }
  /// alone in a narrow place, and upright: its words stand beside it, where there is room
  private var beside: Bool { plan.isSlim && row.things.count == 1 && row.things[0].isPicture && row.things[0].aspect < 0.95 && high > 200 && room - width >= 104 }
  private var upright: some View {
    let t = row.things[0], w = room - width - 14
    return HStack(alignment: .top, spacing: 14) {
      shot(t, width, high)
      VStack(alignment: .leading, spacing: 4) {
        if let n = row.title { bare(Txt(n, look.name, look.text).lineLimit(4).fixedSize(horizontal: false, vertical: true)) }
        if row.isMine == true, !row.of.isEmpty { bare(Txt(L("จากคุณ", "from you"), look.time.weight(.semibold), look.accentText)) }
        bare(HStack(spacing: 7) { Txt(does.ago(row.at), look.time, look.second).lineLimit(1); if row.isNew { news } })
        under(t, w).padding(.top, 10)
      }.frame(width: w, alignment: .leading)
    }.alignmentGuide(.pictures) { $0[.top] }
  }

  // ── it asks ──
  private var asking: some View {
    let small = high < 170, tight = (piece.sizes.min() ?? 0) < 186
    return VStack(alignment: .leading, spacing: small ? 8 : 11) {
      if why != nil { refusing(small) } else {
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 0) {
            Txt(row.ask ?? "", small ? look.askSmall : look.ask, look.needsText).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Txt([[row.title, row.say].compactMap { $0 }.joined(separator: Prefs.shared.lang == .th ? " " : ". "), does.ago(row.at)].filter { !$0.isEmpty }.joined(separator: " · "), small ? look.time : look.line, look.second).lineLimit(3).fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
          if !small { Button(L("ไม่เอาสักอัน…", "None of them…")) { refuses() }.buttonStyle(SlateButton(look)) }
        }.padding(.top, -2)
      }
      HStack(alignment: .top, spacing: plan.gap) {
        ForEach(Array(zip(row.things, piece.sizes).enumerated()), id: \.element.0.id) { i, x in
          let l = row.letter(of: x.0.id) ?? SlateRow.letter(i).uppercased()
          VStack(alignment: .leading, spacing: small ? 9 : 11) {
            shot(x.0, x.1, high, letter: l)
            if tight { VStack(alignment: .leading, spacing: 6) { if let n = x.0.title { Txt(n, look.time, look.text).lineLimit(1) }; Button(L("เอา \(l)", "Take \(l)")) { does.take(row, x.0) }.buttonStyle(SlateButton(look, height: small ? look.buttonSmall : look.button + 2, wide: true)) } } else {
              HStack(spacing: 8) {
                Text(l).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(look.text).frame(width: 24, height: 24).background(look.ink(0.1), in: .circle)
                Txt(x.0.title ?? "", look.name.weight(.medium), look.text).lineLimit(1)
                Spacer(minLength: 0)
                Button(L("เอาอันนี้", "This one")) { does.take(row, x.0) }.buttonStyle(SlateButton(look)).accessibilityLabel(L("เอา \(l)", "Take \(l)"))
              }
            }
          }.frame(width: x.1)
        }
      }.alignmentGuide(.pictures) { $0[.top] }
      if small, why == nil { Button(L("ไม่เอาสักอัน…", "None of them…")) { refuses() }.buttonStyle(SlateButton(look, height: look.buttonSmall, wide: true)) }
    }.padding(plan.pad).frame(width: width, alignment: .topLeading).background(look.page, in: .rect(cornerRadius: 22, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(look.needs, lineWidth: 1.5)).alignmentGuide(.pictures) { $0[explicit: .pictures] ?? $0[.top] }
  }
  /// what is wrong with all of them, in a few words, or without any
  private func refusing(_ small: Bool) -> some View {
    let narrow = width < 420
    return (narrow ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
      ComposerField(text: Binding { why ?? "" } set: { why = String($0.prefix(400)) }, focus: focus, placeholder: L("ไม่เอาสักอัน เพราะ…", "None of them, because…"), size: look.line.size, color: look.text, hint: look.second, maxHeight: ComposerField.line(look.line.size), keys: keys, onFiles: { _ in })
        .padding(.horizontal, 16).frame(height: small ? 38 : 44).background(look.ink(0.07), in: .capsule).overlay(PillRim(look.ink(0.14), lineWidth: 1))
      HStack(spacing: 8) {
        Button(L("บอก", "Tell it"), action: refuse).buttonStyle(SlateButton(look, main: true))
        Button { why = nil } label: { Image(systemName: "xmark") }.buttonStyle(SlateButton(look)).keyboardShortcut(.cancelAction).accessibilityLabel(L("ยังไม่ตอบ", "Not yet"))
      }
    }
  }
  /// what the oracle has not heard yet; and where nobody knows, the person says how it goes on
  @ViewBuilder private func unheard(_ width: CGFloat) -> some View {
    if let w = does.waits(row) {
      bare(Txt(w, look.time, look.second).fixedSize(horizontal: false, vertical: true))
      if row.mine?.owed?.contains(where: { $0.stuck == true }) == true {
        (width < 220 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))) { Button(L("บอกอีกที", "Tell it again")) { does.again(row, true) }.buttonStyle(SlateButton(look)); Button(L("ได้ยินแล้ว", "It heard")) { does.again(row, false) }.buttonStyle(SlateButton(look)) }.padding(.vertical, 5)
      }
    }
  }
  private func refuses() { why = ""; focus.take() }
  private var keys: ComposerKeys { var k = ComposerKeys { if why?.contains(where: { !$0.isWhitespace }) == true { refuse() } }; k.escape = { why = nil; return true }; return k }
  private func refuse() { let w = (why ?? "").trimmingCharacters(in: .whitespacesAndNewlines); why = nil; does.none(row, w) }

  // ── one was taken: it stays, and the others step back ──
  private func taken(_ k: Int) -> some View {
    let t = row.things[k], ring = SlatePicture.radius(high)
    return VStack(alignment: .leading, spacing: 8) {
      name(width)
      HStack(alignment: .bottom, spacing: plan.gap) {
        shot(t, piece.sizes[k], high)
          .overlay(RoundedRectangle(cornerRadius: ring + 5, style: .continuous).strokeBorder(look.accent, lineWidth: 2.5).padding(-5)).background(RoundedRectangle(cornerRadius: ring + 5, style: .continuous).fill(look.well).padding(-5))
          .overlay(alignment: .topTrailing) { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white).frame(width: 26, height: 26).background(look.accent, in: .circle).overlay(Circle().strokeBorder(.white, lineWidth: 2).padding(-2)).padding(8).allowsHitTesting(false).accessibilityHidden(true) }
          .padding(.trailing, 8)
        ForEach(Array(row.things.enumerated()).filter { $0.offset != k }, id: \.element.id) { i, o in shot(o, piece.sizes[i], high / 2, dim: true, letter: row.letter(of: o.id)) }
      }.alignmentGuide(.pictures) { $0[.top] }
      VStack(alignment: .leading, spacing: 1) {
        bare(Txt(L("คุณเลือก \(row.letter(of: t.id) ?? "")", "You took \(row.letter(of: t.id) ?? "")"), look.time.weight(.semibold), look.accentText))
        unheard(width)
        under(t, piece.sizes[k])
      }.padding(.top, 1)
    }.frame(width: width, alignment: .topLeading).alignmentGuide(.pictures) { $0[explicit: .pictures] ?? $0[.top] }
  }
}

private extension View {
  /// two fingers that go apart over it
  @ViewBuilder func apart(_ then: @escaping () -> Void) -> some View {
    #if os(iOS)
    simultaneousGesture(MagnifyGesture(minimumScaleDelta: 0.12).onEnded { if $0.magnification > 1.12 { then() } })
    #else
    self
    #endif
  }
}

/// where the person pointed
struct SlateMark: View {
  var size: CGFloat = 24
  var body: some View { Text("1").font(.system(size: size * 0.54, weight: .bold)).foregroundStyle(.white).frame(width: size, height: size).background(Color(light: "#126FD4", dark: "#1084FE"), in: .circle).overlay(Circle().strokeBorder(.white, lineWidth: 2).padding(-2)).accessibilityHidden(true) }
}

/// says once that something was on the screen for a second; and where nothing is new it asks nothing
private struct Seen: ViewModifier {
  let isNew: Bool, isLooked: Bool, mark: Double, then: () -> Void
  @Environment(\.slateSight) private var sight
  @State private var isHere = false
  func body(content: Content) -> some View {
    if isNew { Group { if let sight { content.modifier(InSight(sight: sight, part: 0.4, near: 0) { isHere = $0 }) } else { content.onScrollVisibilityChange(threshold: 0.4) { isHere = $0 } } }.task(id: "\(isHere) \(isLooked) \(mark)") { if isHere, isLooked, (try? await Task.sleep(for: .seconds(1))) != nil { then() } } } else { content }
  }
}
