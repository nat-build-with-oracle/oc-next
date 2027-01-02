import OracleCore
import OracleKit
import SwiftUI

// The home of all apps (docs/design-lab.md, "Apps"): what waits for the person and what takes too much; "Yours", the living tiles of all that are on; the icons of all, in one order with
// them; and the shelf, in grey, each with a button: on top while there are only one or two.

struct AppsPage: View {
  let desk: Desk, width: CGFloat
  @Environment(\.isNarrow) private var narrow
  @Namespace private var space
  var body: some View {
    let find = AppFind.one, whole = desk.packs, all = whole.filter(find.fits), side = PluginTiles.side(narrow), isSought = !find.words.trimmingCharacters(in: .whitespaces).isEmpty
    let waits = all.filter(\.waits), heavy = all.filter { $0.plugin.map { $0.heavy != nil && $0.state == .on } ?? false }, icons = all.filter { !$0.isOnShelf && $0.plugin?.state != .waits }, shelf = all.filter { $0.isOnShelf && !$0.waits }
    VStack(alignment: .leading, spacing: 0) {
      if !isSought, desk.places.isTold != true { FirstWords(desk: desk).padding(.horizontal, side + 16).padding(.top, 16).transition(.opacity) }
      if !isSought, find.asksForOne { newcomer(side) }
      if !waits.isEmpty || !heavy.isEmpty {
        // (one alone has the whole line)
        Tiles(least: waits.count + heavy.count > 1 ? 440 : min(1100, width) - 2 * side, gap: 12) {
          ForEach(waits) { Waiting(desk: desk, p: $0) }
          ForEach(heavy) { Heavy(desk: desk, p: $0) }
        }.padding(.horizontal, side).padding(.top, 18)
      }
      if !shelf.isEmpty, shelf.count <= Self.fewOnShelf { shelved(shelf, side) }
      if !isSought { PluginTiles(desk: desk, width: width, isAll: true) }
      if !icons.isEmpty {
        // (six across in a window of 760, nine from 1100 on, four on a phone)
        Tiles(least: narrow ? 84 : Self.pitch, gap: 0) { ForEach(icons) { AppIcon(desk: desk, p: $0, size: narrow ? 60 : Self.icon, space: space) } }.padding(.horizontal, narrow ? 10 : 36).padding(.top, 28)
      }
      if shelf.count > Self.fewOnShelf { shelved(shelf, side) }
      let kinds = AgentKind.all.filter(find.fits)
      if !kinds.isEmpty { AgentShelf(desk: desk, kinds: kinds, side: side) }
      if !isSought, !find.asksForOne, desk.isNewcomer(whole) { newcomer(side) }
      if all.isEmpty, kinds.isEmpty { Txt(L("ไม่มี “\(find.words)”", "No “\(find.words)” here"), .crew.weight(.regular), T.text2).frame(maxWidth: .infinity).padding(.vertical, 60) }
    }.padding(.bottom, 24).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
  }
  /// One or two stand on top, where they are seen: what has just come with a new version lay below everything, and nobody found it. More than that would push away what the person uses every day
  private static let fewOnShelf = 2
  private func shelved(_ shelf: [Pack], _ side: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) { Txt(L("บนชั้น", "On the shelf"), .crew, T.text); Txt("\(shelf.count)", .crew.weight(.regular), T.text2).monospacedDigit() }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader).padding(.horizontal, side + 16).padding(.top, 20)
      Tiles(least: 310, gap: 12) { ForEach(shelf) { Shelved(desk: desk, p: $0, space: space) } }.padding(.horizontal, side).padding(.top, 11)
    }
  }
  /// on top when somebody asks for it, else below everything, while all there is came with the app
  private func newcomer(_ side: CGFloat) -> some View { Newcomer(desk: desk).fixedSize(horizontal: false, vertical: true).padding(.horizontal, side).padding(.top, 18) }
  #if os(macOS)
  static let icon: CGFloat = 72, pitch: CGFloat = 114
  #else
  static let icon: CGFloat = 84, pitch: CGFloat = 122
  #endif
}

/// one that is on: a press goes to its page, and one without a page shows its card
private struct AppIcon: View {
  let desk: Desk, p: Pack, size: CGFloat, space: Namespace.ID
  @State private var spot = PressedAt()
  var body: some View {
    Button { desk.press(p, spot) } label: {
      VStack(spacing: 8) {
        PackIcon(p.symbol, p.colour, size: size, corner: desk.corner(p), badge: p.badge, isNew: p.isNew, ground: T.page).marks(spot)
          .overlay { if desk.shelf.lit == p.id { RoundedRectangle(cornerRadius: size * 0.27 + 5, style: .continuous).strokeBorder(T.accent, lineWidth: 2.5).padding(-6).transition(.opacity) } }.matchedGeometryEffect(id: p.id, in: space, properties: .position)
        Txt(p.name, size < 72 ? .small : .row.weight(.regular), T.text).lineLimit(1)
      }.padding(.horizontal, 2).frame(maxWidth: .infinity).padding(.bottom, 20).contentShape(Rectangle())
    }.buttonStyle(Sinks()).hand().contextMenu { PackMenu(desk: desk, id: p.id, at: spot.onScreen) }.help(p.about).accessibilityLabel(p.heard)
  }
}
/// what is pressed gives way a little
private struct Sinks: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { Hover { over in c.label.scaleEffect(c.isPressed ? 0.94 : 1).brightness(over ? 0.04 : 0).animation(Motion.isLess ? nil : .easeOut(duration: 0.12), value: c.isPressed) } } }

/// a line of this page: icon, name and what there is to say, and a button. One of them for all three kinds
struct AppLine<Icon: View, Button: View>: View {
  let title: String, beside: String?, words: String, least: CGFloat
  var isStrong = true
  @ViewBuilder let icon: () -> Icon
  @ViewBuilder let button: () -> Button
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    HStack(spacing: isStrong ? 15 : 12) {
      icon()
      VStack(alignment: .leading, spacing: 1) {
        HStack(alignment: .firstTextBaseline, spacing: 9) { Txt(title, isStrong ? .crew : .row, T.text).lineLimit(beside == nil && isStrong ? 2 : 1).layoutPriority(1); if let beside { Txt(beside, .small.weight(.semibold), T.needsText).lineLimit(1) } }
        Txt(words, isStrong ? .body : .small, T.text2).lineLimit(narrow ? 3 : 2).fixedSize(horizontal: false, vertical: true)
      }.accessibilityElement(children: .combine)
      Spacer(minLength: 4)
      button()
    }.padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: least).frame(maxHeight: .infinity).background(T.well, in: .rect(cornerRadius: 20, style: .continuous))
  }
}

/// On a device the yes is said on the Mac. A press says so and where: a line that waits for somebody is never dead under the finger
private struct LookThere: View {
  let desk: Desk, p: Pack
  var body: some View { Button(FarMark.shared.isBound ? L("เปิดใช้", "Activate") : L("ดู", "Look")) { desk.shelf.elsewhere = p.id }.buttonStyle(Pill(height: Hand.act)).accessibilityLabel(FarMark.shared.isBound ? L("เปิดใช้\(p.name)", "Activate \(p.name)") : L("ดู\(p.name)", "Look at \(p.name)")) }
}
private extension View {
  @ViewBuilder func leadsThere(_ desk: Desk, _ p: Pack, if isIt: Bool = true) -> some View {
    if Hand.hasCard || !isIt { self } else { contentShape(.rect).onTapGesture { desk.shelf.elsewhere = p.id } }
  }
}

private struct Waiting: View {
  let desk: Desk, p: Pack
  @State private var spot = PressedAt()
  var body: some View {
    let s = p.plugin!, by = desk.soul(s.maker)?.name, new = s.state == .waits ? nil : s.next
    AppLine(title: p.name, beside: new.map { L("รุ่น \($0) รอคุณ", "version \($0) waits for you") } ?? (Hand.hasCard || FarMark.shared.isBound ? L("รอคุณเปิดใช้", "waits for you") : L("เปิดใช้ที่ \(desk.home)", "say yes on \(desk.home)")),
      words: new == nil ? p.about + (by.map { L(" · \($0) ทำ", "\(p.about.last.map { ".!?".contains($0) } ?? true ? "" : ".") \($0) made it") } ?? "") : [by.map { L("จาก \($0)", "From \($0)") }, s.state != .on ? L("ตอนนี้ไม่ได้ใช้อยู่", "it is switched off") : s.version.map { L("รุ่น \($0) ยังทำงานอยู่", "version \($0) goes on until then") }].compactMap { $0 }.joined(separator: " · "), least: 88) {
      PackIcon(p.symbol, p.colour, size: 60, state: new == nil ? .waits : .newer, corner: desk.corner(p), ground: T.well).marks(spot)
    } button: {
      #if os(macOS)
      Button(new.map { L("ดูรุ่น \($0)", "Look at version \($0)") } ?? L("เปิดใช้", "Activate")) { desk.shelf.open(p.id, at: spot.onScreen) }.buttonStyle(Pill(kind: .primary, height: Hand.act)).accessibilityLabel(new.map { L("ดู\(p.name)รุ่น \($0)", "Look at version \($0) of \(p.name)") } ?? L("เปิดใช้\(p.name)", "Activate \(p.name)"))
      #else
      LookThere(desk: desk, p: p)
      #endif
    }.leadsThere(desk, p).contextMenu { PackMenu(desk: desk, id: p.id, at: spot.onScreen) }
  }
}
private struct Heavy: View {
  let desk: Desk, p: Pack
  var body: some View {
    let h = p.plugin!.heavy!, by = desk.soul(h.by)?.name ?? L("มีตัวหนึ่ง", "Somebody"), n = Say.number(Double(h.calls))
    AppLine(title: L("\(p.name) กินแรงกว่าแอปอื่น \(h.times) เท่า", "\(p.name) took \(h.times) times as much as the others"), beside: nil, words: L("วันนี้ \(by) เรียก \(n) ครั้ง", "\(by) called it \(n) times today"), least: 88) {
      PackIcon(p.symbol, p.colour, size: 60, corner: desk.corner(p), ground: T.well)
    } button: { Button(L("ให้พัก", "Let it rest")) { desk.shelf.rest(p.id) }.buttonStyle(Pill(height: Hand.act)).accessibilityLabel(L("ให้\(p.name)พัก", "Let \(p.name) rest")) }
  }
}
/// What an app is, and what to press, in one sentence. It stands here from the first visit on, until one press puts it away
private struct FirstWords: View {
  let desk: Desk
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Txt(Hand.hasTouch ? L("แอปคือการ์ดเล็กๆ ที่ oracle ทำไว้ให้ เช่น ใครรอคุณอยู่ กดเปิดใช้แล้วดูได้ที่หน้านี้ กดค้างถ้าอยากวางไว้หน้าแรก", "An app is a small card that an oracle made for you, like who is waiting for you. Press Activate and see it on this page. Hold it to put it on the first page.")
        : L("แอปคือการ์ดเล็กๆ ที่ oracle ทำไว้ให้ เช่น ใครรอคุณอยู่ กดเปิดใช้แล้วดูได้ที่หน้านี้ คลิกขวาถ้าอยากวางไว้หน้าแรก", "An app is a small card that an oracle made for you, like who is waiting for you. Press Activate and see it on this page. Right-click it to put it on the first page."), .body, T.text).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 4)
      Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.places.isTold = true } } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2).frame(width: 26, height: 22).contentShape(Rectangle().inset(by: -11)) }.buttonStyle(.plain).hand().accessibilityLabel(L("เก็บบรรทัดนี้", "Put this line away"))
    }
  }
}
/// "+ New app", at the right of the head: what one says to an oracle comes up on this page. Where it stands already the press takes it along
struct NewApp: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let find = AppFind.one
    Button { if find.asksForOne { find.take() } else { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { find.asksForOne = true } } } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !narrow { Text(L("แอปใหม่", "New app")) } } }
      .buttonStyle(Pill(kind: .primary, height: 44)).help(L("ให้ oracle ทำแอปให้", "An oracle makes one for you")).accessibilityLabel(L("แอปใหม่", "New app"))
  }
}
extension AppFind {
  func take() { Clip.copy(whose.map { L("ทำแอปในเมนูของ \($0) ใน Oracle Desk ให้หน่อย อ่านวิธีจาก `desk plugin help` ก่อน เริ่มด้วย `desk plugin new ชื่อ --place oracle` ถ้าไม่มีคำสั่ง desk มันอยู่ใน Oracle Desk.app/Contents/Resources บน Mac อยากเห็น: ", "Make me a menu app for \($0) in Oracle Desk. Read `desk plugin help` first, and begin with `desk plugin new NAME --place oracle`. If there is no command desk, it lies in Oracle Desk.app/Contents/Resources on the Mac. I would like to see: ") } ?? L("ทำแอปสำหรับ Oracle Desk ให้หน่อย อ่านวิธีจาก `desk plugin help` ก่อน ถ้าไม่มีคำสั่ง desk มันอยู่ใน Oracle Desk.app/Contents/Resources บน Mac อยากเห็น: ", "Make me an app for Oracle Desk. Read `desk plugin help` first, it says how. If there is no command desk, it lies in Oracle Desk.app/Contents/Resources on the Mac. I would like to see: ")); isTaken = true }
}
/// How one gets an app of one's own. What one says to an oracle is ready to be taken along: the oracle finds the rest by itself (`desk plugin help`)
private struct Newcomer: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let some = (desk.busy + desk.recent(besides: desk.busy)).prefix(3).map(\.first), isTaken = AppFind.one.isTaken
    AppLine(title: AppFind.one.whose.map { L("แอปในเมนูของ \($0)", "A menu app for \($0)") } ?? L("oracle ของคุณทำแอปให้ได้", "Your oracles can make one for you"), beside: nil, words: isTaken ? L("วางในแชทของตัวไหนก็ได้ แล้วเติมว่าอยากเห็นอะไร", "Paste it into a chat with one of them, and add what you would like to see") : L("บอกตัวไหนก็ได้เป็นประโยคว่าอยากเห็นอะไร", "Tell one of them in a sentence what you would like to see"), least: 88) {
      if !narrow { HStack(spacing: -12) { ForEach(some) { FaceView(desk.face($0), size: 40).padding(2.5).background(T.well, in: .circle) } }.accessibilityHidden(true) }
    } button: {
      Button { AppFind.one.take() } label: { HStack(spacing: 6) { Image(systemName: isTaken ? "checkmark" : "doc.on.doc").font(.system(size: 12, weight: .semibold)); Text(isTaken ? L("คัดลอกแล้ว", "Copied") : narrow ? L("คัดลอกคำขอ", "Copy") : L("คัดลอกคำขอไปให้ oracle", "Copy a request for an oracle")) } }.buttonStyle(Pill(kind: .primary, height: Hand.act))
    }
  }
}
private struct Shelved: View {
  let desk: Desk, p: Pack, space: Namespace.ID
  @State private var spot = PressedAt()
  /// back on this screen by one press: our own pages, what came with the app and wants nothing, and what is on and was only put away
  /// (one that stopped so often that it was switched off goes through its card, whoever made it)
  private var isFree: Bool { p.plugin.map { $0.state == .on } ?? true }
  /// it stood here once
  private var wasHere: Bool { desk.places.placed[p.id] != nil }
  var body: some View {
    AppLine(title: p.name, beside: nil, words: p.plugin?.stopped.map { L("หยุดเอง: \(Say.stopped($0))", "Stopped: \(Say.stopped($0))") } ?? p.about, least: 76, isStrong: false) {
      PackIcon(p.symbol, p.colour, size: 44, state: .shelf, corner: desk.corner(p), ground: T.well).marks(spot).matchedGeometryEffect(id: p.id, in: space, properties: .position)
    } button: {
      if isFree {
        Button(wasHere ? L("วางกลับ", "Put back") : L("เปิดใช้", "Activate")) { withAnimation(Motion.isLess ? nil : .spring(duration: 0.4, bounce: 0.12)) { desk.place(p.id, true) } }.buttonStyle(Pill(height: Hand.act)).accessibilityLabel(wasHere ? L("วาง\(p.name)กลับ", "Put \(p.name) back") : L("เปิดใช้\(p.name)", "Activate \(p.name)"))
      } else {
        #if os(macOS)
        Button(L("เปิดใช้", "Activate")) { desk.shelf.open(p.id, at: spot.onScreen) }.buttonStyle(Pill(height: Hand.act)).accessibilityLabel(L("เปิดใช้\(p.name)", "Activate \(p.name)"))
        #else
        LookThere(desk: desk, p: p)
        #endif
      }
    }.leadsThere(desk, p, if: !isFree).contextMenu { PackMenu(desk: desk, id: p.id, at: spot.onScreen) }
  }
}

/// On a device: this one waits for a yes, or is changed, on the Mac, and only there. There is no button for it here
struct ElsewhereCard: View {
  let desk: Desk
  var body: some View {
    let p = desk.shelf.elsewhere.flatMap(desk.pack)
    ZStack {
      if let p {
        let s = p.plugin, by = desk.soul(s?.maker)?.name, isOn = s?.state == .on
        Veil { desk.shelf.elsewhere = nil }
        VStack(spacing: 0) {
          PackIcon(p.symbol, p.colour, size: 84, state: s?.state == .waits ? .waits : s?.state == .off ? .shelf : s?.next != nil ? .newer : .on, corner: desk.corner(p), ground: T.float)
          Txt(p.name, .title, T.text).multilineTextAlignment(.center).padding(.top, 14)
          Txt(p.about, .body, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
          Txt([L("ปลั๊กอิน · ", "Plugin · ") + p.id, by.map { L("จาก \($0)", "from \($0)") }, s?.version.map { L("รุ่น \($0)", "version \($0)") }].compactMap { $0 }.joined(separator: " · "), .small, T.text2).multilineTextAlignment(.center).padding(.top, 10)
          HStack(spacing: 9) { Image(systemName: "laptopcomputer").font(.system(size: 17)).foregroundStyle(T.text2); Txt(isOn && s?.next == nil ? L("ทุกอย่างของมันอยู่ใน Oracle One ที่ \(desk.home)", "All about it is in Oracle One on \(desk.home)") : L("เปิดใช้ได้ที่ \(desk.home) เท่านั้น เพราะมันทำงานที่เครื่องนั้น เปิด Oracle Desk ที่นั่น หน้า แอป แล้วกด เปิดใช้", "Only \(desk.home) can say yes, because it runs there. Open Oracle Desk on it, go to Apps and press Activate"), .row, T.text).fixedSize(horizontal: false, vertical: true) }.padding(.top, 20)
          Button(L("ปิด", "Close")) { desk.shelf.elsewhere = nil }.buttonStyle(Pill(height: 44)).keyboardShortcut(.cancelAction).padding(.top, 14)
        }.padding(24).frame(maxWidth: 400).background(T.float, in: .rect(cornerRadius: 28, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1)).padding(20).transition(.scale(scale: 0.94).combined(with: .opacity))
          .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
      }
    }.moves(.easeOut(duration: 0.18), p?.id)
  }
}
/// the page steps back: what lies over it is all there is now
struct Veil: View {
  var then: () -> Void = {}
  var body: some View { ZStack { Rectangle().fill(.ultraThinMaterial); Rectangle().fill(T.dim) }.ignoresSafeArea().contentShape(Rectangle()).onTapGesture(perform: then).accessibilityHidden(true).transition(.opacity) }
}

/// ⌘1 to ⌘4 are the ways to group the list, ⌘5 is Tasks, ⌘6 Canvas, ⌘7 the app that is kept in the bar, ⌘0 Apps, and there once more, or ⌘F, the field to find one
struct PageKeys: View {
  let desk: Desk
  var body: some View {
    let bar = desk.bar
    ForEach(bar.ways + bar.others) { p in if let page = p.page { Button(p.name) { Visits.shared.stepsAside(); desk.show(page) }.keyboardShortcut(KeyEquivalent(Character(p.level?.key ?? "7"))) } }
    Button(L("แอปทั้งหมด", "All Apps")) { let was = Visits.shared.isShown; Visits.shared.stepsAside(); if desk.page == .apps, !was { find() } else { desk.show(.apps) } }.keyboardShortcut("0")
    Button(L("หาแอป…", "Find an App…"), action: find).keyboardShortcut("f")
    if desk.hasDock { Divider(); Button(desk.dockLow ? L("เรียก Dock กลับมา", "Bring the Dock Back") : L("ซ่อน Dock", "Hide the Dock")) { desk.dockLow.toggle() } }
  }
  private func find() { Visits.shared.stepsAside(); desk.show(.apps); AppFind.one.isOpen = true; AppFind.one.wantsKeys = true }
}
