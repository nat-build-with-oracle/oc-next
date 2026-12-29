import OracleCore
import OracleKit
import SwiftUI

/// An oracle and the computers it is on, as herdr draws a repo and its worktrees. A tap on one with several chats opens or closes it
struct TreeOracle: View {
  let nav: Nav, soul: Soul
  var body: some View {
    let n = TreeNode(soul, nav)
    head(n)
    if n.isOpen { let all = Everywhere.places(soul, nav).count; if all > 1 { TreeAll(nav: nav, soul: soul, count: all) } }
    if n.isOpen { ForEach(n.spots) { p in branch(p, last: p.id == n.spots.last?.id) } }
  }
  private func head(_ n: TreeNode) -> some View {
    let many = n.rows.count > 1, alone = many ? nil : n.rows.first, on = alone.map { nav.isOpen($0.id) } ?? false
    return Button { if many { withAnimation(.snappy(duration: 0.25)) { nav.fold(n.key) } } else if let alone { nav.go(alone.id) } } label: {
      HStack(spacing: 12) {
        FaceView(Here.face(soul), size: 32).opacity(n.rows.allSatisfy { $0.body.pane.isEmpty } ? 0.5 : 1)
        Txt(soul.name, Role(17, .medium, line: 22, thai: 26), T.text).lineLimit(1).layoutPriority(1)
        // (a spacer would take half of the room that is left, and the place would be cut)
        if let alone {
          ViewThatFits(in: .horizontal) { Txt([n.spots[0].name, n.spots[0].session].filter { !$0.isEmpty }.joined(separator: "  "), .preview, T.text2).lineLimit(1).fixedSize(); Txt(n.spots[0].name, .preview, T.text2).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .trailing)
          StateMark(row: alone)
        }
        else {
          Spacer(minLength: 4)
          if !n.isOpen { if let r = n.pressing { StateMark(row: r) }; Txt(soul.hosts.count > 2 ? L("\(soul.hosts.count) เครื่อง", "\(soul.hosts.count) computers") : soul.hosts.joined(separator: " · "), .preview, T.text2).lineLimit(1) }
          Chevron(open: n.isOpen)
        }
      }.padding(.leading, 14).padding(.trailing, 14).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
    }
    .buttonStyle(.row(T.small, on: on)).padding(.horizontal, 8)
    .accessibilityLabel(([soul.name] + n.spots.map(\.name)).joined(separator: ", ")).accessibilityValue(many ? n.isOpen ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed") : "")
    .contextMenu { if let alone { RowMenu(nav: nav, row: alone) } }
  }
  /// one computer, and its side jobs a step further in. A single side job without a chat over it needs no step of its own
  @ViewBuilder private func branch(_ p: Spot, last: Bool) -> some View {
    if p.shows(nav) { full(p, last: last) } else if let r = p.front { TreeLeaf(nav: nav, row: r, name: p.name, more: p.session, jobs: TreeJobs(p, nav), level: 1, last: last, under: nil) }
  }
  @ViewBuilder private func full(_ p: Spot, last: Bool) -> some View {
    let alone = p.main == nil && p.jobs.count == 1, jobs = alone ? [] : p.jobs
    if let m = p.main { TreeLeaf(nav: nav, row: m, name: p.name, more: p.session, jobs: TreeJobs(p, nav), level: 1, last: last, under: nil) }
    else if alone { TreeLeaf(nav: nav, row: p.jobs[0], name: p.name, more: p.title(p.jobs[0]), level: 1, last: last, under: nil) }
    // a computer without a chat of its own: only side jobs hang under it
    else { HStack(spacing: 8) { Txt(p.name, .body.weight(.medium), T.text); Txt(p.session, .preview, T.text2).lineLimit(1); Spacer(minLength: 0) }.padding(.leading, 66).frame(minHeight: 40).background(alignment: .leading) { TreeLines(level: 1, last: last, under: nil) } }
    ForEach(Array(jobs.enumerated()), id: \.element.id) { j, r in TreeLeaf(nav: nav, row: r, name: p.title(r), more: nil, level: 2, last: j == jobs.count - 1, under: !last) }
  }
}

private struct TreeLeaf: View {
  let nav: Nav, row: ChatRow, name: String, more: String?
  /// what else is done there
  var jobs: TreeJobs?
  let level: Int, last: Bool, under: Bool?
  var body: some View {
    let on = nav.isOpen(row.id), left: CGFloat = level == 1 ? 56 : 82
    Button { nav.go(row.id) } label: {
      HStack(spacing: 9) {
        StateMark(row: row)
        Txt(name, level == 1 ? Role(16, .medium, line: 21, thai: 25) : .preview, T.text).lineLimit(1).layoutPriority(1)
        if let more { Txt(more, .preview, T.text2).lineLimit(1) }
        Spacer(minLength: 4)
        if row.unread, !on { Circle().fill(T.accent).frame(width: 9, height: 9).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
        RowTime(row: row, onlyTalks: true)
      }.padding(.leading, 9).padding(.trailing, jobs == nil ? 12 : 56).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
    .buttonStyle(.row(T.inner, on: on)).padding(.leading, left).padding(.trailing, 8).background(alignment: .leading) { TreeLines(level: level, last: last, under: under) }
    .accessibilityLabel([name, more ?? "", row.unread ? L("ใหม่", "new") : "", BodyState.words(row.needs ? "blocked" : row.body.status)].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
    .rowActions(nav, row)
    .overlay(alignment: .trailing) { if let jobs { TreeFold(jobs: jobs) } }
  }
}

/// "+2" and an arrow, at the end of a place that has side jobs: they come out under it
private struct TreeFold: View {
  let jobs: TreeJobs
  var body: some View {
    Button { withAnimation(.snappy(duration: 0.25)) { jobs.fold() } } label: { HStack(spacing: 5) { Txt("+\(jobs.count)", .small.weight(.medium), T.text2); Chevron(open: jobs.isOpen) }.frame(width: 52, height: 44).contentShape(Rectangle()) }
      .buttonStyle(.plain).padding(.trailing, 8).accessibilityLabel(jobs.words)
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
      let trunk: CGFloat = 38.5, twig: CGFloat = 73.5, mid = (z.height / 2).rounded() + 0.5, x = level == 1 ? trunk : twig
      if level == 2, under == true { line(CGPoint(x: trunk, y: 0), CGPoint(x: trunk, y: z.height)) }
      line(CGPoint(x: x, y: 0), CGPoint(x: x, y: last ? mid : z.height))
      line(CGPoint(x: x, y: mid), CGPoint(x: x + 18, y: mid))
    }.frame(width: 96).allowsHitTesting(false).accessibilityHidden(true)
  }
}
