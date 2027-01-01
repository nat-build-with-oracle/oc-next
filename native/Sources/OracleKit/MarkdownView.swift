import SwiftUI

/// everything a look may decide about an answer. Behaviour (selection, copy, scrolling wide things) is the kit's.
public struct MarkdownStyle {
  public var size: CGFloat = 15
  /// height of one line, for Latin and for Thai text
  public var line: CGFloat = 22
  public var thaiLine: CGFloat = 25
  public var text = Color.primary
  public var second = Color.secondary
  public var link = Color.accentColor
  public var codeText = Color.primary
  public var codeFill = Color.primary.opacity(0.06)
  /// `code` inside a sentence
  public var inlineFill = Color.primary.opacity(0.07)
  public var grid = Color.primary.opacity(0.14)
  public var headFill = Color.primary.opacity(0.04)
  public var codeSize: CGFloat = 13
  /// false: a look without colours. Code then reads by weight, with quieter comments
  public var codeColours = true
  public var codeRadius: CGFloat = 8
  public var tableRadius: CGFloat = 8
  /// h1, h2, h3 and below
  public var headings: [CGFloat] = [18, 16, 15]
  public var gap: CGFloat = 8
  public var indent: CGFloat = 20
  public var wide: CGFloat = .infinity
  public init() {}
}

public struct MarkdownView: View, @MainActor Equatable {
  let text: String, style: MarkdownStyle, find: String, stranger: Bool
  /// find: words to mark (search in a chat). ofStranger: out of somebody else's chat
  public init(_ text: String, style: MarkdownStyle, find: String = "", ofStranger: Bool = false) { self.text = text; self.style = style; self.find = find; stranger = ofStranger }
  public static func == (a: Self, b: Self) -> Bool { a.text == b.text && a.find == b.find && a.style.size == b.style.size }
  public var body: some View { Scaled(text: text, style: style, find: find, stranger: stranger) }
}
/// inside, so that a new text size draws again what is otherwise the same
private struct Scaled: View {
  let text: String, style: MarkdownStyle, find: String, stranger: Bool
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View { Blocks(blocks: Markdown.blocks(text, ofStranger: stranger), style: style.scaled(Role.factor(reader)), find: find) }
}

extension MarkdownStyle {
  public func scaled(_ k: CGFloat) -> MarkdownStyle {
    guard k != 1 else { return self }
    var s = self
    s.size *= k; s.line = (line * k).rounded(); s.thaiLine = (thaiLine * k).rounded(); s.codeSize *= k; s.headings = headings.map { $0 * k }; s.indent *= k
    return s
  }
}

extension View {
  /// on the Mac words are picked right in the message; on a phone a long press belongs to the message's menu, which has "select text"
  func picksText() -> some View {
    #if os(macOS)
    textSelection(.enabled)
    #else
    self
    #endif
  }
}

struct Blocks: View {
  let blocks: [Block], style: MarkdownStyle, find: String
  var body: some View {
    VStack(alignment: .leading, spacing: style.gap) {
      ForEach(Array(blocks.enumerated()), id: \.offset) { i, b in block(b).padding(.top, i > 0 && isHeading(b) ? style.gap * 0.75 : 0) }
    }
  }
  private func isHeading(_ b: Block) -> Bool { if case .heading = b { return true }; return false }
  @ViewBuilder private func block(_ b: Block) -> some View {
    switch b {
    case .text(let s): Words(s, style: style, find: find)
    case .heading(let n, let s): Words(s, style: style, find: find, size: style.headings[min(n, style.headings.count) - 1], weight: .semibold)
    case .rule: Rectangle().fill(style.grid).frame(height: 1).padding(.vertical, 4)
    case .quote(let inner):
      Blocks(blocks: inner, style: style.quoted, find: find).padding(.horizontal, 10).padding(.vertical, 7).fixedSize(horizontal: false, vertical: true)
       .background(style.inlineFill, in: .rect(cornerRadius: style.codeRadius, style: .continuous))
    case .list(let items):
      VStack(alignment: .leading, spacing: style.gap / 2) {
        ForEach(Array(items.enumerated()), id: \.offset) { _, it in
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let done = it.done { Image(systemName: done ? "checkmark.square.fill" : "square").font(.system(size: style.size - 1)).foregroundStyle(done ? style.link : style.second).frame(minWidth: style.indent - 6, alignment: .leading) }
            else { Text(it.marker).font(.system(size: style.size)).monospacedDigit().lineBox(style.line, size: style.size).foregroundStyle(style.second).frame(minWidth: style.indent - 6, alignment: it.marker == "•" ? .center : .leading) }
            Blocks(blocks: it.blocks, style: style, find: find)
          }
        }
      }
    case .code(let s, let lang): CodeBox(code: s, lang: lang, style: style, find: find)
    case .table(let head, let align, let rows): TableBox(head: head, align: align, rows: rows, style: style, find: find)
    }
  }
}
extension MarkdownStyle { var quoted: MarkdownStyle { var s = self; s.text = second; return s } }

/// one paragraph: its line height fits the script it is written in
public struct Words: View {
  let s: String, style: MarkdownStyle, find: String, size: CGFloat, weight: Font.Weight
  public init(_ s: String, style: MarkdownStyle, find: String = "", size: CGFloat? = nil, weight: Font.Weight = .regular) { self.s = s; self.style = style; self.find = find; self.size = size ?? style.size; self.weight = weight }
  public var body: some View {
    let a = styled, all = a.characters.count, hit = find.isEmpty || all == 0 ? nil : a.range(of: find, options: .caseInsensitive)
    Group {
      let t = Text(a).font(.system(size: size, weight: weight)).foregroundStyle(style.text).tint(style.link)
      if Self.forgets, a.runs.contains(where: { $0.link != nil }) { t.lineSpacing(room).padding(.vertical, room / 2) } else { t.lineBox(line, size: size) }
    }
    .picksText().fixedSize(horizontal: false, vertical: true)
    // (letters before it: a paragraph taller than the screen is rare, and there this is near enough)
    .tellsMark(hit.map { CGFloat(a.characters.distance(from: a.startIndex, to: $0.lowerBound)) / CGFloat(all) })
  }
  /// before 27 the system forgets the line height of a paragraph with a link in it: there the room goes between the lines
  private static let forgets = if #available(iOS 27, macOS 27, *) { false } else { true }
  private var room: CGFloat { max(0, line - size * 1.21) }
  private var line: CGFloat { (s.isThai ? style.thaiLine : style.line) * size / style.size }
  private var styled: AttributedString {
    var a = Markdown.inline(s)
    for r in a.runs {
      if r.inlinePresentationIntent?.contains(.code) == true { a[r.range].font = .system(size: size * 0.92, design: .monospaced); a[r.range].backgroundColor = style.inlineFill }
      if r.link != nil { a[r.range].foregroundColor = style.link; a[r.range].underlineStyle = .single }
      // Thai letters do not lean: weight says there what a slant says in Latin
      if let how = r.inlinePresentationIntent, how.contains(.emphasized), String(a[r.range].characters).isThai {
        a[r.range].inlinePresentationIntent = how.subtracting(.emphasized)
        a[r.range].font = .system(size: size, weight: how.contains(.stronglyEmphasized) ? .bold : .semibold)
      }
    }
    if !find.isEmpty {
      var from = a.startIndex
      while let hit = a[from...].range(of: find, options: .caseInsensitive) { a[hit].backgroundColor = .yellow.opacity(0.45); from = hit.upperBound }
    }
    return a
  }
}

/// a wide thing scrolls sideways inside itself; the chat never does
struct Sideways<C: View>: View {
  @ViewBuilder var content: C
  var body: some View { ScrollView(.horizontal, showsIndicators: true) { content.thinScrollers() }.scrollBounceBehavior(.basedOnSize, axes: .horizontal).fixedSize(horizontal: false, vertical: true) }
}

struct CodeBox: View {
  let code: String, lang: String?, style: MarkdownStyle, find: String
  @State private var copied = false
  #if os(iOS)
  /// a finger needs 44 points: the first line of code moves up into the empty part of them
  private static let head: CGFloat = 44, pulled: CGFloat = -6
  private var small: CGFloat { style.codeSize }
  #else
  private static let head: CGFloat = 30, pulled: CGFloat = 0
  private var small: CGFloat { 12 }
  #endif
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text(lang ?? L("โค้ด", "code")).font(.system(size: small, weight: .medium)).foregroundStyle(style.second)
        Spacer(minLength: 12)
        Button { Clip.copy(code); copied = true; Task { try? await Task.sleep(for: .seconds(1.4)); copied = false } } label: {
          Label(copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"), systemImage: copied ? "checkmark" : "doc.on.doc").font(.system(size: small)).foregroundStyle(style.second).padding(.horizontal, 6).frame(minWidth: 44, minHeight: Self.head - 2).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().help(L("คัดลอกโค้ด", "Copy code"))
      }.padding(.leading, 12).padding(.trailing, 6).frame(minHeight: Self.head).padding(.bottom, Self.pulled)
      Sideways {
        Text(coloured).font(.system(size: style.codeSize, design: .monospaced)).lineBox(code.isThai ? style.codeSize + 9 : style.codeSize + 6, size: style.codeSize)
          .picksText().fixedSize().tellsMark(hit).padding(.horizontal, 12).padding(.bottom, 12)
      }
    }
    .background(style.codeFill, in: RoundedRectangle(cornerRadius: style.codeRadius, style: .continuous))
  }
  /// the line of the first match: the middle of it, as a part of all lines
  private var hit: CGFloat? {
    guard !find.isEmpty, let r = code.range(of: find, options: .caseInsensitive) else { return nil }
    let above = code[..<r.lowerBound].count { $0 == "\n" }, all = code.count { $0 == "\n" } + 1
    return (CGFloat(above) + 0.5) / CGFloat(all)
  }
  private var coloured: AttributedString {
    var a = AttributedString(code)
    a.foregroundColor = style.codeText
    if !find.isEmpty {
      var from = a.startIndex
      while let hit = a[from...].range(of: find, options: .caseInsensitive) { a[hit].backgroundColor = .yellow.opacity(0.45); from = hit.upperBound }
    }
    for (r, k) in CodeColour.spans(code, lang) {
      guard let ar = Range(r, in: a) else { continue }
      guard style.codeColours else {
        if k == .comment { a[ar].foregroundColor = style.second }
        if k == .word { a[ar].font = .system(size: style.codeSize, weight: .semibold, design: .monospaced) }
        continue
      }
      switch k {
      case .comment: a[ar].foregroundColor = style.second
      case .string: a[ar].foregroundColor = Color(light: "#0B6B3A", dark: "#7FD39B")
      case .number: a[ar].foregroundColor = Color(light: "#8A4B00", dark: "#E9B36B")
      case .word: a[ar].foregroundColor = Color(light: "#7A2E9E", dark: "#CFA2F2")
      }
    }
    return a
  }
}

struct TableBox: View {
  let head: [String], align: [Block.Align], rows: [[String]], style: MarkdownStyle, find: String
  var body: some View {
    // the words take more lines before anything has to be scrolled to; only very many columns scroll
    ViewThatFits(in: .horizontal) {
      table.frame(minWidth: 0, idealWidth: CGFloat(head.count) * TableLayout.least, maxWidth: .infinity, alignment: .leading)
      Sideways { table }
    }
  }
  private var table: some View {
    TableLayout(columns: max(1, head.count)) {
      ForEach(head.indices, id: \.self) { cell(head[$0], $0, head: true) }
      ForEach(rows.indices, id: \.self) { r in ForEach(head.indices, id: \.self) { cell(rows[r][$0], $0, head: false) } }
    }
    .clipShape(RoundedRectangle(cornerRadius: style.tableRadius, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: style.tableRadius, style: .continuous).strokeBorder(style.grid))
  }
  private func cell(_ s: String, _ c: Int, head: Bool) -> some View {
    let a: HorizontalAlignment = align[c] == .right ? .trailing : align[c] == .center ? .center : .leading
    return Words(s, style: style, find: find, size: style.size - 1, weight: head ? .semibold : .regular).monospacedDigit()
      .multilineTextAlignment(a == .trailing ? .trailing : a == .center ? .center : .leading)
      .padding(.horizontal, 12).padding(.vertical, 6).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: a, vertical: .center))
      .background { if head { Rectangle().fill(style.headFill) } }
      .overlay(alignment: .top) { if !head { Rectangle().fill(style.grid).frame(height: 1) } }
  }
}

/// Cells row by row. Every column is as wide as its words; when that is more than there is room, the narrow ones stay as they are, and the
/// wide ones share the rest and take more lines
struct TableLayout: Layout {
  let columns: Int
  static let least: CGFloat = 88, most: CGFloat = 420
  /// how wide each column would like to be
  func makeCache(subviews: Subviews) -> [CGFloat] {
    var w = [CGFloat](repeating: 0, count: columns)
    for (i, s) in subviews.enumerated() { w[i % columns] = max(w[i % columns], min(Self.most, s.sizeThatFits(.unspecified).width.rounded(.up))) }
    return w
  }
  func updateCache(_ cache: inout [CGFloat], subviews: Subviews) { cache = makeCache(subviews: subviews) }
  private func widths(_ w: [CGFloat], _ room: CGFloat?) -> [CGFloat] {
    guard let room, room.isFinite, w.reduce(0, +) > room else { return w }
    var out = w, left = room, open = Array(w.indices)
    while !open.isEmpty {
      let share = left / CGFloat(open.count), narrow = open.filter { w[$0] <= share }
      if narrow.isEmpty { for i in open { out[i] = max(min(w[i], Self.least), share) }; break }
      for i in narrow { left -= w[i] }
      open.removeAll { narrow.contains($0) }
    }
    return out
  }
  private func heights(_ subviews: Subviews, _ w: [CGFloat]) -> [CGFloat] {
    stride(from: 0, to: subviews.count, by: columns).map { r in (r..<min(r + columns, subviews.count)).map { subviews[$0].sizeThatFits(ProposedViewSize(width: w[$0 - r], height: nil)).height }.max() ?? 0 }
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat]) -> CGSize {
    let w = widths(cache, proposal.width)
    return CGSize(width: w.reduce(0, +), height: heights(subviews, w).reduce(0, +))
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat]) {
    let w = widths(cache, b.width), h = heights(subviews, w)
    var y = b.minY
    for (r, tall) in h.enumerated() {
      var x = b.minX
      for c in 0..<columns where r * columns + c < subviews.count { subviews[r * columns + c].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: w[c], height: tall)); x += w[c] }
      y += tall
    }
  }
}
