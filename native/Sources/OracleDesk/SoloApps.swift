import OracleCore
import OracleKit
import SwiftUI

// Plugins in an oracle's own app: the same ones that Oracle Desk has, run by the Oracle One of the Mac, allowed once for all. A plugin that is made for the menu of an oracle stands here about this oracle; one with a
// page brings its page. They are lines in the menu at the side (SoloSide.swift), and a part of its home where that is not there.

extension Desk {
  /// Those that have something to show here: first what speaks of this oracle, in the order of its menu, then what has a page
  func ownApps(_ s: Session) -> [Pack] {
    let its = packs(for: soul(s)), first = ringed(its), some = first + its.filter { p in !first.contains { $0.id == p.id } }
    return some + packs.filter { p in p.isPlaced && p.plugin != nil && p.page != nil && !some.contains { $0.id == p.id } }
  }
  /// and what there is beside them: not allowed yet, switched off, or put away. (A figure that walks over the screen of the Mac has nothing to say here)
  func otherApps(_ s: Session) -> [Pack] {
    let on = Set(ownApps(s).map(\.id))
    return packs.filter { p in p.plugin.map { $0.places.contains { $0 == .oracle || $0 == .page || $0 == .tile } } ?? false && !on.contains(p.id) }
  }
}

/// the part "Apps" of its home: all of them, or the one that is open
struct SoloApps: View {
  let desk: Desk, w: Watch, s: Session, name: String
  var body: some View {
    let mine = desk.ownApps(s), rest = desk.otherApps(s)
    if let id = w.homeApp, let p = mine.first(where: { $0.id == id }) { SoloApp(desk: desk, w: w, s: s, name: name, p: p).id(id + " " + s.id) } else {
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          ForEach(mine) { p in line(p, .on) { w.homeApp = p.id } button: { Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(T.text2) } }
          if !rest.isEmpty {
            Txt(L("ยังไม่ได้ใช้", "Not in use"), .small.weight(.semibold), T.text2).padding(.horizontal, 12).padding(.top, mine.isEmpty ? 4 : 18).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            ForEach(rest) { p in
              line(p, p.waits ? .waits : .shelf) { activates(p) } button: { Text(L("เปิดใช้", "Activate")).font(Role.small.weight(.semibold).font).foregroundStyle(T.text).padding(.horizontal, 14).frame(height: Hand.hasTouch ? 38 : 28).background(T.ink(0.08), in: .capsule) }
            }
          }
          if !desk.shelf.isKnown || desk.shelf.all.isEmpty { said(desk.shelf.isAlone ? L("Oracle One ไม่ตอบ มันเป็นตัวที่รันปลั๊กอิน เปิดไว้บน Mac", "Oracle One does not answer. It runs the plugins: open it on your Mac") : L("กำลังดูว่ามีแอปอะไร", "Looking what there is")) }
          asks
        }.padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 20)
      }
    }
  }
  /// Allowed once by a press on the card of Oracle One, or only put back where it was. Nothing is allowed from here
  private func activates(_ p: Pack) {
    if let g = p.plugin, g.state == .on, g.next == nil { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.place(p.id, true) } } else { desk.askedApp = p.id; desk.shelf.open(p.id, at: nil) }
  }
  private func line(_ p: Pack, _ state: PackIcon.State, _ then: @escaping () -> Void, @ViewBuilder button: @escaping () -> some View) -> some View {
    Hover("app:" + p.id) { over in
      Button(action: then) {
        HStack(spacing: 14) {
          PackIcon(p.symbol, p.colour, size: 44, state: state, badge: p.badge, ground: T.float)
          VStack(alignment: .leading, spacing: 1) { Txt(p.name, .row, T.text).lineLimit(1); if !p.about.isEmpty { Txt(p.about, .small, T.text2).lineLimit(2).multilineTextAlignment(.leading) } }
          Spacer(minLength: 8)
          button()
        }.padding(.horizontal, 12).padding(.vertical, 9).background(T.ink(over ? 0.055 : 0), in: .rect(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel(state == .on ? p.heard : L("เปิดใช้\(p.name)", "Activate \(p.name)"))
    }
  }
  /// the words lie in the field of its chat, and the person says the rest
  private var asks: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 1) { Txt(L("ให้ \(name) ทำแอปให้", "Let \(name) make one"), .row, T.text); Txt(L("บอกเป็นประโยคว่าอยากเห็นอะไร", "Say in a sentence what you would like to see"), .small, T.text2) }
      Spacer(minLength: 8)
      Button(L("บอกเลย", "Tell it")) { w.draft = words + w.draft; w.toChat(); w.focus.call() }.buttonStyle(Pill(kind: .primary, height: Hand.hasTouch ? 40 : 30)).disabled(s.isAsleep)
    }.padding(16).background(T.well, in: .rect(cornerRadius: 20, style: .continuous)).padding(.horizontal, 8).padding(.top, 20)
  }
  private var words: String { L("ทำแอปในเมนูของคุณใน Oracle Desk ให้หน่อย อ่านวิธีจาก `desk plugin help` ก่อน เริ่มด้วย `desk plugin new ชื่อ --place oracle` ถ้าไม่มีคำสั่ง desk มันอยู่ใน Oracle Desk.app/Contents/Resources บน Mac อยากเห็น: ", "Make me an app for your own menu in Oracle Desk. Read `desk plugin help` first, and begin with `desk plugin new NAME --place oracle`. If there is no command desk, it lies in Oracle Desk.app/Contents/Resources on the Mac. I would like to see: ") }
  private func said(_ t: String) -> some View { Txt(t, .body, T.text2).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 40).padding(.horizontal, 24) }
}

/// One of them: what it says about this oracle, and its page
private struct SoloApp: View {
  let desk: Desk, w: Watch, s: Session, name: String, p: Pack
  @State private var going: String?
  @State private var gone: String?
  @State private var problem: String?
  @State private var isLate = false
  @State private var wide: CGFloat = 0
  private var isOwn: Bool { p.plugin?.places.contains(.oracle) == true }
  /// (one with neither has a tile: that is shown as in the menu of an oracle)
  private var isAbout: Bool { isOwn || p.page == nil }
  private var now: Session { desk.reach.board.body(s.chat) ?? s }
  var body: some View {
    let seen = desk.shelf.opened[p.id]
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 12) {
        Button { w.homeApp = nil } label: { HStack(spacing: 5) { Image(systemName: "chevron.left").font(.system(size: 12, weight: .bold)); Text(L("แอป", "Apps")) } }.buttonStyle(Pill(height: Hand.hasTouch ? 40 : 30))
        PackIcon(p.symbol, p.colour, size: 30)
        Txt(p.name, .crew, T.text).lineLimit(1)
        Spacer(minLength: 0)
      }.padding(.horizontal, 20).padding(.bottom, 8)
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if isAbout {
            Group {
              if let parts = seen?.parts, !parts.parts.isEmpty { PartsMenu(parts, look: T.parts, line: Hand.deed, saying: saying, agent: { desk.agent($0, in: seen) }) { does($0) } }
              else if let t = seen?.stopped { said(L("หยุดอยู่: ", "It has stopped: ") + Say.stopped(t)) }
              else if seen != nil { said(L("ตอนนี้ไม่มีอะไร", "Nothing now")) }
              else if isLate { said(L("Oracle One ไม่ตอบ", "Oracle One does not answer")) } else { Color.clear.frame(height: 80) }
            }.frame(maxWidth: 560, alignment: .leading).padding(.horizontal, 12)
          }
          if case .pack(let id)? = p.page, wide > 0 { PackPage(desk: desk, id: id, width: wide) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 20)
      }.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
    }.task {
      // (as often as the page of an app is asked for: on the Mac it is a question to this very computer)
      while isAbout, !Task.isCancelled {
        if desk.isSeen { await desk.shelf.opens(p.id, isOwn: isOwn, of: s.chat); if desk.shelf.opened[p.id] == nil { isLate = true } }
        try? await Task.sleep(for: .seconds(Hand.hasTouch ? 30 : 5))
      }
    }
  }
  private func said(_ t: String) -> some View { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10).padding(.vertical, 12) }
  private var saying: PartsSaying {
    PartsSaying(title: L("ส่งให้ \(name) ที่ \(desk.at(s))", "Send to \(name) at \(desk.at(s))"), asks: Mood(now) == .needs ? (L("ตอบคำถามก่อน", "Answer it first"), { w.toChat() }) : nil, going: going, gone: gone, problem: problem) { send($0) }
  }
  /// the same way as from its chat, and then one sees it there
  private func send(_ words: String) {
    guard going == nil, gone == nil, Mood(now) != .needs else { return }
    (going, problem) = (words, nil)
    Task {
      do {
        try await desk.reach.type(words, files: [], into: s.id)
        desk.files.wrote(to: s)
        (going, gone) = (nil, words)
        try? await Task.sleep(for: .seconds(0.9))
        if w.homeApp == p.id, w.isHome { w.toChat() }
        gone = nil
      } catch { (going, problem) = (nil, Say.problem((error as? PurrError)?.message ?? error.localizedDescription)) }
    }
  }
  private func does(_ d: PartsDeed) {
    switch d {
    case .press(let q, let v): Task { await desk.shelf.press(p.id, of: s.chat, isOwn: isOwn, q, v, desk) }
    case .open(let a): if let o = desk.shelf.opened[p.id]?.who.first(where: { $0.id == a }), let b = desk.reach.board.body(o.chat) { desk.look(b) }
    }
  }
}
