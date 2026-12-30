import OracleCore
import OracleKit
import SwiftUI

/// The canvas of whoever asks, or put something last, as a tile among the others (Plugins.swift): its newest row, and whose it is. A press on a picture brings it near, any other opens the
/// page there
struct SlateItem: View {
  let desk: Desk, size: PackSize, width: CGFloat
  /// its name as in every tile (PartsTile)
  static let high = TileGrid.high, name = Role.row.weight(.semibold).plus(-1)
  @State private var over = false
  private let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
  var body: some View {
    let of = desk.foremost
    Group { if let of { let r = Self.row(desk.rows(of: of)); if size == .round { round(of, r) } else if let r { item(of, r) } else { empty(of) } } }.reads(of, desk)
  }
  private func says(_ of: String, _ r: SlateRow?) -> String { [desk.canvasName(of), r.flatMap { $0.waits ? $0.ask : $0.title }, r?.waits == true ? L("\(r!.things.count) แบบ รอคุณเลือก", "\(r!.things.count) drafts wait for you") : nil].compactMap { $0 }.joined(separator: ", ") }
  /// its rows are on their way here
  private func empty(_ of: String) -> some View {
    let p = desk.painter(of)
    return ZStack(alignment: .topLeading) { SlateDots(p.face); HStack(spacing: 7) { FaceView(p.face, size: 20); Txt(p.name, Self.name, T.text).lineLimit(1) }.background(T.well).padding(.horizontal, 14).padding(.top, 12) }.frame(width: width, height: Self.high, alignment: .topLeading).background(T.well).clipShape(shape)
  }
  /// in the line of the title: whose it is, and the ring says that it asks
  private func round(_ of: String, _ r: SlateRow?) -> some View {
    let waits = r?.waits == true, isNew = r?.isNew == true
    return Button { desk.openCanvas(of) } label: {
      FaceView(desk.painter(of).face, size: width - 8).frame(width: width, height: width).background(T.well, in: .circle).overlay(Circle().strokeBorder(waits ? T.needs : isNew ? T.accent : T.ink(0.2), lineWidth: waits || isNew ? 2.5 : 2)).contentShape(Circle())
    }.buttonStyle(.plain).scaleEffect(over ? 1.06 : 1).animation(.easeOut(duration: 0.14), value: over).onHover { over = $0 }.hand().help(desk.canvasName(of)).accessibilityLabel(says(of, r))
  }
  private func item(_ of: String, _ r: SlateRow) -> some View {
      let p = desk.painter(of), w = width, words = r.ask.flatMap { r.waits ? $0 : nil } ?? (size == .wide ? r.title : nil), old = r.at < Note.now - 7 * 86_400_000
      return ZStack(alignment: .topLeading) {
          Button { desk.openCanvas(of) } label: { SlateDots(p.face).frame(width: w, height: Self.high).contentShape(shape) }.buttonStyle(.plain).hand().accessibilityLabel(says(of, r))
          VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
              HStack(spacing: 7) { FaceView(p.face, size: 20); Txt(p.name, Self.name, T.text).lineLimit(1) }.background(T.well.padding(-3))
              Spacer(minLength: 4)
              // (as in every tile: only a wide one has room for the minutes)
              HStack(spacing: 5) { if r.waits ? size == .small : r.isNew { Circle().fill(r.waits ? T.needs : T.accent).frame(width: 8, height: 8) }; if size == .wide { Txt(Desk.ago(r.at), Role.small.plus(-1), T.text2).lineLimit(1).fixedSize() } }.background(T.well.padding(-3))
            }.frame(height: 20).allowsHitTesting(false)
            body(r, words, w - 28).frame(width: w - 28, height: Self.high - 55)
          }.padding(.horizontal, 14).padding(.top, 12)
        }
        .frame(width: w, height: Self.high, alignment: .topLeading).background(T.well).clipShape(shape).opacity(old ? 0.55 : 1).overlay { if over { shape.strokeBorder(T.ink(0.16), lineWidth: 1).allowsHitTesting(false) } }.onHover { over = $0 }
  }
  /// what asks, else what came last
  static func row(_ all: [SlateRow]) -> SlateRow? { all.first(where: \.waits) ?? all.max { max($0.at, $0.raised ?? 0) < max($1.at, $1.raised ?? 0) } }
  /// the pictures side by side as high as they fit, at the right; the words in what is left
  @ViewBuilder private func body(_ r: SlateRow, _ words: String?, _ width: CGFloat) -> some View {
    let high = Self.high - 55, gap: CGFloat = 7, k = r.took, all = r.things.filter(\.isPicture), shots = size == .small ? Array(all.prefix(1)) : k.map { [r.things[$0]] } ?? all, find = desk.does(r.of).picture
    if shots.isEmpty {
      let t = r.things[0]
      Txt(t.words ?? (t.list ?? []).map { ($0.done == true ? "✓ " : "· ") + $0.words }.joined(separator: "\n"), .body, T.text).lineLimit(5).multilineTextAlignment(.leading).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(T.tile, in: .rect(cornerRadius: 10, style: .continuous)).allowsHitTesting(false)
    } else {
      // (what is wide in all has the whole width, under its words; and no more than can be seen)
      let isFlat = size == .wide && words != nil && shots.reduce(0) { $0 + $1.aspect } > 3, seen = isFlat ? Array(shots.prefix(4)) : shots, sum = seen.reduce(0) { $0 + $1.aspect }, least: CGFloat = words == nil || size == .small || isFlat ? 0 : 78, h = min(isFlat ? high - 48 : high, (width - gap * CGFloat(seen.count - 1) - least) / sum)
      let lay = isFlat ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
      lay {
        if size == .wide {
          VStack(alignment: .leading, spacing: 2) {
            if let words { Txt(words, .crew, r.waits ? T.needsText : T.text).lineLimit(isFlat ? 2 : 3).multilineTextAlignment(.leading).background(T.well.padding(-3)) }
            if let k { Txt(L("คุณเลือก \(r.letter(of: r.things[k].id) ?? "")", "You took \(r.letter(of: r.things[k].id) ?? "")"), .small.weight(.semibold), T.accentText).background(T.well) }
          }.frame(maxWidth: .infinity, alignment: .leading).allowsHitTesting(false)
        }
        HStack(spacing: gap) { ForEach(seen) { t in
          GeometryReader { g in Button { desk.does(r.of).near(r, t, g.frame(in: .global)) } label: { SlatePicture(t.sum ?? "", width: h * t.aspect, height: h, radius: 7, look: T.slate, find: find) }.buttonStyle(.plain).hand() }.frame(width: h * t.aspect, height: h)
            .accessibilityLabel([L("ดูใกล้ๆ", "Look at"), r.ask == nil ? nil : r.letter(of: t.id), t.title ?? r.title].compactMap { $0 }.joined(separator: " "))
        } }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

