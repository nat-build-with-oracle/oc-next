import OracleCore
import SwiftUI

// What an app shows on a page of its own (docs/design-lab.md, "The page of an app"). Like a tile it only names its parts: every colour, size and place is ours, and nothing in it moves by itself.

/// Everything of a page that stands under its head: boxes (section) with what lies in them, tables, and the other parts in their own size. The head (Parts.head) is drawn by whoever has the page's top.
/// width: what it has. From 600 points on two halves stand beside each other; narrower a table becomes rows
public struct PartsPage: View {
  let parts: Parts, width: CGFloat, look: PartsLook, now: Date?, agent: (String) -> PartsAgent?, does: (PartsDeed) -> Void
  public init(_ parts: Parts, width: CGFloat, look: PartsLook, now: Date? = nil, agent: @escaping (String) -> PartsAgent?, does: @escaping (PartsDeed) -> Void) {
    (self.parts, self.width, self.look, self.now, self.agent, self.does) = (parts, width, look, now, agent, does)
  }
  static let gap: CGFloat = 12, side: CGFloat = 16
  /// from this width on there are halves, and tables with columns
  public static let roomy: CGFloat = 600
  public var body: some View {
    if let now { all(now) } else if parts.hasClock { TimelineView(.everyMinute) { all($0.date) } } else { all(.now) }
  }
  private struct Box { var head: Parts.Section?, parts: [Parts.Part] }
  /// what lies between one section and the next, and what stands before the first
  private var boxes: [Box] {
    var all: [Box] = []
    for p in parts.parts { if case .section(let s) = p { all.append(Box(head: s, parts: [])) } else if all.isEmpty { all.append(Box(head: nil, parts: [p])) } else { all[all.count - 1].parts.append(p) } }
    return all
  }
  /// two halves that follow each other share a line
  private var lines: [[Box]] {
    var all: [[Box]] = []
    for b in boxes { if width >= Self.roomy, b.head?.isHalf == true, let l = all.last, l.count == 1, l[0].head?.isHalf == true { all[all.count - 1].append(b) } else { all.append([b]) } }
    return all
  }
  private func all(_ now: Date) -> some View {
    VStack(alignment: .leading, spacing: Self.gap) {
      ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
        if l.count == 1 { box(l[0], width, now, fills: false) } else {
          let one = (width - Self.gap) / 2
          HStack(alignment: .top, spacing: Self.gap) { ForEach(Array(l.enumerated()), id: \.offset) { _, b in box(b, one, now, fills: true).frame(width: one) } }.fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }
  private func box(_ b: Box, _ width: CGFloat, _ now: Date, fills: Bool) -> some View {
    // (the box is this one: what lies in it brings none of its own)
    var inner = look
    inner.box = .clear
    let endsOpen = switch b.parts.last { case .table, .rows: true; default: false }
    return VStack(alignment: .leading, spacing: 0) {
      if let s = b.head {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Txt(s.title, look.head, look.text).lineLimit(1)
          if let n = s.count { Txt("\(n)", look.head.weight(.regular), look.second).monospacedDigit() }
          Spacer(minLength: 8)
          if let n = s.note { Txt(n, look.small, look.second).lineLimit(1) }
        }.padding(.horizontal, Self.side).padding(.top, 14).padding(.bottom, 2).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      }
      ForEach(Array(b.parts.enumerated()), id: \.offset) { i, p in
        let isFirst = i == 0 && b.head != nil
        switch p {
        case .table(let t): PageTable(t: t, width: width, look: look, now: now, does: does).padding(.top, isFirst ? 4 : 12)
        case .big, .ring, .chart, .faces, .steps:
          PartsMark(p, in: .page, look: inner, now: now, agent: agent, does: does).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Self.side).padding(.top, isFirst ? 12 : 16)
        case .section: EmptyView()
        case .rows: PartsView(Parts([p]), look: inner, isTile: false, narrow: width < Self.roomy * 0.75, now: now, agent: agent, does: does).padding(.top, i > 0 ? 8 : b.head == nil ? 4 : 2)
        // (it keeps 16 points round itself; under a title that is more than there is between the others)
        default: PartsView(Parts([p]), look: inner, isTile: false, narrow: width < Self.roomy * 0.75, now: now, agent: agent, does: does).padding(.top, isFirst ? -6 : i > 0 ? -2 : 0).padding(.bottom, -16)
        }
      }
      if b.parts.isEmpty { Color.clear.frame(height: 14) } else { Color.clear.frame(height: endsOpen ? 6 : 18) }
    }.frame(maxWidth: .infinity, maxHeight: fills ? .infinity : nil, alignment: .topLeading).background(look.box, in: .rect(cornerRadius: 20, style: .continuous)).clipShape(.rect(cornerRadius: 20, style: .continuous))
  }
}

/// Lines with columns, and a press on a title sorts them, here and at once. Under 600 points each line is a row with its name, what else there is under it, and its number at the right
private struct PageTable: View {
  let t: Parts.Table, width: CGFloat, look: PartsLook, now: Date, does: (PartsDeed) -> Void
  /// what the person pressed; nil: as the app wants it
  @State private var chosen: (column: Int, down: Bool)?
  private static let icon: CGFloat = 36, between: CGFloat = 20
  private var order: (column: Int, down: Bool)? { if let c = chosen, c.column < t.columns.count { c } else { t.sort.map { ($0, false) } } }
  private var lines: [Parts.Table.Line] {
    guard let o = order else { return t.all }
    // (since: the later it began the less has gone by, and what one sees is how much)
    let counts = t.all.contains { if case .time(.since) = $0.cells[o.column].what { true } else { false } }
    return t.sorted(by: o.column, down: o.down != counts)
  }
  private var hasIcons: Bool { t.all.contains { $0.icon != nil } }
  private func said(_ c: Parts.Table.Cell) -> String { switch c.what { case .words(let w): w; case .number(let n): Say.number(n); case .time(let v): Say.value(v, now) } }
  var body: some View {
    let wide = width >= PartsPage.roomy, lines = lines
    if t.all.isEmpty { Txt(L("ยังไม่มีอะไร", "Nothing yet"), look.body, look.second).padding(.horizontal, PartsPage.side).padding(.vertical, 12) }
    else if wide {
      let room = room
      VStack(alignment: .leading, spacing: 0) { titles(room); LazyVStack(spacing: 0) { ForEach(Array(lines.enumerated()), id: \.offset) { _, l in line(l, room) } } }
    } else {
      // (there are no columns, so nobody asks for their names: they stand as the app wants them)
      LazyVStack(spacing: 0) { ForEach(Array(lines.enumerated()), id: \.offset) { i, l in row(l, i > 0) } }
    }
  }

  // ── with columns ──
  /// how wide each column is, and what the buttons take. Each gets what its longest words need; what is left over is shared out, and when it is too little the widest ones give
  private var room: (columns: [CGFloat], button: CGFloat) {
    let button = t.all.compactMap { $0.button.map(PageButton.width(look)) }.max() ?? 0
    let all = width - 2 * PartsPage.side - (hasIcons ? Self.icon : 0) - (button > 0 ? button + Self.between : 0) - CGFloat(t.columns.count - 1) * Self.between
    var need = t.columns.indices.map { c in max(Ruler.width(t.columns[c], look.small) + 18, t.all.map { Ruler.width(said($0.cells[c]), c == 0 ? look.row : look.body.weight(.semibold)) }.max() ?? 0) + 2 }
    let sum = need.reduce(0, +)
    if sum <= all { return (need.map { $0 + (all - sum) / CGFloat(need.count) }, button) }
    // the level to which the widest ones come down
    var low: CGFloat = 0, high = need.max() ?? 0
    for _ in 0..<20 { let mid = (low + high) / 2; if need.reduce(0, { $0 + min($1, mid) }) > all { high = mid } else { low = mid } }
    need = need.map { min($0, low) }
    return (need, button)
  }
  private func titles(_ room: (columns: [CGFloat], button: CGFloat)) -> some View {
    HStack(spacing: Self.between) {
      ForEach(t.columns.indices, id: \.self) { c in
        let on = order?.column == c, right = t.isNumbers(c)
        Button { chosen = on ? (c, !order!.down) : (c, false) } label: {
          HStack(spacing: 5) {
            if right { Spacer(minLength: 0) }
            if right, on { arrow }
            Txt(t.columns[c], look.small.weight(on ? .medium : .regular), on ? look.text : look.second).lineLimit(1)
            if !right, on { arrow }
            if !right { Spacer(minLength: 0) }
          }.frame(width: room.columns[c]).frame(maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().help(L("เรียงตาม\(t.columns[c])", "Sort by \(t.columns[c])")).accessibilityLabel(L("เรียงตาม\(t.columns[c])", "Sort by \(t.columns[c])")).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.padding(.leading, PartsPage.side + (hasIcons ? Self.icon : 0)).frame(height: Self.high)
  }
  #if os(macOS)
  private static let high: CGFloat = 34, least: CGFloat = 44
  #else
  private static let high: CGFloat = 44, least: CGFloat = 54
  #endif
  private var arrow: some View { Image(systemName: order!.down ? "chevron.down" : "chevron.up").font(.system(size: 9, weight: .semibold)).foregroundStyle(look.text) }
  private func line(_ l: Parts.Table.Line, _ room: (columns: [CGFloat], button: CGFloat)) -> some View {
    HStack(spacing: 0) {
      HStack(spacing: Self.between) {
        ForEach(t.columns.indices, id: \.self) { c in
          let x = l.cells[c]
          HStack(spacing: 0) { if c == 0, hasIcons { sign(l) }; words(x, c).frame(width: room.columns[c], alignment: t.isNumbers(c) ? .trailing : .leading) }
        }
      }.accessibilityElement(children: .combine)
      Spacer(minLength: 0)
      if let b = l.button { PageButton(b: b, look: look, about: said(l.cells[0]), does: does) }
    }.padding(.horizontal, PartsPage.side).frame(height: Self.least).overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1).padding(.leading, PartsPage.side) }
  }
  private func sign(_ l: Parts.Table.Line) -> some View {
    Group { if let i = l.icon { Image(systemName: PackIcon.known(i)).font(.system(size: 16)).foregroundStyle(l.ink.map { look.ink($0).mark } ?? look.second) } else { Color.clear } }.frame(width: 24).padding(.trailing, Self.icon - 24).accessibilityHidden(true)
  }
  /// the first is its name; other words are quieter than numbers and times
  private func words(_ x: Parts.Table.Cell, _ c: Int) -> some View {
    let isWords = if case .words = x.what { true } else { false }
    return Txt(said(x), c == 0 ? look.row : x.ink == nil ? look.body : look.body.weight(.semibold), x.ink.map { look.ink($0).words } ?? (c > 0 && isWords ? look.second : look.text)).monospacedDigit().lineLimit(1).truncationMode(.tail)
  }

  // ── as rows ──
  /// the last column of numbers stands at the right, the others under the name, and first those with a colour
  private var figure: Int? { t.columns.indices.dropFirst().last { t.isNumbers($0) } }
  private func row(_ l: Parts.Table.Line, _ isLined: Bool) -> some View {
    let rest = l.cells.indices.dropFirst().filter { $0 != figure && !said(l.cells[$0]).isEmpty }, under = rest.filter { l.cells[$0].ink != nil } + rest.filter { l.cells[$0].ink == nil }
    return HStack(spacing: 12) {
      HStack(spacing: 0) {
        if hasIcons { sign(l) }
        VStack(alignment: .leading, spacing: 1) {
          Txt(said(l.cells[0]), look.row, look.text).lineLimit(1)
          if !under.isEmpty {
            under.enumerated().reduce(Text("")) { all, x in
              let c = l.cells[x.element]
              return Text("\(all)\(Text(x.offset > 0 ? " · " : ""))\(Text(said(c)).fontWeight(c.ink == nil ? .regular : .semibold).foregroundStyle(c.ink.map { look.ink($0).words } ?? look.second))")
            }.font(look.small.font).foregroundStyle(look.second).lineBox(under.contains { said(l.cells[$0]).isThai } ? look.small.thai : look.small.line, size: look.small.size).lineLimit(1)
          }
        }
        Spacer(minLength: 8)
        if let f = figure { words(l.cells[f], f).fixedSize() }
      }.accessibilityElement(children: .combine)
      if let b = l.button { PageButton(b: b, look: look, about: said(l.cells[0]), does: does) }
    }.padding(.horizontal, PartsPage.side).padding(.vertical, 8).frame(minHeight: 60).overlay(alignment: .top) { if isLined { Rectangle().fill(look.line).frame(height: 1).padding(.leading, PartsPage.side) } }
  }
}

/// the button at the end of a line. One that asks for a time does so in a small window over it
private struct PageButton: View {
  let b: Parts.Button, look: PartsLook, about: String, does: (PartsDeed) -> Void
  @State private var asks = false
  @State private var time = Date.now
  static func width(_ look: PartsLook) -> (Parts.Button) -> CGFloat { { min(180, Ruler.width($0.words, look.small.size, .semibold)) + 28 } }
  var body: some View {
    Button {
      switch b.deed {
      case .press(let p, let v): does(.press(p, value: v))
      case .open(let a): does(.open(a))
      // (there is a field for them in the menu of an oracle alone: PartsMenu)
      case .words: break
      case .time(_, let start):
        time = PartsButton.begin(start)
        asks = true
      }
    } label: { Text(b.words).lineLimit(1).frame(maxWidth: 180).fixedSize(horizontal: true, vertical: false) }.buttonStyle(Quiet(look: look, strong: b.isPrimary)).accessibilityLabel("\(b.words): \(about)")
      .popover(isPresented: $asks) {
        VStack(spacing: 14) {
          DatePicker(b.words, selection: $time, displayedComponents: .hourAndMinute).labelsHidden()
          Button(L("ตกลง", "OK")) {
            asks = false
            let c = Calendar.current.dateComponents([.hour, .minute], from: time)
            if case .time(let p, _) = b.deed { does(.press(p, value: String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0))) }
          }.buttonStyle(Quiet(look: look, strong: true)).keyboardShortcut(.defaultAction)
        }.padding(20)
      }
  }
  private struct Quiet: ButtonStyle {
    let look: PartsLook, strong: Bool
    func makeBody(configuration c: Configuration) -> some View {
      Hover { over in
        c.label.font(.system(size: look.small.size, weight: .semibold)).foregroundStyle(strong ? look.onText : look.text).padding(.horizontal, 14).frame(height: look.press)
          .background(strong ? look.text.opacity(over ? 0.86 : 1) : look.text.opacity(over ? 0.13 : 0.08), in: .capsule).scaleEffect(c.isPressed ? 0.98 : 1).contentShape(Rectangle().inset(by: -6)).hand()
      }
    }
  }
}

extension Say {
  /// 2140 is "2,140", 0.25 is "0.25", in both languages. (Parts.said has no comma: the plain locale it asks knows none)
  public static func number(_ n: Double) -> String { n.formatted(.number.grouping(.automatic).precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US"))) }
}

/// the head of a page as it stands in a picture of it: the large number, and the words beside it
public struct PartsHead: View {
  let h: Parts.Head, look: PartsLook, now: Date
  public init(_ h: Parts.Head, look: PartsLook, now: Date) { (self.h, self.look, self.now) = (h, look, now) }
  public var body: some View {
    HStack(spacing: 14) {
      Txt(Say.value(h.value, now) + (h.unit.map { " " + $0 } ?? ""), Role(84, .semibold, line: 84, thai: 100), look.text).lineLimit(1).minimumScaleFactor(0.5)
      VStack(alignment: .leading, spacing: 4) { if let a = h.about { Txt(a, Role(21, .semibold, line: 26, thai: 30), look.text) }; if let s = h.sub { Txt(s, Role(20, line: 26, thai: 30), look.ink(h.ink ?? .second).words) } }
    }.padding(.horizontal, 12)
  }
}
