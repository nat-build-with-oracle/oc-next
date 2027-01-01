import OracleCore
import OracleKit
import SwiftUI

// Those at work who sit in one room stand together in the line of those at work (Nat, 1 Jan 2027: "if same room pack?"): one box with their faces, called as the room is. A press opens the room, where everybody has a seat.
// From two on: one alone is shown as itself, for there is nothing to put together

/// what stands in that line: somebody, or a room
enum AtWork: Identifiable {
  case one(Busy), room(SharedRoom)
  var id: String { switch self { case .one(let b): b.id; case .room(let r): "room " + r.id } }
}

extension Desk {
  /// The room takes the place of its first one. Who is at something elsewhere, too, stands there for that alone; and whoever one asked to be reminded of stands by itself, with its bell
  func packed(_ all: [Busy]) -> [AtWork] {
    let there = Dictionary(all.filter { bell(of: $0)?.remind.isDue != true }.flatMap(\.all).compactMap { p in SharedRoom.space(p.session).map { ($0, 1) } }, uniquingKeysWith: +).filter { $1 > 1 }
    guard !there.isEmpty else { return all.map(AtWork.one) }
    let rooms = Dictionary(rooms.filter { there[$0.id] != nil && !$0.isAsleep }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    var out: [AtWork] = [], told: Set<String> = []
    for b in all {
      guard bell(of: b)?.remind.isDue != true else { out.append(.one(b)); continue }
      var rest: [Placed] = []
      for p in b.all { if let k = SharedRoom.space(p.session), let r = rooms[k] { if told.insert(k).inserted { out.append(.room(r)) } } else { rest.append(p) } }
      if !rest.isEmpty { out.append(.one(Busy(id: b.id, all: rest))) }
    }
    return out
  }
}

/// a room in which two or more are at something, as large as a face
struct RoomOrbit: View {
  let desk: Desk, r: SharedRoom, one: CGFloat
  @State private var over = false
  private var moods: [Mood] { r.all.filter { !$0.isAsleep }.map(Mood.init) }
  var body: some View {
    let needs = moods.count { $0 == .needs }, works = moods.count { $0 == .works }, says = says(needs, works)
    Button { desk.enter(r) } label: {
      VStack(spacing: 0) {
        box(needs, works)
        Txt(r.name, .row.weight(.semibold), T.text).lineLimit(1).truncationMode(.middle).padding(.top, 8)
        state(says, needs, works)
        place.padding(.top, 1)
      }.frame(maxWidth: .infinity).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.contextMenu { RoomDeeds(desk: desk, r: r) }.frame(width: one).help(names).accessibilityLabel(spoken(says))
  }
  private var names: String { r.all.map { desk.names[$0.id] ?? $0.soul }.joined(separator: ", ") }
  private func says(_ needs: Int, _ works: Int) -> String {
    if needs > 0 { return L("\(needs) รอคุณ", needs == 1 ? "1 waits for you" : "\(needs) wait for you") }
    return works > 0 ? L("\(works) กำลังทำงาน", "\(works) working") : L("เพิ่งเสร็จ", "just finished")
  }
  private func spoken(_ says: String) -> String {
    let who: [String] = r.all.map { s in (desk.names[s.id] ?? s.soul) + " " + (s.isAsleep ? L("หลับ", "asleep") : Mood(s).words) }
    return ([L("ห้อง \(r.name)", "Room \(r.name)"), says] + who).joined(separator: ", ")
  }
  private func box(_ needs: Int, _ works: Int) -> some View {
    let size = Hand.face, ink: Color = needs > 0 ? T.needs : works > 0 ? T.works : T.ink(0.2), shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
    return faces(size).frame(width: size, height: size).background(T.card, in: shape).overlay(shape.strokeBorder(ink, lineWidth: 3))
      .overlay(alignment: .topTrailing) { if needs > 0 { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 19)).symbolRenderingMode(.palette).foregroundStyle(.white, T.needs).background(T.page, in: .circle).offset(x: 4, y: -4) } }
      .scaleEffect(over ? 1.04 : 1).animation(.easeOut(duration: 0.14), value: over)
  }
  /// (one ring turns for all of them)
  private func state(_ says: String, _ needs: Int, _ works: Int) -> some View {
    let ink: Color = needs > 0 ? T.needsText : works > 0 ? T.worksText : T.text2
    return HStack(spacing: 5) { if works > 0, needs == 0 { SpinArc(T.works, width: 2, part: 0.65, seconds: 1.6).frame(width: 11, height: 11) }; Txt(says, .small, ink).lineLimit(1) }
  }
  private var place: some View { HStack(spacing: 4) { Image(systemName: desk.symbol(of: r.host)).font(.system(size: 10.5)).foregroundStyle(T.text3); Txt(desk.at(r.all[0]), .small, T.text2).lineLimit(1) } }
  /// two beside each other, three with one below, four in a square; of more than that three, and how many more
  private func faces(_ size: CGFloat) -> some View {
    let many = r.all.count, shown = Array(r.all.prefix(many > 4 ? 3 : 4)), d: CGFloat = (size - 20) / 2
    let upper = Array(shown.prefix(2)), lower = Array(shown.dropFirst(2))
    return VStack(spacing: 2) {
      HStack(spacing: 2) { ForEach(upper) { face($0, d) } }
      if !lower.isEmpty { HStack(spacing: 2) { ForEach(lower) { face($0, d) }; if many > 4 { Text("+\(many - 3)").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text2).frame(width: d, height: d) } } }
    }.accessibilityHidden(true)
  }
  private func face(_ s: Session, _ d: CGFloat) -> some View {
    let ink: Color = s.isAsleep ? T.ink(0.16) : Mood(s).ink
    return FaceView(desk.face(s), size: d - 7).opacity(s.isAsleep ? 0.4 : 1).padding(2).overlay(Circle().strokeBorder(ink, lineWidth: 1.5)).frame(width: d, height: d)
  }
}
