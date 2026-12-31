import OracleCore
import OracleKit
import SwiftUI

// What comes back when they sleep, over the list of who shall: two large numbers, as an app that tidies a computer has them. Memory comes back at once. Of the disk only what was built, and only with the
// tick below: it can be built again, but that takes a while. A press on the numbers says it computer by computer (Nat, 31 Dec 2026)

struct Claim: View {
  let desk: Desk, m: Many, narrow: Bool
  var body: some View {
    let who = m.goers, ram = m.ram(who), disk = m.disk(who), hosts = Dictionary(grouping: who, by: \.host).map { ($0.key, m.ram($0.value), m.disk($0.value)) }.sorted { ($1.1, $0.0) < ($0.1, $1.0) }
    VStack(spacing: 8) {
      Button { if hosts.count > 1 { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { m.isSplit.toggle() } } } label: {
        HStack(spacing: 8) {
          tile(L("ได้ RAM คืน", "Memory back"), ram, T.done, m.isWeighed ? L("จาก \(who.count) ตัว วัดจริง", "from \(who.count), measured") : L("กำลังวัด…", "measuring…"), isSure: m.isWeighed)
          tile(L("ดิสก์ ไฟล์ build", "Disk, build files"), disk, m.sweeps && disk > 0 ? T.done : T.text, !m.isWeighed ? L("กำลังวัด…", "measuring…") : disk == 0 ? L("ไม่มีอะไรให้ล้าง", "nothing to clear") : m.sweeps ? L("จะล้างให้ด้วย", "cleared, too") : L("ล้างได้ ถ้าติ๊กข้างล่าง", "with the tick below"), isSure: m.isWeighed)
        }.contentShape(Rectangle())
      }.buttonStyle(.plain).hand(hosts.count > 1).accessibilityLabel(L("ได้ RAM คืน \(Self.words(ram)) ดิสก์ล้างได้ \(Self.words(disk))", "Memory back \(Self.words(ram)), disk that can be cleared \(Self.words(disk))")).accessibilityHint(hosts.count > 1 ? L("แตะเพื่อดูรายเครื่อง", "Press for each computer") : "")
      if m.isSplit, hosts.count > 1 {
        let most = hosts.map(\.1).max() ?? 1
        VStack(spacing: 5) {
          ForEach(hosts, id: \.0) { h in
            HStack(spacing: 10) {
              Txt(h.0, .small.weight(.semibold), T.text).lineLimit(1).frame(width: 84, alignment: .leading)
              GeometryReader { g in Capsule().fill(T.ink(0.1)).overlay(alignment: .leading) { Capsule().fill(T.done).frame(width: max(6, g.size.width * h.1 / most)) } }.frame(height: 8)
              Txt(Self.words(h.1) + (h.2 > 0 ? " + " + Self.words(h.2) : ""), .small, T.text2).monospacedDigit().lineLimit(1).fixedSize()
            }.frame(height: 20)
          }
        }.padding(12).background(T.ink(0.05), in: .rect(cornerRadius: 14, style: .continuous))
      }
      if m.isWeighed, disk > 0 {
        Button { m.sweeps.toggle() } label: {
          HStack(spacing: 11) {
            Image(systemName: m.sweeps ? "checkmark.circle.fill" : "circle").font(.system(size: 19)).foregroundStyle(m.sweeps ? T.accent : T.text3)
            VStack(alignment: .leading, spacing: 0) { Txt(L("ล้างไฟล์ build ด้วย", "Clear what they built, too"), .row, T.text).lineLimit(1); Txt(L("สร้างใหม่ได้ ครั้งหน้าช้าลงหนึ่งรอบ", "It can be built again, once that takes longer"), .small, T.text2).lineLimit(1) }
            Spacer(minLength: 6); Txt(Self.words(disk), .row.weight(.semibold), T.text).monospacedDigit().fixedSize()
          }.padding(.horizontal, 14).frame(height: 52).background(T.ink(0.05), in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().accessibilityAddTraits(m.sweeps ? .isSelected : [])
      }
    }
  }
  /// so much higher the sheet is with it
  static func high(_ m: Many) -> CGFloat { let n = Set(m.goers.map(\.host)).count; return 104 + (m.isWeighed && m.disk(m.goers) > 0 ? 60 : 0) + (m.isSplit && n > 1 ? CGFloat(n) * 25 + 27 : 0) }
  private func tile(_ name: String, _ n: Double, _ ink: Color, _ note: String, isSure: Bool) -> some View {
    let (number, unit) = Self.parts(n)
    return VStack(alignment: .leading, spacing: 1) {
      Txt(name, .small, T.text2).lineLimit(1)
      HStack(alignment: .firstTextBaseline, spacing: 5) { Text(isSure || n == 0 ? number : "~" + number).font(.system(size: 34, weight: .bold)).monospacedDigit().contentTransition(.numericText()); Text(unit).font(.system(size: 16, weight: .semibold)) }.foregroundStyle(n == 0 ? T.text3 : ink).lineLimit(1).minimumScaleFactor(0.7).opacity(isSure ? 1 : 0.6)
      Txt(note, .small, T.text2).lineLimit(1).minimumScaleFactor(0.85)
    }.padding(.horizontal, 14).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 16, style: .continuous)).animation(Motion.isLess ? nil : .easeOut(duration: 0.2), value: n)
  }
  static func parts(_ b: Double) -> (String, String) { let g = b / 1_073_741_824; return b == 0 ? ("0", "GB") : g < 0.95 ? ("\(max(1, Int((b / 1_048_576).rounded())))", "MB") : (String(format: g < 99.5 ? "%.1f" : "%.0f", g), "GB") }
  static func words(_ b: Double) -> String { let p = parts(b); return p.0 + " " + p.1 }
}
