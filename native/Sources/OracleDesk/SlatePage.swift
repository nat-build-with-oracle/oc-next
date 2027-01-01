import OracleCore
import OracleKit
import SwiftUI

// The page of canvases: whose it is, large, where the other pages have their number; the faces of all who have one; and what lies on it

extension T {
  @MainActor static var slate: SlateLook {
    var l = SlateLook()
    (l.text, l.second, l.onText, l.page, l.well, l.tile) = (text, text2, onText, page, well, tile)
    (l.needs, l.needsText, l.accent, l.accentText, l.done, l.ink) = (needs, needsText, accent, accentText, done, { ink($0) })
    (l.name, l.time, l.line, l.ask, l.askSmall) = (.row.weight(.semibold), .small, .body, .machine, .crew)
    (l.words, l.said, l.press) = (.chat.weight(.medium), .small.weight(.medium), .small.weight(.semibold))
    if Hand.hasTouch { (l.button, l.buttonSmall) = (44, 44) }
    return l
  }
}

/// the face, or the sign of the person
struct PainterFace: View {
  let p: Desk.Painter, size: CGFloat
  var body: some View { if p.id.isEmpty { Image(systemName: "person.fill").font(.system(size: size * 0.42)).foregroundStyle(T.text).frame(width: size, height: size).background(T.ink(0.08), in: .circle).accessibilityHidden(true) } else { FaceView(p.face, size: size) } }
}

/// where the other pages say how many
struct SlateFigures: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  @Environment(\.isSlim) private var slim
  var body: some View {
    let of = desk.easel, p = desk.painter(of), rows = desk.rows(of: of), (words, ink) = about(of, rows), size: CGFloat = slim ? 44 : narrow ? 64 : Hand.hasTouch ? 92 : 84, name = slim ? Role.crew : .beside, said = slim ? Role.small : .beside
    // (as high as the number of every other page: so the bar under it never goes up or down)
    ZStack(alignment: .bottomLeading) { if !slim { Text("0").figures(narrow ? Role.totalNarrow : .total).hidden() }
    HStack(spacing: narrow ? 12 : 18) {
      if of.isEmpty { PainterFace(p: p, size: size) } else { Button { if let s = p.soul, let at = desk.hears(SlateRow(id: "", of: of)) ?? s.bodies.first { desk.look(at) } } label: { PainterFace(p: p, size: size).contentShape(Circle()) }.buttonStyle(.plain).hand(p.soul != nil).disabled(p.soul == nil).help(L("ดูแชท", "Look at the chat")).accessibilityLabel(L("ดูแชทของ \(p.name)", "Look at \(p.name)'s chat")) }
      VStack(alignment: .leading, spacing: 0) {
        Txt(desk.canvasName(of), name, T.text).lineLimit(1).minimumScaleFactor(slim ? 0.85 : 0.7).accessibilityAddTraits(.isHeader)
        Txt(words, said.weight(ink == nil ? .regular : .semibold), ink ?? T.text2).lineLimit(1).minimumScaleFactor(slim ? 0.85 : 0.7)
      }.fixedSize(horizontal: false, vertical: true)
    }.frame(minHeight: slim ? 52 : nil) }
  }
  private func about(_ of: String, _ rows: [SlateRow]) -> (String, Color?) {
    let _ = desk.slate.minute, new = rows.count(where: \.isNew)
    if let q = rows.first(where: \.waits) { return (L("\(q.things.count) แบบ รอคุณเลือก", "\(q.things.count) drafts wait for you"), T.needsText) }
    if of.isEmpty { return (L("ไม่มีอะไรออกจากตรงนี้เอง", "Nothing here goes out by itself"), nil) }
    guard let last = rows.map(\.at).max() else { return (L("ยังไม่มีอะไรบนนี้", "Nothing here yet"), nil) }
    let ago = Desk.ago(last)
    return (new > 0 ? L("มีของใหม่ \(new) อย่าง ล่าสุด\(ago == L("เมื่อกี้", "just now") ? ago : " \(ago)ก่อน")", "\(new == 1 ? "1 new thing" : "\(new) new things"), last \(ago)\(ago == "just now" ? "" : " ago")") : L("ล่าสุด\(ago == L("เมื่อกี้", "just now") ? ago : " \(ago)ก่อน")", "Last added \(ago)\(ago == "just now" ? "" : " ago")"), nil)
  }
}
extension Desk { func canvasName(_ of: String) -> String { of.isEmpty ? L("กระดานของคุณ", "Your canvas") : L("กระดานของ \(painter(of).name)", "\(painter(of).name)’s canvas") } }

/// a picture of the person's own onto this canvas
struct SlateAdd: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    #if os(macOS)
    let of = desk.easel, who = desk.painter(of).name, words = of.isEmpty ? L("วางรูปบนกระดานของคุณ", "Put a picture on your canvas") : L("วางรูปให้ \(who) ดู ได้ยินในแชทด้วย", "Put a picture there for \(who), who hears of it in its chat")
    Button { Mac.pickFiles(pictures: true) { desk.put($0, on: of) } } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !narrow { Text(L("วางรูป", "Picture")) } } }.buttonStyle(Pill(kind: .primary, height: 44)).help(words).accessibilityLabel(words)
    #else
    EmptyView()
    #endif
  }
}

#if os(iOS)
/// For the right thumb: a photo from here onto the canvas one looks at
struct SlateCamera: View {
  let desk: Desk
  var body: some View {
    GeometryReader { g in
      let ground = desk.ground(g.size.width), isHere = desk.list == .canvas && desk.opener == nil && !desk.isCarrying && !desk.pad.hasIdea && desk.slate.near == nil && ground.hasFoot, side: CGFloat = g.size.width < 600 ? 12 : 20
      // (over a face that stands at that corner)
      let lift: CGFloat = !desk.isPhone && desk.faces.contains { $0.side == .right && $0.high > 0.8 } ? Hand.bubble + 20 : 0, of = desk.easel, going = desk.slate.coming > 0
      ZStack(alignment: .bottomTrailing) {
        Color.clear.allowsHitTesting(false)
        if isHere {
          AttachMenu(add: { _, fetch in Task { if let u = await fetch() { desk.put([u], on: of) } } }, done: {}) {
            Image(systemName: going ? "arrow.up" : "camera.fill").font(.system(size: 19, weight: .semibold)).contentTransition(.symbolEffect(.replace)).foregroundStyle(T.text).frame(width: 52, height: 52).background(T.bar, in: .circle).overlay(Circle().strokeBorder(T.ink(0.16), lineWidth: 1)).shadow(color: .black.opacity(0.28), radius: 12, y: 4).contentShape(Circle())
          }.accessibilityLabel(going ? L("รูปกำลังไป", "The picture is on its way") : of.isEmpty ? L("วางรูปบนกระดานของคุณ", "Put a picture on your canvas") : L("วางรูปให้ \(desk.painter(of).name) ดู", "Put a picture there for \(desk.painter(of).name)"))
            .padding(side).padding(.bottom, lift).padding(.trailing, ground.right).transition(.opacity)
        }
      }.moves(.spring(duration: 0.3, bounce: 0.12), "\(isHere) \(ground) \(lift)")
    }
  }
}
#endif

/// all who have a canvas, and the person's own. An orange dot: it asks; a blue one: something new
struct SlateFaces: View {
  let desk: Desk
  var body: some View {
    let on = desk.easel, size: CGFloat = Hand.hasTouch ? 40 : 32
    ScrollViewReader { to in ScrollView(.horizontal) {
      HStack(spacing: 9) {
        Button { desk.paint("") } label: { Text(L("ของคุณ", "Yours")).font(.system(size: Role.small.size, weight: .semibold)).foregroundStyle(on.isEmpty ? T.onText : T.text).padding(.horizontal, 13).frame(height: size).background(on.isEmpty ? T.text : T.ink(0.08), in: .capsule).contentShape(Capsule().inset(by: -4)) }.buttonStyle(.plain).hand().accessibilityLabel(L("กระดานของคุณ", "Your canvas")).accessibilityAddTraits(on.isEmpty ? .isSelected : [])
        ForEach(desk.painters, id: \.self) { of in
          let p = desk.painter(of), head = desk.files.slateHeads[of], asks = head?.asks == true, new = head?.isNew == true
          Button { desk.paint(of) } label: {
            FaceView(p.face, size: size)
              .overlay { if on == of { Circle().strokeBorder(T.text, lineWidth: 2.5).padding(-4) } }
              .overlay(alignment: .topTrailing) { if asks || new { Circle().fill(asks ? T.needs : T.accent).frame(width: 12, height: 12).padding(2.5).background(T.page, in: .circle).offset(x: 5, y: -5) } }
              .contentShape(Circle().inset(by: -4))
          }.buttonStyle(.plain).hand().help(desk.canvasName(of)).accessibilityLabel([desk.canvasName(of), asks ? L("รอคุณเลือก", "waits for you") : new ? L("มีของใหม่", "something new") : nil].compactMap { $0 }.joined(separator: ", ")).accessibilityAddTraits(on == of ? .isSelected : [])
            .id(of).contextMenu { Button(role: .destructive) { desk.clear(of) } label: { Label(L("เอาทุกอย่างของ \(p.name) ลง", "Take down all of \(p.name)’s"), systemImage: "arrow.down.circle") } }
        }
      }.padding(.horizontal, 5).padding(.vertical, 6).thinScrollers()
    }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal).padding(.leading, -5).padding(.vertical, -6).frame(maxWidth: .infinity, minHeight: 46, alignment: .leading).onChange(of: on, initial: true) { to.scrollTo(on, anchor: .center) } }
  }
}
extension Desk {
  /// a whole canvas is put away, and can be had back for a moment
  func clear(_ of: String) {
    let all = rows(of: of), p = painter(of)
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { for r in all { files.slate(SlateDeed(r) { $0.isDown = true }) } }
    if slate.whose == of { paint(nil) }
    told = Told(face: p.face, who: p.name, what: L("กระดานว่างแล้ว", "has an empty canvas now")) { [files] in for r in all { files.slate(SlateDeed(r) { $0.isDown = false }) } }
  }
}

/// what lies there. wide: of the page
struct SlatePage: View {
  let desk: Desk, wide: CGFloat
  /// the board has the window but for the head over it; on it one goes every way with a finger
  let tall: CGFloat
  @Environment(\.isNarrow) private var narrow
  @Environment(\.isSlim) private var slim
  @State private var over = false
  var body: some View {
    let of = desk.easel, rows = desk.rows(of: of), side: CGFloat = narrow ? 8 : 24, width = max(200, wide - 2 * side)
    VStack(alignment: .leading, spacing: 12) {
      if let t = desk.slate.trouble { Txt(t, .small, T.danger).padding(.horizontal, 16).onTapGesture { desk.slate.trouble = nil } }
      Group { if rows.isEmpty, desk.files.slateHeads[of] != nil { SlateDots(desk.painter(of).face).frame(width: width, height: 420).background(T.well).clipShape(.rect(cornerRadius: 26, style: .continuous)) } else if rows.isEmpty { SlateEmpty(desk: desk, of: of).frame(width: width, height: 320) } else { SlateBoard(rows, width: width, look: T.slate, face: desk.painter(of).face, pad: narrow ? 10 : 16, does: desk.does(of)).frame(width: width, height: tall).clipShape(.rect(cornerRadius: 26, style: .continuous)) } }
        .overlay { if over { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(T.accent, lineWidth: 2.5).allowsHitTesting(false) } }
    }
    #if os(macOS)
    .takesFiles(over: $over) { desk.put($0, on: of) }
    #endif
    .padding(.horizontal, side).padding(.top, slim ? 0 : 18).overlay(alignment: .top) { if !slim { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, side) } }
    .reads(of, desk).id(of).onAppear { if desk.slate.whose == nil { desk.slate.whose = of } }
  }
}

/// nothing lies there yet
struct SlateEmpty: View {
  let desk: Desk, of: String
  @State private var isAsked = false
  var body: some View {
    let p = desk.painter(of), to = desk.hears(SlateRow(id: "", of: of))
    ZStack {
      SlateDots(p.face)
      VStack(spacing: 4) {
        Txt(L("ยังไม่มีอะไรบนนี้", "Nothing here yet"), .crew, T.text)
        Txt(of.isEmpty ? Hand.hasTouch ? L("ถ่ายรูป หรือเลือกรูปมาวาง", "Take a photo, or pick a picture") : L("ลากรูปมาวาง หรือกดวางรูป", "Drop a picture here, or press Picture") : L("\(p.name) วางของที่อยากให้คุณเห็นไว้ตรงนี้", "\(p.name) puts here what it wants you to see"), .body, T.text2).multilineTextAlignment(.center)
        if let to { Button(isAsked ? L("ขอแล้ว", "Asked") : L("ขอให้โชว์อะไรสักอย่าง", "Ask it to show you something")) { isAsked = true; Task { try? await desk.reach.type(L("โชว์อะไรสักอย่างบนกระดานของคุณให้ดูหน่อย (\(Watch.canvasHelp(to)))", "Show me something on your canvas (\(Watch.canvasHelp(to)))"), files: [], into: to.id) } }.buttonStyle(Pill(height: Hand.hasTouch ? 44 : 40)).disabled(isAsked).padding(.top, 8) }
      }.padding(.horizontal, 24).padding(.vertical, 14).background(T.well, in: .rect(cornerRadius: 12))
    }.background(T.well).clipShape(.rect(cornerRadius: 26, style: .continuous))
  }
}

/// one thing near, over everything
struct SlateOver: View {
  let desk: Desk
  var body: some View {
    if let n = desk.slate.near {
      let p = desk.painter(n.of)
      SlateNear(desk.rows(of: n.of), target: n.target, name: desk.canvasName(n.of), who: p.name, face: p.id.isEmpty ? Face(emoji: L("คุณ", "You"), color: "#4E6470") : p.face, look: T.slate, veil: T.dim, does: desk.does(n.of), move: { desk.slate.near?.target = $0 }, say: n.of.isEmpty ? nil : { desk.say($0, $1) }) { desk.slate.near = nil }
    }
  }
}
