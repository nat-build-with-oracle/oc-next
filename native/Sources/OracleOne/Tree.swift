import OracleCore
import OracleKit
import SwiftUI

/// where an oracle is, on one computer in one account: the chat in its own folder, and its side jobs there
@MainActor struct Spot: Identifiable {
  let id: String
  /// "garden", "garden ada"
  let name: String
  let host: String
  let session: String
  /// the chat in the oracle's own folder; nil where there are side jobs only
  var main: ChatRow?
  var jobs: [ChatRow] = []
  var rows: [ChatRow] { (main.map { [$0] } ?? []) + jobs }
  /// the one that speaks for this place where side jobs are not told: the main chat, else the one that was talked to last
  var front: ChatRow? { main ?? jobs.max { $0.talked < $1.talked } }

  /// this computer first, then the others by name; on each one's own account first
  static func all(_ s: Soul, _ nav: Nav, on host: String? = nil) -> [Spot] {
    var out: [Spot] = []
    for b in s.bodies where host == nil || b.host == host {
      let r = ChatRow(s, b, nav), key = b.pane.isEmpty ? "\(b.host)/asleep" : b.place, own = b.worktree == nil
      let i = out.firstIndex { $0.id == key } ?? { out.append(Spot(id: key, name: Here.home(b), host: b.host, session: b.hsession)); return out.count - 1 }()
      if own, out[i].main == nil { out[i].main = r } else { out[i].jobs.append(r) }
    }
    let here = Here.board.accounts.first { $0.account.isHere }?.host
    return out.enumerated().sorted { ($0.element.host == here ? 0 : 1, $0.element.host, $0.offset) < ($1.element.host == here ? 0 : 1, $1.element.host, $1.offset) }.map(\.element)
  }
  /// what a chat is called under its computer. Two in one folder: by what the terminal says it is about, and the pane only where nothing
  /// else tells them apart
  func title(_ r: ChatRow) -> String {
    func own(_ x: ChatRow) -> String { Here.job(x.body) ?? L("แชทหลัก", "Main chat") }
    func called(_ x: ChatRow) -> String { rows.contains { $0.id != x.id && own($0) == own(x) } && x.body.title.contains(" ") ? x.body.title : own(x) }
    // the very same talk, open a second time
    if r.body.isTwin, r.id != main?.id { return L("แชทเดียวกัน · \(r.body.pane)", "Same chat · \(r.body.pane)") }
    let mine = called(r)
    return rows.contains { $0.id != r.id && called($0) == mine } ? "\(mine) · \(r.body.name ?? r.body.pane)" : mine
  }
}

/// Every oracle once, and under it the computers it is on, as herdr draws a repo and its worktrees: the branches are places here. The ones
/// one talked with last stand on top
struct OracleTree: View {
  let nav: Nav, souls: [Soul]
  var body: some View {
    ForEach(souls) { s in TreeOracle(nav: nav, soul: s).id("tree·" + s.id) }
  }
  /// newest talk first, then by name
  static func order(_ souls: [Soul], _ nav: Nav) -> [Soul] {
    var last: [String: Double] = [:]
    for s in souls { for b in s.bodies where nav.team == nil || b.host == nav.team { last[s.id] = max(last[s.id] ?? 0, Talked.shared.time(b, nav.store.chat(b.chat), in: s)) } }
    return souls.sorted { a, b in
      let x = last[a.id] ?? 0, y = last[b.id] ?? 0
      return x != y ? x > y : a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
  }
}

private struct TreeOracle: View {
  let nav: Nav, soul: Soul
  var body: some View {
    let spots = Spot.all(soul, nav, on: nav.team), rows: [ChatRow] = nav.showsJobs ? spots.flatMap(\.rows) : spots.compactMap(\.front), lately = isLately(rows), key = "tree:\(soul.id):\(lately)"
    // open where something goes on, until somebody says otherwise
    let open: Bool = rows.count > 1 && lately != nav.isFolded(key)
    VStack(spacing: 0) {
      Hover("tree:" + soul.id) { over in head(spots, rows, open: open, key: key, over: over) }
      if open {
        ForEach(spots) { p in branch(p, last: p.id == spots.last?.id) }
        Color.clear.frame(height: 6)
      }
    }.padding(.horizontal, 8)
  }
  private func isLately(_ rows: [ChatRow]) -> Bool {
    let since = (Date.now.timeIntervalSince1970 - 2 * 86_400) * 1000
    return rows.contains { $0.needs || $0.works || $0.talked > since }
  }
  private func head(_ spots: [Spot], _ rows: [ChatRow], open: Bool, key: String, over: Bool) -> some View {
    let many = rows.count > 1, words: [String] = [soul.name] + spots.map(\.name)
    return Button { if many { nav.fold(key) } else if let r = rows.first { nav.go(r.id) } } label: { TreeHead(soul: soul, spots: spots, rows: rows, open: open) }
      .buttonStyle(RowStyle(on: !many && isOpen(rows.first), over: over, radius: 10))
      .help(many ? L("มี \(rows.count) แชท", "\(rows.count) chats") : rows.first?.body.place ?? "").accessibilityLabel(words.joined(separator: ", "))
      .contextMenu { if !many, let r = rows.first { RowMenu(nav: nav, body_: r.body) } }
  }
  private func isOpen(_ r: ChatRow?) -> Bool { r?.id == nav.chat && nav.page != .places }
  /// one computer, and its side jobs a step further in. A single side job without a chat over it needs no step of its own
  @ViewBuilder private func branch(_ p: Spot, last: Bool) -> some View {
    if nav.showsJobs { full(p, last: last) } else if let r = p.front { TreeLeaf(nav: nav, row: r, name: p.name, more: p.session, hidden: p.rows.count - 1, level: 1, last: last, under: nil, on: isOpen(r)) }
  }
  @ViewBuilder private func full(_ p: Spot, last: Bool) -> some View {
    let alone = p.main == nil && p.jobs.count == 1, jobs = alone ? [] : p.jobs
    if let m = p.main { TreeLeaf(nav: nav, row: m, name: p.name, more: p.session, level: 1, last: last, under: nil, on: isOpen(m)) }
    else if alone { TreeLeaf(nav: nav, row: p.jobs[0], name: p.name, more: p.title(p.jobs[0]), level: 1, last: last, under: nil, on: isOpen(p.jobs[0])) }
    else { TreeStem(name: p.name, session: p.session, last: last) }
    ForEach(Array(jobs.enumerated()), id: \.element.id) { j, r in TreeLeaf(nav: nav, row: r, name: p.title(r), more: nil, level: 2, last: j == jobs.count - 1, under: !last, on: isOpen(r)) }
  }
}

/// the oracle itself. Folded, the most pressing thing under it still shows
private struct TreeHead: View {
  let soul: Soul, spots: [Spot], rows: [ChatRow], open: Bool
  var body: some View {
    HStack(spacing: 10) {
      FaceView(Here.face(soul), size: 26).opacity(rows.allSatisfy { $0.body.pane.isEmpty } ? 0.5 : 1)
      Txt(soul.name, Role(14.5, .medium, line: 20, thai: 22), T.text).lineLimit(1).layoutPriority(1)
      Spacer(minLength: 4)
      if rows.count > 1 {
        if !open {
          if let r = pressing { StateMark(row: r) }
          Txt(places, .body, T.text2).lineLimit(1).fixedSize()
        }
        Chevron(open: open)
      } else if let r = rows.first {
        Txt(alone(r), .body, T.text2).lineLimit(1)
        StateMark(row: r)
      }
    }.padding(.leading, 10).padding(.trailing, 8).frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
  }
  private var pressing: ChatRow? { rows.first(where: \.needs) ?? rows.first(where: \.works) ?? rows.first(where: \.unread) }
  private var places: String { soul.hosts.count > 2 ? L("\(soul.hosts.count) เครื่อง", "\(soul.hosts.count) computers") : soul.hosts.joined(separator: " · ") }
  private func alone(_ r: ChatRow) -> String { [spots[0].name, spots[0].session].filter { !$0.isEmpty }.joined(separator: "  ") }
}

/// a computer without a chat of its own: only side jobs hang under it
private struct TreeStem: View {
  let name: String, session: String, last: Bool
  var body: some View { HStack(spacing: 7) { Txt(name, .body.weight(.medium), T.text); Txt(session, .body, T.text2).lineLimit(1); Spacer(minLength: 0) }.padding(.leading, 47).frame(height: 28).background(alignment: .leading) { TreeLines(level: 1, last: last, under: nil) } }
}

private struct TreeLeaf: View {
  let nav: Nav, row: ChatRow, name: String, more: String?
  /// so many side jobs are there and not told
  var hidden = 0
  let level: Int, last: Bool, under: Bool?, on: Bool
  var body: some View {
    let left: CGFloat = level == 1 ? 47 : 69
    Hover("leaf:" + row.id) { over in
      Button { nav.words = ""; nav.go(row.id) } label: {
        HStack(spacing: 7) {
          StateMark(row: row)
          Txt(name, level == 1 ? .body.weight(.medium) : .body, on || row.unread ? T.text : level == 1 ? T.text : T.text2).lineLimit(1)
          if let more { Txt(more, .body, T.text2).lineLimit(1) }
          if hidden > 0 { Txt("+\(hidden)", .tiny, T.text3).fixedSize().help(L("มีงานแยกอีก \(hidden)", hidden == 1 ? "and 1 side job" : "and \(hidden) side jobs")) }
          Spacer(minLength: 4)
          if row.unread, !on { Circle().fill(T.accent).frame(width: 8, height: 8).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
          time
        }.padding(.leading, 7).padding(.trailing, 8).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
      }.buttonStyle(RowStyle(on: on, over: over, radius: 8)).padding(.leading, left - 7).background(alignment: .leading) { TreeLines(level: level, last: last, under: under) }
        .help("\(row.body.place) · \(row.body.pane)\n\(row.body.title)\n\(row.chat.map { nav.line($0).text } ?? "")").accessibilityLabel([name, more ?? "", BodyState.words(row.body.status)].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
        .contextMenu { RowMenu(nav: nav, body_: row.body) }
    }
  }
  @ViewBuilder private var time: some View {
    if case .working(_, let since) = row.chat?.state, !row.needs, RunningClock.knows(since) { RunningClock(since: since).font(Role.tiny.font).foregroundStyle(T.text2).fixedSize() }
    else if row.talked > 0 { Txt(Say.time(Date(timeIntervalSince1970: row.talked / 1000)), .tiny, T.text3).lineLimit(1).fixedSize() }
  }
}

/// the lines of a tree: down from the parent, and across to this row
private struct TreeLines: View {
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
    default: return ("circle", T.success)
    }
  }
  var body: some View {
    let (symbol, ink) = look, thin = symbol != "checkmark"
    Image(systemName: symbol).font(.system(size: thin ? 11 : 10, weight: thin ? .medium : .bold)).foregroundStyle(ink).frame(width: 14, height: 14)
      .accessibilityLabel(BodyState.words(row.needs ? "blocked" : row.body.status))
  }
}
