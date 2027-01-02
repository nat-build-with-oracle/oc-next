import OracleCore
import OracleKit
import SwiftUI

extension Desk {
  /// what stands on the screen now, for the meter: the page, and what is open beside it. nil: nobody sees the app
  var metered: String? {
    guard isSeen else { return nil }
    let w = cards.last { $0.stand == .open }
    return page.id + (w.map { $0.isScreen ? "+screen" : $0.isHome ? "+home" : $0.isMission ? "+mission" : $0.isCanvas ? "+canvas" : "+chat" } ?? (horn != nil ? "+horn" : ""))
  }
  /// in words: "Sessions, with a chat"
  func meterWords(_ id: String) -> String {
    let p = id.split(separator: "+", maxSplits: 1).map(String.init), first = p.first ?? "", page = Level(rawValue: first)?.words ?? (first == "apps" ? L("แอป", "Apps") : first)
    let beside: String? = switch p.count > 1 ? p[1] : "" { case "chat": L("เปิดแชท", "a chat open"); case "screen": L("เปิดเทอร์มินัล", "a terminal open"); case "mission": L("เปิดภารกิจ", "a mission open"); case "canvas": L("เปิดกระดานในการ์ด", "a canvas open"); case "horn": L("เปิดโทรโข่ง", "the megaphone open"); default: nil }
    return beside.map { page + " · " + $0 } ?? page
  }
}

/// The list in the settings: the page that took the most of the processor on top
struct MeterRows: View {
  let desk: Desk
  var body: some View {
    let all = PageMeter.shared.all, whole = max(0.001, all.reduce(0) { $0 + $1.row.cpu })
    if all.isEmpty { Text(L("ยังไม่มีตัวเลข เปลี่ยนหน้าไปมาสักพักแล้วกลับมาดู", "Nothing yet. Use a few pages and look again")).foregroundStyle(.secondary) }
    ForEach(all.prefix(8), id: \.page) { p, r in
      VStack(alignment: .leading, spacing: 5) {
        HStack(alignment: .firstTextBaseline) { Text(desk.meterWords(p)); Spacer(minLength: 8); Text(String(format: "%.1f %%", r.percent)).monospacedDigit().foregroundStyle(.secondary) }
        GeometryReader { g in Capsule().fill(T.ink(0.1)).overlay(alignment: .leading) { Capsule().fill(T.accent).frame(width: max(4, g.size.width * r.cpu / whole)) } }.frame(height: 5)
        Text(L("\(Int(r.cpu / whole * 100))% ของที่แอปใช้ทั้งหมด · เปิดอยู่ \(Self.time(r.wall))", "\(Int(r.cpu / whole * 100))% of all the app used · open for \(Self.time(r.wall))")).font(.caption).foregroundStyle(.secondary)
      }.padding(.vertical, 3).accessibilityElement(children: .combine)
    }
  }
  private static func time(_ s: Double) -> String { let m = Int(s / 60); return m < 1 ? L("\(Int(s)) วิ", "\(Int(s)) s") : m < 60 ? L("\(m) นาที", "\(m) min") : L("\(m / 60) ชม. \(m % 60) นาที", "\(m / 60) h \(m % 60) min") }
}

/// What the system wrote about the app: that it crashed or hung, and what the last whole day took
struct DiaryRows: View {
  var body: some View {
    let d = Diary.shared, crashes = d.entries.count { $0.kind == .crash }
    LabeledContent { Text(crashes == 0 ? L("ไม่เคย", "none") : "\(crashes)").foregroundStyle(crashes == 0 ? .secondary : T.danger) } label: { Text(L("แอปล้ม", "Crashes")); if d.since > 0 { Text(L("นับตั้งแต่ ", "since ") + Self.day(d.since)).font(.caption).foregroundStyle(.secondary) } }
    ForEach(d.entries.prefix(6)) { e in
      VStack(alignment: .leading, spacing: 2) {
        HStack { Text(Self.name(e.kind)); Spacer(minLength: 8); Text(Self.day(e.at)).foregroundStyle(.secondary) }
        Text([L("รุ่น ", "version ") + e.build, e.words].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).lineLimit(3)
      }.padding(.vertical, 2)
    }
    if let n = d.day, n.open > 0 {
      LabeledContent(L("วันล่าสุดที่นับครบ", "The last whole day"), value: Self.day(n.at))
      LabeledContent(L("เปิดแอปไว้", "Open for"), value: Self.long(n.open)); LabeledContent("CPU", value: Self.long(n.cpu)); LabeledContent(L("การ์ดจอ", "Graphics"), value: Self.long(n.gpu))
      if n.killed > 0 { LabeledContent(L("ถูกปิดเพราะหน่วยความจำเต็ม", "Ended for want of memory"), value: "\(n.killed)") }
    } else { Text(L("ตัวเลขรายวันจะมาหลังใช้ครบหนึ่งวัน", "The numbers of a day come when one is over")).font(.caption).foregroundStyle(.secondary) }
  }
  private static func name(_ k: Diary.Entry.Kind) -> String { switch k { case .crash: L("แอปล้ม", "Crash"); case .hang: L("แอปค้าง", "It hung"); case .cpu: L("ใช้ CPU มากเกิน", "Too much CPU"); case .disk: L("เขียนดิสก์มากเกิน", "Too much written") } }
  private static func day(_ t: Double) -> String { Date(timeIntervalSince1970: t).formatted(.dateTime.day().month(.abbreviated).hour().minute()) }
  private static func long(_ s: Double) -> String { s < 60 ? L("\(Int(s)) วิ", "\(Int(s)) s") : s < 3600 ? L("\(Int(s / 60)) นาที", "\(Int(s / 60)) min") : L("\(Int(s / 3600)) ชม. \(Int(s / 60) % 60) นาที", "\(Int(s / 3600)) h \(Int(s / 60) % 60) min") }
}
