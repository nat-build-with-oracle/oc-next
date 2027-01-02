import OracleCore
import SwiftUI

// What a plugin shows, in the look of the app it stands in. The plugin only names the parts (Parts.swift); every colour, size, face and time comes from here, and the name over it
// and the mark "Plugin" beside it, too, so that it never passes for the app itself. Nothing in it moves by itself. A clock runs only where it counts a time, once a minute.

/// the colours and letters of an app, for this. A pair is one ink: as a mark, and as words
public struct PartsLook {
  public typealias Ink = (mark: Color, words: Color)
  public var text = Color.primary, second = Color.secondary, line = Color.primary.opacity(0.1), box = Color.primary.opacity(0.05), onText = Color.white
  /// a sign that stands on a mark
  public var onMark = Color(light: "#FFFFFF", dark: "#0E0E0E")
  public var needs: Ink = (.orange, .orange), works: Ink = (.yellow, .primary), done: Ink = (.teal, .teal), free: Ink = (.gray, .secondary), danger: Ink = (.red, .red), accent: Ink = (.blue, .blue)
  public var head = Role(16, .semibold, line: 22, thai: 25), figure = Role(28, .semibold, line: 34, thai: 34), title = Role(20, .semibold, line: 26, thai: 29), row = Role(14.5, .medium, line: 20, thai: 23)
  public var body = Role(14, line: 20, thai: 23), small = Role(12.5, line: 17, thai: 20), mono = Role(12, line: 17, thai: 19, mono: true)
  /// how tall a button and a row are, and a face
  public var press: CGFloat = 30, least: CGFloat = 52, face: CGFloat = 30
  public init() {}
  /// The same without any colour: what is old, or made up. Colour is true
  public var grey: PartsLook {
    var l = self
    let ink: Ink = (second.opacity(0.75), second)
    (l.needs, l.works, l.done, l.danger, l.accent) = (ink, ink, ink, ink, ink)
    return l
  }
  public func ink(_ i: Parts.Ink?) -> Ink {
    switch i { case .needs: needs; case .works: works; case .done: done; case .free: free; case .danger: danger; case .accent: accent; case .second: (second, second); case .text, nil: (text, text) }
  }
}
/// an oracle that a part names by its id: the host knows who that is
public struct PartsAgent { public var name: String, computer: String, face: Face; public init(name: String, computer: String, face: Face) { (self.name, self.computer, self.face) = (name, computer, face) } }
public enum PartsDeed: Equatable, Sendable { case press(String, value: String), open(String) }

/// The parts, in one box. isTile: only the first five rows and the beginning of a long text, until somebody asks for the rest
public struct PartsView: View {
  let parts: Parts, look: PartsLook, isTile: Bool, narrow: Bool, now: Date?, agent: (String) -> PartsAgent?, does: (PartsDeed) -> Void
  @State private var isOpen = false
  /// now: a clock that stands still, for a picture
  public init(_ parts: Parts, look: PartsLook, isTile: Bool = true, narrow: Bool = false, now: Date? = nil, agent: @escaping (String) -> PartsAgent?, does: @escaping (PartsDeed) -> Void) {
    (self.parts, self.look, self.isTile, self.narrow, self.now, self.agent, self.does) = (parts, look, isTile, narrow, now, agent, does)
  }
  static let mostRows = 5, mostLines = 8
  public var body: some View {
    if let now { all(now) } else if parts.hasClock { TimelineView(.everyMinute) { all($0.date) } } else { all(.now) }
  }
  private func all(_ now: Date) -> some View {
    let few = fewer, cut = isTile && !isOpen, side: CGFloat = 16
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(parts.parts.enumerated()), id: \.offset) { i, p in
        if case .rows(let rows) = p {
          let some = cut ? rows.prefix(few.counts[i] ?? 0) : rows[...]
          VStack(spacing: 0) {
            ForEach(Array(some.enumerated()), id: \.offset) { n, r in
              row(r, now).overlay(alignment: .top) { if n > 0 || i > 0 { Rectangle().fill(look.line).frame(height: 1).padding(.leading, n > 0 ? side : 0) } }
            }
            if few.at == i { more(few.rest) }
          }.padding(.top, i > 0 && !some.isEmpty ? 14 : 0)
        } else { one(p, now, cut).padding(.horizontal, side).padding(.top, i == 0 ? 16 : 14) }
      }
      if few.at == parts.parts.count { more(0).padding(.top, 12) } else if !endsWithRows { Color.clear.frame(height: 16) }
    }.frame(maxWidth: .infinity, alignment: .leading).background(look.box, in: .rect(cornerRadius: 16, style: .continuous)).clipShape(.rect(cornerRadius: 16, style: .continuous))
  }
  /// the line that unfolds the rest: under the list that goes on, or at the end when only a text does
  private func more(_ rest: Int) -> some View {
    Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { isOpen.toggle() } } label: {
      HStack(spacing: 6) { Txt(isOpen ? L("ย่อ", "Show less") : rest == 0 ? L("อ่านทั้งหมด", "Read all of it") : L("อีก \(rest)", "\(rest) more"), look.small.weight(.semibold), look.text); Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(look.second).rotationEffect(.degrees(isOpen ? 180 : 0)) }
        .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().overlay(alignment: .top) { Rectangle().fill(look.line).frame(height: 1).padding(.leading, 16) }
  }
  private var endsWithRows: Bool { if case .rows(let r)? = parts.parts.last { !r.isEmpty } else { false } }
  /// What a folded tile has: so many rows of each list, and after which part the line stands that brings the others. at: nil, all of it is there
  private var fewer: (counts: [Int: Int], rest: Int, at: Int?) {
    var left = Self.mostRows, counts: [Int: Int] = [:], rest = 0, at: Int?, isLong = false
    guard isTile else { return ([:], 0, nil) }
    for (i, p) in parts.parts.enumerated() {
      switch p {
      case .rows(let r):
        let n = min(left, r.count)
        (counts[i], left, rest) = (n, left - n, rest + r.count - n)
        if n < r.count, at == nil { at = i }
      case .text(let t, _, _): isLong = isLong || t.count > 500 || t.count(where: \.isNewline) >= Self.mostLines
      default: break
      }
    }
    return (counts, rest, at ?? (isLong ? parts.parts.count : nil))
  }

  @ViewBuilder func one(_ p: Parts.Part, _ now: Date, _ cut: Bool) -> some View {
    switch p {
    case .text(let t, let l, let ink):
      let role = switch l { case .title: look.title; case .body: look.body; case .small: look.small; case .mono: look.mono }
      Txt(t, role, ink.map { look.ink($0).words } ?? (l == .small ? look.second : look.text)).lineLimit(cut ? Self.mostLines : nil).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    case .numbers(let all):
      FlowRow(spacing: narrow ? 24 : 36, line: 12) { ForEach(Array(all.enumerated()), id: \.offset) { _, n in
        VStack(alignment: .leading, spacing: 1) { Txt(counted(n.value, now), look.figure, look.ink(n.ink).words).lineLimit(1); if let a = n.about { Txt(a, look.small, look.second).lineLimit(1) } }.frame(maxWidth: narrow ? 260 : 420, alignment: .leading).fixedSize(horizontal: true, vertical: false).accessibilityElement(children: .combine)
      } }
    case .ticks(let all): PartsTicks(all: all, look: look)
    case .buttons(let all): FlowRow(spacing: 8) { ForEach(Array(all.enumerated()), id: \.offset) { _, b in PartsButton(b: b, look: look, does: does) } }
    case .rows: EmptyView()
    case .big, .ring, .chart, .faces, .steps: PartsMark(p, in: .page, look: look, now: now, agent: agent, does: does).frame(maxWidth: .infinity, alignment: .leading)
    // (those two are a page's: PartsPage; and words for an oracle stand in its menu: PartsMenu)
    case .section, .table, .say, .mascot: EmptyView()
    }
  }

  /// A row that names an oracle always has the oracle's own name in it, and a press on it opens the oracle: the arrow says so. The plugin's words stand under the name
  @ViewBuilder func row(_ r: Parts.Row, _ now: Date) -> some View {
    let who = r.agent.flatMap(agent), value = r.value.map { counted($0, now) }
    // (its own name stands there already, also when whoever wrote this says it once more)
    let under = who == nil ? r.sub : [r.title == who?.name ? nil : r.title, r.sub].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? who?.computer
    let words = HStack(spacing: 12) {
      if let who { FaceView(who.face, size: look.face) } else if let i = r.icon { PartsIcon(i).font(.system(size: 17)).foregroundStyle(look.ink(r.ink).mark).frame(width: look.face).accessibilityHidden(true) }
      VStack(alignment: .leading, spacing: 1) {
        if let t = who?.name ?? r.title { Txt(t, look.row, who == nil && r.icon == nil && r.ink != nil ? look.ink(r.ink).words : look.text).lineLimit(1).truncationMode(.middle) }
        // (where there is no room beside it, the time stands with the words)
        if under != nil || narrow && value != nil {
          HStack(spacing: 0) { if let under { Txt(under, look.small, look.second).lineLimit(1) }; if narrow, let value { Txt((under == nil ? "" : " · ") + value, look.small, look.second).lineLimit(1).layoutPriority(1) } }
        }
      }
      Spacer(minLength: 8)
      if !narrow, let value { Txt(value, look.small, look.second).monospacedDigit().lineLimit(1).frame(maxWidth: 220, alignment: .trailing).fixedSize(horizontal: true, vertical: false) }
      if who != nil { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(look.second).accessibilityHidden(true) }
    }
    let id = r.agent ?? ""
    Hover { over in
      HStack(spacing: 10) {
        if who != nil { Button { does(.open(id)) } label: { words.frame(maxHeight: .infinity).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("เปิดแชท", "Open the chat")) } else { words.accessibilityElement(children: .combine) }
        if let b = r.button { PartsButton(b: b, look: look, about: who?.name ?? r.title, most: narrow ? 120 : 240, does: does) }
      }.padding(.leading, 16).padding(.trailing, 14).padding(.vertical, 8).frame(minHeight: look.least).fixedSize(horizontal: false, vertical: true).background(look.text.opacity(over && who != nil ? 0.04 : 0))
    }
  }
  private func counted(_ v: Parts.Value, _ now: Date) -> String { Say.value(v, now) }
}
extension String { var nonEmpty: String? { isEmpty ? nil : self } }

extension Say {
  /// words as they are, or a time that is counted
  public static func value(_ v: Parts.Value, _ now: Date) -> String {
    switch v {
    case .words(let w): w
    case .since(let t): counted(now.timeIntervalSince1970 - Double(t))
    // (it ends at the time itself, so a minute that has begun is one)
    case .until(let t): counted((Double(t) - now.timeIntervalSince1970 + 59).rounded(.down))
    }
  }
  /// The same for large letters: a number, and small behind it what it counts. 44 min · 5:12 h · 3 days
  public static func figure(_ v: Parts.Value, _ now: Date) -> (number: String, unit: String?) {
    let s: TimeInterval
    switch v { case .words(let w): return (w, nil); case .since(let t): s = now.timeIntervalSince1970 - Double(t); case .until(let t): s = (Double(t) - now.timeIntervalSince1970 + 59).rounded(.down) }
    let m = max(0, Int(s / 60)), h = m / 60
    if m < 60 { return ("\(m)", L("นาที", "min")) }
    return h < 48 ? (m % 60 == 0 ? "\(h)" : "\(h):\(m % 60 < 10 ? "0" : "")\(m % 60)", L("ชม.", "h")) : ("\(h / 24)", L("วัน", "days"))
  }
  /// a time without its minutes from the first hour on, where there is little room: 21 min · 3 h · 2 days
  static func short(_ v: Parts.Value, _ now: Date) -> String {
    let s: Double
    switch v { case .words(let w): return w; case .since(let t): s = now.timeIntervalSince1970 - Double(t); case .until(let t): s = Double(t) - now.timeIntervalSince1970 + 59 }
    let m = max(0, Int(s / 60))
    return counted(m < 60 ? s : Double(m / 60) * 3600)
  }
  public static func step(_ s: Parts.Steps.State) -> String { switch s { case .done: L("เสร็จแล้ว", "done"); case .now: L("กำลังทำ", "now"); case .no: L("ไม่ผ่าน", "failed"); case .next: L("ยังไม่ถึง", "not yet") } }
  /// 0 min · 44 min · 5 h 12 min · 3 days: whole minutes that a plugin has the host count
  public static func counted(_ seconds: TimeInterval) -> String {
    let m = max(0, Int(seconds / 60)), h = m / 60
    if m < 60 { return L("\(m) นาที", "\(m) min") }
    if h < 48 { return m % 60 == 0 ? L("\(h) ชม.", "\(h) h") : L("\(h) ชม. \(m % 60) นาที", "\(h) h \(m % 60) min") }
    return L("\(h / 24) วัน", "\(h / 24) days")
  }
  /// why a plugin stands still, for the person. What the plugin's maker needs is in PluginStop itself
  public static func stopped(_ k: PluginStop.Kind) -> String {
    switch k {
    case .steps, .time: L("คำนวณนานเกินไป", "It calculated for too long")
    case .memory: L("ใช้หน่วยความจำมากเกินไป", "It wanted too much memory")
    case .busy: L("เครื่องไม่ว่างพอ", "The Mac was too busy")
    case .trap: L("โปรแกรมของมันพัง", "Its program crashed")
    case .answer: L("ตอบมาแบบที่อ่านไม่ได้", "Its answer could not be read")
    case .imports, .exports: L("ไม่ใช่โปรแกรมของปลั๊กอิน", "It is no program of a plugin")
    case .runner: L("ตัวที่รันมันปิดไป", "What runs it has ended")
    }
  }
}

/// a symbol by its name, or a puzzle piece where this device has none of that name
struct PartsIcon: View {
  let name: String
  init(_ name: String) { self.name = name }
  var body: some View { Image(systemName: Symbols.has(name) ? name : "puzzlepiece") }
}
public enum Symbols {
  public static func has(_ name: String) -> Bool {
    #if os(macOS)
    NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
    #else
    UIImage(systemName: name) != nil
    #endif
  }
}

/// strokes side by side, one for each: ten points for one, and closer together when there are more than fit
struct PartsTicks: View {
  let all: [Parts.Tick], look: PartsLook
  var body: some View {
    let marks = all.flatMap { Array(repeating: look.ink($0.ink).mark, count: $0.count) }
    Canvas { c, z in
      let pitch = min(10, z.width / CGFloat(max(1, marks.count))), w = max(1, pitch * 0.7)
      for (i, m) in marks.enumerated() { c.fill(Path(roundedRect: CGRect(x: CGFloat(i) * pitch, y: 0, width: w, height: z.height), cornerRadius: min(2, w / 2)), with: .color(m)) }
    }.frame(height: marks.isEmpty ? 0 : 18).accessibilityElement().accessibilityLabel(all.map { "\($0.count)" }.joined(separator: " + ")).accessibilityAddTraits(.isImage)
  }
}

struct PartsButton: View {
  let b: Parts.Button, look: PartsLook
  /// what it is about, for one who hears it; and lower than the others, in a line of a tile; and how wide its words may be
  var about: String?, high: CGFloat?, most: CGFloat = 240
  let does: (PartsDeed) -> Void
  @State private var asks = false
  @State private var time = Date.now
  var body: some View {
    Button {
      switch b.deed {
      case .press(let p, let v): does(.press(p, value: v))
      case .open(let a): does(.open(a))
      // (there is a field for them in the menu of an oracle alone: PartsMenu)
      case .words: break
      case .time(_, let start): time = Self.begin(start); asks = true
      }
    } label: { Text(b.words).lineLimit(1).frame(maxWidth: most).fixedSize(horizontal: true, vertical: false) }
      .buttonStyle(PartsPill(look: look, isPrimary: b.isPrimary, high: high)).accessibilityLabel(about.map { "\(b.words): \($0)" } ?? b.words)
      .popover(isPresented: $asks) {
        VStack(spacing: 14) {
          DatePicker(b.words, selection: $time, displayedComponents: .hourAndMinute).labelsHidden()
            #if os(iOS)
            .datePickerStyle(.wheel)
            #endif
          Button(L("ตกลง", "OK")) { asks = false; if case .time(let p, _) = b.deed { does(.press(p, value: Self.words(time))) } }.buttonStyle(PartsPill(look: look, isPrimary: true)).keyboardShortcut(.defaultAction)
        }.padding(20).presentationCompactAdaptation(.popover)
      }
  }
  /// where the clock stands when it opens: at the time that was said, else at the next full hour (the present minute would be a whole day from now)
  static func begin(_ start: String?) -> Date { start.flatMap(date) ?? Calendar.current.nextDate(after: .now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? .now }
  private static func date(_ s: String) -> Date? { let p = s.split(separator: ":").compactMap { Int($0) }; return p.count == 2 ? Calendar.current.date(bySettingHour: p[0], minute: p[1], second: 0, of: .now) : nil }
  private static func words(_ d: Date) -> String { let c = Calendar.current.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) }
}
struct PartsPill: ButtonStyle {
  let look: PartsLook, isPrimary: Bool
  var high: CGFloat?
  func makeBody(configuration c: Configuration) -> some View {
    Hover { over in
      c.label.font(.system(size: look.small.size, weight: .semibold)).foregroundStyle(isPrimary ? look.onText : look.text).padding(.horizontal, high == nil ? 14 : 10).frame(height: high ?? look.press)
        .background(isPrimary ? look.text.opacity(over ? 0.86 : 1) : look.text.opacity(over ? 0.13 : 0.08), in: .capsule).scaleEffect(c.isPressed ? 0.98 : 1).contentShape(Rectangle().inset(by: -3)).hand()
    }
  }
}
