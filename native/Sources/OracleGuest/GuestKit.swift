// What stands round a guest.swift. `kit` is compiled together with it, for the app as for a picture: Desk, all that a guest knows, and our colours. `shell` is the rest of the
// extension, `picture` a program that draws the same view into a PNG without a window. A guest never sees more of us than this.

public enum GuestKit {
  static let kit = #"""
  import AppKit
  import SwiftUI

  /// What the app hands over. When it is another one, body runs again
  @Observable final class Desk {
    /// "page" or "tile"; "th" or "en"
    fileprivate(set) var place = "page"
    fileprivate(set) var lang = "en"
    /// something may move now: the pointer is on it, and neither Reduce Motion nor Low Power Mode is on. At all other times stand still
    fileprivate(set) var moves = false
    fileprivate var value = Data("null".utf8)
    @ObservationIgnored var line: DeskLine?
    /// What the plugin gave as "guest" in its answer to view. nil: it does not fit T, and then `desk plugin try` says where
    func read<T: Decodable>(_ type: T.Type) -> T? {
      do { return try JSONDecoder().decode(type, from: value) } catch {
        let s = "desk.read(\(type)): the value of plugin.ts does not fit. \(error)"
        if s != said { said = s; FileHandle.standardError.write(Data((s.replacingOccurrences(of: "\n", with: " ") + "\n").utf8)) }
        return nil
      }
    }
    @ObservationIgnored private var said = ""
    func t(_ th: String, _ en: String) -> String { lang == "th" ? th : en }
    /// goes to the plugin's press, as from one of our buttons. After it comes a new value
    func press(_ name: String, _ value: String = "") { line?.press(name, value: value) }
    /// opens an oracle, by an id that stands in the value
    func open(_ agent: String) { line?.open(agent) }
    /// the person sees the whole address first, and says yes or no
    func link(_ address: String) { line?.link(address) }
  }

  /// our colours: they follow light and dark by themselves
  enum Ink {
    static let page = of(0xFFFFFF, 0x171717), card = of(0xF1F0EC, 0x1F1F1F), line = of(0xE2E2E2, 0x2A2A2A), text = of(0x0B0B0C, 0xF5F5F5), second = of(0x636364, 0xAAAAAA)
    static let needs = of(0xD9480F, 0xFF7A2F), works = of(0xE0A12C, 0xE5B454), done = of(0x2C9AA6, 0x5CC3CE), free = of(0xCFCECA, 0x4A4A4A), danger = of(0xCD2834, 0xFF5667), accent = of(0x126FD4, 0x1084FE)
    /// "waiting" "working" "finished" "free"
    static func state(_ s: String) -> Color { ["waiting": needs, "working": works, "finished": done][s] ?? free }
    static func of(_ light: Int, _ dark: Int) -> Color {
      func c(_ x: Int) -> NSColor { NSColor(srgbRed: CGFloat(x >> 16) / 255, green: CGFloat(x >> 8 & 255) / 255, blue: CGFloat(x & 255) / 255, alpha: 1) }
      return Color(nsColor: NSColor(name: nil) { c($0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light) })
    }
  }

  /// the few words between the app and a guest
  @objc(OracleDeskLine) protocol DeskLine { func press(_ name: String, value: String); func open(_ agent: String); func link(_ address: String); func scroll(_ x: Double, _ y: Double, _ phase: Int, _ momentum: Int) }
  @objc(OracleGuestLine) protocol GuestLine { func show(_ d: Data, answer: @escaping @Sendable () -> Void) }
  struct Handed: Codable { var place: String, lang: String, moves: Bool, value: Data }
  extension Desk { func take(_ h: Handed) { if place != h.place { place = h.place }; if lang != h.lang { lang = h.lang }; if moves != h.moves { moves = h.moves }; if value != h.value { value = h.value } } }
  """#

  static let shell = #"""
  import AppKit
  import ExtensionFoundation
  import ExtensionKit
  import SwiftUI

  /// the end of the line in a guest, one for each place it draws in
  @MainActor @Observable final class Seat {
    static let all = ["page": Seat(), "tile": Seat()]
    let desk = Desk()
    var isHere = false
    @ObservationIgnored var line: NSXPCConnection?
    func take(_ x: NSXPCConnection, _ h: Handed, _ then: @escaping @Sendable () -> Void) {
      if line !== x { line = x; desk.line = x.remoteObjectProxy as? DeskLine }
      desk.take(h); isHere = true
      DispatchQueue.main.async { then() }
    }
  }
  final class End: NSObject, GuestLine {
    let place: String
    weak var line: NSXPCConnection?
    init(_ p: String, _ x: NSXPCConnection) { (place, line) = (p, x) }
    func show(_ d: Data, answer: @escaping @Sendable () -> Void) {
      guard let h = try? JSONDecoder().decode(Handed.self, from: d), let line else { return }
      Task { @MainActor in Seat.all[place]?.take(line, h, answer) }
    }
  }
  struct Room: View {
    let seat: Seat
    var body: some View {
      ZStack { if seat.isHere { Guest(desk: seat.desk) } }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.page)
        .environment(\.openURL, OpenURLAction { seat.desk.link($0.absoluteString); return .handled })
    }
  }
  struct Rooms: AppExtensionScene {
    @AppExtensionSceneBuilder var body: some AppExtensionScene { one("page"); one("tile") }
    private func one(_ place: String) -> PrimitiveAppExtensionScene {
      PrimitiveAppExtensionScene(id: place) { Room(seat: Seat.all[place]!) } onConnection: { x in
        (x.exportedInterface, x.exportedObject, x.remoteObjectInterface) = (NSXPCInterface(with: GuestLine.self), End(place, x), NSXPCInterface(with: DeskLine.self))
        x.resume()
        return true
      }
    }
  }
  /// Two fingers over a guest: a scroll view of its own gets what it can use, everything else moves the page under it. That is settled when they begin, and holds until the last of
  /// their swing is over
  @MainActor enum Fingers {
    private static var isForPage: Bool?, hasBegun = false
    /// true: the page has it, and nothing in the guest
    static func goes(_ e: NSEvent) -> Bool {
      let x = e.scrollingDeltaX, y = e.scrollingDeltaY, isWheel = e.phase == [] && e.momentumPhase == []
      if isWheel || e.phase.contains(.began) || e.phase.contains(.mayBegin) { (isForPage, hasBegun) = (nil, false) }
      let own = e.window.flatMap { w in w.contentView.flatMap { $0.hitTest($0.superview?.convert(e.locationInWindow, from: nil) ?? e.locationInWindow) } }.flatMap { $0 as? NSScrollView ?? $0.enclosingScrollView }
      if isForPage == nil {
        guard x != 0 || y != 0 else { return false }
        isForPage = !sequence(first: own, next: { $0?.superview?.enclosingScrollView }).contains { $0.map { moves($0, x, y) } ?? false }
      }
      guard isForPage == true, let s = Seat.all.values.first(where: { $0.isHere }) else { return false }
      // (the page has to hear of a beginning, also when the first of it had no way yet)
      let c = e.cgEvent, phase = !isWheel && !hasBegun && e.phase == .changed ? 1 : c?.getIntegerValueField(.scrollWheelEventScrollPhase) ?? 0
      hasBegun = true
      (s.line?.remoteObjectProxy as? DeskLine)?.scroll(x, y, Int(phase), Int(c?.getIntegerValueField(.scrollWheelEventMomentumPhase) ?? 0))
      return own != nil
    }
    /// sideways: is it wider than its place. Up and down: is there still a way in this direction
    private static func moves(_ s: NSScrollView, _ x: Double, _ y: Double) -> Bool {
      guard let d = s.documentView?.frame else { return false }
      let seen = s.contentView.bounds, i = s.contentInsets
      if abs(x) > abs(y) { return d.width + i.left + i.right > seen.width + 1 }
      guard d.height + i.top + i.bottom > seen.height + 1 else { return false }
      let isUp = (y > 0) == s.contentView.isFlipped
      return isUp ? seen.minY > d.minY - i.top + 1 : seen.maxY < d.maxY + i.bottom - 1
    }
  }
  @main final class Extension: AppExtension {
    init() {
      NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { e in
        nonisolated(unsafe) let e = e
        return MainActor.assumeIsolated { Fingers.goes(e) } ? nil : e
      }
    }
    var configuration: AppExtensionSceneConfiguration { AppExtensionSceneConfiguration(Rooms()) }
  }
  """#

  /// PNG on its output, for one line of JSON on its input. The view stands in a window, as in the app, but one that is never shown; what moves at the beginning comes to its end first.
  /// It is started behind walls, so that what will not work in the app does not work here
  static let picture = #"""
  import AppKit
  import SwiftUI

  struct Shot: Codable { var handed: Handed, width: Double, height: Double, dark: Bool, walk: Double? }
  @main enum Picture {
    @MainActor static func main() {
      guard let s = try? JSONDecoder().decode(Shot.self, from: FileHandle.standardInput.readDataToEndOfFile()) else { exit(2) }
      // (its own print goes aside: only the picture belongs into the picture)
      let out = dup(1)
      dup2(2, 1); setvbuf(stdout, nil, _IOLBF, 0)
      NSApplication.shared.setActivationPolicy(.prohibited)
      let desk = Desk(), size = NSSize(width: s.width, height: s.height)
      desk.take(s.handed)
      let v = NSHostingView(rootView: Guest(desk: desk).frame(width: s.width, height: s.height).background(Ink.page)), w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: true)
      w.appearance = NSAppearance(named: s.dark ? .darkAqua : .aqua)
      w.contentView = v
      v.layoutSubtreeIfNeeded()
      RunLoop.main.run(until: .now + 0.6)
      func scrolls(_ x: NSView) -> NSScrollView? { x as? NSScrollView ?? x.subviews.lazy.compactMap(scrolls).first }
      if let k = s.walk {
        if let q = scrolls(v), let d = q.documentView?.frame {
          let c = q.contentView, i = q.contentInsets, x = d.width + i.left + i.right - c.bounds.width, y = d.height + i.top + i.bottom - c.bounds.height
          c.scroll(to: NSPoint(x: x > 1 ? x * k - i.left : c.bounds.minX, y: x > 1 || y <= 1 ? c.bounds.minY : y * k - i.top)); q.reflectScrolledClipView(c)
          RunLoop.main.run(until: .now + 0.6)
        } else { FileHandle.standardError.write(Data("--walk: there is no ScrollView in it\n".utf8)) }
      }
      guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s.width * 2), pixelsHigh: Int(s.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(3) }
      r.size = size
      v.cacheDisplay(in: v.bounds, to: r)
      guard let d = r.representation(using: .png, properties: [:]) else { exit(3) }
      FileHandle(fileDescriptor: out).write(d)
      exit(0)
    }
  }
  """#

  /// what `desk plugin new ID --guest` writes, and what stands in the help: a whole guest
  public static let example = #"""
  import SwiftUI

  // The type is called Guest and has a `desk`. The app compiles this file by itself and runs it behind walls: no file, no network, no clipboard, no window
  struct Guest: View {
    let desk: Desk
    /// what plugin.ts gives as "guest"
    struct Given: Decodable { var until: Double?, what: String }
    @State private var over: Int?

    var body: some View {
      let g = desk.read(Given.self)
      GeometryReader { room in
        let size = min(room.size.width * 0.5, room.size.height * 0.72)
        VStack(spacing: 18) {
          // once a minute is enough for minutes. Whatever moves faster does so only while desk.moves
          TimelineView(.everyMinute) { now in face(g?.until.map { max(0, ($0 - now.date.timeIntervalSince1970) / 60) }, size) }
          HStack(spacing: 8) {
            ForEach([15, 30, 60], id: \.self) { n in
              Button { desk.press("in", String(n)) } label: {
                Text("\(n) " + desk.t("นาที", "min")).font(.system(size: 14, weight: .medium)).padding(.horizontal, 16).frame(height: 36)
                  .background(over == n ? Ink.line : Ink.card, in: .capsule)
              }.buttonStyle(.plain).onHover { over = $0 ? n : nil }
            }
          }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      }.foregroundStyle(Ink.text)
    }

    /// the hour as a ring, and what is left of it in orange
    private func face(_ left: Double?, _ size: Double) -> some View {
      ZStack {
        Canvas { c, z in
          let r = z.width / 2 - 14, m = CGPoint(x: z.width / 2, y: z.height / 2)
          for i in 0..<60 {
            var p = Path(); let a = Double(i) * .pi / 30 - .pi / 2, long = i % 5 == 0 ? 14.0 : 8
            p.move(to: CGPoint(x: m.x + cos(a) * r, y: m.y + sin(a) * r)); p.addLine(to: CGPoint(x: m.x + cos(a) * (r - long), y: m.y + sin(a) * (r - long)))
            c.stroke(p, with: .color(Double(i) < min(60, left ?? 0) ? Ink.needs : Ink.line), style: StrokeStyle(lineWidth: 4, lineCap: .round))
          }
        }
        VStack(spacing: 2) {
          Text(left.map { "\(Int($0.rounded(.up)))" } ?? "–").font(.system(size: size * 0.26, weight: .semibold)).monospacedDigit()
          Text(desk.t("นาที", "minutes")).font(.system(size: 14)).foregroundStyle(Ink.second)
        }
      }.frame(width: size, height: size)
    }
  }
  """# + "\n"
}
