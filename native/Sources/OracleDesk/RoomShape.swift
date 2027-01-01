import OracleCore
import OracleKit
import SwiftUI

// How those in a room sit (Nat, 1 Jan 2027: "choose layout to 1 | 2 | 3 or current or like rotate"): side by side, one of them large and the others over each other beside it, or in rows of two or three. They are the shapes
// of /herdr-room, which arranges the same people in the terminal; here only this page changes, and nobody's pane is moved. Turned, everybody goes on by one place. Each room keeps its own

enum RoomShape: String, CaseIterable, Identifiable {
  case large, columns, grid
  var id: String { rawValue }
  @MainActor var words: String { switch self { case .large: L("ตัวแรกใหญ่ ที่เหลือซ้อนข้างๆ", "The first one large"); case .columns: L("เรียงข้างกัน", "Side by side"); case .grid: L("เป็นตาราง", "In a grid") } }
  var symbol: String { switch self { case .large: "rectangle.leadinghalf.inset.filled"; case .columns: "rectangle.split.3x1"; case .grid: "rectangle.split.2x2" } }
  /// what a room begins with: three as herdr sets them, one at the left and two beside it
  static func first(_ n: Int) -> RoomShape { n == 3 ? .large : .grid }

  /// Where each of them sits. No seat becomes too small to read in: what has no room then is scrolled to
  func seats(_ n: Int, in size: CGSize, gap: CGFloat = 12) -> (all: [CGRect], needs: CGSize) {
    guard n > 1 else { return (n == 1 ? [CGRect(origin: .zero, size: size)] : [], size) }
    let least = CGSize(width: 300, height: 230)
    switch self {
    case .columns:
      let w = max(least.width, (size.width - gap * CGFloat(n - 1)) / CGFloat(n))
      return ((0..<n).map { CGRect(x: CGFloat($0) * (w + gap), y: 0, width: w, height: size.height) }, CGSize(width: max(size.width, w * CGFloat(n) + gap * CGFloat(n - 1)), height: size.height))
    case .large:
      let rest = n - 1, big = ((size.width - gap) * (rest == 1 ? 0.62 : 0.54)).rounded(), side = size.width - gap - big, high = max(least.height, (size.height - gap * CGFloat(rest - 1)) / CGFloat(rest)), all = high * CGFloat(rest) + gap * CGFloat(rest - 1)
      return ([CGRect(x: 0, y: 0, width: big, height: size.height)] + (0..<rest).map { CGRect(x: big + gap, y: CGFloat($0) * (high + gap), width: side, height: high) }, CGSize(width: size.width, height: max(size.height, all)))
    case .grid:
      let columns = n > 4 && size.width >= 1360 ? 3 : 2, rows = (n + columns - 1) / columns, free = (size.height - gap * CGFloat(rows - 1)) / CGFloat(rows), high = free >= least.height || rows < 2 ? free : 320
      return ((0..<n).map { i in
        let r = i / columns, here = min(columns, n - r * columns), w = (size.width - gap * CGFloat(here - 1)) / CGFloat(here)
        return CGRect(x: CGFloat(i % columns) * (w + gap), y: CGFloat(r) * (high + gap), width: w, height: high)
      }, CGSize(width: size.width, height: max(size.height, high * CGFloat(rows) + gap * CGFloat(rows - 1))))
    }
  }
}

extension Seats {
  var shape: RoomShape { get { chosen ?? .first(all.count) } set { chosen = newValue } }
  /// as they sit now
  var seated: [Watch] { let n = first; return all.isEmpty ? [] : Array(all[n...] + all[..<n]) }
  /// (kept is who it is and not which one: somebody may leave, or fall asleep and go to the end)
  private var first: Int { front.flatMap { f in all.firstIndex { $0.session?.spot == f } } ?? 0 }
  /// everybody goes on by one place, and the last one comes to the front
  func turns() { guard all.count > 1 else { return }; front = all[(first + all.count - 1) % all.count].session?.spot }
  /// this one comes to the front
  func fronts(_ w: Watch) { front = w.session?.spot }
}

/// in the heading of a room: how they sit, and on by one place
struct RoomShapes: View {
  let t: Seats
  private func moves(_ then: () -> Void) { withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.1), then) }
  var body: some View {
    let side = Hand.level + 8
    HStack(spacing: 8) {
      Menu {
        Picker(L("แบบการจัด", "How they sit"), selection: Binding(get: { t.shape }, set: { s in moves { t.shape = s } })) { ForEach(RoomShape.allCases) { Label($0.words, systemImage: $0.symbol).tag($0) } }.pickerStyle(.inline)
      } label: { sign(t.shape.symbol, side) }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().help(L("เลือกแบบการจัด", "Choose how they sit")).accessibilityLabel(L("แบบการจัด: \(t.shape.words)", "How they sit: \(t.shape.words)"))
      Button { moves { t.turns() } } label: { sign("arrow.triangle.2.circlepath", side) }.buttonStyle(.plain).hand().help(L("หมุนที่นั่ง", "Everybody on by one place")).accessibilityLabel(L("หมุนที่นั่ง", "Everybody on by one place"))
    }
  }
  private func sign(_ s: String, _ side: CGFloat) -> some View { Image(systemName: s).font(.system(size: 15, weight: .semibold)).foregroundStyle(T.text).frame(width: side, height: side).background(T.ink(0.09), in: .circle).contentShape(Circle()) }
}
