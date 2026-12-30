import AppKit
import ExtensionFoundation
import ExtensionKit
import OracleCore
import OracleKit
import SwiftUI

public enum GuestDeed: Equatable, Sendable { case press(String, value: String), open(String) }

/// A place where a guest draws, or the closed parts of the same plugin. The parts stand there until the guest has drawn itself, and again as soon as it is gone: one fades into the
/// other, and what stands under them moves once
public struct GuestPlace<Closed: View>: View {
  let id: String, name: String, guest: PluginGuest, place: PluginPlace, value: JSON?, lang: String, height: CGFloat, isSeen: Bool, look: PartsLook, does: (GuestDeed) -> Void
  @ViewBuilder let closed: () -> Closed
  /// the guest has drawn itself; its place is on the screen; the sheet with macOS's switch is open
  @State private var isDrawn = false
  @State private var isIn = false
  @State private var asks = false
  /// the pointer: on it, when it moved last, and whether it lies still
  @State private var isOver = false
  @State private var moved = Date.distantPast
  @State private var isStill = true
  /// it is made for longer than a second
  @State private var isLong = false
  /// lang: "th" or "en". isSeen: false while the window is hidden. does: what a press in it means for the app
  public init(_ id: String, name: String, guest: PluginGuest, place: PluginPlace, value: JSON?, lang: String, height: CGFloat, isSeen: Bool = true, look: PartsLook, does: @escaping (GuestDeed) -> Void, @ViewBuilder closed: @escaping () -> Closed) {
    (self.id, self.name, self.guest, self.place, self.value, self.lang, self.height, self.isSeen, self.look, self.does, self.closed) = (id, name, guest, place, value, lang, height, isSeen, look, does, closed)
  }
  private var house: GuestHouse { .shared }
  public var body: some View {
    let one = house.all[id], ready = one?.state == .ready && one?.guest == guest ? one?.identity : nil, shows = isDrawn && ready != nil && value != nil
    VStack(alignment: .leading, spacing: 10) {
      if let words = said(one) { note(words, one?.state) }
      ZStack(alignment: .top) {
        if shows { Color.clear.frame(height: height) } else { closed().transition(.opacity) }
      }.frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
          if let ready, let value, isIn {
            // (it draws at its full size before one sees it, so that nothing in it jumps)
            GuestRoom(id: id, identity: ready, cdhash: one?.cdhash ?? "", handed: Handed(place: place.rawValue, lang: lang, moves: isOver && (!isStill || house.walked.contains(id)) && house.mayMove(), value: value.data), drawn: { isDrawn = $0 }, does: does)
              .id("\(guest.hash) \(place.rawValue)").frame(height: height).clipShape(.rect(cornerRadius: 16, style: .continuous)).opacity(shows ? 1 : 0).allowsHitTesting(shows)
              .onContinuousHover { if case .active = $0 { point(true) } else { point(false) } }
              .accessibilityLabel(name)
          }
        }
        .moves(.easeInOut(duration: 0.28), shows)
    }
    .onAppear { come(isSeen) }.onDisappear { come(false) }.onChange(of: isSeen) { come(isSeen) }
    .onChange(of: guest) { if isIn { come(false); come(true) } }
    .onChange(of: ready == nil) { if ready == nil { isDrawn = false } }
    .task(id: moved) { guard isOver else { return }; try? await Task.sleep(for: .seconds(Self.calm)); if !Task.isCancelled { isStill = true } }
    .task(id: one?.state == .making) { isLong = false; guard one?.state == .making else { return }; try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { isLong = true } }
    .sheet(isPresented: $asks) { GuestSwitch(name: name, listed: guest.listed, look: look) }
    .sheet(isPresented: Binding(get: { house.link?.id == id }, set: { if !$0 { house.link = nil } })) { if let l = house.link { GuestLink(name: name, address: l.address, look: look) } }
    .onChange(of: house.isPointed, initial: true) { if let p = house.isPointed { point(p) } }
  }
  private func come(_ on: Bool) { guard on != isIn else { return }; isIn = on; if on { house.enter(id, guest, name) } else { house.leave(id); isDrawn = false } }
  /// A pointer that lies still for a quarter of a minute is nobody's any more
  private static var calm: Double { 15 }
  private func point(_ on: Bool) { if house.isPointed != nil || GuestHouse.isMoved { house.touched(id, more: on ? Self.calm : 0) }; isOver = on; if on { if isStill { isStill = false }; if moved.timeIntervalSinceNow < -1 { moved = .now } } else { isStill = true } }

  private func said(_ o: GuestHouse.One?) -> String? {
    switch o?.state {
    case .making: isLong ? L("กำลังเตรียม “\(name)” บน Mac เครื่องนี้", "“\(name)” is being made ready on this Mac") : nil
    case .asks: L("“\(name)” วาดหน้านี้เองได้ macOS จะถามคุณหนึ่งครั้ง", "“\(name)” can draw this by itself. macOS asks you once")
    case .ended(let e): switch e {
      case .crashed: L("ส่วนที่ “\(name)” วาดเองหยุดกลางคัน ตอนนี้แสดงแบบธรรมดาแทน", "What “\(name)” draws by itself has crashed. This is its plain form")
      case .silent: L("ส่วนที่ “\(name)” วาดเองไม่ตอบ ตอนนี้แสดงแบบธรรมดาแทน", "What “\(name)” draws by itself does not answer. This is its plain form")
      case .other: L("โปรแกรมที่ตอบไม่ใช่ตัวที่คุณอนุญาต จึงไม่ได้แสดงมัน", "The program that answered is not the one you said yes to, so it is not shown")
      case .greedy(let n): L("ปิดส่วนที่ “\(name)” วาดเองแล้ว เพราะทำงานไม่หยุดทั้งที่ไม่มีใครแตะ เปลืองแบต (\(n)% ของหนึ่งคอร์)", "“\(name)” was stopped: it kept working while nobody touched it, which costs battery (\(n)% of a core)")
      case .large(let n): L("ปิดส่วนที่ “\(name)” วาดเองแล้ว เพราะใช้หน่วยความจำ \(n) MB", "“\(name)” was stopped: it took \(n) MB of memory")
      case .windows: L("ปิดส่วนที่ “\(name)” วาดเองแล้ว เพราะเปิดหน้าต่างของตัวเองไม่หยุด", "“\(name)” was stopped: it kept opening windows of its own")
      }
    // (the reason is for whoever wrote it, and stands in the hint)
    case .no: L("“\(name)” วาดเองไม่ได้บน Mac นี้ จึงแสดงแบบธรรมดา", "“\(name)” cannot draw by itself on this Mac. This is its plain form")
    default: o?.hint == nil ? nil : L("“\(name)” จะเปิดหน้าต่างของตัวเอง เลยปิดให้แล้ว", "“\(name)” wanted to open a window of its own. It was closed")
    }
  }
  private func note(_ words: String, _ s: GuestHouse.State?) -> some View {
    let isOut = { switch s { case .ended, .no: true; default: false } }()
    return HStack(spacing: 12) {
      Image(systemName: s == .asks ? "switch.2" : s == .making ? "hammer" : isOut ? "pause.circle" : "macwindow").font(.system(size: 15, weight: .medium)).foregroundStyle(isOut ? look.needs.mark : look.second).frame(width: 22).accessibilityHidden(true)
      Txt(words, look.small, look.text).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 8)
      switch s {
      case .asks: Button(L("ดูสวิตช์", "Show the switch")) { asks = true }.buttonStyle(GuestPill(look: look, isPrimary: true))
      case .ended, .no: Button(L("ลองอีกครั้ง", "Try again")) { house.again(id) }.buttonStyle(GuestPill(look: look))
      default: EmptyView()
      }
    }.padding(.leading, 14).padding(.trailing, 10).frame(minHeight: 48).background(look.box, in: .rect(cornerRadius: 14, style: .continuous))
      .help({ if case .no(let why)? = s { why } else { "" } }())
  }
}

struct GuestPill: ButtonStyle {
  let look: PartsLook
  var isPrimary = false
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: look.small.size, weight: .semibold)).foregroundStyle(isPrimary ? look.onText : look.text).padding(.horizontal, 14).frame(height: look.press)
      .background(isPrimary ? look.text : look.text.opacity(0.08), in: .capsule).opacity(c.isPressed ? 0.8 : 1).contentShape(Capsule()).hand().fixedSize()
  }
}

// ── the line ──
struct Handed: Codable, Equatable { var place: String, lang: String, moves: Bool, value: Data }
@objc(OracleDeskLine) protocol DeskLine { func press(_ name: String, value: String); func open(_ agent: String); func link(_ address: String); func scroll(_ x: Double, _ y: Double, _ phase: Int, _ momentum: Int) }
@objc(OracleGuestLine) protocol GuestLine { func show(_ d: Data, answer: @escaping () -> Void) }

/// the view of another process, and the line to it. Nothing of it is seen before the program at the other end has proved to be the one that was checked, and has drawn
private struct GuestRoom: NSViewControllerRepresentable {
  let id: String, identity: AppExtensionIdentity, cdhash: String, handed: Handed, drawn: (Bool) -> Void, does: (GuestDeed) -> Void
  func makeCoordinator() -> Talk { Talk(id, cdhash) }
  func makeNSViewController(context: Context) -> EXHostViewController {
    let r = EXHostViewController(), t = context.coordinator
    (t.handed, t.drawn, t.does, t.view) = (handed, drawn, does, r.view)
    GuestHouse.shared.stands(id, r.view)
    r.delegate = t
    r.placeholderView = NSView()
    r.configuration = .init(appExtension: identity, sceneID: handed.place)
    t.waits()
    return r
  }
  func updateNSViewController(_ r: EXHostViewController, context: Context) { let t = context.coordinator; (t.drawn, t.does) = (drawn, does); if t.handed != handed { t.handed = handed; t.show() } }
  func sizeThatFits(_ p: ProposedViewSize, nsViewController: EXHostViewController, context: Context) -> CGSize? { p.replacingUnspecifiedDimensions() }
  static func dismantleNSViewController(_ r: EXHostViewController, coordinator t: Talk) { t.isOver = true; t.line?.invalidate(); t.line = nil; r.configuration = nil }
}

@MainActor final class Talk: NSObject, EXHostViewControllerDelegate {
  let id: String, cdhash: String
  var handed: Handed?, line: NSXPCConnection?, drawn: (Bool) -> Void = { _ in }, does: (GuestDeed) -> Void = { _ in }, isOver = false
  weak var view: NSView?
  private var hasDrawn = false, said: [Date] = []
  init(_ id: String, _ cdhash: String) { (self.id, self.cdhash) = (id, cdhash) }
  private var house: GuestHouse { .shared }

  func hostViewControllerDidActivate(_ c: EXHostViewController) {
    guard !isOver, let x = try? c.makeXPCConnection() else { return }
    // (macOS starts whatever is registered under this name. Only the very program that was looked at gets a word from us)
    x.setCodeSigningRequirement("cdhash H\"\(cdhash)\"")
    (x.remoteObjectInterface, x.exportedInterface, x.exportedObject) = (NSXPCInterface(with: GuestLine.self), NSXPCInterface(with: DeskLine.self), Ear(self))
    x.resume()
    line = x
    house.began(id, x.processIdentifier)
    show()
  }
  func hostViewControllerWillDeactivate(_ c: EXHostViewController, error: Error?) { if !isOver { line = nil; drawn(false); if error != nil { house.gone(id, .crashed) } } }
  func show() {
    guard let line, let handed, let d = try? JSONEncoder().encode(handed) else { return }
    let g = line.remoteObjectProxyWithErrorHandler { [weak self] e in Task { @MainActor in self?.failed(e as NSError) } } as? GuestLine
    g?.show(d) { [weak self] in Task { @MainActor in self?.answered() } }
  }
  private func answered() {
    guard !hasDrawn, !isOver else { return }
    hasDrawn = true
    if let line { house.began(id, line.processIdentifier) }
    // (its first picture is on its way to the screen)
    Task { try? await Task.sleep(for: .milliseconds(80)); if !isOver, line != nil { drawn(true) } }
  }
  private func failed(_ e: NSError) {
    guard !isOver else { return }
    if e.code == NSXPCConnectionCodeSigningRequirementFailure { drawn(false); house.stop(id, .other) }
  }
  /// a Mac that is very busy may take ten seconds to start it
  func waits() { Task { try? await Task.sleep(for: .seconds(40)); if !hasDrawn, !isOver { house.stop(id, .silent) } } }

  /// from a hand of the person's, and not more often than a hand can
  private func isMeant() -> Bool {
    said.removeAll { $0.timeIntervalSinceNow < -5 }
    guard hasDrawn, !isOver, said.count < 10, house.hand(view) else { house.refused(id); return false }
    said.append(.now)
    house.touched(id)
    return true
  }
  func press(_ name: String, value: String) { if name.count <= PluginAnswer.longestPress, value.count <= PluginAnswer.longestValue, isMeant() { does(.press(name, value: value)) } }
  func open(_ agent: String) { if agent.count <= 60, isMeant() { does(.open(agent)) } }
  func link(_ address: String) { if house.link == nil, isMeant() { house.link = (id, address) } }
  /// Two fingers over it, that it had no use for: the page under it moves. Only when they are there; and it is no touch, because a guest can say this for ever
  func scroll(_ x: Double, _ y: Double, _ phase: Int, _ momentum: Int) {
    guard x.isFinite, y.isFinite, abs(x) < 5000, abs(y) < 5000, let s = view?.enclosingScrollView, house.fingers(view), let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(y), wheel2: Int32(x), wheel3: 0) else { return }
    // (as the system counts them in a CGEvent, which is not as NSEvent does)
    c.setIntegerValueField(.scrollWheelEventIsContinuous, value: phase == 0 && momentum == 0 ? 0 : 1)
    c.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase)); c.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum))
    if let e = NSEvent(cgEvent: c) { s.scrollWheel(with: e) }
  }
}
/// (the line calls on a thread of its own, and holds this one for as long as it lives)
private final class Ear: NSObject, DeskLine {
  weak var talk: Talk?
  private let lock = NSLock()
  private var second = 0, words = 0
  init(_ t: Talk) { talk = t }
  /// One after the other, as they were said, and not more than two hands could say: a trackpad speaks 120 times a second. The rest is lost before our main thread hears of it
  private func on(_ go: @escaping @MainActor (Talk) -> Void) {
    let now = Int(ProcessInfo.processInfo.systemUptime)
    guard lock.withLock({ if now != second { (second, words) = (now, 0) }; words += 1; return words <= 240 }) else { return }
    DispatchQueue.main.async { [weak talk] in MainActor.assumeIsolated { if let talk { go(talk) } } }
  }
  func press(_ name: String, value: String) { on { $0.press(name, value: value) } }
  func open(_ agent: String) { on { $0.open(agent) } }
  func link(_ address: String) { on { $0.link(address) } }
  func scroll(_ x: Double, _ y: Double, _ phase: Int, _ momentum: Int) { on { $0.scroll(x, y, phase, momentum) } }
}

// ── what the person is asked ──
/// macOS's own list with its own switch, drawn by macOS. Over it one sentence of ours. There is no other way to the switch, and we look for none
struct GuestSwitch: View {
  /// listed: what macOS calls it, in every language the same
  let name: String, listed: String, look: PartsLook
  @Environment(\.dismiss) private var dismiss
  private struct List: NSViewControllerRepresentable { func makeNSViewController(context: Context) -> EXAppExtensionBrowserViewController { EXAppExtensionBrowserViewController() }; func updateNSViewController(_ v: EXAppExtensionBrowserViewController, context: Context) {} }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Txt(name == listed ? L("เปิดสวิตช์ของ “\(name)” ข้างล่างนี้ แล้วมันจะวาดหน้าของมันเอง", "Switch “\(name)” on below, and it draws its own page")
        : L("เปิดสวิตช์ “\(listed)” ข้างล่างนี้ แล้ว “\(name)” จะวาดหน้าของมันเอง", "Switch “\(listed)” on below, and “\(name)” draws its own page"), look.row, look.text).fixedSize(horizontal: false, vertical: true)
      List().frame(height: 320).clipShape(.rect(cornerRadius: 10, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(look.line))
      HStack {
        Txt(L("“\(name)” แตะไฟล์ เครือข่าย และคลิปบอร์ดไม่ได้ สวิตช์นี้เป็นของ macOS เอง", "“\(name)” reaches no file, no network and no clipboard. The switch is macOS's own"), look.small, look.second).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 12)
        Button(L("เสร็จแล้ว", "Done")) { dismiss() }.buttonStyle(GuestPill(look: look, isPrimary: true)).keyboardShortcut(.defaultAction)
      }
    }.padding(20).frame(width: 520)
  }
}

/// An address that a guest wants to have opened. It could carry away what the guest was handed, so all of it stands here
struct GuestLink: View {
  let name: String, address: String, look: PartsLook
  @Environment(\.dismiss) private var dismiss
  /// It may come up under a finger that is pressing already: Open does something only after a second of rest
  @State private var since = Date.now
  @State private var isReady = false
  /// only a page on the web, and in letters one can tell apart: no name in it that hides
  static func good(_ s: String) -> URL? { guard s.count <= 2000, s.unicodeScalars.allSatisfy({ $0.value > 32 && $0.value < 127 }), let u = URL(string: s), u.scheme == "https", u.host()?.isEmpty == false, u.user() == nil else { return nil }; return u }
  var body: some View {
    let u = Self.good(address)
    VStack(alignment: .leading, spacing: 14) {
      Txt(u == nil ? L("“\(name)” จะเปิดที่อยู่นี้ แต่ที่นี่เปิดให้เฉพาะหน้า https", "“\(name)” wanted to open this address. Only https pages open from here") : L("“\(name)” จะเปิดหน้านี้ในเบราว์เซอร์", "“\(name)” wants to open this page in your browser"), look.row, look.text).fixedSize(horizontal: false, vertical: true)
      ScrollView { Text(PluginText.short(address, most: 2000)).font(look.mono.font).foregroundStyle(look.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(12) }
        .frame(maxHeight: 180).fixedSize(horizontal: false, vertical: true).background(look.box, in: .rect(cornerRadius: 10, style: .continuous))
      if u != nil { Txt(L("เจ้าของเว็บจะเห็นทุกตัวอักษรในที่อยู่นี้ อ่านก่อนเปิด", "Whoever owns this page sees every letter of the address. Read it first"), look.small, look.second).fixedSize(horizontal: false, vertical: true) }
      HStack(spacing: 8) {
        Spacer(minLength: 0)
        Button(u == nil ? L("ปิด", "Close") : L("ไม่เปิด", "Do not open")) { dismiss() }.buttonStyle(GuestPill(look: look)).keyboardShortcut(.cancelAction)
        if let u { Button(L("เปิด", "Open")) { guard -since.timeIntervalSinceNow > 1 else { (since, isReady) = (.now, false); return }; dismiss(); Mac.open(u) }.buttonStyle(GuestPill(look: look, isPrimary: true)).opacity(isReady ? 1 : 0.35) }
      }
    }.padding(20).frame(width: 480).task(id: since) { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { isReady = true } }
  }
}
