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
struct FaceMark: View {
  let name: String, ring: Color?
  var size: CGFloat = 52
  var body: some View {
    Text(name.prefix(2)).font(.system(size: size * 0.36, weight: .bold)).foregroundStyle(.white).frame(width: size, height: size).background(T.face(name), in: .circle)
      .padding(3).overlay { if let ring { Circle().strokeBorder(ring, lineWidth: 3).padding(-2) } }.accessibilityHidden(true)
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
  static func why(_ l: Lane) -> String {
    let n = l.waits.count, waits = n == 0 ? "" : L(" · รอ \(n) ข้อความ", " · \(n) \(n == 1 ? "waits" : "wait")")
    if !l.open.isEmpty, n == 0 { return l.open[0].stand == .given ? L("ส่งไปแล้ว รอให้ได้ยิน", "Given, not heard yet") : L("ได้ยินแล้ว กำลังตอบ", "Heard, it answers") }
    return switch l.why {
    case .held: L("คุณพักไว้", "Held by you") + waits
    case .before: L("ยังตอบเรื่องก่อนหน้าอยู่", "Still at the one before") + waits
    case .works: n > 1 ? L("กำลังทำงาน · รอ \(n) ข้อความ ส่งรวมกันเมื่อเสร็จ", "At work · \(n) wait, and go together when it is through") : L("กำลังทำงาน", "At work") + waits
    case .asks: L("มีคำถามค้างรอคุณตอบ", "It asks you something") + waits
    case .asleep: L("หลับอยู่ · รอ \(n) ข้อความจนกว่าจะตื่น", "Asleep · \(n) \(n == 1 ? "waits" : "wait") until it is awake")
    case .waking: L("กำลังปลุก", "It is being woken") + waits
    case .wakeFailed: L("ปลุกไม่ตื่น จะลองใหม่เอง", "It did not wake, and is tried again") + waits
    case .limit(let t): L("ติดลิมิตจนถึง \(clock(t))", "At its usage limit until \(clock(t))") + waits
    case .away: L("ไม่ได้เปิดอยู่บนเครื่องนี้", "Not open on this Mac") + waits
    case nil: L("กำลังส่ง", "On its way") + waits
    }
  }
  static func doing(_ d: Doing) -> String {
    switch d {
    case .free: L("ว่าง", "Free"); case .works: L("กำลังทำงาน", "At work"); case .asks: L("มีคำถามรอคุณ", "Asks you something"); case .asleep: L("หลับอยู่", "Asleep")
    case .waking: L("กำลังตื่น", "Waking"); case .limit(let t): L("ติดลิมิตถึง \(clock(t))", "At its limit until \(clock(t))"); case .away: L("ไม่ได้เปิดอยู่", "Not open")
    }
  }
  static func tint(_ d: Doing) -> Color? { switch d { case .works, .waking, .limit: T.works; case .asks: T.needs; default: nil } }
  static func line(_ l: Gateway.Line) -> (String, Color) {
    switch l { case .live: (L("ออนไลน์", "Online"), T.done); case .connecting: (L("กำลังต่อ", "Connecting"), T.works); case .away: (L("ไม่ออนไลน์", "Not online"), T.text2); case .refused: (L("ไม่ออนไลน์", "Not online"), T.danger) }
  }
  static func refused(_ why: String) -> String { why.contains("4014") ? L("เปิด Message Content ในหน้าของ Discord ก่อน", "Switch on Message Content on Discord's page") : why == "no token" ? L("ยังไม่มีโทเคน", "It has no token") : L("Discord ไม่รับโทเคนนี้", "Discord does not take this token") }
  static func trouble(_ s: String) -> String {
    switch s {
    case "off": L("รุ่นทดลองนี้ยังไม่ต่อ Discord จริง", "This prototype does not connect to the real Discord")
    case "bun": L("ต้องมี bun บนเครื่องนี้ก่อน", "It needs bun on this Mac")
    case "silent": L("gateway ไม่ตอบ", "The gateway does not answer")
    case "name": L("ชื่อใช้ได้แค่ตัวอักษรอังกฤษ ตัวเลข และ -", "Letters, digits and - only in the name")
    case "folder": L("ไม่พบโฟลเดอร์นี้", "This folder is not there")
    case "taken": L("oracle นี้มีบอตแล้ว", "This oracle has a bot already")
    case "people": L("ใส่เลขผู้ใช้ Discord ของคุณ", "Your user number in Discord is missing")
    case "token": L("โทเคนไม่ถูกต้อง", "This is no token")
    default: s
    }
  }
  static func clock(_ t: Double) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "HH:mm"; return f.string(from: Date(timeIntervalSince1970: t)) }
}
