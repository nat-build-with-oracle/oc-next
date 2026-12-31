import OracleCore
import OracleKit
import SwiftUI

// Rooms as an app of its own, beside Tasks and Canvas (Nat, 31 Dec 2026: "make room a plugin"): a page with every room, awake or asleep, and who sits in each. Put away in Apps, neither this page nor the line
// on the first page is there. What a room is, and the inside of one, stands in Room.swift

extension Desk {
  /// the app is on: it is not on the shelf of this device
  var showsRooms: Bool { places.placed[Level.rooms.rawValue] ?? true }
  /// so many rooms in which somebody waits for the person
  var roomsForMe: Int { rooms.count { r in r.all.contains { !$0.isAsleep && Mood($0) == .needs } } }
}

struct RoomsPage: View {
  let desk: Desk, width: CGFloat
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let all = desk.rooms, up = all.filter { !$0.isAsleep }, down = all.filter(\.isAsleep), side = PluginTiles.side(narrow), free = desk.sleepers.count
    VStack(alignment: .leading, spacing: 0) {
      if all.isEmpty { empty } else {
        if !up.isEmpty { grid(up).padding(.top, 20) }
        if !down.isEmpty { title(L("หลับอยู่", "Asleep"), down.count).padding(.top, up.isEmpty ? 20 : 30); grid(down).padding(.top, 12) }
      }
      if free >= 3 { title(L("ถังหลับ", "Sleep bucket"), nil).padding(.top, 30); bucket(free).padding(.top, 12) }
    }.padding(.horizontal, side).padding(.bottom, 30).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
      .accessibilityElement(children: .contain).accessibilityLabel(Level.rooms.words)
  }
  private func title(_ words: String, _ n: Int?) -> some View {
    HStack(spacing: 8) { Txt(words, .crew, T.text); if let n { Txt("\(n)", .crew.weight(.regular), T.text2).monospacedDigit() } }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
  private func grid(_ some: [SharedRoom]) -> some View { Tiles(least: narrow ? 280 : 340, gap: 14) { ForEach(some) { RoomCard(desk: desk, r: $0) } } }
  /// whoever has been quiet for long stands together here, as if it were a room: the app has put them there
  private func bucket(_ n: Int) -> some View {
    Button { desk.askSmart() } label: {
      HStack(spacing: 14) {
        Image(systemName: Resting.moon).font(.system(size: 19, weight: .semibold)).foregroundStyle(T.onText).frame(width: 46, height: 46).background(T.text, in: .circle)
        VStack(alignment: .leading, spacing: 1) { Txt(L("\(n) ตัวหลับได้แล้ว", "\(n) may well sleep"), .row, T.text).lineLimit(1); Txt(L("เงียบเกิน 3 ชั่วโมง คืนหน่วยความจำ\(Resting.room(n))", "Quiet for over 3 hours. Frees \(Resting.room(n))"), .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
        Spacer(minLength: 8)
        HStack(spacing: -8) { ForEach(desk.sleepers.prefix(narrow ? 3 : 6)) { FaceView(desk.face($0), size: 30).padding(2).background(T.card, in: .circle) } }
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(T.text2)
      }.padding(16).background(T.card, in: .rect(cornerRadius: 24, style: .continuous)).contentShape(.rect(cornerRadius: 24, style: .continuous))
    }.buttonStyle(.plain).hand()
  }
  private var empty: some View {
    VStack(spacing: 6) {
      Image(systemName: Level.rooms.symbol).font(.system(size: 34, weight: .medium)).foregroundStyle(T.text3).padding(.bottom, 6)
      Txt(L("ยังไม่มีห้อง", "No room yet"), .crew, T.text)
      Txt(L("oracle ที่อยู่ใน space เดียวกันของ herdr จะมานั่งด้วยกันที่นี่ เห็นทุกแชทพร้อมกัน และพิมพ์ครั้งเดียวถึงทุกตัว", "Oracles in one space of herdr sit together here: you see all their chats at once, and write to all of them in one go"), .body, T.text2).multilineTextAlignment(.center).frame(maxWidth: 440)
      if !desk.circles.isEmpty { Button(L("สร้างห้อง", "New room")) { desk.planRoom() }.buttonStyle(Pill(kind: .primary, height: 44)).padding(.top, 14) }
    }.frame(maxWidth: .infinity).padding(.vertical, 70)
  }
}

/// one room: its name, and everybody who sits there with what they are at. A press opens it
private struct RoomCard: View {
  let desk: Desk, r: SharedRoom
  @State private var over = false
  var body: some View {
    let up: [Session] = r.all.filter { !$0.isAsleep }, most: Int = r.all.count > 6 ? 5 : 6
    let comes: Bool = r.asleep.contains { Resting.shared.rousing.contains($0.id) }, free: [Session] = desk.free(up)
    let says = Says(r, up)
    Button { desk.enter(r) } label: {
      VStack(alignment: .leading, spacing: 12) {
        VStack(alignment: .leading, spacing: 0) {
          Txt(r.name, .crew, T.text).lineLimit(1).padding(.trailing, 52)
          HStack(spacing: 5) { Txt(L("\(r.all.count) ตัว · \(r.host) ·", "\(r.all.count) · \(r.host) ·"), .small, T.text2); Txt(says.words, .small.weight(says.needs ? .semibold : .regular), says.ink) }.lineLimit(1)
        }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
          ForEach(r.all.prefix(most), id: \.id) { seat($0) }
          if r.all.count > 6 { Txt(L("อีก \(r.all.count - 5) ตัว", "\(r.all.count - 5) more"), .small.weight(.semibold), T.text2).frame(maxWidth: .infinity, minHeight: 50).background(T.ink(0.05), in: .rect(cornerRadius: 14, style: .continuous)) }
        }
      }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(T.card, in: .rect(cornerRadius: 26, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(T.ink(over ? 0.04 : 0)).strokeBorder(says.needs ? T.needs.opacity(0.7) : T.ink(0.08), lineWidth: 1))
        .contentShape(.rect(cornerRadius: 26, style: .continuous))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.contextMenu { RoomDeeds(desk: desk, r: r) }.accessibilityLabel(about(says.words))
      .overlay(alignment: .topTrailing) {
        // (one thing at a time, as in the room itself: whoever sleeps comes first)
        if !r.asleep.isEmpty { round(comes ? "ellipsis" : Resting.sun, r.isAsleep ? L("ปลุกห้อง \(r.name)", "Wake the room \(r.name)") : L("ปลุกอีก \(r.asleep.count)", "Wake \(r.asleep.count) more"), isYes: true) { desk.wake(room: r.asleep) }.disabled(comes) }
        else if !free.isEmpty { round(Resting.moon, L("ให้ห้อง \(r.name) หลับ", "Let the room \(r.name) sleep"), isYes: false) { desk.ask(many: up, r.name, only: Set(free.map(\.id))) } }
      }
  }
  private func about(_ says: String) -> String {
    let who = r.all.map { desk.names[$0.id] ?? $0.soul }.joined(separator: ", ")
    return L("ห้อง \(r.name)", "Room \(r.name)") + ", " + who + ", " + says
  }
  /// what there is to say of all of them in one word: who waits for the person comes first
  private struct Says {
    var words: String, needs = false, ink: Color = T.text2
    @MainActor init(_ r: SharedRoom, _ up: [Session]) {
      let moods = up.map(Mood.init), n = moods.count { $0 == .needs }, w = moods.count { $0 == .works }
      if n > 0 { (words, needs, ink) = (L("\(n) ตัวรอคุณ", n == 1 ? "1 waits for you" : "\(n) wait for you"), true, T.needsText) }
      else if w > 0 { (words, ink) = (L("\(w) กำลังทำงาน", "\(w) working"), T.worksText) }
      else if r.isAsleep { words = L("หลับทั้งห้อง", "all asleep") }
      else { words = moods.contains(.done) ? L("เสร็จแล้ว ยังไม่ได้อ่าน", "done, unread") : L("พร้อม", "ready") }
    }
  }
  private func round(_ symbol: String, _ words: String, isYes: Bool, _ act: @escaping () -> Void) -> some View {
    Button(action: act) { Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(isYes ? T.onText : T.text).frame(width: 40, height: 40).background(isYes ? T.text : T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words).padding(13)
  }
  private func seat(_ s: Session) -> some View {
    let mood = Mood(s), about = s.about(desk.me)
    return HStack(spacing: 9) {
      FaceView(desk.face(s), size: 28).opacity(s.isAsleep ? 0.45 : 1).padding(2.5).overlay(Circle().strokeBorder(s.isAsleep ? T.ink(0.16) : mood.ink, lineWidth: 1.5))
      VStack(alignment: .leading, spacing: 0) {
        Txt(desk.names[s.id] ?? s.soul, .small.weight(.semibold), s.isAsleep ? T.text2 : T.text).lineLimit(1)
        Txt(s.isAsleep ? L("หลับ", "asleep") : about.isEmpty ? mood.words : about, .small, s.isAsleep ? T.text3 : mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1)
      }
      Spacer(minLength: 0)
    }.padding(.horizontal, 9).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 14, style: .continuous))
  }
}
