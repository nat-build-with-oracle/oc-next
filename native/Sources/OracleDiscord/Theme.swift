import OracleCore
import OracleKit
import SwiftUI

/// the paper of Oracle Desk
enum T {
  static let page = Color(light: "#FFFFFF", dark: "#171717"), card = Color(light: "#F1F0EC", dark: "#1F1F1F"), well = Color(light: "#F4F3F0", dark: "#0E0E0E")
  static let line = Color(light: "#E2E2E2", dark: "#2A2A2A"), text = Color(light: "#0B0B0C", dark: "#F5F5F5"), text2 = Color(light: "#636364", dark: "#AAAAAA"), text3 = Color(light: "#6D6D6D", dark: "#959595")
  static let accent = Color(light: "#126FD4", dark: "#1084FE"), onText = Color(light: "#FFFFFF", dark: "#171717")
  static let danger = Color(light: "#CD2834", dark: "#FF5667"), needs = Color(light: "#B23A08", dark: "#FF8A47"), works = Color(light: "#8F5A00", dark: "#E5B454"), done = Color(light: "#1F7680", dark: "#5CC3CE")
  static func ink(_ a: Double) -> Color { Color(light: "#0B0B0C", dark: "#F5F5F5", lightAlpha: a, darkAlpha: a) }
  /// one of a few quiet colours for a face, always the same for a name
  static func face(_ s: String) -> Color { let all = ["#2F6B4A", "#7A5136", "#4B4A86", "#8A4A5C", "#2C6C7C", "#6A5A2A"]; return RGB(all[s.unicodeScalars.reduce(0) { $0 + Int($1.value) } % all.count]).color }
}
extension Role {
  static let title = Role(32, .semibold, line: 40, thai: 46), sub = Role(16, line: 23, thai: 26), name = Role(18, .semibold, line: 24, thai: 27)
  static let body = Role(15, line: 21, thai: 24), strong = Role(15, .semibold, line: 21, thai: 24), small = Role(13.5, line: 18, thai: 21), smallStrong = Role(13.5, .semibold, line: 18, thai: 21)
}
struct Pill: ButtonStyle {
  var isFirst = false, isSmall = false
  @Environment(\.isEnabled) private var on
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font((isSmall ? Role.smallStrong : .strong).font).lineLimit(1).fixedSize().foregroundStyle(isFirst ? T.onText : T.text).padding(.horizontal, isSmall ? 14 : 18).frame(height: isSmall ? 32 : 40)
      .background(isFirst ? T.text : T.ink(c.isPressed ? 0.14 : 0.08), in: .capsule).opacity(on ? 1 : 0.4).contentShape(.capsule).hand()
  }
}
/// the oracle's own face, as in the other apps. Two letters only for one that has none
struct FaceMark: View {
  let name: String, face: Face?, ring: Color?
  var size: CGFloat = 52
  var body: some View {
    Group {
      if let face { FaceView(face, size: size) }
      else { Text(name.prefix(2)).font(.system(size: size * 0.36, weight: .bold)).foregroundStyle(.white).frame(width: size, height: size).background(T.face(name), in: .circle) }
    }.padding(3).overlay { if let ring { Circle().strokeBorder(ring, lineWidth: 3).padding(-2) } }.accessibilityHidden(true)
  }
}
/// A small sign at the edge of a row, in the room beside it. It is seen when the pointer is on the row or the keyboard is on it, so that a calm page stays calm; to VoiceOver it is there always
struct Edge<Sign: View>: ViewModifier {
  var isShown = true
  @ViewBuilder let sign: () -> Sign
  @State private var isOn = false
  @FocusState private var isReached: Bool
  func body(content: Content) -> some View {
    content.padding(.trailing, 20)
      .overlay(alignment: .trailing) { if isShown { sign().focused($isReached).opacity(isOn || isReached ? 1 : 0.01) } }
      .contentShape(.rect).onHover { isOn = $0 }.padding(.trailing, -20)
  }
}
struct Cross: View {
  let words: String, then: () -> Void
  var body: some View { Button(action: then) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(T.text2).frame(width: 20, height: 28).contentShape(.rect) }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words) }
}
/// a field to write or paste into. A click at its edge counts, too
struct Well: ViewModifier {
  var isNow = false
  @FocusState private var isIn: Bool
  func body(content: Content) -> some View {
    content.focused($isIn).textFieldStyle(.plain).padding(.horizontal, 16).frame(height: 46).background(T.well, in: .rect(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(isNow ? T.accent : T.line, lineWidth: isNow ? 1.5 : 1)).contentShape(.rect).onTapGesture { isIn = true }
  }
}
/// On or off. The one of macOS turns grey as soon as another app is in front, and one that is on looks as if it were off
struct Flip: ToggleStyle {
  func makeBody(configuration c: Configuration) -> some View {
    Button { c.isOn.toggle() } label: {
      Circle().fill(.white).padding(3).frame(width: 46, height: 28, alignment: c.isOn ? .trailing : .leading).background(c.isOn ? T.accent : T.ink(0.2), in: .capsule).contentShape(.capsule)
    }.buttonStyle(.plain).hand().moves(.snappy(duration: 0.18), c.isOn).accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
  }
}
/// one of a few, side by side
struct Choice<V: Hashable>: View {
  let all: [(V, String)], now: V, then: (V) -> Void
  var body: some View {
    HStack(spacing: 0) {
      ForEach(all, id: \.0) { v, words in
        Button { then(v) } label: { Txt(words, .smallStrong, v == now ? T.onText : T.text2).padding(.horizontal, 14).frame(height: 32).background(v == now ? T.text : .clear, in: .capsule).contentShape(.capsule) }
          .buttonStyle(.plain).hand().accessibilityAddTraits(v == now ? .isSelected : [])
      }
    }.padding(3).background(T.ink(0.08), in: .capsule)
  }
}

/// what stands and waits, in words
@MainActor enum Words {
  /// Given a minute ago, and still nobody has seen it in the chat although nothing is being done there: a person has to look. (While it works the words may stand in its line)
  static func isLost(_ m: Mail, _ d: Doing, _ now: Date) -> Bool { m.stand == .given && now.timeIntervalSince1970 - m.moved > 60 && d != .works && d != .waking }
  static func why(_ l: Lane, _ now: Date) -> String {
    let n = l.waits.count, waits = n == 0 ? "" : L(" · มี\u{a0}\(n)\u{a0}ข้อความรอ", " · \(n)\u{a0}\(n == 1 ? "waits" : "wait")")
    // What the oracle itself does comes first: one that has heard a message and stops at a question answers nobody before the person has answered it
    if !(l.isHeld && l.open.isEmpty) {
      switch l.doing {
      case .asks: return L("มีคำถามรอคุณตอบ", "It asks you something") + (n == 0 ? "" : L(" · มี\u{a0}\(n)\u{a0}ข้อความรออยู่", " · \(n)\u{a0}\(n == 1 ? "waits" : "wait") behind it"))
      case .limit(let t, let isTold): return limit(t, isTold) + waits
      case .signedOut: return L("ยังไม่ได้ล็อกอิน Claude", "Nobody is signed in to Claude there") + waits
      default: break
      }
    }
    if let m = l.open.first {
      if isLost(m, l.doing, now) { return L("ส่งไปแล้ว แต่ยังไม่ขึ้นในแชท ลองเปิดดูหน่อย", "Given, but not in its chat: please have a look") + waits }
      if n == 0 { return m.stand == .given ? L("ส่งไปแล้ว รอเปิดอ่าน", "Given, not heard yet") : L("อ่านแล้ว กำลังตอบ", "Heard, it answers") }
    }
    return switch l.why {
    case .held: L("คุณพักไว้", "Held by you") + waits
    case .before: L("ยังตอบเรื่องก่อนหน้าอยู่", "Still at the one before") + waits
    case .works:
      if n < 2 { L("กำลังทำงาน", "At work") + waits }
      else if l.goesTogether { L("กำลังทำงาน · มี \(n) ข้อความรอ เสร็จแล้วส่งรวดเดียว", "At work · \(n) wait, and go together when it is through") }
      else { L("กำลังทำงาน · มี \(n) ข้อความรอ เสร็จแล้วทยอยส่ง", "At work · \(n) wait, and go one by one when it is through") }
    case .asks: L("มีคำถามรอคุณตอบ", "It asks you something") + waits
    case .signedOut: L("ยังไม่ได้ล็อกอิน Claude", "Nobody is signed in to Claude there") + waits
    case .asleep: L("หลับอยู่ · มี \(n) ข้อความรอจนกว่าจะตื่น", "Asleep · \(n) \(n == 1 ? "waits" : "wait") until it is awake")
    case .waking: L("กำลังปลุก", "It is being woken") + waits
    case .typing: L("คุณพิมพ์ค้างไว้ในแชทของตัวนี้", "You have begun to write there") + waits
    case .trust: L("ถามว่าเชื่อถือโฟลเดอร์ของมันไหม เปิดดูแล้วตอบที", "It asks whether it may trust its folder: open it and answer") + waits
    case .wakeFailed(let t): (t.map { L("ปลุกไม่ตื่น จะลองอีกที \(clock($0))", "It did not wake. Next try at \(clock($0))") } ?? L("ปลุกหลายครั้งแล้วไม่ตื่น ลองเปิดดูหน่อย", "It does not wake: please have a look")) + waits
    case .limit(let t, let isTold): limit(t, isTold) + waits
    case .away: L("ไม่ได้เปิดอยู่บนเครื่องนี้", "Not open on this Mac") + waits
    case nil: L("กำลังส่ง", "On its way") + waits
    }
  }
  /// (isTold false: Claude Code named no time, and this one is ours)
  private static func limit(_ t: Double, _ isTold: Bool) -> String { isTold ? L("ติดลิมิต ใช้ได้อีกที \(clock(t))", "At its usage limit until \(clock(t))") : L("ติดลิมิต จะลองใหม่ \(clock(t))", "At its usage limit, tried again at \(clock(t))") }
  static func doing(_ d: Doing) -> String {
    switch d {
    case .free: L("ว่าง", "Free"); case .works: L("กำลังทำงาน", "At work"); case .asks: L("มีคำถามรอคุณ", "Asks you something"); case .typing: L("คุณพิมพ์ค้างไว้", "You have begun to write there"); case .asleep: L("หลับอยู่", "Asleep")
    case .waking: L("กำลังตื่น", "Waking"); case .limit(let t, let isTold): isTold ? limit(t, true) : L("ติดลิมิต", "At its usage limit"); case .signedOut: L("ยังไม่ได้ล็อกอิน Claude", "Not signed in to Claude"); case .away: L("ไม่ได้เปิดอยู่", "Not open")
    }
  }
  /// orange: it needs the person. Yellow: it goes on by itself
  static func tint(_ l: Lane, _ now: Date) -> Color? {
    if l.why == .wakeFailed(until: nil) || l.why == .trust || l.open.contains(where: { isLost($0, l.doing, now) }) { return T.needs }
    return switch l.doing { case .works, .waking, .limit: T.works; case .asks, .typing, .signedOut: T.needs; default: nil }
  }
  static func line(_ l: Gateway.Line) -> (String, Color) {
    switch l { case .live: (L("ออนไลน์", "Online"), T.done); case .connecting: (L("กำลังต่อ", "Connecting"), T.works); case .away: (L("ไม่ออนไลน์", "Not online"), T.text2); case .deaf: (L("ข้อความไม่เข้า", "Deaf"), T.needs); case .refused: (L("ไม่ออนไลน์", "Not online"), T.danger) }
  }
  /// What Discord, or the way to it, has against a bot. Only the first two are cured by another token
  enum Fault { case token, none, content, pipe, program(String) }
  static func fault(_ why: String) -> Fault {
    if why == "no token" { return .none }
    if why == "no pipe" { return .pipe }
    if why.hasPrefix("4014") { return .content }
    if let n = why.split(separator: " ").first, n.count == 4, n.allSatisfy(\.isNumber), n != "4004" { return .program(String(n)) }
    return .token
  }
  static func refused(_ f: Fault) -> String {
    switch f {
    case .token: L("Discord ไม่รับโทเคนนี้", "Discord does not take this token")
    case .none: L("ยังไม่มีโทเคน", "It has no token")
    case .content: L("ยังไม่ได้เปิด Message Content ที่ Discord", "Message Content is switched off at Discord")
    case .pipe: L("ส่งโทเคนให้ gateway ไม่ได้", "The token could not be handed to the gateway")
    case .program(let n): L("gateway มีปัญหา (\(n)) ไม่เกี่ยวกับโทเคน", "A fault of the gateway (\(n)), not of the token")
    }
  }
  static func trouble(_ s: String) -> String {
    switch s {
    case "off": L("รุ่นทดลองนี้ยังไม่ต่อ Discord จริง", "This prototype does not connect to the real Discord")
    case "bun": L("ต้องติดตั้ง bun บนเครื่องนี้ก่อน", "It needs bun on this Mac")
    case "silent": L("gateway ไม่ตอบ", "The gateway does not answer")
    case "fell": L("gateway หยุดเอง กำลังเปิดให้ใหม่", "The gateway stopped by itself and is being started again")
    case "config", "log": L("เขียนไฟล์ของแอปไม่ได้ ดูว่าดิสก์เต็มหรือเปล่า", "The app cannot write its files: is the disk full?")
    case "name": L("ชื่อใช้ได้แค่ตัวอักษรอังกฤษ ตัวเลข และ -", "Letters, digits and - only in the name")
    case "folder": L("ไม่พบโฟลเดอร์ของ oracle ตัวนี้", "The folder of this oracle is not there")
    case "taken": L("oracle ตัวนี้มีบอตแล้ว", "This oracle has a bot already")
    case "people": L("ตรงนี้ต้องเป็นตัวเลขยาว ๆ ไม่ใช่ชื่อ", "This has to be a long number, not a name")
    case "token": L("นี่ไม่ใช่โทเคน ลองก๊อปมาใหม่", "This is no token: please copy it again")
    case "twice": L("โทเคนนี้เป็นของบอตอีกตัวที่ลงทะเบียนไว้แล้ว", "Another bot here has this token already")
    default: L("เก็บข้อความไม่ได้: \(s)", "The messages cannot be kept: \(s)")
    }
  }
  /// with the day in front when it is another one
  static func clock(_ t: Double) -> String {
    let f = DateFormatter(), d = Date(timeIntervalSince1970: t), isToday = Calendar.current.isDateInToday(d)
    f.locale = Locale(identifier: isToday || L("th", "en") == "en" ? "en_GB" : "th_TH"); f.dateFormat = isToday ? "HH:mm" : "d MMM HH:mm"
    return f.string(from: d)
  }
}
