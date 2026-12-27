import OracleCore
import OracleKit
import SwiftUI

/// Whom one can talk to, in one list: what waits, the chats of lately, every oracle by name. A line is one chat, and what it says is what a
/// click opens. Nothing in it moves by itself but what waits for the person
struct ChatList: View {
  let nav: Nav
  @State private var picked = 0
  /// of all oracles only those at work
  @State private var busy = false
  var body: some View {
    let o = ListOrder(nav), working = o.all.filter { s in s.bodies.contains { $0.status == "working" && (nav.team == nil || $0.host == nav.team) } }
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        Spacer(minLength: 0)
        LayoutSwitch(nav: nav).padding(.trailing, 4)
        RoundButton(symbol: "arrow.triangle.branch", words: nav.showsJobs ? L("ซ่อนงานแยก (worktree)", "Hide side jobs (worktrees)") : L("แสดงงานแยก (worktree)", "Show side jobs (worktrees)"), size: 28, on: nav.showsJobs) { nav.showsJobs.toggle() }
        RoundButton(symbol: "sidebar.left", words: L("ซ่อนรายชื่อ ⌃⌘S", "Hide the list ⌃⌘S"), size: 30) { nav.listHidden = true }
      }.padding(.trailing, 10).frame(height: 52).background(Color.clear.dragsWindow())
      ListSearch(nav: nav, found: o.found ?? [], picked: $picked).padding(.horizontal, 12)
      HostChips(nav: nav).padding(.horizontal, 10).padding(.top, 8)
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          if let found = o.found {
            Color.clear.frame(height: 8)
            ForEach(Array(found.enumerated()), id: \.element.id) { i, r in ChatRowView(nav: nav, row: r, on: i == min(picked, found.count - 1)) }
            if found.isEmpty { Txt(L("ไม่พบ “\(nav.words)”", "Nothing for “\(nav.words)”"), .body, T.text2).padding(.horizontal, 20).padding(.vertical, 8) }
          } else {
            part(L("รอคุณตอบ", "Waiting for you"), o.needs, T.needs)
            if nav.asTree {
              if !o.all.isEmpty { heading(L("ทั้งหมด \(o.all.count)", "All \(o.all.count)"), T.text2) { only(working.count) } }
              OracleTree(nav: nav, souls: OracleTree.order(busy && !working.isEmpty ? working : o.all, nav))
            } else {
              part(L("คุยล่าสุด", "Recent"), o.recent, T.text2)
            }
            if !nav.asTree, !o.all.isEmpty {
              heading(busy && !working.isEmpty ? L("กำลังทำ \(working.count)", "At work \(working.count)") : L("ทั้งหมด \(o.all.count)", "All \(o.all.count)"), T.text2) {
                only(working.count)
              }
              ForEach(busy && !working.isEmpty ? working : o.all) { s in SoulLine(nav: nav, soul: s, on: isOpen(s, o)).id("all·" + s.id) }
            }
            if o.all.isEmpty { nobody }
          }
        }.padding(.bottom, 16)
      }
      .overlay(alignment: .bottom) { LinearGradient(colors: [T.side.opacity(0), T.side], startPoint: .top, endPoint: .bottom).frame(height: 14).allowsHitTesting(false) }
      ListLost()
      if let v = AppVersion.text { Txt(v, .tiny, T.text3).lineLimit(1).textSelection(.enabled).padding(.horizontal, 18).padding(.bottom, 9).frame(maxWidth: .infinity, alignment: .leading).help([v, AppVersion.commit].compactMap { $0 }.joined(separator: " · ")) }
    }
  }
  /// marked here only when no line further up is the open chat
  private func isOpen(_ s: Soul, _ o: ListOrder) -> Bool {
    if nav.page == .places { return nav.about == s.id }
    return s.bodies.contains { $0.chat == nav.chat } && !(o.needs + o.recent).contains { $0.id == nav.chat }
  }
  @ViewBuilder private func part(_ title: String, _ rows: [ChatRow], _ ink: Color) -> some View {
    if !rows.isEmpty {
      heading(title, ink) { EmptyView() }
      ForEach(rows) { r in ChatRowView(nav: nav, row: r, on: nav.page != .places && r.id == nav.chat).id("\(title)·\(r.id)") }
    }
  }
  /// while nobody works there is nothing to choose, and it goes back by itself
  @ViewBuilder private func only(_ n: Int) -> some View {
    if n > 0 { Button { busy.toggle() } label: { Txt(busy ? L("ดูทั้งหมด", "Show all") : L("กำลังทำ \(n)", "\(n) at work"), .small.weight(.medium), T.accentText).padding(.vertical, 3).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("ดูเฉพาะตัวที่กำลังทำงาน", "Only those at work")) }
  }
  private func heading<V: View>(_ title: String, _ ink: Color, @ViewBuilder _ side: () -> V) -> some View {
    HStack(spacing: 6) { Txt(title, .small.weight(.semibold), ink).lineLimit(1).accessibilityAddTraits(.isHeader); Spacer(minLength: 4); side() }.padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 4)
  }
  @ViewBuilder private var nobody: some View {
    if nav.store.isListed { Txt(nav.team.map { L("ไม่มีใครอยู่ที่ \($0)", "Nobody is at \($0)") } ?? L("ยังไม่มี oracle", "No oracles yet"), .body, T.text2).padding(.horizontal, 20).padding(.vertical, 12) }
    else { HStack(spacing: 8) { SpinArc(T.text2).frame(width: 14, height: 14); Txt(L("กำลังดูทุกเครื่อง", "Looking at every computer"), .body, T.text2) }.padding(.horizontal, 20).padding(.vertical, 12) }
  }
}

/// one line for each chat, or a tree of oracles and computers
private struct LayoutSwitch: View {
  let nav: Nav
  var body: some View {
    HStack(spacing: 0) {
      half("list.bullet", !nav.asTree, L("รายชื่อ: คุยล่าสุดก่อน", "List: the latest talk first")) { nav.asTree = false }
      half("list.bullet.indent", nav.asTree, L("ต้นไม้: oracle แล้วแยกตามเครื่อง", "Tree: each oracle, and the computers it is on")) { nav.asTree = true }
    }.padding(2).background(T.ink(0.06), in: .rect(cornerRadius: 8, style: .continuous))
  }
  private func half(_ symbol: String, _ on: Bool, _ words: String, _ then: @escaping () -> Void) -> some View {
    Button(action: then) {
      Image(systemName: symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(on ? T.text : T.text2).frame(width: 30, height: 22)
        .background { if on { RoundedRectangle(cornerRadius: 6, style: .continuous).fill(T.segment).shadow(color: .black.opacity(0.12), radius: 1, y: 1) } }.contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// "v26.12.27-alpha.2015", as scripts/app.sh wrote it into the app; nil in a run without a bundle
enum AppVersion {
  static let text = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, commit = Bundle.main.object(forInfoDictionaryKey: "GitCommit") as? String
}

/// one chat: who, where, and what it said to the person last
struct ChatRowView: View {
  let nav: Nav, row: ChatRow, on: Bool
  var body: some View {
    let news = row.unread && !on, place = Here.spot(row.body, row.soul), job = Here.job(row.body), where_ = job == nil ? place : Here.home(row.body)
    Hover("row:" + row.id) { over in
      Button { nav.words = ""; nav.go(row.id) } label: {
        HStack(spacing: 10) {
          RowPicture(face: Here.face(row.soul), size: 38, needs: row.needs, works: row.works, asleep: row.body.pane.isEmpty, ground: on ? T.raised : T.side)
          VStack(alignment: .leading, spacing: 0) {
            // the time goes before the place does, and of a long name only the end
            ViewThatFits(in: .horizontal) { head(where_, news, timed: true).fixedSize(horizontal: false, vertical: true); head(where_, news, timed: false); head(where_, news, timed: false, whole: false) }.frame(height: 22)
            HStack(spacing: 6) {
              if let job { Txt(job, .preview.weight(.medium), T.text).lineLimit(1).frame(maxWidth: 118, alignment: .leading).fixedSize(horizontal: true, vertical: false) }
              words(news)
              Spacer(minLength: 0)
              if news { Circle().fill(T.accent).frame(width: 9, height: 9).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
            }.frame(height: 21)
          }
        }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
      }
      .buttonStyle(RowStyle(on: on, over: over)).help("\(row.body.place) · \(row.body.pane)\n\(row.body.title)")
      .accessibilityLabel([row.soul.name, place, row.needs ? L("รอคุณตอบ", "waiting for you") : "", line.text].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
      .contextMenu { RowMenu(nav: nav, body_: row.body) }
    }.padding(.horizontal, 8)
  }
  private func head(_ place: String, _ news: Bool, timed: Bool, whole: Bool = true) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Txt(row.soul.name, .rowName.weight(news || row.needs ? .semibold : .medium), T.text).lineLimit(1).fixedSize(horizontal: whole, vertical: false)
      Txt(place, .body, T.text2).lineLimit(1).fixedSize()
      if row.pinned { Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(T.text2).accessibilityLabel(L("ปักหมุดไว้", "Pinned")) }
      Spacer(minLength: 2)
      if timed { time }
    }
  }
  @ViewBuilder private var time: some View {
    if case .working(_, let since) = row.chat?.state, !row.needs, RunningClock.knows(since) { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.text2).fixedSize() }
    else { Txt(Say.time(row.talked > 0 ? Date(timeIntervalSince1970: row.talked / 1000) : row.chat?.at), .time, T.text3).lineLimit(1).fixedSize() }
  }
  private var line: (text: String, tone: Say.Tone) { row.chat.map { nav.line($0) } ?? ("", .plain) }
  private func words(_ news: Bool) -> some View {
    let l = line
    return Group { if case .working = l.tone { CalmStep(words: l.text, role: .preview, color: T.text2) } else { Txt(l.text, news ? .preview.weight(.medium) : .preview, l.tone == .plain && news ? T.text : RowInk.tone(l.tone)).lineLimit(1) } }
  }
}

/// one oracle by its name, and the computers it is on. One that is in many places first shows them
private struct SoulLine: View {
  let nav: Nav, soul: Soul, on: Bool
  var body: some View {
    let here = soul.bodies.filter { nav.team == nil || $0.host == nav.team }, hosts = soul.hosts, many = here.count > 1
    let place = hosts.count > 2 ? L("\(hosts.count) เครื่อง", "\(hosts.count) computers") : hosts.joined(separator: " · ")
    Hover("all:" + soul.id) { over in
      Button { nav.words = ""; nav.open(soul) } label: {
        HStack(spacing: 10) {
          RowPicture(face: Here.face(soul), size: 24, needs: here.contains { $0.status == "blocked" }, works: here.contains { $0.status == "working" }, asleep: here.allSatisfy { $0.pane.isEmpty }, ground: on ? T.raised : T.side).frame(width: 38)
          Txt(soul.name, Role(14, line: 20, thai: 22), T.text).lineLimit(1)
          Spacer(minLength: 4)
          HStack(spacing: 5) {
            Txt(place, .body, T.text2).lineLimit(1).fixedSize()
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3).opacity(many ? 1 : 0).accessibilityHidden(true)
          }
        }.padding(.leading, 10).padding(.trailing, 8).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
      }.buttonStyle(RowStyle(on: on, over: over, radius: 10)).help(many ? L("มี \(here.count) แชท กดเพื่อเลือก", "\(here.count) chats, click to choose") : here.first?.place ?? "")
        .accessibilityLabel([soul.name, place, many ? L("\(here.count) แชท", "\(here.count) chats") : ""].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
        .contextMenu { if here.count == 1 { RowMenu(nav: nav, body_: here[0]) } }
    }.padding(.horizontal, 8)
  }
}

/// a face, and the one thing about it that counts: it waits (a dot), it works (a ring), it sleeps (paler). Free is no news: no mark
struct RowPicture: View {
  let face: Face, size: CGFloat, needs: Bool, works: Bool, asleep: Bool, ground: Color
  var body: some View {
    FaceView(face, size: size).opacity(asleep ? 0.5 : 1)
      .overlay { if works, !needs { SpinArc(Tint.of(face).name, width: size > 30 ? 2 : 1.5, part: 0.7).padding(size > 30 ? -3.5 : -2.5) } }
      .overlay(alignment: .bottomTrailing) { if needs { Circle().fill(T.needsDot).frame(width: size > 30 ? 10 : 8, height: size > 30 ? 10 : 8).padding(2).background(ground, in: .circle).offset(x: 3, y: 3) } }
  }
}

/// what one can do with a chat besides opening it
struct RowMenu: View {
  let nav: Nav, body_: OracleCore.Body
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let key = Talked.key(body_), pinned = nav.store.files.state.pinned.contains(key)
    Button { nav.store.toggle(pin: key) } label: { Label(pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้บนสุด", "Pin to the top"), systemImage: pinned ? "pin.slash" : "pin") }
    Button { openWindow(id: "chat", value: body_.chat) } label: { Label(L("เปิดในหน้าต่างใหม่", "Open in new window"), systemImage: "macwindow.badge.plus") }
    Button { Mac.copy("\(body_.place) \(body_.pane)") } label: { Label(L("คัดลอกที่อยู่", "Copy its place"), systemImage: "doc.on.doc") }
  }
}

/// the one search: names, computers, subjects and last words. ⌘K brings the cursor here
private struct ListSearch: View {
  @Bindable var nav: Nav
  let found: [ChatRow]
  @Binding var picked: Int
  /// a new field each time takes the cursor when it appears
  @State private var calls = 0
  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true)
      KeyField(L("ค้นหา", "Search"), text: $nav.words, size: 14, color: T.text, hint: T.text2, takesFocus: calls > 0, keys: key).id(calls).frame(height: 22)
      if nav.words.isEmpty { Keycap("⌘K").accessibilityHidden(true) } else { RoundButton(symbol: "xmark", words: L("ล้างคำค้น Esc", "Clear Esc"), size: 24) { nav.words = "" } }
    }
    .padding(.leading, 11).padding(.trailing, 7).frame(height: 36).fieldRim().background(T.inset, in: .rect(cornerRadius: 10, style: .continuous))
    .help(L("ชื่อ เครื่อง หรือเรื่องที่คุย พิมพ์หลายคำต่อกันได้", "A name, a computer or a subject, or several of them together"))
    .onChange(of: nav.words) { picked = 0 }
    .onChange(of: nav.palette, initial: true) { if nav.palette { nav.palette = false; calls += 1 } }
  }
  private func key(_ k: KeyField.Key) -> Bool {
    switch k {
    case .up: picked = max(0, min(picked, found.count - 1) - 1); return true
    case .down: picked = min(max(0, found.count - 1), picked + 1); return true
    case .take:
      guard !found.isEmpty else { return true }
      let to = found[min(picked, found.count - 1)].id
      nav.words = ""
      nav.go(to)
      return true
    case .escape: if nav.words.isEmpty { nav.focus.take() } else { nav.words = "" }; return true
    case .backspaceOnEmpty: return false
    }
  }
}

/// a computer with all its accounts
@MainActor struct PlaceHost: Identifiable {
  let id: String
  let accounts: [AccountState]
  let bodies: [OracleCore.Body]
  var needs: Bool { bodies.contains { $0.status == "blocked" } }
  /// no account there answers
  var lost: Bool { !accounts.isEmpty && accounts.allSatisfy { if case .failed = $0.answer { true } else { false } } }
  static func all() -> [PlaceHost] {
    let b = Here.board, bodies = Dictionary(grouping: b.souls.flatMap(\.bodies), by: \.host)
    var seen: Set<String> = []
    // this computer stands first (the board has it so), then the others by name
    let names = (b.accounts.map(\.host) + bodies.keys.sorted()).filter { !$0.isEmpty && seen.insert($0).inserted }
    return names.map { h in PlaceHost(id: h, accounts: b.accounts.filter { $0.host == h }, bodies: bodies[h] ?? []) }
  }
  var words: String {
    ([id] + accounts.map { a in
      if case .failed(let why) = a.answer { return L("\(a.user): ติดต่อไม่ได้ (\(why))", "\(a.user): no answer (\(why))") }
      return L("\(a.user): \(a.bodies) แชท", a.bodies == 1 ? "\(a.user): 1 chat" : "\(a.user): \(a.bodies) chats")
    }).joined(separator: "\n")
  }
}

/// only the oracles of one computer
private struct HostChips: View {
  let nav: Nav
  var body: some View {
    let hosts = PlaceHost.all()
    if hosts.count > 1 {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 2) { chip(nil); ForEach(hosts) { chip($0) } }
        menu(hosts)
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }
  private func chip(_ h: PlaceHost?) -> some View {
    let on = nav.team == h?.id, words = h?.words ?? L("ทุกเครื่อง", "Every computer")
    return Hover("host:" + (h?.id ?? "")) { over in
      Button { nav.team = on ? nil : h?.id } label: {
        HStack(spacing: 4) {
          if h?.lost == true { Image(systemName: "wifi.slash").font(.system(size: 10, weight: .medium)) }
          Text(h?.id ?? L("ทั้งหมด", "All")).font(.system(size: 13, weight: on ? .semibold : .medium))
          if h?.needs == true { Circle().fill(T.needsDot).frame(width: 6, height: 6) }
        }.foregroundStyle(on ? T.text : h?.lost == true ? T.text3 : T.text2).padding(.horizontal, 9).frame(height: 28)
          .background(T.ink(on ? 0.09 : over ? 0.05 : 0), in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().fixedSize().help(words).accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
    }
  }
  /// more computers than fit side by side
  private func menu(_ hosts: [PlaceHost]) -> some View {
    let now = nav.team ?? L("ทุกเครื่อง", "Every computer")
    return HStack(spacing: 5) { Txt(now, .body.weight(.medium), T.text).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text3) }
      .padding(.horizontal, 9).frame(height: 28).background(T.ink(0.06), in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle()).opensMenu(now, L("เลือกเครื่อง", "Choose a computer")) {
        Toggle(L("ทุกเครื่อง", "Every computer"), isOn: Binding(get: { nav.team == nil }, set: { _ in nav.team = nil }))
        Divider()
        ForEach(hosts) { h in Toggle(h.id, isOn: Binding(get: { nav.team == h.id }, set: { nav.team = $0 ? h.id : nil })) }
      }
  }
}

/// only when a computer does not answer: which one, why, and the way to the settings
private struct ListLost: View {
  var body: some View {
    let lost = PlaceHost.all().filter(\.lost)
    if !lost.isEmpty {
      Hover { over in
        SettingsLink {
          HStack(spacing: 8) {
            Image(systemName: "wifi.slash").font(.system(size: 11, weight: .medium)).foregroundStyle(T.needs).accessibilityHidden(true)
            Txt(L("\(lost.map(\.id).joined(separator: ", ")) ไม่ตอบ", "\(lost.map(\.id).joined(separator: ", ")): no answer"), .small, T.text).lineLimit(1)
            Spacer(minLength: 0)
          }.padding(.horizontal, 12).frame(minHeight: 34)
        }.buttonStyle(RowStyle(on: false, over: over)).help(lost.map(\.words).joined(separator: "\n"))
      }.padding(.horizontal, 8).padding(.bottom, 8)
    }
  }
}
