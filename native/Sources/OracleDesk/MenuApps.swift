import OracleCore
import OracleKit
import SwiftUI

// The apps in the menu of an oracle (docs/plan-plugins.md, "In the menu of an oracle"): which ones stand there, the word at the right of each, and what opens in the same card. Words that an
// app offers are sent by our own button, into the chat that the button names, exactly as they stood there. No plugin hears of it.

extension Desk {
  /// Those made for any oracle, in the person's order; then what this one has made or feeds. Never one that was put away
  func packs(for soul: String) -> [Pack] {
    let on = packs.filter { p in p.plugin.map { $0.state == .on && places.placed[p.id] != false } ?? false }, any = on.filter { $0.plugin!.places.contains(.oracle) }, isIts = { (p: Pack) in p.plugin!.maker == soul || p.plugin!.fed?.by == soul }
    return any + on.filter { p in !p.plugin!.places.contains(.oracle) && isIts(p) && !p.plugin!.places.isEmpty }
  }
  /// under ours: up to four of them, More for the others, and the way to one more
  func menuApps(_ o: OracleMenu.Open) -> [MenuRow] {
    // (who stands in the ring is first here too, in the same order: the head of an open chat brings this list and no ring, and there Bud was under More. Nat, 2 Jan 2027)
    let own = packs(for: soul(o.session)), first = ringed(own), all = first + own.filter { p in !first.contains { $0.id == p.id } }, some = menu.isLong || all.count <= OracleMenu.mostApps + 1 ? all[...] : all.prefix(OracleMenu.mostApps)
    return some.map { MenuRow(what: .app($0.id), name: $0.name, symbol: $0.symbol) }
      + (some.count < all.count ? [MenuRow(what: .more, name: L("เพิ่มเติม", "More"), symbol: "ellipsis", value: "\(all.count - some.count)")] : [])
      + [MenuRow(what: .add, name: L("เพิ่มแอป…", "Add an app…"), symbol: "plus")]
  }
  /// (a time in it goes on by itself only when the menu is drawn anew: it is open for seconds)
  func menuValue(_ id: String) -> (String, Color)? { shelf.lines[id]?.parts?.short(.now).map { ($0.words, $0.ink.map { T.parts.ink($0).words } ?? T.text2) } }
  /// all lines are asked at once when the menu opens
  func asksLines(_ o: OracleMenu.Open) { Task { await shelf.asks(lines: packs(for: soul(o.session)), of: o.session.chat) { [menu] in menu.open?.id == o.id } } }

  /// what one says to an oracle to have one made for this one
  func asksForApp(_ o: OracleMenu.Open) {
    let find = AppFind.one
    show(.apps)
    find.whose = names[o.session.id] ?? o.session.soul
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { find.asksForOne = true }
  }
  // ── reminders ──
  func bell(_ s: Session) -> PluginBell? { shelf.bells.isEmpty ? nil : shelf.bells.first { $0.chat == s.chat } }
  /// the most pressing one of this oracle, at whichever of its places
  func bell(of b: Busy) -> PluginBell? { shelf.bells.isEmpty ? nil : shelf.bells.filter { $0.soul == b.id }.max { ($0.remind.isDue ? 1 : 0) < ($1.remind.isDue ? 1 : 0) } }
  var due: [PluginBell] { shelf.bells.filter(\.remind.isDue) }
  /// Whoever is due stands first at work, also one that rests, until one looks at it
  /// still: a pointer is on the line, and nobody comes to the front under it who was not there already
  func reminded(_ line: [Busy], still: Bool) -> [Busy] {
    let due = still ? due.filter { inFrontDue.contains($0.soul) } : due
    inFrontDue = Set(due.map(\.soul))
    guard !due.isEmpty else { return line }
    var first: [Busy] = []
    for d in due where !first.contains(where: { $0.id == d.soul }) {
      if let b = line.first(where: { $0.id == d.soul }) { first.append(b) }
      else { for m in machines { if let s = m.sessions.first(where: { $0.chat == d.chat }) { first.append(Busy(id: d.soul, all: [Placed(session: s, machine: m)])); break } } }
    }
    let ids = Set(first.map(\.id))
    return first + line.filter { !ids.contains($0.id) }
  }
  /// the person looks at it: that was it
  func hears(_ s: Session) { let k = soul(s); if shelf.bells.contains(where: { $0.soul == k && $0.remind.isDue }) { shelf.heard(k) } }
}

/// what an app shows about the one whose menu is open, in the same card, with the way back
struct MenuApp: View {
  let desk: Desk, o: OracleMenu.Open, id: String, face: Face
  @State private var going: String?
  @State private var gone: String?
  @State private var problem: String?
  @State private var isLate = false
  /// all of it is seen: there is nothing to scroll
  @State private var isShort = false
  var body: some View {
    let p = desk.pack(id), seen = desk.shelf.opened[id], isOwn = p?.plugin?.places.contains(.oracle) == true
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 9) {
        Button { desk.menu.show(nil) } label: { Image(systemName: "chevron.left").font(.system(size: Hand.hasTouch ? 16 : 13, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.hasTouch ? 34 : 24, height: Hand.hasTouch ? 44 : 28).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("กลับ", "Back"))
        if let p { PackIcon(p.symbol, p.colour, size: Hand.hasTouch ? 30 : 24); Txt(p.name, .crew, T.text).lineLimit(1) }
        Spacer(minLength: 6)
        MenuFace(face: face, mood: Mood(now), size: Hand.hasTouch ? 26 : 22)
      }.padding(.leading, 2).padding(.trailing, 8).padding(.vertical, 6).modifier(MenuSlides(menu: desk.menu, grip: true))
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if let parts = seen?.parts, !parts.parts.isEmpty {
            PartsMenu(parts, look: T.parts, line: Hand.deed, saying: saying, agent: { desk.agent($0, in: seen) }, types: { desk.menu.types = $0 }) { does($0) }
          } else if let s = seen?.stopped { said(L("หยุดอยู่: ", "It has stopped: ") + Say.stopped(s)) }
          else if seen != nil { said(L("ตอนนี้ไม่มีอะไร", "Nothing now")) }
          else if isLate { said(L("Oracle One ไม่ตอบ", "Oracle One does not answer")) } else { Color.clear.frame(height: Hand.deed * 2) }
          // (one that has a page of its own is opened from here)
          if !isOwn, let page = p?.page { Button { desk.menu.close(); desk.show(page) } label: { HStack(spacing: 6) { Text(L("เปิดหน้าของมัน", "Open its page")); Image(systemName: "arrow.up.forward").font(.system(size: 11, weight: .bold)) }.frame(maxWidth: .infinity) }.buttonStyle(Pill(height: Hand.deed + 4)).padding(.horizontal, 8).padding(.top, 12) }
        }.frame(maxWidth: .infinity, alignment: .leading).thinScrollers()
      }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.never)
        .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height <= $0.containerSize.height + 1 } action: { isShort = $1 }.modifier(MenuSlides(menu: desk.menu, isOn: isShort))
      HStack { Txt(AppSign.mark(id), Role(11.5, line: 16, thai: 18), T.text3).lineLimit(1); Spacer(minLength: 8); if !isOwn, let f = p?.plugin?.fed { Txt(Desk.ago(Double(f.at) * 1000), Role(11.5, line: 16, thai: 18), T.text3) } }.padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 5).modifier(MenuSlides(menu: desk.menu))
    }.padding(6)
      .task(id: id) { await desk.shelf.opens(id, isOwn: isOwn, of: o.session.chat); try? await Task.sleep(for: .seconds(1)); isLate = !Task.isCancelled }
  }
  /// as the board knows it at this moment: it may have asked something since the menu came up
  private var now: Session { desk.reach.board.body(o.session.chat) ?? o.session }
  private func said(_ words: String) -> some View { Txt(words, .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10).padding(.vertical, 10) }
  private var saying: PartsSaying {
    let asks: (String, () -> Void)? = Mood(now) == .needs ? (L("ตอบคำถามก่อน", "Answer it first"), { desk.menu.close(); desk.seek = nil; desk.read(o.session) }) : nil
    return PartsSaying(title: L("ส่งให้ \(desk.addressed(o))", "Send to \(desk.addressed(o))"), asks: asks, going: going, gone: gone, problem: problem) { send($0) }
  }
  /// The same way as from its chat. It is told for a moment, and the menu goes
  private func send(_ words: String) {
    guard going == nil, gone == nil, desk.menu.isUp, Mood(now) != .needs else { return }
    (going, problem) = (words, nil)
    Task {
      do {
        try await desk.reach.type(words, files: [], into: o.session.id)
        desk.files.wrote(to: o.session)
        (going, gone) = (nil, words)
        try? await Task.sleep(for: .seconds(0.9))
        if desk.menu.open?.id == o.id { desk.menu.close(); desk.seek = nil }
      } catch { (going, problem) = (nil, Say.problem((error as? PurrError)?.message ?? error.localizedDescription)) }
    }
  }
  private func does(_ d: PartsDeed) {
    switch d {
    case .press(let p, let v): Task { await desk.shelf.press(id, of: o.session.chat, isOwn: desk.pack(id)?.plugin?.places.contains(.oracle) == true, p, v, desk) }
    case .open(let a): if let w = desk.shelf.opened[id]?.who.first(where: { $0.id == a }), let s = desk.reach.board.body(w.chat) { desk.menu.close(); desk.look(s) }
    }
  }
}
