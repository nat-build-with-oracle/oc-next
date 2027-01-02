import OracleCore
import OracleKit
import SwiftUI

// The menu at the side of an oracle's own app, where the window is wide enough: everything it has, one press away. Its places, its mission, canvas and screen; and its home: inbox, pull requests, issues, memory, labs.
// While it stands there, the card leaves out what it says already: the tabs in its head, the row of places, the parts of its home. In a narrow window, and on a phone, those are there and this is not.

/// What the page Home shows and the menu counts, read once for both
@MainActor @Observable final class OwnHome {
  private(set) var home: OracleHome?
  var trouble: String?
  /// its notes as a sky (MapPage.swift)
  var map: HomeMap?
  var tries = 0
  var seen = Desk.HomeRead(from: 0)
  @ObservationIgnored private var place = ""
  func isNew(_ p: HomePaper) -> Bool { p.at > seen.from && !seen.read.contains(p.path) }
  func reads(_ all: [HomePaper], _ id: String) { seen.read.formUnion(all.map(\.path)); Desk.keep(seen, id) }
  func many(_ p: HomePage.Part) -> Int? {
    guard let h = home else { return nil }
    return switch p { case .inbox: h.inbox.count(where: isNew); case .pulls: h.work.count(where: \.isPull); case .issues: h.work.count { !$0.isPull }; case .notes, .map: nil; case .labs: h.labs.count; case .apps: nil }
  }
  /// Again every two minutes while somebody looks at it, and every ten for the numbers alone: GitHub counts what it is asked
  func follows(_ desk: Desk, _ s: Session, looks: Bool) async {
    if place != s.id { (place, home, trouble, map) = (s.id, nil, nil, nil) }
    seen = Desk.homeRead(desk.soul(s))
    while !Task.isCancelled {
      if desk.isSeen || home == nil {
        do { let h = try await desk.reach.home(s.id); if Task.isCancelled { return }; if h != home { home = h }; trouble = nil } catch { if Task.isCancelled { return }; trouble = Say.problem(error.localizedDescription) }
      }
      try? await Task.sleep(for: .seconds(trouble != nil ? 30 : looks ? 120 : 600))
    }
  }
}

/// the menu, and beside it what was there before: the card
struct SoloSplit<Card: View>: View {
  let desk: Desk, card: Card
  init(_ desk: Desk, @ViewBuilder card: () -> Card) { self.desk = desk; self.card = card() }
  static var from: CGFloat { 820 }
  static var wide: CGFloat { Hand.hasTouch ? 264 : 228 }
  var body: some View {
    GeometryReader { g in
      let has = g.size.width >= Self.from && desk.corner.session != nil
      ZStack(alignment: .topLeading) {
        card.padding(.leading, has ? Self.wide + Hand.inset : 0)
        if has, let s = desk.corner.session { SoloSide(desk: desk, w: desk.corner, s: s).frame(width: Self.wide).padding([.leading, .bottom], Hand.inset).padding(.top, Hand.hasTouch ? 0 : Hand.inset).transition(.opacity) }
      }.onChange(of: has, initial: true) { desk.hasMenu = has }
    }
  }
}

private struct SoloSide: View {
  let desk: Desk, w: Watch, s: Session
  private enum At: Equatable { case chat, all, mission, canvas, screen, home(HomePage.Part) }
  private var canvas: String? { desk.folder(of: s) }
  private var at: At {
    if w.isScreen, !s.isAsleep { return .screen }
    if w.isHome { return .home(HomePage.Part(rawValue: w.homePart) ?? .inbox) }
    return w.isMission ? .mission : w.isCanvas && canvas != nil ? .canvas : w.isAll ? .all : .chat
  }
  var body: some View {
    let told = desk.spots(of: s), all = told.filter { !$0.isJob } + told.filter(\.isJob), name = desk.names[s.id] ?? s.soul
    VStack(alignment: .leading, spacing: 0) {
      whose(name, all)
      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          head(L("งาน", "Work"))
          if all.count > 1 { line("megaphone", L("ทุกที่พร้อมกัน", "All places"), on: at == .all, many: all.count) { w.toChat(); w.turn(all: true) } }
          ForEach(all) { p in place(p, alone: all.count == 1) }
          line("flag", L("ภารกิจ", "Mission"), on: at == .mission, asks: desk.mission(of: s).map { $0.ask != nil && desk.said(to: $0) == nil } ?? false) { w.isMission = true }
          if let canvas { line(Level.canvas.symbol, Level.canvas.words, on: at == .canvas, asks: desk.files.slateHeads[canvas]?.asks == true) { w.isCanvas = true } }
          if !s.isAsleep { line("terminal", L("หน้าจอ", "Screen"), on: at == .screen) { w.isScreen = true } }
          head(L("บ้าน", "Home")).padding(.top, 14)
          ForEach(HomePage.Part.home, id: \.self) { p in
            let n = desk.own.many(p) ?? 0
            line(p.symbol, p.long, on: at == .home(p), many: n, isNews: p == .inbox) { w.homePart = p.rawValue; w.homeTurn += 1; w.isHome = true }
          }
          // (without a plugin that is on there is one line, the way to them)
          let apps = desk.ownApps(s)
          head(L("แอป", "Apps")).padding(.top, 14)
          // (the first four, and whichever is open: the way to all of them stays in sight)
          ForEach(Array(apps.enumerated()).filter { $0.offset < 4 || at == .home(.apps) && $0.element.id == w.homeApp }.map(\.element)) { p in app(p) }
          line(HomePage.Part.apps.symbol, apps.isEmpty ? L("เปิดใช้แอป", "Activate one") : L("แอปทั้งหมด", "All apps"), on: at == .home(.apps) && !apps.contains { $0.id == w.homeApp }, many: desk.otherApps(s).count(where: \.waits) > 0 ? desk.otherApps(s).count(where: \.waits) : apps.count > 4 ? apps.count : 0, isNews: desk.otherApps(s).contains(where: \.waits)) { goes(nil) }
        }.padding(.horizontal, 10).padding(.bottom, 12)
      }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
      foot
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .background(T.card, in: .rect(cornerRadius: 34, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(T.ink(0.1), lineWidth: 1).allowsHitTesting(false) }
    .accessibilityElement(children: .contain).accessibilityLabel(L("เมนูของ \(name)", "\(name)'s menu"))
    .task(id: "\(s.id) \(desk.own.tries) \(w.isHome)") { await desk.own.follows(desk, s, looks: w.isHome) }
  }

  // ── whose it is ──
  private func whose(_ name: String, _ all: [Spot]) -> some View {
    let moods = all.map { Mood($0.session) }, mood = moods.min { $0.rawValue < $1.rawValue } ?? .free, n = moods.count { $0 == mood }, sleeps = all.allSatisfy { $0.session.isAsleep }
    return HStack(spacing: 12) {
      FaceView(desk.face(s), size: 46).saturation(sleeps ? 0.35 : 1)
        .overlay(alignment: .bottomTrailing) { Circle().fill(sleeps ? T.free : mood.ink).frame(width: 13, height: 13).overlay { Circle().strokeBorder(T.card, lineWidth: 2.5) }.offset(x: 2, y: 2) }
      VStack(alignment: .leading, spacing: 1) {
        Txt(name, .crew, T.text).lineLimit(1)
        Txt(sleeps ? L("หลับ", "asleep") : mood.words + (all.count > 1 ? " · " + L("\(n) ใน \(all.count) ที่", "\(n) of \(all.count)") : ""), .small, T.text2).lineLimit(1)
      }
      Spacer(minLength: 0)
    }.padding(.horizontal, 18).padding(.top, Hand.hasTouch ? 18 : 46).padding(.bottom, 12).accessibilityElement(children: .combine)
    #if os(macOS)
    .background { Color.clear.dragsWindow() }
    #endif
  }
  private func head(_ words: String) -> some View { Txt(words, .small.weight(.semibold), T.text2).padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 4).accessibilityAddTraits(.isHeader) }

  // ── its rows ──
  private func place(_ p: Spot, alone: Bool) -> some View {
    let on = at == .chat && p.id == s.id, mood = Mood(p.session), works = mood == .works && !p.session.isAsleep
    return Hover("side:" + p.id) { over in
      Button { w.toChat(); if w.isAll { w.turn(all: false) }; if p.id != s.id { desk.read(p.session, beside: false) } } label: {
        HStack(spacing: 11) {
          Group { if p.session.isAsleep { Image(systemName: Resting.moon).font(.system(size: 12, weight: .semibold)).foregroundStyle(on ? T.onText : T.text2) } else if works { SpinArc(on ? T.onText : T.works, width: 2, part: 0.7).frame(width: 13, height: 13) } else { Circle().fill(mood.ink).frame(width: 9, height: 9) } }.frame(width: 20)
          VStack(alignment: .leading, spacing: 0) {
            Txt(alone ? L("แชท", "Chat") : p.what, .row, on ? T.onText : T.text).lineLimit(1)
            Txt(p.at, .small, on ? T.onText.opacity(0.7) : T.text2).lineLimit(1)
          }
          Spacer(minLength: 0)
        }.padding(.horizontal, 12).frame(minHeight: Hand.hasTouch ? 50 : 44).background(ground(on, over), in: .rect(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel("\(p.words), \(p.about)").accessibilityAddTraits(on ? .isSelected : [])
    }
  }
  private func line(_ symbol: String, _ words: String, on: Bool, many: Int = 0, isNews: Bool = false, asks: Bool = false, _ then: @escaping () -> Void) -> some View {
    Hover("side:" + symbol) { over in
      Button(action: then) {
        HStack(spacing: 11) {
          Image(systemName: symbol).font(.system(size: Hand.hasTouch ? 16 : 13.5, weight: .medium)).foregroundStyle(on ? T.onText : T.text2).frame(width: 20)
          Txt(words, .row, on ? T.onText : T.text).lineLimit(1)
          Spacer(minLength: 4)
          if asks { Circle().fill(T.needs).frame(width: 8, height: 8) }
          if many > 0 { Txt("\(many)", .small.weight(isNews ? .semibold : .regular), on ? T.onText.opacity(0.75) : isNews ? T.needsText : T.text2).monospacedDigit() }
        }.padding(.horizontal, 12).frame(minHeight: Hand.hasTouch ? 42 : 34).background(ground(on, over), in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel(asks ? L("\(words) รอคำตอบ", "\(words), waits for an answer") : many > 0 ? "\(words), \(many)" : words).accessibilityAddTraits(on ? .isSelected : [])
    }
  }
  private func goes(_ id: String?) { (w.homePart, w.homeApp) = (HomePage.Part.apps.rawValue, id); w.isHome = true }
  private func app(_ p: Pack) -> some View {
    let on = at == .home(.apps) && w.homeApp == p.id
    return Hover("side:app:" + p.id) { over in
      Button { goes(p.id) } label: {
        HStack(spacing: 11) {
          PackIcon(p.symbol, p.colour, size: Hand.hasTouch ? 24 : 20)
          Txt(p.name, .row, on ? T.onText : T.text).lineLimit(1)
          Spacer(minLength: 4)
          if p.badge > 0 { Txt("\(p.badge)", .small.weight(.semibold), on ? T.onText.opacity(0.75) : T.needsText).monospacedDigit() }
        }.padding(.leading, Hand.hasTouch ? 10 : 12).padding(.trailing, 12).frame(minHeight: Hand.hasTouch ? 42 : 34).background(ground(on, over), in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel(p.heard).accessibilityAddTraits(on ? .isSelected : [])
    }
  }
  private func ground(_ on: Bool, _ over: Bool) -> Color { on ? T.text : T.ink(over ? 0.06 : 0) }

  private var foot: some View {
    HStack(spacing: 8) {
      #if os(iOS)
      Button { desk.showsSettings = true } label: { settings }.buttonStyle(.plain).accessibilityLabel(L("ตั้งค่า", "Settings"))
      #else
      SettingsLink { settings }.buttonStyle(.plain).hand().accessibilityLabel(L("ตั้งค่า", "Settings"))
      #endif
      Spacer(minLength: 0)
      if !Boot.shared.isStage, let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, !v.isEmpty { Txt(v, .small, T.text2).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7) }
    }.padding(.leading, 22).padding(.trailing, 18).frame(height: Hand.hasTouch ? 50 : 46).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, 18) }
  }
  private var settings: some View { HStack(spacing: 11) { Image(systemName: "gearshape").font(.system(size: Hand.hasTouch ? 16 : 13.5, weight: .medium)).foregroundStyle(T.text2).frame(width: 20); Txt(L("ตั้งค่า", "Settings"), .row, T.text) }.fixedSize().frame(minHeight: Hand.hasTouch ? 44 : 32).contentShape(Rectangle()) }
}
