import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// what stands in the panel: the card, on its way or in its place, and the line about one that was taken out
struct PluginCardStage: View {
  private var cards: PluginCards { .shared }
  @State private var high: CGFloat = 600
  var body: some View {
    ZStack(alignment: .topLeading) {
      Color.clear
      if let s = cards.stand {
        let room = s.room.offsetBy(dx: -s.all.minX, dy: -s.all.minY), at = CGPoint(x: s.base.midX - s.all.minX, y: min(max(s.base.midY - s.all.minY, room.minY + high / 2), room.maxY - high / 2)), isUp = cards.isUp
        if !cards.isAway {
          let from = s.from.map { CGPoint(x: $0.midX - s.all.minX, y: $0.midY - s.all.minY) }, small = Motion.isLess ? 1 : s.from.map { min(1, max(0.1, $0.width / PluginCards.width)) } ?? 0.95
          PluginCardView(id: s.id, most: room.height).id(s.number).frame(width: PluginCards.width).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high = $0 }
            .scaleEffect(isUp ? 1 : small).offset(isUp || Motion.isLess ? .zero : from.map { CGSize(width: $0.x - at.x, height: $0.y - at.y) } ?? .zero)
            .opacity(isUp ? 1 : 0).animation(isUp ? .easeOut(duration: 0.12) : .easeIn(duration: 0.12).delay(Motion.isLess ? 0 : 0.16), value: isUp).allowsHitTesting(isUp).position(at)
        }
        if let g = cards.gone { GoneLine(g: g).frame(maxWidth: min(room.width, s.base.width - 48)).fixedSize(horizontal: false, vertical: true).position(x: at.x, y: min(s.base.maxY - s.all.minY, room.maxY) - 104).transition(.opacity) }
      }
    }.ignoresSafeArea()
  }
}

/// "Bills is out, with its page, its tile and 2 tools". The way back is a yes like the first one, so it is drawn here
private struct GoneLine: View {
  let g: PluginHost.Gone
  var body: some View {
    let a = g.about, n = a.tools.count
    let with = [a.places.contains(.page) ? L("หน้า", "its page") : nil, a.places.contains(.tile) ? L("แผ่น", "its tile") : nil, a.places.contains(.oracle) ? L("แถวในเมนู", "its line in the menus") : nil, n > 0 ? L("เครื่องมือ \(n) อย่าง", n == 1 ? "its tool" : "\(n) tools") : nil].compactMap { $0 }
    HStack(spacing: 14) {
      Txt(L("เอา\(Plugins.said(g.name))ออกแล้ว พร้อม\(with.joined(separator: " "))", "\(Plugins.said(g.name)) is out, with " + (with.count > 1 ? with.dropLast().joined(separator: ", ") + " and " + with.last! : with.first ?? "")), .cardTitle, T.text).lineLimit(2)
      Button(L("เอากลับ", "Undo")) { PluginCards.shared.bringBack() }.buttonStyle(Pill())
    }.padding(.leading, 20).padding(.trailing, 10).padding(.vertical, 10).background { RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.sheet).shadow(color: .black.opacity(0.22), radius: 22, y: 8) }.overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.14), lineWidth: 1).allowsHitTesting(false))
  }
}

/// Everything about one app, before the yes and after it. All of it is drawn by us; its own words stand in quotation marks. The button carries the hash of the bytes this card was drawn
/// from: when others have come since, nothing is switched on, and the card is drawn anew
struct PluginCardView: View {
  let id: String, most: CGFloat
  /// one version, as it was when this was drawn. was: the one that works now, when this one would take its place
  private struct Drawn { var version: PluginHost.Version, plugin: Plugin, was: Plugin?, isNext: Bool, isOdd: Bool, isSameMaker: Bool }
  @State private var it: Drawn?
  @State private var menu: Parts?
  @State private var granted: Set<Want> = []
  @State private var tile: PartsTile.State?
  @State private var page: PartsTile.State?
  @State private var who: [PluginWho] = []
  @State private var tall: CGFloat = 400
  /// there is more under what one sees
  @State private var isMore = false
  /// another version came while one was reading
  @State private var isAnew = false
  /// its picture is made of what it keeps, not of its sample
  @State private var isTrue = false
  @State private var isCopied = false
  private var host: PluginHost { Plugins.host }
  private var cards: PluginCards { .shared }
  private var kept: PluginHost.Kept? { host.plugins[id] }
  private var isOurs: Bool { host.isOurs(id) }
  /// it works, and nothing waits for a word of the person's
  private var isOn: Bool { kept?.isOn == true && it?.isNext == false }
  private static let side: CGFloat = 24, inner = PluginCards.width - 2 * side, box: CGFloat = 192

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
    VStack(alignment: .leading, spacing: 0) {
      if let it {
        VStack(alignment: .leading, spacing: 14) { top; head(it) }.padding(.horizontal, Self.side).padding(.top, 20).padding(.bottom, 14)
        ScrollView {
          VStack(alignment: .leading, spacing: 12) {
            notes(it)
            if !it.plugin.about.places.isEmpty { looks(it) }
            title(L("มีอะไรมาบ้าง", "It brings")).padding(.top, 4)
            brings(it)
            GuestPart(plugin: it.plugin, folder: host.place(id, it.version), isOther: it.was.map { $0.guest != nil && $0.guest != it.plugin.guest } ?? false)
            // (what it may reach comes before the words of its tools, which can be long)
            if isOn { DetailsRows(after(it), ground: T.ink(0.045)) { _, v in v } } else { reaches(it) }
            if !isOn, !it.plugin.about.tools.isEmpty || it.was?.about.tools.isEmpty == false { title(L("agent ทุกตัวจะได้อ่านคำเหล่านี้", "Every agent reads these words of it")).padding(.top, 4); tools(it) }
          }.padding(.horizontal, Self.side).padding(.bottom, 4).frame(maxWidth: .infinity, alignment: .leading).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }.thinScrollers()
        }.id(it.version.hash).scrollBounceBehavior(.basedOnSize).onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.containerSize.height < $0.contentSize.height - 6 } action: { isMore = $1 }
          .overlay(alignment: .bottom) { if isMore { LinearGradient(colors: [T.sheet.opacity(0), T.sheet], startPoint: .top, endPoint: .bottom).frame(height: 30).overlay(alignment: .bottom) { Image(systemName: "chevron.compact.down").font(.system(size: 15, weight: .medium)).foregroundStyle(T.text2) }.allowsHitTesting(false).accessibilityHidden(true) } }
          .frame(height: min(tall, max(160, most - 280)))
        if hasFoot(it) { foot(it).padding(.horizontal, Self.side).padding(.top, 16).padding(.bottom, Self.side) } else { Color.clear.frame(height: 14) }
      }
    }
    .background { shape.fill(T.sheet).shadow(color: .black.opacity(0.28), radius: 30, y: 12) }.overlay(shape.strokeBorder(T.ink(0.14), lineWidth: 1).allowsHitTesting(false))
    .accessibilityElement(children: .contain).accessibilityLabel(L("เกี่ยวกับ \(id)", "About \(id)"))
    .onAppear { draw() }
    .onChange(of: kept == nil) { if kept == nil { cards.close() } }
    // (somebody switched it off, or on, while one reads: other buttons stand in the same places now, and none of them takes the press that was meant for what stood there)
    .onChange(of: kept?.isOn) { if kept != nil, cards.open == id { draw(); cards.isAnew() } }
    // (a new version of one that is on went live by itself, under the eyes of whoever reads this)
    .onChange(of: kept?.now.hash) { if isOn, kept?.now.hash != it?.version.hash { anew() } }
    // (what it shows now: again when it was fed, or allowed something else)
    .task(id: "\(it?.version.hash ?? "") \(isOn) \(isOn ? kept?.granted ?? [] : granted.sorted()) \(isOn ? kept?.fed?.at ?? 0 : 0) \(Prefs.shared.lang)") { await look() }
  }
  private func draw() {
    guard let k = kept, let p = host.plugin(id, k.next ?? k.now) else { cards.close(); return }
    let isSame = k.next.map { $0.file == nil && !$0.by.isEmpty && $0.by == k.now.by } ?? true
    it = Drawn(version: k.next ?? k.now, plugin: p, was: k.next == nil ? nil : host.plugin(id, k.now), isNext: k.next != nil, isOdd: k.has(.odd), isSameMaker: isSame)
    // What the person has allowed stays allowed as long as nobody takes it back: to these very bytes, and to the next ones of the same maker. A yes that somebody else filled in is none, so for
    // anybody else's version everything stands off, and the row says that the one in use may do this
    // Ours begins with all it asks for: its bytes are the app's own, the switches stand over the button, and the press is for what one sees there
    (granted, tile, page) = (isOurs && (!k.hasYes || k.granted.isEmpty) ? Set(p.about.wants.keys) : k.hasYes && isSame ? Set(k.granted).intersection(p.about.wants.keys) : [], nil, nil)
  }
  /// other bytes than the ones that were read stand here now
  private func anew() { draw(); isAnew = true; cards.isAnew() }

  // ── what it looks like ──
  /// (beside a page there is only room for a small one: a wide one would be drawn so small that nobody could read it)
  private var size: PackSize { it.map { $0.plugin.about.size == .wide && !$0.plugin.about.places.contains(.page) } == true ? .wide : .small }
  /// On: as it is now. Else a try with its own sample, on oracles that do not exist, in a store that is thrown away
  private func look() async {
    guard let p = it?.plugin, cards.open == id else { return }
    let lang = Prefs.shared.lang.rawValue, size = size, places = p.about.places.filter { $0 != .oracle && $0 != .screen }
    await lookAtMenu(p)
    if isOn {
      for x in places {
        let s = try? await host.view(id, x, size: x == .tile ? size : nil, lang: lang)
        let state = s.map { s in s.stopped.map(PartsTile.State.stopped) ?? s.parts.map(PartsTile.State.shows) ?? (kept?.fed == nil && !p.about.tools.isEmpty && p.about.wants.isEmpty ? .unfed : .nothing) }
        guard !Task.isCancelled else { return }
        (who, isTrue) = (who + (s?.who ?? []), true)
        if x == .tile { tile = state } else { page = state }
      }
      return
    }
    // The next one of the same maker is tried on what the one in use keeps: so one sees true numbers, and a crash that its own sample does not show. Anybody else's sees nothing true before the yes
    let own = it?.isNext == true && it?.isSameMaker == true ? host.trial(id, lang: lang) : nil
    let seat = PluginSeat(p, granted: granted, store: own?.store ?? PluginStore()), world = own?.world ?? PluginWorld.made(lang: lang), isFed = own == nil && !p.about.sample.isEmpty
    seat.hasIcon = { Symbols.has($0) }
    let new: [PluginPlace: PartsTile.State]? = try? await seat.run { s in
      var out: [PluginPlace: PartsTile.State] = [:]
      for x in places {
        do {
          if own == nil, x == places.first { try s.sample(world) }
          out[x] = try s.view(x, world, size: x == .tile ? size : nil).answer.view.map(PartsTile.State.shows) ?? (isFed || !p.about.wants.isEmpty ? .nothing : .unfed)
        } catch { out[x] = .stopped((error as? PluginStop)?.kind ?? .answer) }
      }
      return out
    }
    if !Task.isCancelled { (tile, page, who, isTrue) = (new?[.tile], new?[.page], own?.who ?? [], own != nil) }
  }
  /// In the menu of an oracle: what opens there, tried in the menu of one that does not exist, so nothing true is shown, also when it is on
  private func lookAtMenu(_ p: Plugin) async {
    guard p.about.places.contains(.oracle), let world = PluginWorld.made(lang: Prefs.shared.lang.rawValue).menu(of: "Solis") else { menu = nil; return }
    let seat = PluginSeat(p, granted: isOn ? Set(kept?.granted ?? []) : granted)
    seat.hasIcon = { Symbols.has($0) }
    defer { seat.stop() }
    let v = try? await seat.run { s in if !p.about.sample.isEmpty { try s.sample(world) }; return try s.view(.oracle, world).answer.view }
    if !Task.isCancelled { menu = v }
  }
  private var menuPicture: some View {
    let a = it?.plugin.about, name = a.map { Plugins.said($0.name) } ?? id
    return VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 9) { PackIcon(a.map { Symbols.has($0.icon) ? $0.icon : "puzzlepiece" } ?? "puzzlepiece", a?.colour(of: id) ?? .of(id), size: 24); Txt(name, .cardTitle, T.text); Spacer(minLength: 6); FaceView(PluginWorld.face("a1") ?? Face(emoji: "So", color: "#5B6472"), size: 22) }.padding(.horizontal, 10).padding(.vertical, 6)
      if let menu { PartsMenu(menu, look: T.parts, saying: PartsSaying(title: L("ส่งให้ Solis", "Send to Solis")) { _ in }, agent: agent, does: { _ in }) } else { Txt(L("ตอนนี้ไม่มีอะไร", "Nothing now"), .body, T.text2).padding(10) }
      Spacer(minLength: 0)
    }.padding(6).frame(width: 300, height: Self.box, alignment: .top)
  }
  private var hasStopped: Bool { [tile, page].contains { if case .stopped? = $0 { true } else { false } } }
  private var isMadeUp: Bool { !isOn && !isTrue && it.map { !$0.plugin.about.sample.isEmpty || !granted.isEmpty } ?? false }
  private func agent(_ a: String) -> PartsAgent? {
    if isTrue { return who.first { $0.id == a }.map { w in PartsAgent(name: w.name, computer: w.computer, face: Here.board.soul(of: w.chat).map(Here.face) ?? Face(emoji: String(w.name.prefix(2)), color: OracleStore.colour(w.name))) } }
    return PluginWorld.made(lang: "en").agents.first { $0.id == a }.map { PartsAgent(name: $0.name, computer: $0.computer, face: PluginWorld.face(a) ?? Face(emoji: "?", color: "#4E6470")) }
  }
  @ViewBuilder private func looks(_ it: Drawn) -> some View {
    let a = it.plugin.about, both = a.places.contains(.page) && a.places.contains(.tile), narrow: CGFloat = 168, isMenu = a.places.contains(.oracle) && !a.places.contains(.page) && !a.places.contains(.tile), isScreen = a.places.contains(.screen)
    VStack(spacing: 8) {
      HStack(spacing: 12) {
        if isMenu { frame { menuPicture } }
        if isScreen { frame { MascotStill() } }
        if a.places.contains(.page) { frame { pagePicture(both ? Self.inner - narrow - 12 : Self.inner) } }
        if a.places.contains(.tile) { frame { tilePicture(both ? narrow : Self.inner, it) }.frame(width: both ? narrow : nil) }
      }
      Txt(isScreen ? L("อยู่ริมล่างของจอ กดแล้วเปิดแชทของตัวที่รอ", "At the lower edge of the screen. A press opens the chat of the one that waits") : isMenu ? L("ในเมนูของ oracle ทุกตัว ตัวในรูปนี้ไม่มีจริง", "In the menu of every oracle. The one in this picture does not exist") : isOn ? L("ตอนนี้เป็นแบบนี้", "as it is now") : hasStopped ? L("ลองแล้วมันหยุดไป", "It stopped when it was tried") : isTrue ? L("ถ้าใช้รุ่นนี้จะเป็นแบบนี้ จากสิ่งที่มันจำไว้ตอนนี้", "So it would look, with what it knows now") : isMadeUp ? L("หน้าตาจะเป็นแบบนี้ เลขยังสมมติ", "So it will look. These numbers are made up") : !a.wants.isEmpty ? L("ตอนนี้ยังไม่เห็นอะไร ลองอนุญาตข้างล่าง แล้วดูว่าเปลี่ยนไปอย่างไร", "It sees nothing yet. Allow it something below, and look what changes") : L("ตอนเริ่มเป็นแบบนี้ จนกว่าจะมีใครส่งอะไรมา", "So it begins, until somebody brings it something"), .body, T.text2)
    }.frame(maxWidth: .infinity)
  }
  private func frame(@ViewBuilder _ c: () -> some View) -> some View { c().frame(maxWidth: .infinity).frame(height: Self.box).clipShape(.rect(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1)).allowsHitTesting(false).accessibilityHidden(true) }
  private func tilePicture(_ width: CGFloat, _ it: Drawn) -> some View {
    let a = it.plugin.about, own: CGFloat = size == .wide ? 350 : 169, k = min(1, (width - 24) / own)
    var t = PartsTile(id: id, name: Plugins.said(a.name), icon: a.icon, size: size, state: tile ?? .asking, isMadeUp: isMadeUp, look: T.parts, agent: agent, does: { _ in })
    if id == PlanLine.id, isOurs { t.feeder = PartsFeeder(words: PlanLine.who(Prefs.shared.lang.rawValue)) }
    return t.frame(width: own, height: 168).scaleEffect(k).frame(width: own * k, height: 168 * k)
  }
  /// The page as it would stand in a window, made smaller. The head of it is ours
  private func pagePicture(_ width: CGFloat) -> some View {
    let full: CGFloat = 720, k = width / full, l = isMadeUp ? T.parts.grey : T.parts
    return VStack(alignment: .leading, spacing: 14) {
      switch page {
      case .shows(let p):
        if let h = p.head {
          TimelineView(.everyMinute) { t in PartsHead(h, look: l, now: t.date) }
        }
        PartsPage(p, width: full - 48, look: l, agent: agent, does: { _ in })
      case .stopped(let s), .off(let s): Txt(L("หยุดไป: ", "It stopped: ") + Say.stopped(s), Role(26, line: 34, thai: 40), T.needs).padding(24)
      case .nothing, .unfed: Txt(L("รอข้อมูลแรก oracle ตัวไหนส่งมาก็ได้", "Waits for its first number. Any oracle can bring it"), Role(26, line: 34, thai: 40), T.text2).padding(24)
      case .asking, .waits, nil: Color.clear.frame(height: 1)
      }
    }.padding(24).frame(width: full, alignment: .topLeading).fixedSize(horizontal: false, vertical: true).scaleEffect(k, anchor: .topLeading).frame(width: width, height: Self.box, alignment: .topLeading)
  }

  // ── who it is ──
  private var top: some View {
    HStack(spacing: 9) {
      RoundedRectangle(cornerRadius: 5, style: .continuous).fill(T.primary).frame(width: 18, height: 18).overlay(Circle().strokeBorder(T.onPrimary, lineWidth: 3).frame(width: 10, height: 10)).accessibilityHidden(true)
      Txt("Oracle One", .speaker, T.text2)
      Spacer(minLength: 8)
      if let it { RoundButton(symbol: "folder", words: L("ไฟล์ของมันใน Finder", "Its files in Finder"), size: 30) { Mac.reveal(host.place(id, it.version).appending(path: "plugin.json").path) } }
      RoundButton(symbol: "xmark", words: L("ปิดการ์ดนี้", "Close"), size: 30) { cards.notNow() }.background(T.ink(0.07), in: .circle)
    }
  }
  private func head(_ it: Drawn) -> some View {
    let a = it.plugin.about, soul = Here.board.souls.first { $0.id == it.version.by }, isWaiting = kept?.hasYes == false && !isOurs
    let corner: PackIcon.Corner? = isOurs ? nil : it.version.file != nil ? .symbol("doc.fill") : soul.map { .face(Here.face($0)) }
    return HStack(alignment: .center, spacing: 18) {
      PackIcon(Symbols.has(a.icon) ? a.icon : "puzzlepiece", a.colour(of: id), size: 72, state: isWaiting ? .waits : it.isNext ? .newer : isOn ? .on : .shelf, corner: corner, ground: T.sheet)
      VStack(alignment: .leading, spacing: 2) {
        Txt(Plugins.said(a.name), Role(23, .semibold, line: 28, thai: 33), T.text).lineLimit(2).accessibilityAddTraits(.isHeader)
        Txt("“\(Plugins.said(a.about))”", Role(14.5, line: 20, thai: 23), T.text).fixedSize(horizontal: false, vertical: true)
        Txt(from(it) + " · " + L("ปลั๊กอิน ", "Plugin ") + id + (it.version.number.map { L(" รุ่น \($0)", ", version \($0)") } ?? ""), .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 1)
      }
      Spacer(minLength: 0)
    }.padding(.leading, 2)
  }
  /// A name is what somebody says of itself, and here is where that counts: so it always says so
  private func from(_ it: Drawn) -> String {
    let v = it.version, by = Plugins.maker(v.by), at = Plugins.ago(v.at)
    if isOurs { return L("มากับแอป", "It came with the app") }
    if let f = v.file { return f.isEmpty ? L("มาเป็นไฟล์ \(at)", "It came as a file, \(at)") : L("มาเป็นไฟล์ \(at) บอกว่า \(f) เป็นคนทำ", "It came as a file, \(at). It says \(f) made it") }
    return isOn ? L("ปลั๊กอินบอกว่า \(by) ทำ", "\(by) made it, so it says") : L("บอกว่ามาจาก \(by) \(at)", "It says it is from \(by), \(at)")
  }
  @ViewBuilder private func notes(_ it: Drawn) -> some View {
    if isAnew { note("arrow.triangle.2.circlepath", isOn ? L("ระหว่างที่คุณอ่าน มีรุ่นใหม่เข้ามาแทนเอง นี่คือรุ่นนั้น", "While you were reading, a new version took its place by itself. This is that one") : L("มีรุ่นอื่นเข้ามาระหว่างที่คุณอ่าน นี่คือรุ่นนั้น ยังไม่ได้เปิดอะไร", "Another version came while you were reading. This is that one; nothing was switched on")) }
    if it.isOdd { note("exclamationmark.triangle", L("ไฟล์หรือการตั้งค่าของมันถูกแก้จากข้างนอก จึงต้องถามคุณใหม่", "Its files or its settings were changed from outside, so you are asked again")) }
    if it.isNext, kept?.isOn == true, let n = kept?.now.number { note("clock.arrow.circlepath", L("รุ่น \(n) ยังทำงานต่อ จนกว่าคุณจะใช้รุ่นนี้", "Version \(n) goes on working until you use this one")) }
    if it.isNext, kept?.has(.changed) == true, let k = kept, let n = k.now.number { note("arrow.left.arrow.right", L("รุ่น \(n) เข้ามาแทนเอง เมื่อ \(Plugins.ago(k.since ?? k.now.at)) คุณยังไม่ได้ดู ย้อนได้ที่บรรทัดใน Oracle One", "Version \(n) came by itself, \(Plugins.ago(k.since ?? k.now.at)), and you have not looked at it yet. The line in Oracle One takes it back")) }
    if !isOn, !it.isNext, let m = kept?.mistake, kept?.has(.stopped) == true || kept?.mistakes ?? 0 > 0 { note("pause.circle", L("ครั้งล่าสุดหยุดเพราะ: ", "It stopped the last time: ") + Say.stopped(m.kind)) }
    // (nothing that an oracle says by itself: one line in a script of the person's own)
    if id == PlanLine.id, isOurs {
      HStack(spacing: 12) {
        Image(systemName: "text.line.last.and.arrowtriangle.forward").font(.system(size: 15, weight: .medium)).foregroundStyle(T.text2).frame(width: 24).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) { Txt(PlanLine.who(Prefs.shared.lang.rawValue), .cardTitle, T.text).fixedSize(horizontal: false, vertical: true); Txt(L("วางหนึ่งบรรทัดนี้ในสคริปต์ของ status line", "Put one line into the script of your status line"), .body, T.text2).fixedSize(horizontal: false, vertical: true) }
        Spacer(minLength: 8)
        Button(isCopied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอกบรรทัด", "Copy the line")) { Clip.copy(PlanLine.words); isCopied = true }.buttonStyle(Pill(height: 30))
      }.padding(.leading, 13).padding(.trailing, 14).padding(.vertical, 11).background(T.ink(0.045), in: .rect(cornerRadius: 12, style: .continuous))
    }
    if let h = host.heavy(id) { note("bolt.badge.clock", Plugins.words(h)) }
  }
  private func note(_ symbol: String, _ words: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(T.needs).accessibilityHidden(true); Txt(words, .body, T.text).fixedSize(horizontal: false, vertical: true) }
      .padding(.horizontal, 14).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).background(T.needs.opacity(0.1), in: .rect(cornerRadius: 12, style: .continuous))
  }
  private func title(_ s: String) -> some View { Txt(s, .speaker, T.text2).accessibilityAddTraits(.isHeader) }

  // ── what it brings, and what it reaches ──
  private func brings(_ it: Drawn) -> some View {
    let a = it.plugin.about, n = a.tools.count, day = host.today(id)?.called ?? 0
    return HStack(spacing: 8) {
      if a.places.contains(.page) { cell("rectangle", L("หน้าของตัวเอง", "A page"), L("เปิดจากหน้าแอป", "opens from Apps")) }
      if a.places.contains(.tile) { cell("square", L("แผ่น", "A tile"), L("อยู่ในหน้าแอป", "in Apps")) }
      if a.places.contains(.oracle) { cell("filemenu.and.selection", L("แถวในเมนู", "A line in a menu"), L("ของ oracle ทุกตัว", "of every oracle")) }
      if a.places.contains(.screen) { cell("macwindow.on.rectangle", L("บนจอ", "On the screen"), L("เหนือทุกแอป", "over all apps")) }
      if n > 0 { cell("wrench.adjustable", L("เครื่องมือ \(n)", n == 1 ? "1 tool" : "\(n) tools"), isOn && day > 0 ? L("วันนี้เรียก \(day) ครั้ง", day == 1 ? "1 call today" : "\(day) calls today") : L("ให้ oracle ใช้", "for oracles")) }
    }
  }
  private func cell(_ symbol: String, _ a: String, _ b: String) -> some View {
    HStack(spacing: 12) {
      Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(T.text).frame(width: 22).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) { Txt(a, .cardTitle, T.text).lineLimit(1); Txt(b, .body, T.text2).lineLimit(1) }
      Spacer(minLength: 0)
    }.padding(.horizontal, 14).frame(height: 62).background(T.ink(0.045), in: .rect(cornerRadius: 12, style: .continuous)).accessibilityElement(children: .combine)
  }
  /// each with all its words, because every agent reads them; and what they were before
  private func tools(_ it: Drawn) -> some View {
    let old = it.was?.about.tools ?? [], new = it.plugin.about.tools
    return DetailsRows(new.map { ($0, false) } + old.filter { o in !new.contains { $0.name == o.name } }.map { ($0, true) }, ground: T.ink(0.045)) { _, x in PluginToolRow(tool: x.0, was: old.first { $0.name == x.0.name }, isNew: it.isNext && !old.contains { $0.name == x.0.name }, isGone: x.1) }
  }
  private func switches(_ it: Drawn) -> [AnyView] {
    it.plugin.about.wants.sorted { $0.key < $1.key }.map { w in
      let on: Binding<Bool> = isOn ? Binding(get: { kept?.granted.contains(w.key) == true }, set: { if !cards.isDeaf { host.allow(id, hash: it.version.hash, w.key, $0) } }) : Binding(get: { granted.contains(w.key) }, set: { if $0 { granted.insert(w.key) } else { granted.remove(w.key) } })
      // (beside a version that works: what is new in this one, and what that one may do already)
      let isNew = it.isNext && it.was?.about.wants[w.key] == nil, may = it.isNext && !isNew ? kept?.granted.contains(w.key) == true : nil
      return AnyView(PluginWant(want: w.key, reason: Plugins.said(w.value), passes: !it.plugin.about.tools.isEmpty, isNew: isNew, may: may, on: on))
    }
  }
  private func reaches(_ it: Drawn) -> some View {
    let all = switches(it)
    return DetailsRows(all + [AnyView(lock(all.isEmpty, L("ไม่เห็นไฟล์ เครือข่าย แชท หรือคีย์ของคุณ", "It sees no files, no network, no chats, no keys")))], ground: T.ink(0.045)) { _, v in v }
  }
  private func lock(_ isNothing: Bool, _ words: String) -> some View { row("lock", T.done, isNothing ? L("มันไม่แตะอะไรของคุณ", "It reaches nothing of yours") : L("นอกจากนี้มันไม่แตะอะไรของคุณ", "Beyond that it reaches nothing of yours"), words) { EmptyView() } }
  private func row(_ symbol: String, _ ink: Color, _ a: String, _ b: String, @ViewBuilder _ side: () -> some View) -> some View {
    HStack(spacing: 14) {
      Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(ink).frame(width: 24).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 1) { Txt(a, .cardTitle, T.text).fixedSize(horizontal: false, vertical: true); Txt(b, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
      Spacer(minLength: 8)
      side()
    }.padding(.leading, 13).padding(.trailing, 14).padding(.vertical, 9).frame(minHeight: 52)
  }
  /// whoever brought it something last. A name is what somebody says of itself
  private var fed: String? { kept?.fed.map { L("รู้แค่สิ่งที่ oracle บอกมัน ล่าสุด \(Plugins.maker($0.by)) \(Plugins.ago($0.at))", "It knows only what oracles tell it, last \(Plugins.maker($0.by)), \(Plugins.ago($0.at))") } }
  /// once it is on: its version with the way back, what it was allowed, and the way out to somebody else
  private func after(_ it: Drawn) -> [AnyView] {
    var all: [AnyView] = []
    if let n = it.version.number, !isOurs {
      all.append(AnyView(row("clock", T.text2, L("รุ่น \(n)", "Version \(n)"), L("ใช้มาตั้งแต่ ", "since ") + Say.day(Date(timeIntervalSince1970: Double(kept?.since ?? it.version.at))).replacing(/^(Today|Yesterday)/) { $0.output.0.lowercased() }) {
        if let l = kept?.last { Button(Self.back(l)) { if !cards.isDeaf { host.takeBack(id); draw() } }.buttonStyle(Pill(height: 30)).help(L("สิ่งที่มันจำไว้ตอนนั้นกลับมาด้วย", "What it knew then comes back with it")) }
      }))
    }
    all += switches(it)
    let isNothing = it.plugin.about.wants.isEmpty, sees = it.plugin.about.wants.keys.contains(where: \.shows)
    all.append(AnyView(lock(isNothing, !sees ? id == PlanLine.id && isOurs ? L("รู้แค่สิ่งที่ status line บอกมัน", "It knows only what your status line tells it") : fed ?? L("รู้แค่สิ่งที่ oracle บอกมัน", "It knows only what oracles tell it") : L("เมื่อเลิกให้มันดูอย่างใดอย่างหนึ่ง สิ่งที่มันจำไว้จะถูกล้าง", "When you take back what it may see, what it keeps is emptied"))))
    if !isOurs { all.append(AnyView(row("square.and.arrow.up", T.text2, L("ให้คนอื่น", "Give it"), L("สิ่งที่มันรู้ไม่ไปด้วย", "What it knows does not go along")) { Button(L("เป็นไฟล์", "As a file")) { Plugins.give(id) }.buttonStyle(Pill(height: 30)) })) }
    return all
  }

  // ── the buttons ──
  /// one that is never off, has no page and cannot be taken out has none
  private func hasFoot(_ it: Drawn) -> Bool { !isOn || !isOurs || !host.isFree(id) || it.plugin.about.places.contains(.page) }
  @ViewBuilder private func foot(_ it: Drawn) -> some View {
    VStack(spacing: 12) {
      // (nothing goes without a word: what it keeps may hold what it has seen)
      if !isOn, kept?.hasYes == true, host.empties(id, allowed: granted) { Txt(L("สิ่งที่มันจำไว้จะถูกล้าง เพราะอาจมีสิ่งที่คุณไม่ได้อนุญาตแล้ว", "What it keeps will be emptied: it may hold what you do not allow any more"), .small, T.needs).frame(maxWidth: .infinity) }
      if !isOn, let who = Plugins.hears(it.version, of: it.plugin) { Txt(L("พอเปิดแล้ว \(who) จะได้รู้ และส่งข้อมูลมาได้", "Once it is on, \(who) is told, and can bring it something"), .small, T.text2).frame(maxWidth: .infinity) }
      HStack(spacing: 8) {
        if it.isNext { Button(kept?.now.number.map { L("ใช้รุ่น \($0) ต่อ", "Keep version \($0)") } ?? L("ใช้รุ่นเดิมต่อ", "Keep the old one")) { host.refuse(id, hash: it.version.hash); cards.close() }.buttonStyle(Pill(height: 44)) }
        else {
          if isOn, !host.isFree(id) { Button(L("หยุดใช้", "Switch off")) { host.off(id); cards.close() }.buttonStyle(Pill(height: 44)) }
          if !isOurs { Button(L("เอาออก", "Take it out")) { cards.takeOut(id) }.buttonStyle(Pill(kind: .danger, height: 44)).help(L("ไฟล์ของมันไปอยู่ในถังขยะ", "Its files go to the Trash")) }
          // (switched off, after its mistakes or not: the version before works still)
          if !isOn, let l = kept?.last { Button(Self.back(l)) { if !cards.isDeaf { host.takeBack(id); cards.close() } }.buttonStyle(Pill(height: 44)) }
        }
        Spacer(minLength: 8)
        if !isOn { Button(yesWords(it)) { yes(it) }.buttonStyle(Pill(kind: .primary, height: 44)).opacity(cards.isFresh ? 0.35 : 1) }
        else if it.plugin.about.places.contains(.page) { Button(L("เปิดดู", "Open")) { cards.go(id) }.buttonStyle(Pill(kind: .primary, height: 44)) }
      }
    }
  }
  static func back(_ v: PluginHost.Version) -> String { v.number.map { L("กลับไปรุ่น \($0)", "Back to \($0)") } ?? L("กลับไปรุ่นก่อน", "Back to the one before") }
  private func yesWords(_ it: Drawn) -> String {
    let n = granted.count, all = it.plugin.about.wants.count
    // (one of ours: all it asks for is allowed unless a switch says no, and then the button says what it does without)
    if isOurs { let without = Set(it.plugin.about.wants.keys).subtracting(granted).sorted().map(\.without); return L("เปิดใช้", "Activate") + (without.isEmpty ? "" : " " + without.joined(separator: L(" และ", " and "))) }
    return (it.isNext ? it.version.number.map { L("ใช้รุ่น \($0)", "Use version \($0)") } ?? L("ใช้รุ่นนี้", "Use this version") : L("เปิดใช้", "Activate")) + (all == 0 ? "" : n == 0 ? L(" โดยไม่อนุญาตอะไร", ", allow nothing") : n == all ? L(n == 1 ? " และอนุญาตสิ่งที่ขอ" : " และอนุญาตทั้ง \(n) อย่าง", n == 1 ? ", allow it" : n == 2 ? ", allow both" : ", allow all \(n)") : L(" และอนุญาต \(n) จาก \(all) อย่าง", ", allow \(n) of \(all)"))
  }
  private func yes(_ it: Drawn) {
    guard !cards.isDeaf else { cards.tooEarly(); return }
    if host.switchOn(id, hash: it.version.hash, granted: granted) { Plugins.tell(id); cards.close() } else { anew() }
  }
}
