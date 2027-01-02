import SwiftUI

/// The widget as it looks, without WidgetKit: a check draws it, too. One number says what matters now: who waits for the person, else who works. Everything else is small
public struct GlanceView: View {
  public enum Size { case small, medium, large }
  let g: GlanceNote, size: Size, face: Image?, isPlain: Bool, isEmpty: Bool
  /// isPlain: the system gives it one colour. isEmpty: the app has never been open
  public init(_ g: GlanceNote, size: Size, face: Image?, isPlain: Bool = false, isEmpty: Bool = false) { (self.g, self.size, self.face, self.isPlain, self.isEmpty) = (g, size, face, isPlain, isEmpty) }
  @Environment(\.colorScheme) private var look
  private func L(_ th: String, _ en: String) -> String { g.isThai ? th : en }
  private func ink(_ m: GlanceNote.Mood) -> Color {
    let dark = look == .dark
    func c(_ l: UInt32, _ d: UInt32) -> Color { let v = dark ? d : l; return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
    return switch m { case .needs: c(0xD9480F, 0xFF7A2F); case .works: c(0xE0A12C, 0xE5B454); case .done: c(0x2C9AA6, 0x5CC3CE); case .free: c(0xB4B3AE, 0x6A6A6A); case .asleep: c(0xDAD9D5, 0x4A4A4A) }
  }
  private var lead: GlanceNote.Mood { [.needs, .works, .done, .free].first { g.count($0) > 0 } ?? .asleep }
  private var words: String {
    switch lead {
    case .needs: L("รอคุณตอบ", "waiting for you")
    case .works: L("กำลังทำ", "working")
    case .done: L("เสร็จแล้ว", "done")
    case .free: L("พร้อม", "ready")
    case .asleep: g.places.isEmpty ? L("ยังไม่เปิดที่ไหน", "open nowhere") : L("หลับอยู่", "asleep")
    }
  }
  private var rows: [GlanceNote.Place] { let order: [GlanceNote.Mood] = [.needs, .works, .done, .free, .asleep]; return g.places.enumerated().sorted { (order.firstIndex(of: $0.element.mood)!, $0.offset) < (order.firstIndex(of: $1.element.mood)!, $1.offset) }.map(\.element) }

  public var body: some View {
    if isEmpty {
      VStack(alignment: .leading, spacing: 8) { who; Spacer(minLength: 0); Text(L("เปิดแอปนี้หนึ่งครั้ง แล้วสถานะจะขึ้นตรงนี้", "Open the app once, and its state shows here")).font(.system(size: 13)).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    } else {
      switch size {
      case .small: VStack(alignment: .leading, spacing: 0) { who; Spacer(minLength: 4); number; if let r = rows.first { Text(r.title).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).padding(.top, 3) } }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      case .medium: HStack(alignment: .top, spacing: 18) { VStack(alignment: .leading, spacing: 0) { who; Spacer(minLength: 4); number }.frame(width: 122, alignment: .leading); VStack(alignment: .leading, spacing: 0) { list(3); Spacer(minLength: 4); counts } }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      case .large: VStack(alignment: .leading, spacing: 0) { who; number.padding(.top, 16); list(6).padding(.top, 14); Spacer(minLength: 8); counts }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      }
    }
  }
  private var who: some View {
    HStack(spacing: 7) {
      if let face, !isPlain { face.resizable().scaledToFill().frame(width: 24, height: 24).clipShape(Circle()) }
      Text(g.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
      if size != .medium, !isEmpty { Spacer(minLength: 4); time }
    }
  }
  private var number: some View {
    VStack(alignment: .leading, spacing: -2) {
      if lead != .asleep { Text("\(g.count(lead))").font(.system(size: size == .large ? 56 : 44, weight: .bold)).monospacedDigit().foregroundStyle(lead == .needs ? ink(.needs) : .primary).minimumScaleFactor(0.6) }
      HStack(spacing: 5) { Circle().fill(ink(lead)).frame(width: 8, height: 8); Text(words).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8) }
    }
  }
  private func list(_ n: Int) -> some View {
    VStack(alignment: .leading, spacing: size == .large ? 9 : 6) {
      ForEach(Array(rows.prefix(n).enumerated()), id: \.offset) { _, r in
        HStack(spacing: 7) {
          Circle().fill(ink(r.mood)).frame(width: 7, height: 7)
          Text(r.title).font(.system(size: 13)).lineLimit(1).foregroundStyle(r.mood == .asleep ? .secondary : .primary)
          Spacer(minLength: 4)
          if size == .large { Text(r.computer).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1) }
        }
      }
      if rows.count > n { Text(L("และอีก \(rows.count - n)", "and \(rows.count - n) more")).font(.system(size: 12)).foregroundStyle(.secondary) }
    }
  }
  /// (when it was so: the app writes only while it is open)
  private var time: some View { Text(g.at, style: .time).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).fixedSize() }
  private var counts: some View {
    HStack(spacing: 10) {
      if let n = g.inbox { count("tray", n, L("จดหมายใหม่", "new letters")) }
      if let n = g.pulls { count("arrow.triangle.pull", n, L("PR เปิดอยู่", "open pull requests")) }
      if let n = g.issues { count("circle.dotted", n, L("issue เปิดอยู่", "open issues")) }
      Spacer(minLength: 0)
      if size == .medium { time }
    }
  }
  private func count(_ symbol: String, _ n: Int, _ words: String) -> some View {
    HStack(spacing: 3) { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)); Text("\(n)").font(.system(size: 12, weight: .medium)).monospacedDigit() }.foregroundStyle(.secondary).accessibilityElement(children: .ignore).accessibilityLabel("\(n) \(words)")
  }
}
