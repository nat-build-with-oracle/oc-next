import OracleCore
import OracleKit
import SwiftUI

/// one row for each oracle, wherever it lives; its places stand in the row
struct SoulList: View {
  let nav: Nav
  /// the rail had no room: choose the computer here
  var placeMenu = false
  @State private var picked = 0
  var body: some View {
    let parts = SoulOrder.parts(nav), found = parts.flatMap(\.rows)
    VStack(spacing: 0) {
      HStack(spacing: 2) {
        if placeMenu { PlaceMenu(nav: nav).padding(.leading, 78) }
        Spacer(minLength: 0)
        RoundButton(symbol: "sidebar.left", words: L("ซ่อนรายชื่อ ⌃⌘S", "Hide the list ⌃⌘S"), size: 32) { nav.listHidden = true }
      }.padding(.trailing, 10).frame(height: 52).background(Color.clear.dragsWindow())
      SoulSearch(nav: nav, found: found, picked: $picked).padding(.horizontal, 12).padding(.bottom, 6)
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 2) {
          ForEach(parts) { p in
            if !p.title.isEmpty { heading(p) }
            if !nav.isFolded("souls:" + p.id) || p.id == "found" || p.id == "needs" {
              ForEach(p.rows) { r in SoulRowView(nav: nav, row: r, on: p.id == "found" ? r.id == found[min(picked, found.count - 1)].id : isOpen(r))
                // a lazy stack may else show the row as it was in another part of the list, or with fewer places
                .id("\(p.id)·\(r.id)·\(r.soul.bodies.count)") }
            }
          }
          if found.isEmpty { empty }
        }.padding(.horizontal, 8).padding(.bottom, 14)
      }
      .onHover { SoulKeeper.shared.over = $0 }
      .overlay(alignment: .bottom) { LinearGradient(colors: [T.side.opacity(0), T.side], startPoint: .top, endPoint: .bottom).frame(height: 14).allowsHitTesting(false) }
      SoulFoot(nav: nav)
    }
  }
  private func isOpen(_ r: SoulRow) -> Bool { nav.page == .chat && r.soul.bodies.contains { $0.chat == nav.chat } }
  private func heading(_ p: SoulOrder.Part) -> some View {
    let folded = nav.isFolded("souls:" + p.id), fixed = p.id == "needs"
    return Button { if !fixed { nav.fold("souls:" + p.id) } } label: {
      HStack(spacing: 6) {
        Txt(p.title, .body, fixed ? T.needs : T.text2).lineLimit(1)
        if !fixed { Chevron(open: !folded) }
        Spacer(minLength: 4)
        Text("\(p.rows.count)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text3)
      }.padding(.leading, 12).padding(.trailing, 10).frame(minHeight: 30).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().allowsHitTesting(!fixed).accessibilityLabel("\(p.title) (\(p.rows.count))").padding(.top, 6)
  }
  @ViewBuilder private var empty: some View {
    if !nav.words.isEmpty { Txt(L("ไม่พบ “\(nav.words)”", "Nothing for “\(nav.words)”"), .body, T.text2).padding(12) }
    else if nav.store.isListed { Txt(nav.team == nil ? L("ยังไม่มี oracle", "No oracles yet") : L("ไม่มีใครอยู่ที่ \(nav.team!)", "Nobody is at \(nav.team!)"), .body, T.text2).padding(12) }
    else { HStack(spacing: 8) { SpinArc(T.text2).frame(width: 14, height: 14); Txt(L("กำลังดูทุกเครื่อง", "Looking at every computer"), .body, T.text2) }.padding(12) }
  }
}

private struct SoulRowView: View {
  let nav: Nav, row: SoulRow, on: Bool
  var body: some View {
    let s = row.soul, front = SoulKeeper.shared.front(row, nav.team), line = row.chat.map { nav.line($0) }
    Hover("soul:" + s.id) { over in
      Button { nav.words = ""; nav.go(front.chat) } label: {
        HStack(alignment: .top, spacing: 10) {
          SoulFace(row: row, ground: on ? T.raised : T.side)
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
              Txt(s.name, .name.weight(row.unread > 0 ? .semibold : .medium), T.text).lineLimit(1).layoutPriority(1)
              if row.pinned { Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(T.text2).accessibilityLabel(L("ปักหมุดไว้", "Pinned")) }
              // who lives in one place has it beside the name; more than one get a line of their own
              if s.bodies.count == 1 { Txt(s.bodies[0].host, .small, T.text2).lineLimit(1) }
              Spacer(minLength: 4)
              if case .working(_, let since) = row.chat?.state, row.chat?.needsYou != true { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text2).fixedSize() }
              else if row.body.changed > 0 { Txt(Say.time(Date(timeIntervalSince1970: row.body.changed / 1000)), .time, on ? T.text2 : T.text3).lineLimit(1).fixedSize() }
            }.frame(minHeight: 21)
            HStack(spacing: 6) {
              words(line).lineLimit(1)
              Spacer(minLength: 0)
              if row.unread > 0 { CountBadge(row.unread) }
            }.frame(minHeight: 20)
            if s.bodies.count > 1 { HostChips(soul: s).padding(.top, 3) }
          }
        }.padding(.leading, 12).padding(.trailing, 10).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
      }
      .buttonStyle(RowStyle(on: on, over: over)).help(([s.id] + s.bodies.map { "\($0.place) · \(BodyDot.words($0.status))" }).joined(separator: "\n"))
      .accessibilityLabel([s.name, s.hosts.joined(separator: " "), row.needs ? L("รอคุณตอบ", "waiting for you") : "", line?.text ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
      .contextMenu {
        Section(L("เปิดร่างที่", "Open the body at")) { ForEach(s.bodies) { b in Button("\(b.place)\(b.worktree.map { " · " + $0 } ?? "") · \(BodyDot.words(b.status))") { nav.go(b.chat) } } }
        Divider()
        Button { nav.store.toggle(pin: "soul:" + s.id) } label: { Label(row.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้บนสุด", "Pin to the top"), systemImage: row.pinned ? "pin.slash" : "pin") }
      }
    }
  }
  @ViewBuilder private func words(_ line: (text: String, tone: Say.Tone)?) -> some View {
    if let line, !line.text.isEmpty {
      if case .working = line.tone { CalmStep(words: line.text, role: .preview, color: T.text2) } else { Txt(line.text, .preview, RowInk.tone(line.tone)) }
    } else { Txt(row.body.title, .preview, T.text2) }
  }
}

/// the face of a soul, with the most pressing thing any of its bodies says
struct SoulFace: View {
  let row: SoulRow
  var size: CGFloat = 36
  var ground: Color = T.side
  var body: some View {
    let f = Here.face(row.soul), asleep = row.soul.bodies.allSatisfy { $0.status == "asleep" }
    FaceView(f, size: size).opacity(asleep ? 0.6 : 1)
      .overlay { if row.works, !row.needs { SpinArc(Tint.of(f).name, width: 2, part: 0.7).padding(-3.5) } }
      .overlay(alignment: .bottomTrailing) { if row.needs || !(row.works || asleep) { Circle().fill(row.needs ? T.needs : T.success).frame(width: 10, height: 10).padding(2).background(ground, in: .circle).offset(x: 3, y: 3) } }
      .padding(.top, 2)
  }
}

/// "m5 2 · black · white": where it lives, and how each one is
private struct HostChips: View {
  let soul: Soul
  var body: some View {
    ViewThatFits(in: .horizontal) { chips(9); chips(4); chips(3); chips(2); chips(1) }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func chips(_ most: Int) -> some View {
    let by = Dictionary(grouping: soul.bodies, by: \.host)
    return HStack(spacing: 4) {
      ForEach(soul.hosts.prefix(most), id: \.self) { h in
        let all = by[h] ?? [], most = ["blocked", "working"].first { s in all.contains { $0.status == s } } ?? all.first { $0.status != "asleep" }?.status ?? "asleep"
        HStack(spacing: 4) {
          BodyDot(status: most)
          Text(h).font(.system(size: 11)).foregroundStyle(T.text)
          if all.count > 1 { Text("\(all.count)").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(T.text2) }
        }.padding(.horizontal, 7).frame(height: 20).background(T.ink(0.06), in: .capsule).fixedSize()
      }
      if soul.hosts.count > most { Text("+\(soul.hosts.count - most)").font(.system(size: 11)).foregroundStyle(T.text2).fixedSize() }
    }
  }
}

private struct SoulSearch: View {
  @Bindable var nav: Nav
  let found: [SoulRow]
  @Binding var picked: Int
  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true)
      KeyField(L("ค้นหาชื่อ เครื่อง หรือเรื่อง", "Name, computer or subject"), text: $nav.words, size: 13, color: T.text, hint: T.text2, takesFocus: false, keys: key).frame(height: 22)
      if nav.words.isEmpty { Button { nav.palette = true } label: { Keycap("⌘K").frame(minWidth: 28, minHeight: 24).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("ค้นหาและสั่งงาน", "Search and commands")).accessibilityLabel(L("ค้นหาและสั่งงาน", "Search and commands")) }
      else { RoundButton(symbol: "xmark", words: L("ล้างคำค้น", "Clear"), size: 24) { nav.words = "" } }
    }
    .padding(.leading, 10).padding(.trailing, 5).frame(height: 34).fieldRim().background(T.inset, in: .rect(cornerRadius: 9, style: .continuous))
    .onChange(of: nav.words) { picked = 0 }
  }
  private func key(_ k: KeyField.Key) -> Bool {
    switch k {
    case .up: picked = max(0, min(picked, found.count - 1) - 1); return true
    case .down: picked = min(max(0, found.count - 1), picked + 1); return true
    case .take:
      guard !found.isEmpty else { return true }
      let to = SoulKeeper.shared.front(found[min(picked, found.count - 1)], nav.team).chat
      nav.words = ""
      nav.go(to)
      return true
    case .escape: if nav.words.isEmpty { nav.focus.take() } else { nav.words = "" }; return true
    case .backspaceOnEmpty: return false
    }
  }
}

/// how many there are, which computer does not answer, and the settings
private struct SoulFoot: View {
  let nav: Nav
  var body: some View {
    let b = Here.board, lost = b.accounts.filter { if case .failed = $0.answer { true } else { false } }, bodies = b.souls.reduce(0) { $0 + $1.bodies.count }
    HStack(spacing: 8) {
      if lost.isEmpty { Txt(L("\(b.souls.count) oracle · \(bodies) ร่าง", "\(b.souls.count) oracles · \(bodies) bodies"), .small, T.text2).lineLimit(1) }
      else {
        Image(systemName: "wifi.slash").font(.system(size: 11, weight: .medium)).foregroundStyle(T.needs).accessibilityHidden(true)
        Txt(L("\(lost.map(\.host).joined(separator: ", ")) ไม่ตอบ", "\(lost.map(\.host).joined(separator: ", ")): no answer"), .small, T.text).lineLimit(1)
      }
      Spacer(minLength: 0)
      Hover("settings-button") { over in
        SettingsLink { Image(systemName: "gearshape").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 36, height: 36) }
          .buttonStyle(RowStyle(on: false, over: over)).help(L("ตั้งค่า ⌘,", "Settings ⌘,")).accessibilityLabel(L("ตั้งค่า", "Settings"))
      }
    }.padding(.leading, 20).padding(.trailing, 8).padding(.vertical, 6).help(lost.map { a in if case .failed(let why) = a.answer { "\(a.user)@\(a.host): \(why)" } else { "" } }.joined(separator: "\n"))
  }
}
