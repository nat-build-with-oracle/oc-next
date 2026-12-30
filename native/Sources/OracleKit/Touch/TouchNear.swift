#if os(iOS)
import OracleCore
import SwiftUI
import UIKit

/// A picture of a canvas near, under fingers: one large, and the next ones look in at the edges. A swipe goes on; two fingers together, a pull down, or a press beside it lead back,
/// and two fingers apart hold it closer for as long as they are down. Held at one place it says which place is meant. On a phone what one does stands where the thumb is. (With a
/// mouse it is SlateNear.swift)
public struct SlateNear: View {
  let rows: [SlateRow], target: SlateTarget, name: String, who: String, face: Face, look: SlateLook, veil: Color, does: SlateDoes, move: (SlateTarget) -> Void, say: ((SlateRow, SlateSay) -> Void)?, close: () -> Void
  /// as it was pressed on the canvas: from there it comes
  @State private var opened: SlateTarget
  @State private var out = false
  /// the thing in the middle
  @State private var at: String?
  @State private var spot: [Double]?
  @State private var words = ""
  /// on a phone the field is there when one wants to say something
  @State private var writes = false
  /// one of the pictures that lay there before
  @State private var version: Int?
  @State private var focus = ComposerFocus()
  /// two fingers on it: how far apart they went, and round which place
  @State private var pull: CGFloat = 1
  @State private var pinned = UnitPoint.center
  /// the finger draws them to a side, or this one down
  @State private var shift: CGFloat = 0
  @State private var drawn: CGFloat = 0
  /// name: of the canvas; who: the oracle. say: nil where nobody would hear it, on the person's own canvas
  public init(_ rows: [SlateRow], target: SlateTarget, name: String, who: String, face: Face, look: SlateLook, veil: Color, does: SlateDoes, move: @escaping (SlateTarget) -> Void, say: ((SlateRow, SlateSay) -> Void)?, close: @escaping () -> Void) {
    (self.rows, self.target, self.name, self.who, self.face, self.look, self.veil, self.does, self.move, self.say, self.close) = (rows, target, name, who, face, look, veil, does, move, say, close)
    (_opened, _at) = (State(initialValue: target), State(initialValue: target.thing))
  }
  private struct One: Identifiable { let row: SlateRow, thing: SlateThing; var id: String { thing.id } }
  private var all: [One] { rows.flatMap { r in r.things.filter(\.isPicture).map { One(row: r, thing: $0) } } }
  /// a phone upright, a phone that lies, or a tablet
  private enum Place { case slim, low, wide }

  public var body: some View {
    GeometryReader { g in
      let all = all, one = all.first { $0.id == at } ?? all.first { $0.id == target.thing }, place: Place = g.size.width < 480 ? .slim : g.size.height < 480 && !focus.isOn && !writes ? .low : g.size.width < 700 ? .slim : .wide
      ZStack {
        ZStack { Rectangle().fill(.ultraThinMaterial); Rectangle().fill(veil) }.ignoresSafeArea().opacity(out ? 1 - min(0.6, drawn / 500) : 0).accessibilityHidden(true)
        if let one {
          if place == .low {
            HStack(spacing: 0) { pager(all, place).padding(.vertical, 12); beside(one).frame(width: 236).padding(.trailing, 12).padding(.vertical, 12).opacity(chrome) }
          } else {
            VStack(spacing: 0) {
              // (while one writes on a phone the keyboard needs the room)
              if g.size.height > 300 { head(one, place).opacity(chrome) }
              pager(all, place).padding(.vertical, place == .wide ? 18 : 8)
              foot(one, place, g.size.width, tight: g.size.height < 300).opacity(chrome)
            }
          }
        }
      }
      .onChange(of: one == nil) { if one == nil { close() } }
      .onChange(of: at) {
        guard let at, at != target.thing, let o = all.first(where: { $0.id == at }) else { return }
        version = nil
        (words, spot) = SlateDrafts.of(o.row, at)
        writes = !isEmpty
        move(SlateTarget(row: o.row.id, thing: at, from: .zero))
      }
      .onChange(of: target.thing) { if at != target.thing { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { at = target.thing } } }
      .background { keys(all) }
    }
    .onAppear { withAnimation(Motion.isLess ? nil : .spring(duration: 0.32, bounce: 0.08)) { out = true }; if say != nil, let r = rows.first(where: { $0.id == target.row }) { (words, spot) = SlateDrafts.of(r, target.thing); writes = !isEmpty } }
    .onChange(of: focus.isOn) { if !focus.isOn, isEmpty { (writes, spot) = (false, nil) } }
    .sensoryFeedback(.selection, trigger: at).sensoryFeedback(.impact(weight: .light), trigger: spot)
    .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityAction(.escape) { leave() }
  }
  private var chrome: Double { out ? 1 - min(1, drawn / 160) : 0 }
  private var isEmpty: Bool { words.allSatisfy(\.isWhitespace) }
  private func leave() {
    guard out else { return }
    focus.drop()
    if let at, let o = all.first(where: { $0.id == at }) { SlateDrafts.keep(o.row, at, words, spot) }
    if Motion.isLess { return close() }
    withAnimation(.easeOut(duration: 0.24)) { out = false } completion: { close() }
  }
  private func quiet() { focus.drop(); if isEmpty { (writes, spot) = (false, nil) } }
  private func go(_ step: Int, _ all: [One]) { if let i = all.firstIndex(where: { $0.id == at }), all.indices.contains(i + step) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { at = all[i + step].id } } }
  /// an iPad may have a keyboard
  private func keys(_ all: [One]) -> some View {
    ZStack {
      Button("") { leave() }.keyboardShortcut(.cancelAction)
      if !focus.isOn { Button("") { go(-1, all) }.keyboardShortcut(.leftArrow, modifiers: []); Button("") { go(1, all) }.keyboardShortcut(.rightArrow, modifiers: []) }
    }.opacity(0).accessibilityHidden(true)
  }

  // ── the pictures ──
  /// All in a row, each as wide as its picture, and the one that is looked at in the middle, whatever becomes of the room (a keyboard, a turn). They follow the finger, and what is
  /// far away is not there. (A ScrollView only guesses where the middle one is, once they are of several widths)
  private func pager(_ all: [One], _ place: Place) -> some View {
    GeometryReader { g in
      let edge: CGFloat = place == .wide ? 100 : 40, gap: CGFloat = place == .wide ? 30 : 20, most = CGSize(width: max(80, g.size.width - 2 * edge), height: max(40, g.size.height)), pane = g.frame(in: .global)
      let now = all.firstIndex { $0.id == at } ?? 0, middles = Self.middles(all.map { Self.fit($0.thing.versions.last, most).width }, gap)
      ZStack {
        // (beside them; its button is the cross)
        Button { if focus.isOn { quiet() } else { leave() } } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityHidden(true)
        ForEach(Array(all.enumerated()).filter { abs($0.offset - now) <= 2 }, id: \.element.id) { i, o in
          let x = middles[i] - middles[now] + shift, away = min(1, abs(x) / (g.size.width * 0.6))
          cell(o, most, CGPoint(x: pane.midX, y: pane.midY), place).scaleEffect(1 - 0.08 * away).opacity(1 - 0.35 * away).offset(x: x).zIndex(i == now ? 1 : 0).transition(.identity)
        }
      }.frame(width: g.size.width, height: g.size.height).contentShape(Rectangle())
        .gesture(Slide(side: { d in guard mayGo else { return }; let isEnd = d > 0 ? now == 0 : now == all.count - 1; shift = isEnd ? d * 0.3 : d }, down: { drawn = max(0, $0) }, ends: { d, push in
          if drawn > 0 { if drawn > 110 || drawn > 30 && push > 700 { leave() } else { withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.1)) { drawn = 0 } }; return }
          guard mayGo else { return }
          // (a push is enough, or a fifth of the way; and one is one, however hard it was)
          let far = d + push * 0.15, step = abs(far) > g.size.width * 0.2 ? (far > 0 ? -1 : 1) : 0
          withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.06)) { shift = 0; if all.indices.contains(now + step) { at = all[now + step].id } }
        }))
        .modifier(Fades(on: place == .low))
    }
  }
  private var mayGo: Bool { pull == 1 && !focus.isOn }
  /// where the middle of each of them is, from that of the first one
  private static func middles(_ wide: [CGFloat], _ gap: CGFloat) -> [CGFloat] {
    var out: [CGFloat] = [], x: CGFloat = 0
    for (i, w) in wide.enumerated() { if i > 0 { x += (wide[i - 1] + w) / 2 + gap }; out.append(x) }
    return out
  }
  private static func fit(_ v: SlateVersion?, _ room: CGSize) -> CGSize { let a = v.map { $0.w / max(1, $0.h) } ?? 1, k = min(room.width / a, room.height); return CGSize(width: k * a, height: k) }
  /// middle of the pager in the window: the one that was pressed comes from its place on the canvas, and goes back there
  private func cell(_ o: One, _ room: CGSize, _ c: CGPoint, _ place: Place) -> some View {
    let isIt = o.id == at, all = o.thing.versions, v = all[min(isIt ? version ?? .max : .max, all.count - 1)], size = Self.fit(v, room), w = size.width, k = size.height
    let from = opened.from, comes = !out && o.id == opened.thing && from.width > 2 && isIt
    return SlatePicture(v.sum, width: w, height: k, radius: 14, look: look, sharp: isIt ? pull > 1.2 ? true : nil : false, find: does.picture)
      .overlay { if isIt, let spot { ring(spot, w, k) } }
      .contentShape(Rectangle())
      // (one that looks in at the edge comes when it is pressed)
      .gesture(SpatialTapGesture().onEnded { t in if !isIt { if mayGo { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { at = o.id } } } else if place == .wide || writes { point(t.location, o, size) } })
      .gesture(Hold { point($0, o, size) })
      .gesture(Pinch(place: { pinned = UnitPoint(x: $0.x / w, y: $0.y / k) }, moves: { pull = min(5, max(0.5, $0)) }, ends: { if $0 < 0.82 { pull = 1; leave() } else { withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.1)) { pull = 1 } } }))
      .shadow(color: .black.opacity(isIt && out && place != .low ? 0.28 : 0), radius: 22, y: 10)
      .scaleEffect(isIt ? pull : 1, anchor: pinned).offset(y: isIt ? drawn : 0)
      .scaleEffect(comes ? from.width / max(1, w) : 1).offset(comes ? CGSize(width: from.midX - c.x, height: from.midY - c.y) : .zero).opacity(out || comes ? 1 : 0)
      .accessibilityElement().accessibilityLabel(title(o, letter: true)).accessibilityAddTraits(.isImage)
  }
  private func title(_ o: One, letter: Bool) -> String { [letter && o.row.ask != nil ? o.row.letter(of: o.id) : nil, o.thing.title ?? o.row.title].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? L("รูป", "Picture") }
  private func ring(_ p: [Double], _ w: CGFloat, _ h: CGFloat) -> some View {
    let d = max(44, SlatePictures.ring * min(w, h))
    return ZStack { Circle().strokeBorder(.white, lineWidth: 7); Circle().strokeBorder(look.accent, lineWidth: 3).padding(2) }.frame(width: d, height: d).overlay(alignment: .topLeading) { SlateMark().offset(x: d * 0.146 - 12, y: d * 0.146 - 12) }
      .position(x: w * p[0], y: h * p[1]).allowsHitTesting(false).accessibilityHidden(true)
  }
  private func point(_ p: CGPoint, _ o: One, _ size: CGSize) {
    guard say != nil, o.id == at else { return }
    spot = [p.x / size.width, p.y / size.height].map { (Double(min(1, max(0, $0))) * 1000).rounded() / 1000 }
    writes = true
    focus.call()
  }

  // ── its name, and what can be done ──
  private func head(_ o: One, _ place: Place) -> some View {
    let asks = o.row.waits, ago = does.ago(o.row.at)
    return Group {
      if place == .wide {
        HStack(spacing: 12) {
          FaceView(face, size: 44)
          VStack(alignment: .leading, spacing: 0) { Txt(title(o, letter: true), look.name, look.text).lineLimit(1); Txt("\(name) · \(ago)", look.time, look.second).lineLimit(1) }
          Spacer(minLength: 8)
          versions(o)
          if let l = o.thing.link { Button(L("เปิดหน้าเว็บ", "Open the page")) { does.visit(l) }.buttonStyle(SlateButton(look, height: 44)) }
          cross
        }.padding(.horizontal, 24).padding(.top, 14)
      } else {
        HStack(spacing: 8) {
          cross
          VStack(spacing: 0) {
            Txt(asks ? o.row.ask ?? "" : o.row.title ?? name, look.name, asks ? look.needsText : look.text).lineLimit(1)
            Txt(asks ? o.row.title ?? name : "\(name) · \(ago)", look.time, look.second).lineLimit(1)
          }.frame(maxWidth: .infinity)
          FaceView(face, size: 36).frame(width: 44, height: 44)
        }.padding(.horizontal, 10).padding(.top, 6)
      }
    }
  }
  private var cross: some View { Button { leave() } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(look.text).frame(width: 44, height: 44).background(look.ink(0.08), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).accessibilityLabel(L("ปิด", "Close")) }
  @ViewBuilder private func versions(_ o: One) -> some View {
    let n = o.thing.versions.count
    if n > 1 {
      HStack(spacing: 0) { ForEach(0..<n, id: \.self) { i in
        let on = i == (version ?? n - 1)
        Button { if !on { (version, spot) = (i, nil) } } label: { Text("\(i + 1)").font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? look.onText : look.text).frame(width: 38, height: 30).background(on ? look.text : .clear, in: .capsule).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(L("แบบที่ \(i + 1) จาก \(n)", "Version \(i + 1) of \(n)")).accessibilityAddTraits(on ? .isSelected : [])
      } }.background { Capsule().fill(look.ink(0.1)).frame(height: 36) }
    }
  }
  private func name(_ o: One) -> some View {
    HStack(spacing: 9) {
      if o.row.ask != nil, let l = o.row.letter(of: o.id) { Text(l).font(.system(size: 13, weight: .semibold)).foregroundStyle(look.text).frame(width: 26, height: 26).background(look.ink(0.1), in: .circle) }
      if let t = o.thing.title { Txt(t, look.name, look.text).lineLimit(1) }
      versions(o)
    }
  }
  /// its row, small: which one stands in the middle
  @ViewBuilder private func small(_ o: One, _ width: CGFloat) -> some View {
    let its = o.row.things.filter(\.isPicture), gap: CGFloat = 14, h = min(52, (width - gap * CGFloat(its.count - 1)) / max(0.1, its.reduce(0) { $0 + $1.aspect }))
    if its.count > 1 {
      HStack(spacing: gap) { ForEach(its) { t in
        let on = t.id == o.id
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { at = t.id } } label: {
          SlatePicture(t.sum ?? "", width: h * t.aspect, height: h, radius: 5, look: look, find: does.picture).opacity(on ? 1 : 0.7).overlay { if on { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(look.text, lineWidth: 2.5).padding(-5) } }.contentShape(Rectangle().inset(by: -7))
        }.buttonStyle(.plain).accessibilityLabel([L("ดู", "Look at"), o.row.letter(of: t.id), t.title].compactMap { $0 }.joined(separator: " ")).accessibilityAddTraits(on ? .isSelected : [])
      } }
    }
  }
  /// the button that takes it, and the way to say something; where there is nothing to take, that one is wide
  @ViewBuilder private func deeds(_ o: One) -> some View {
    let letter = o.row.letter(of: o.id) ?? "", took = o.row.mine?.took, canTake = self.canTake(o), saying = L("พูดถึงรูปนี้", "Say something about it")
    if say != nil {
      Button { writes = true; focus.call() } label: { if canTake || o.thing.link != nil { Image(systemName: "text.bubble").font(.system(size: 17, weight: .medium)).frame(width: 52 - 40) } else { Text(saying) } }.buttonStyle(SlateButton(look, height: 48, wide: !canTake && o.thing.link == nil)).accessibilityLabel(saying)
    }
    if let l = o.thing.link { Button(L("เปิดหน้าเว็บ", "Open the page")) { does.visit(l) }.buttonStyle(SlateButton(look, height: 48, wide: true)) }
    if canTake { take(o, letter, took, wide: true) }
  }
  private func take(_ o: One, _ letter: String, _ took: String?, wide: Bool) -> some View { Button(took == nil ? L("เอา \(letter)", "Take \(letter)") : L("เปลี่ยนเป็น \(letter)", "Take \(letter) instead")) { tell(o); does.take(o.row, o.thing); leave() }.buttonStyle(SlateButton(look, height: 48, wide: wide, main: true)) }
  private func foot(_ o: One, _ place: Place, _ width: CGFloat, tight: Bool) -> some View {
    let took = o.row.mine?.took, canTake = self.canTake(o), isWide = place == .wide
    return VStack(spacing: 10) {
      if !tight, !writes || isWide { about(o).frame(maxWidth: 640) }
      if !isWide, !writes { name(o).frame(height: 30); small(o, width - 48).frame(height: 62) }
      if isWide || writes {
        HStack(spacing: 10) { if say != nil { field(o) }; if isWide, canTake { take(o, o.row.letter(of: o.id) ?? "", took, wide: false) } }.frame(maxWidth: 640)
        if say != nil, !tight { Txt(o.row.said(o.thing).map { L("คุณ: \($0.words)", "You: \($0.words)") } ?? (spot == nil ? L("\(who) ได้ยินในแชท", "\(who) hears it in its chat") : L("\(who) ได้ยินในแชท และเห็นรูปที่คุณวง", "\(who) hears it in its chat, and sees the picture with your ring")), look.time, look.second).lineLimit(1).minimumScaleFactor(0.8) }
      } else { HStack(spacing: 10) { deeds(o) }.frame(minHeight: 48) }
    }.padding(.horizontal, isWide ? 24 : 12).padding(.bottom, 12)
  }
  /// a phone that lies: all of it at the right
  private func beside(_ o: One) -> some View {
    VStack(spacing: 10) {
      HStack(alignment: .top, spacing: 10) {
        VStack(alignment: .leading, spacing: 0) { Txt(o.row.waits ? o.row.ask ?? "" : o.row.title ?? name, look.name, o.row.waits ? look.needsText : look.text).lineLimit(2); Txt(o.row.waits ? o.row.title ?? name : does.ago(o.row.at), look.time, look.second).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
        cross
      }
      Spacer(minLength: 0)
      about(o)
      name(o); small(o, 220)
      HStack(spacing: 10) { deeds(o) }.padding(.top, 4)
    }
  }
  private func field(_ o: One) -> some View {
    let size = look.line.size + 1, line = ComposerField.line(size), high: CGFloat = 50
    return HStack(spacing: 10) {
      if spot != nil { SlateMark() }
      ComposerField(text: $words, focus: focus, placeholder: spot == nil ? L("จิ้มตรงที่หมายถึง แล้วพิมพ์บอก", "Press the place you mean, then say it") : L("อยากบอกอะไรตรงนี้", "What about this spot?"), size: size, color: look.text, hint: look.second, maxHeight: line * 3, keys: typed(o), onFiles: { _ in }).frame(maxWidth: .infinity)
      Button { send(o) } label: { Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(isEmpty ? look.second : look.onText).frame(width: 38, height: 38).background(isEmpty ? look.ink(0.1) : look.text, in: .circle).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(isEmpty).accessibilityLabel(L("ส่ง", "Send"))
    }.padding(.leading, spot == nil ? 20 : 12).padding(.trailing, 3).frame(minHeight: high).background(look.tile, in: .rect(cornerRadius: high / 2, style: .continuous)).overlay(RoundedRectangle(cornerRadius: high / 2, style: .continuous).strokeBorder(look.ink(0.16), lineWidth: 1))
  }
  private func typed(_ o: One) -> ComposerKeys { var k = ComposerKeys { send(o) }; k.escape = { quiet(); return true }; return k }
  private func send(_ o: One) {
    guard !isEmpty else { return }
    tell(o)
    leave()
  }
  private func isNewest(_ o: One) -> Bool { version == nil || version == o.thing.versions.count - 1 }
  private func canTake(_ o: One) -> Bool { o.row.ask != nil && o.row.mine?.took != o.id && isNewest(o) }
  private func tell(_ o: One) {
    guard !isEmpty, let say else { return }
    let all = o.thing.versions
    say(o.row, SlateSay(thing: o.thing, words: words.trimmingCharacters(in: .whitespacesAndNewlines), at: spot, about: all[min(version ?? .max, all.count - 1)].sum))
    (words, spot, writes) = ("", nil, false)
  }
  /// what the oracle says about it, and the address in full: at its beginning alone it tells nothing about where it leads
  @ViewBuilder private func about(_ o: One) -> some View {
    if let s = o.thing.say ?? o.row.say { Txt(s, look.time, look.text).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
    if let l = o.thing.link { Txt(l, look.time, look.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
  }
}

/// at the right there is something else: they end there softly
private struct Fades: ViewModifier {
  let on: Bool
  func body(content: Content) -> some View { if on { content.mask { HStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 28) } } } else { content } }
}

// Fingers on a picture, as UIKit hears them: so they do not take each other's place

/// held for a moment at one place
private struct Hold: UIGestureRecognizerRepresentable {
  let then: (CGPoint) -> Void
  func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let r = UILongPressGestureRecognizer(); r.minimumPressDuration = 0.3; return r }
  func handleUIGestureRecognizerAction(_ r: UILongPressGestureRecognizer, context: Context) { if r.state == .began { then(context.converter.localLocation) } }
}
private struct Pinch: UIGestureRecognizerRepresentable {
  let place: (CGPoint) -> Void, moves: (CGFloat) -> Void, ends: (CGFloat) -> Void
  func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer { UIPinchGestureRecognizer() }
  func handleUIGestureRecognizerAction(_ r: UIPinchGestureRecognizer, context: Context) {
    switch r.state {
    case .began: place(context.converter.localLocation); moves(r.scale)
    case .changed: moves(r.scale)
    case .ended: ends(r.scale)
    default: ends(1)
    }
  }
}
/// one finger, to a side or down, as it began
private struct Slide: UIGestureRecognizerRepresentable {
  let side: (CGFloat) -> Void, down: (CGFloat) -> Void, ends: (CGFloat, CGFloat) -> Void
  final class Way: NSObject, UIGestureRecognizerDelegate {
    var isDown = false
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { let v = (g as! UIPanGestureRecognizer).velocity(in: g.view); isDown = abs(v.y) > abs(v.x) * 1.3; return !isDown || v.y > 0 }
  }
  func makeCoordinator(converter: CoordinateSpaceConverter) -> Way { Way() }
  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let r = UIPanGestureRecognizer(); r.maximumNumberOfTouches = 1; r.allowedScrollTypesMask = .all; r.delegate = context.coordinator; return r }
  func handleUIGestureRecognizerAction(_ r: UIPanGestureRecognizer, context: Context) {
    let isDown = context.coordinator.isDown, d = r.translation(in: nil), v = r.velocity(in: nil)
    switch r.state {
    case .began, .changed: if isDown { down(d.y) } else { side(d.x) }
    case .ended: if isDown { ends(0, v.y) } else { ends(d.x, v.x) }
    default: ends(0, 0)
    }
  }
}
#endif
