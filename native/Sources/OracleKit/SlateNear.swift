import OracleCore
import SwiftUI

/// what is looked at closely: its row and itself; from: where it lies on the canvas, in the window
public struct SlateTarget: Equatable, Sendable { public var row: String, thing: String, from: CGRect; public init(row: String, thing: String, from: CGRect) { (self.row, self.thing, self.from) = (row, thing, from) } }

/// a word about one thing: where they pointed, and the picture they looked at, which may be one of those before
public struct SlateSay {
  public var thing: SlateThing, words: String, at: [Double]?, about: String?
  public init(thing: SlateThing, words: String, at: [Double]? = nil, about: String? = nil) { (self.thing, self.words, self.at, self.about) = (thing, words, at, about) }
}
/// What one had begun to say about a picture is there again when one comes back to it
@MainActor enum SlateDrafts {
  private static var all: [String: (words: String, at: [Double]?)] = [:]
  static func of(_ r: SlateRow, _ thing: String) -> (words: String, at: [Double]?) { all[r.key + thing] ?? ("", nil) }
  static func keep(_ r: SlateRow, _ thing: String, _ words: String, _ at: [Double]?) { all[r.key + thing] = words.allSatisfy(\.isWhitespace) ? nil : (words, at) }
}

#if os(macOS)
// (under a finger it is Touch/TouchNear.swift)

/// One picture of a canvas, as large as the window lets it be, over the page. The ones before and after it stand small at its sides (← →); a press beside it or Esc leads back. A
/// press on the picture says which place is meant, and what one writes then goes into the oracle's chat, with the picture and the ring
public struct SlateNear: View {
  let rows: [SlateRow], target: SlateTarget, name: String, who: String, face: Face, look: SlateLook, veil: Color, does: SlateDoes, move: (SlateTarget) -> Void, say: ((SlateRow, SlateSay) -> Void)?, close: () -> Void
  @State private var out = false
  @State private var spot: [Double]?
  @State private var words = ""
  /// one of the pictures that lay there before
  @State private var version: Int?
  @State private var focus = ComposerFocus()
  /// name: of the canvas; who: the oracle. say: nil where nobody would hear it, on the person's own canvas
  public init(_ rows: [SlateRow], target: SlateTarget, name: String, who: String, face: Face, look: SlateLook, veil: Color, does: SlateDoes, move: @escaping (SlateTarget) -> Void, say: ((SlateRow, SlateSay) -> Void)?, close: @escaping () -> Void) {
    (self.rows, self.target, self.name, self.who, self.face, self.look, self.veil, self.does, self.move, self.say, self.close) = (rows, target, name, who, face, look, veil, does, move, say, close)
  }
  private typealias One = (row: SlateRow, thing: SlateThing)
  private var all: [One] { rows.flatMap { r in r.things.filter(\.isPicture).map { (r, $0) } } }

  public var body: some View {
    GeometryReader { g in
      let all = all, at = all.firstIndex { $0.row.id == target.row && $0.thing.id == target.thing }
      ZStack(alignment: .topLeading) {
        ZStack { Rectangle().fill(.ultraThinMaterial); Rectangle().fill(veil) }.ignoresSafeArea().opacity(out ? 1 : 0).accessibilityHidden(true)
        Button { leave() } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityHidden(true)
        if let at {
          let one = all[at], shown = Self.shown(one, version), (box, page) = Self.box(shown, g.size, low: Self.low(one, g.size.width))
          head(one, g.size.width).opacity(out ? 1 : 0)
          picture(one, shown, box, page, g.frame(in: .global).origin)
          if page == box.height { Pane { point(at: $0, one, box.size) }.frame(width: box.width, height: box.height).position(x: box.midX, y: box.midY).accessibilityHidden(true) }
          sides(all, at, box, g.size).opacity(out ? 1 : 0)
          foot(one, g.size.width).frame(width: g.size.width).padding(.top, box.maxY + 24).opacity(out ? 1 : 0)
        }
      }
      .onChange(of: at == nil) { if at == nil { close() } }
      .onChange(of: target) { was, now in keep(was); (words, spot) = kept(now); version = nil }
    }
    .onAppear { withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.08)) { out = true }; if say != nil { (words, spot) = kept(target); focus.take() } }
    .background { Button("") { leave() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
  }
  private func kept(_ t: SlateTarget) -> (String, [Double]?) { rows.first { $0.id == t.row }.map { SlateDrafts.of($0, t.thing) } ?? ("", nil) }
  private func keep(_ t: SlateTarget) { if let r = rows.first(where: { $0.id == t.row }) { SlateDrafts.keep(r, t.thing, words, spot) } }
  private func leave() {
    guard out else { return }
    keep(target)
    if Motion.isLess { return close() }
    withAnimation(.easeOut(duration: 0.24)) { out = false } completion: { close() }
  }

  private static func shown(_ o: One, _ version: Int?) -> SlateVersion { let all = o.thing.versions; return all[min(version ?? .max, all.count - 1)] }
  /// Under the line with its name, and with room for the words below; and how high the picture itself is. The picture of a long page is as wide as one can read, and is scrolled
  private static func box(_ v: SlateVersion, _ all: CGSize, low: CGFloat) -> (CGRect, page: CGFloat) {
    let top: CGFloat = 78, h = max(120, all.height - top - low), a = v.w / max(1, v.h)
    // (its neighbours have their place beside one that is upright; one that lies takes all of the width)
    let w = max(120, all.width - (a < 1 && all.width >= 560 ? 240 : all.width >= 560 ? 128 : 32))
    // (and a small sign is not blown up)
    let most = max(2, 240 / max(v.w, v.h, 1)), long = a < 1 / 2.2, wide = long ? min(w, 640, v.w) : 0, k = min(w / a, h, v.h * most), size = wide > k * a ? CGSize(width: wide, height: h) : CGSize(width: k * a, height: k)
    return (CGRect(x: (all.width - size.width) / 2, y: top + (h - size.height) / 2, width: size.width, height: size.height), wide > k * a ? wide / a : size.height)
  }
  /// so much below it: the field, a line or two, and an address in full
  private static func low(_ o: One, _ width: CGFloat) -> CGFloat {
    let line = (min(600, width - 48) / 7).rounded(.down)
    return 156 + (o.thing.link.map { (CGFloat($0.count) / line).rounded(.up) * 20 } ?? 0)
  }
  /// (the window's own buttons are at the left)
  private static let lead: CGFloat = 100
  private func head(_ o: One, _ width: CGFloat) -> some View {
    let letter = o.row.ask == nil ? nil : o.row.letter(of: o.thing.id), title = o.thing.title ?? o.row.title, n = o.thing.versions.count
    return HStack(spacing: 12) {
      FaceView(face, size: 40)
      VStack(alignment: .leading, spacing: 0) {
        Txt([letter, title].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? name, look.name.weight(.semibold), look.text).lineLimit(1)
        Txt((letter ?? title == nil ? [does.ago(o.row.at)] : [name, does.ago(o.row.at)]).joined(separator: " · "), look.time, look.second).lineLimit(1)
      }
      Spacer(minLength: 8)
      if n > 1 {
        HStack(spacing: 2) { ForEach(0..<n, id: \.self) { i in
          let on = i == (version ?? n - 1)
          Button { if !on { version = i; spot = nil } } label: { Text("\(i + 1)").font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? look.onText : look.text).frame(width: 32, height: 28).background(on ? look.text : .clear, in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand().accessibilityLabel(L("แบบที่ \(i + 1) จาก \(n)", "Version \(i + 1) of \(n)")).accessibilityAddTraits(on ? .isSelected : [])
        } }.padding(3).background(look.ink(0.1), in: .capsule)
      }
      if let l = o.thing.link { Button(L("เปิดหน้าเว็บ", "Open the page")) { does.visit(l) }.buttonStyle(SlateButton(look, height: 36)).help(l) }
      Button { leave() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(look.text).frame(width: 40, height: 40).background(look.ink(0.1), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("ปิด (esc)", "Close (esc)")).accessibilityLabel(L("ปิด", "Close"))
    }.padding(.leading, Self.lead).padding(.trailing, 24).padding(.top, 18).frame(width: width)
  }
  /// it comes from its place on the canvas, and goes back there
  private func picture(_ o: One, _ v: SlateVersion, _ box: CGRect, _ page: CGFloat, _ window: CGPoint) -> some View {
    let from = CGRect(x: target.from.minX - window.x, y: target.from.minY - window.y, width: max(1, target.from.width), height: max(1, target.from.height)), here = out || target.from.width < 2 ? box : from, d = SlatePictures.ring * min(box.width, box.height)
    return Group {
      if page == box.height { SlatePicture(v.sum, width: box.width, height: page, radius: 14, look: look, find: { s, _ in does.picture(s, true) }).overlay { ring(d, CGSize(width: box.width, height: page)) } } else {
        ScrollView { SlatePicture(v.sum, width: box.width, height: page, radius: 0, look: look, whole: true, find: { s, _ in does.picture(s, true) }).overlay { Pane { point(at: $0, o, CGSize(width: box.width, height: page)) } }.overlay { ring(d, CGSize(width: box.width, height: page)) } }.clipShape(.rect(cornerRadius: 14, style: .continuous)).id(v.sum)
      }
    }.frame(width: box.width, height: box.height)
      .shadow(color: .black.opacity(out ? 0.4 : 0), radius: 34, y: 14)
      .scaleEffect(x: here.width / box.width, y: here.height / box.height).position(x: here.midX, y: here.midY)
      .accessibilityElement().accessibilityLabel([o.row.ask == nil ? nil : o.row.letter(of: o.thing.id), o.thing.title ?? o.row.title].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? L("รูป", "Picture")).accessibilityAddTraits(.isImage)
  }
  @ViewBuilder private func ring(_ d: CGFloat, _ size: CGSize) -> some View {
    if let spot, out { ZStack { Circle().strokeBorder(.white, lineWidth: 7); Circle().strokeBorder(look.accent, lineWidth: 3).padding(2) }.frame(width: d, height: d).overlay(alignment: .topLeading) { SlateMark().offset(x: d * 0.146 - 12, y: d * 0.146 - 12) }.position(x: size.width * spot[0], y: size.height * spot[1]).allowsHitTesting(false).accessibilityHidden(true) }
  }
  private func point(at p: CGPoint, _ o: One, _ size: CGSize) {
    guard say != nil else { return leave() }
    spot = [p.x / size.width, p.y / size.height].map { (Double(min(1, max(0, $0))) * 1000).rounded() / 1000 }
    focus.take()
  }
  /// the ones beside it: small pictures where there is room for them, else an arrow
  @ViewBuilder private func sides(_ all: [One], _ at: Int, _ box: CGRect, _ size: CGSize) -> some View {
    let room = box.minX - 24
    ForEach([-1, 1], id: \.self) { step in
      if all.indices.contains(at + step) {
        let o = all[at + step], letter = o.row.id == all[at].row.id && o.row.ask != nil ? o.row.letter(of: o.thing.id) : nil, w = min(108 * o.thing.aspect, max(1, room - 24)), h = w / o.thing.aspect, big = room >= 84, x = step < 0 ? box.minX / 2 : box.maxX + (size.width - box.maxX) / 2
        Button { move(SlateTarget(row: o.row.id, thing: o.thing.id, from: .zero)) } label: {
          VStack(spacing: 9) {
            if big { SlatePicture(o.thing.sum ?? "", width: w, height: h, radius: 9, look: look, find: does.picture).opacity(0.86) }
            HStack(spacing: 6) {
              if step < 0 { Image(systemName: "chevron.left").font(.system(size: big ? 10 : 15, weight: .bold)) }
              if big, let letter { Text(letter).font(look.press.font) }
              if step > 0 { Image(systemName: "chevron.right").font(.system(size: big ? 10 : 15, weight: .bold)) }
            }.foregroundStyle(big ? look.second : look.text).frame(width: big ? nil : 40, height: big ? nil : 40).background { if !big { Circle().fill(look.ink(0.1)) } }
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).hand().keyboardShortcut(step < 0 ? .leftArrow : .rightArrow, modifiers: []).disabled(focus.isOn && !words.isEmpty).position(x: x, y: box.midY)
          .accessibilityLabel(step < 0 ? L("รูปก่อนหน้า", "The one before") : L("รูปถัดไป", "The next one"))
          // (a new one for each picture: else the arrow keys go on doing what the last one did)
          .id(o.thing.id)
      }
    }
  }
  /// a word about it, and the button that takes it
  @ViewBuilder private func foot(_ o: One, _ width: CGFloat) -> some View {
    let letter = o.row.letter(of: o.thing.id) ?? "", took = o.row.mine?.took, canTake = o.row.ask != nil && took != o.thing.id && isNewest(o), size = look.line.size + 1, line = ComposerField.line(size), high: CGFloat = 48
    VStack(spacing: 10) {
      HStack(spacing: 10) {
        if say != nil {
          HStack(spacing: 10) {
            if spot != nil { SlateMark() }
            ComposerField(text: $words, focus: focus, placeholder: spot == nil ? L("จิ้มตรงที่หมายถึง แล้วพิมพ์บอก", "Press the place you mean, then say it") : L("อยากบอกอะไรตรงนี้", "What about this spot?"), size: size, color: look.text, hint: look.second, maxHeight: line * 3, keys: keys(o), onFiles: { _ in }).frame(maxWidth: .infinity)
            Button { send(o) } label: { Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)).foregroundStyle(isEmpty ? look.second : look.onText).frame(width: 36, height: 36).background(isEmpty ? look.ink(0.1) : look.text, in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().disabled(isEmpty).accessibilityLabel(L("ส่ง", "Send"))
          }.padding(.leading, spot == nil ? 20 : 12).padding(.trailing, 6).frame(minHeight: high).background(look.tile, in: .rect(cornerRadius: high / 2, style: .continuous)).overlay(RoundedRectangle(cornerRadius: high / 2, style: .continuous).strokeBorder(look.ink(0.16), lineWidth: 1))
        }
        if canTake { Button(took == nil ? L("เอา \(letter)", "Take \(letter)") : L("เปลี่ยนเป็น \(letter)", "Take \(letter) instead")) { tell(o); does.take(o.row, o.thing); leave() }.buttonStyle(SlateButton(look, height: high, main: true)) }
      }
      // (all of it: at its beginning alone an address tells nothing about where it leads)
      if let l = o.thing.link { Txt(l, look.time, look.text).multilineTextAlignment(.center).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
      if let s = o.thing.say ?? o.row.say, spot == nil { Txt(s, look.time, look.text).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
      if say != nil, spot != nil || o.row.said(o.thing) != nil || (o.thing.say ?? o.row.say) == nil { Txt(o.row.said(o.thing).map { L("คุณ: \($0.words)", "You: \($0.words)") } ?? (spot == nil ? L("\(who) ได้ยินในแชท", "\(who) hears it in its chat") : L("\(who) ได้ยินในแชท และเห็นรูปที่คุณวง", "\(who) hears it in its chat, and sees the picture with your ring")), look.time, look.second).lineLimit(1) }
    }.frame(maxWidth: 600).padding(.horizontal, 24)
  }
  private var isEmpty: Bool { words.allSatisfy(\.isWhitespace) }
  private func keys(_ o: One) -> ComposerKeys { var k = ComposerKeys { send(o) }; k.escape = { leave(); return true }; k.side = go; return k }
  private func go(_ step: Int) -> Bool {
    let all = all
    guard let i = all.firstIndex(where: { $0.row.id == target.row && $0.thing.id == target.thing }), all.indices.contains(i + step) else { return false }
    move(SlateTarget(row: all[i + step].row.id, thing: all[i + step].thing.id, from: .zero))
    return true
  }
  private func send(_ o: One) {
    guard !isEmpty else { return }
    tell(o)
    leave()
  }
  private func isNewest(_ o: One) -> Bool { version == nil || version == o.thing.versions.count - 1 }
  private func tell(_ o: One) {
    guard !isEmpty, let say else { return }
    say(o.row, SlateSay(thing: o.thing, words: words.trimmingCharacters(in: .whitespacesAndNewlines), at: spot, about: Self.shown(o, version).sum))
    (words, spot) = ("", nil)
  }
}

/// Says where it was pressed. A view of AppKit's own: a gesture of SwiftUI hears nothing while another app is in front, and beside another app is where this window often stands
private struct Pane: View {
  let then: (CGPoint) -> Void
  var body: some View { Under(then: then) }
  private struct Under: NSViewRepresentable {
    let then: (CGPoint) -> Void
    final class Glass: NSView {
      var then: (CGPoint) -> Void = { _ in }
      override var isFlipped: Bool { true }
      override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
      override func mouseDown(with e: NSEvent) {}
      override func mouseUp(with e: NSEvent) { let p = convert(e.locationInWindow, from: nil); if bounds.contains(p) { then(p) } }
      override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    }
    func makeNSView(context: Context) -> Glass { let v = Glass(); v.then = then; return v }
    func updateNSView(_ v: Glass, context: Context) { v.then = then }
  }
}
#endif
