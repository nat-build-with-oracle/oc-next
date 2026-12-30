import OracleCore
import OracleKit
import SwiftUI

/// Every oracle once, and under it the computers it is on, as herdr draws a repo and its worktrees: the branches are places here. The ones
/// one talked with last stand on top
struct OracleTree: View {
  let nav: Nav, souls: [Soul]
  var body: some View {
    ForEach(souls) { s in TreeOracle(nav: nav, soul: s).id("tree·" + s.id) }
  }
}

private struct TreeOracle: View {
  let nav: Nav, soul: Soul
  var body: some View {
    let n = TreeNode(soul, nav)
    VStack(spacing: 0) {
      Hover("tree:" + soul.id) { over in head(n, over: over) }
      if n.isOpen {
        let all = Everywhere.places(soul, nav).count
        if all > 1 { TreeAll(nav: nav, soul: soul, count: all) }
        ForEach(n.spots) { p in branch(p, last: p.id == n.spots.last?.id) }
        Color.clear.frame(height: 6)
      }
    }.padding(.horizontal, 8)
  }
  private func head(_ n: TreeNode, over: Bool) -> some View {
    let many = n.rows.count > 1, words: [String] = [soul.name] + n.spots.map(\.name)
    return Button { if many { nav.fold(n.key) } else if let r = n.rows.first { nav.go(r.id) } } label: { TreeHead(soul: soul, node: n) }
      .buttonStyle(RowStyle(on: !many && isOpen(n.rows.first), over: over, radius: 10))
      .help(many ? L("มี \(n.rows.count) แชท", "\(n.rows.count) chats") : n.rows.first?.body.place ?? "").accessibilityLabel(words.joined(separator: ", "))
      .contextMenu { if !many, let r = n.rows.first { RowMenu(nav: nav, body_: r.body) } }
  }
  private func isOpen(_ r: ChatRow?) -> Bool { r?.id == nav.chat && ![.places, .all].contains(nav.page) }
  /// one computer, and its side jobs a step further in. A single side job without a chat over it needs no step of its own
  @ViewBuilder private func branch(_ p: Spot, last: Bool) -> some View {
    if p.shows(nav) { full(p, last: last) } else if let r = p.front { TreeLeaf(nav: nav, row: r, name: p.name, more: p.session, jobs: TreeJobs(p, nav), level: 1, last: last, under: nil, on: isOpen(r)) }
  }
  @ViewBuilder private func full(_ p: Spot, last: Bool) -> some View {
    let alone = p.main == nil && p.jobs.count == 1, jobs = alone ? [] : p.jobs
    if let m = p.main { TreeLeaf(nav: nav, row: m, name: p.name, more: p.session, jobs: TreeJobs(p, nav), level: 1, last: last, under: nil, on: isOpen(m)) }
    else if alone { TreeLeaf(nav: nav, row: p.jobs[0], name: p.name, more: p.title(p.jobs[0]), level: 1, last: last, under: nil, on: isOpen(p.jobs[0])) }
    else { TreeStem(name: p.name, session: p.session, last: last) }
    ForEach(Array(jobs.enumerated()), id: \.element.id) { j, r in TreeLeaf(nav: nav, row: r, name: p.title(r), more: nil, level: 2, last: j == jobs.count - 1, under: !last, on: isOpen(r)) }
  }
}

/// the oracle itself. Folded, the most pressing thing under it still shows
private struct TreeHead: View {
  let soul: Soul, node: TreeNode
  private var rows: [ChatRow] { node.rows }
  var body: some View {
    HStack(spacing: 10) {
      FaceView(Here.face(soul), size: 26).opacity(rows.allSatisfy { $0.body.pane.isEmpty } ? 0.5 : 1)
      Txt(soul.name, Role(14.5, .medium, line: 20, thai: 22), T.text).lineLimit(1).layoutPriority(1)
      if rows.count > 1 {
        Spacer(minLength: 4)
        if !node.isOpen {
          if let r = node.pressing { StateMark(row: r) }
          Txt(places, .body, T.text2).lineLimit(1).fixedSize()
        }
        Chevron(open: node.isOpen)
      } else if let r = rows.first {
        // (a spacer would take half of the room that is left, and the place would be cut)
        ViewThatFits(in: .horizontal) { Txt(alone(r), .body, T.text2).fixedSize(); Txt(node.spots[0].name, .body, T.text2).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .trailing)
        StateMark(row: r)
      }
    }.padding(.leading, 10).padding(.trailing, 8).frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
  }
  private var places: String { soul.hosts.count > 2 ? L("\(soul.hosts.count) เครื่อง", "\(soul.hosts.count) computers") : soul.hosts.joined(separator: " · ") }
  private func alone(_ r: ChatRow) -> String { [node.spots[0].name, node.spots[0].session].filter { !$0.isEmpty }.joined(separator: "  ") }
}

/// a computer without a chat of its own: only side jobs hang under it
private struct TreeStem: View {
  let name: String, session: String, last: Bool
  var body: some View { HStack(spacing: 7) { Txt(name, .body.weight(.medium), T.text); Txt(session, .body, T.text2).lineLimit(1); Spacer(minLength: 0) }.padding(.leading, 47).frame(height: 28).background(alignment: .leading) { TreeLines(level: 1, last: last, under: nil) } }
}

private struct TreeLeaf: View {
  let nav: Nav, row: ChatRow, name: String, more: String?
  /// what else is done there
  var jobs: TreeJobs?
  let level: Int, last: Bool, under: Bool?, on: Bool
  var body: some View {
    let left: CGFloat = level == 1 ? 47 : 69
    Hover("leaf:" + row.id) { over in
      Button { nav.words = ""; nav.go(row.id) } label: {
        HStack(spacing: 7) {
          StateMark(row: row)
          Txt(name, level == 1 ? .body.weight(.medium) : .body, on || row.unread ? T.text : level == 1 ? T.text : T.text2).lineLimit(1)
          if let more { Txt(more, .body, T.text2).lineLimit(1) }
          Spacer(minLength: 4)
          if row.unread, !on { Circle().fill(T.accent).frame(width: 8, height: 8).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
          time
        }.padding(.leading, 7).padding(.trailing, jobs == nil ? 8 : 46).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
      }.buttonStyle(RowStyle(on: on, over: over, radius: 8)).padding(.leading, left - 7).background(alignment: .leading) { TreeLines(level: level, last: last, under: under) }
        .help("\(row.body.place) · \(row.body.pane)\n\(row.body.title)\n\(row.chat.map { nav.line($0).text } ?? "")").accessibilityLabel([name, more ?? "", BodyState.words(row.body.status)].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
        .contextMenu { RowMenu(nav: nav, body_: row.body) }
        .overlay(alignment: .trailing) { if let jobs { TreeFold(jobs: jobs) } }
    }
  }
  @ViewBuilder private var time: some View {
    if case .working(_, let since) = row.chat?.state, !row.needs, RunningClock.knows(since) { RunningClock(since: since).font(Role.tiny.font).foregroundStyle(T.text2).fixedSize() }
    else if row.talked > 0 { Txt(Say.time(Date(timeIntervalSince1970: row.talked / 1000)), .tiny, T.text3).lineLimit(1).fixedSize() }
  }
}

/// "+2" and an arrow, at the end of a place that has side jobs: they come out under it
private struct TreeFold: View {
  let jobs: TreeJobs
  var body: some View {
    Hover("fold") { over in
      Button { jobs.fold() } label: { HStack(spacing: 4) { Txt("+\(jobs.count)", .tiny.weight(.medium), T.text2); Chevron(open: jobs.isOpen) }.frame(width: 38, height: 22).background(T.ink(over ? 0.09 : 0), in: .rect(cornerRadius: 6)).contentShape(Rectangle()) }
        .buttonStyle(.plain).hand().help(jobs.words).accessibilityLabel(jobs.words)
    }.padding(.trailing, 5)
  }
}

/// the lines of a tree: down from the parent, and across to this row
struct TreeLines: View {
  let level: Int, last: Bool
  /// on the second level: does the first one go on below
  let under: Bool?
  var body: some View {
    Canvas { c, z in
      func line(_ from: CGPoint, _ to: CGPoint) { var p = Path(); p.move(to: from); p.addLine(to: to); c.stroke(p, with: .color(T.ink(0.24)), lineWidth: 1) }
      let trunk: CGFloat = 23.5, twig: CGFloat = 53.5, mid = (z.height / 2).rounded() + 0.5, x = level == 1 ? trunk : twig
      if level == 2, under == true { line(CGPoint(x: trunk, y: 0), CGPoint(x: trunk, y: z.height)) }
      line(CGPoint(x: x, y: 0), CGPoint(x: x, y: last ? mid : z.height))
      line(CGPoint(x: x, y: mid), CGPoint(x: x + 14, y: mid))
    }.frame(width: 72).allowsHitTesting(false).accessibilityHidden(true)
  }
}

/// herdr's own marks: half full at work, a check when it has finished, a ring when it is free, full when it waits for the person
struct StateMark: View {
  let row: ChatRow
  private var look: (String, Color) {
    if row.needs { return ("circle.fill", T.needsDot) }
    switch row.body.status {
    case "working": return ("circle.lefthalf.filled", T.working)
    case "done": return ("checkmark", T.done)
    case "asleep": return ("moon.zzz", T.text3)
    case "waking": return ("sun.max", T.working)
    default: return ("circle", T.success)
    }
  }
  var body: some View {
    let (symbol, ink) = look, thin = symbol != "checkmark"
    Image(systemName: symbol).font(.system(size: thin ? 11 : 10, weight: thin ? .medium : .bold)).foregroundStyle(ink).frame(width: 14, height: 14)
      .accessibilityLabel(BodyState.words(row.needs ? "blocked" : row.body.status))
  }
}
