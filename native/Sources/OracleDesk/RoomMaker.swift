import OracleCore
import OracleKit
import SwiftUI

// A room is made in the app (Nat, 31 Dec 2026: "how do you make a room in the app?"): who shall sit together, what it is called, one press. Their terminals come into one space of herdr, side by side; nobody stops
// with what he does, and parted they go home again, each to a space called as before (OracleCore/Reach/Gather.swift). Only those of one session of herdr can sit together: no terminal can leave its session.

@MainActor @Observable final class RoomPlan {
  var name = ""
  /// by their conversations, in the order in which they were pressed: so they sit
  var picked: [String] = []
  var isGoing = false
  var trouble: String?
}
/// those who can sit together: everybody awake in one session of herdr on one computer
struct SeatCircle: Identifiable { let id: String, name: String, host: String, all: [Session] }

extension Desk {
  var circles: [SeatCircle] {
    var seen: Set<String> = []
    let up = machines.flatMap(\.sessions).filter { !$0.isAsleep && !$0.pane.isEmpty && seen.insert($0.session).inserted }
    let some = Dictionary(grouping: up, by: \.place).filter { $0.value.count > 1 }
    let all = some.map { id, them in SeatCircle(id: id, name: them[0].hsession, host: at(them[0]), all: them.sorted { heard($0) > heard($1) }) }
    return all.sorted { a, b in (heard(a.all[0]), b.id) > (heard(b.all[0]), a.id) }
  }
  func planRoom() { menu.close(); plan = RoomPlan() }
  /// what it is called when nobody says a name: who sits there
  func roomName(_ p: RoomPlan) -> String {
    let all = machines.flatMap(\.sessions), who = p.picked.compactMap { k in all.first { $0.session == k } }.map { names[$0.id] ?? $0.soul }
    return String(who.prefix(3).joined(separator: " + ").prefix(40)) + (who.count > 3 ? " +\(who.count - 3)" : "")
  }
  func make(_ p: RoomPlan) {
    let typed = p.name.trimmingCharacters(in: .whitespacesAndNewlines), name = typed.isEmpty ? roomName(p) : typed, all = machines.flatMap(\.sessions).filter { !$0.isAsleep }
    let them = p.picked.compactMap { k in all.first { $0.session == k } }, ids = them.map(\.id)
    guard ids.count > 1, !p.isGoing else { return }
    (p.isGoing, p.trouble) = (true, nil)
    Task {
      do {
        try await reach.gather(ids, called: name)
        let r = await meets(p.picked)
        if plan === p { plan = nil; if let r { enter(r) } }
        told = Told(face: face(them[0]), who: name, what: L("พร้อมแล้ว \(ids.count) ตัว", "is ready, with \(ids.count)"), undo: { [weak self] in self?.partRoom(p.picked, name) }, seconds: 12)
      } catch { (p.isGoing, p.trouble) = (false, Say.problem((error as? PurrError)?.message ?? error.localizedDescription)) }
    }
  }
  /// until the news has told of it: from an iPad that is a moment later
  private func meets(_ who: [String]) async -> SharedRoom? {
    for _ in 0..<80 {
      if let r = rooms.first(where: { r in Set(r.all.map(\.session)).isSuperset(of: who) }) { return r }
      try? await Task.sleep(for: .milliseconds(100))
    }
    return nil
  }
  func part(_ r: SharedRoom) { partRoom(r.all.map(\.session), r.name) }
  /// Everybody goes home. Undone, they sit together again under the old name
  private func partRoom(_ who: [String], _ name: String) {
    let all = machines.flatMap { $0.sessions + $0.asleep }, them = who.compactMap { k in all.first { $0.session == k } }, up = them.filter { !$0.isAsleep }
    guard !them.isEmpty, parting == nil else { return }
    (parting, seats) = (name, nil)
    Task {
      defer { parting = nil }
      do {
        try await reach.part(them.map(\.id))
        told = Told(face: face(them[0]), who: name, what: L("แยกห้องแล้ว ทุกตัวกลับที่เดิม", "is parted, and everybody is back home"), undo: up.count < 2 ? nil : { [weak self] in let p = RoomPlan(); (p.name, p.picked) = (name, up.map(\.session)); self?.make(p) }, seconds: 12)
      } catch { told = Told(face: face(them[0]), who: name, what: Say.problem((error as? PurrError)?.message ?? error.localizedDescription), undo: nil) }
    }
  }
}

struct RoomMaker: View {
  let desk: Desk, p: RoomPlan
  @FocusState private var typing: Bool
  var body: some View {
    GeometryReader { g in
      let narrow = g.size.width < 600, all = desk.circles, mine = all.first { c in c.all.contains { p.picked.contains($0.session) } }?.id, n = p.picked.count
      let rows = CGFloat(all.reduce(0) { $0 + $1.all.count }) * Self.row + CGFloat(all.count) * Self.title + 8, most = g.size.height - (narrow ? 270 : 330)
      ZStack(alignment: .top) {
        Veil { if !p.isGoing { desk.plan = nil } }
        VStack(spacing: 0) {
          head.padding(.horizontal, 18).padding(.vertical, 14)
          field.padding(.horizontal, 18).padding(.bottom, 14)
          Rectangle().fill(T.line).frame(height: 1)
          if all.isEmpty { nobody } else {
            ScrollView { LazyVStack(spacing: 0) { ForEach(all) { circle($0, isOff: mine != nil && mine != $0.id) } }.padding(.bottom, 8).thinScrollers() }.frame(height: min(max(Self.row * 2, most), rows))
          }
          Rectangle().fill(T.line).frame(height: 1)
          foot(n, narrow).padding(.leading, 18).padding(.trailing, 14).padding(.vertical, 12)
        }
        .background(T.bar, in: .rect(cornerRadius: 24, style: .continuous)).clipShape(.rect(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: .black.opacity(0.35), radius: 40, y: 18)
        .frame(width: max(280, min(540, g.size.width - (narrow ? 20 : 80)))).padding(.top, narrow ? 10 : min(84, g.size.height * 0.09)).disabled(p.isGoing)
        .accessibilityElement(children: .contain).accessibilityLabel(L("สร้างห้อง", "New room"))
      }
    }.background { Button("") { if !p.isGoing { desk.plan = nil } }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
  }
  private static let row: CGFloat = Hand.tile - 2, title: CGFloat = 40
  private var head: some View {
    HStack(spacing: 13) {
      Image(systemName: Level.rooms.symbol).font(.system(size: 19, weight: .semibold)).foregroundStyle(T.onText).frame(width: 46, height: 46).background(T.text, in: .circle)
      VStack(alignment: .leading, spacing: 0) {
        Txt(L("สร้างห้อง", "New room"), .crew, T.text)
        Txt(L("ใครนั่งด้วยกัน เห็นทุกแชทพร้อมกัน", "Who sits together, all their chats at once"), .small, T.text2).lineLimit(1)
      }
      Spacer(minLength: 0)
      Button { desk.plan = nil } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 8, height: Hand.level + 8).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ปิด", "Close"))
    }
  }
  private var field: some View {
    @Bindable var p = p
    let hint = p.picked.count > 1 ? desk.roomName(p) : L("ชื่อห้อง", "What it is called")
    return TextField(L("ชื่อห้อง", "What it is called"), text: $p.name, prompt: Text(hint).foregroundStyle(T.text2)).textFieldStyle(.plain).font(Role.row.weight(.regular).font).focused($typing).onSubmit { desk.make(p) }
      .padding(.horizontal, 15).frame(height: 44).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous)).overlay(PillRim(T.ink(typing ? 0.3 : 0.14), lineWidth: 1, corner: 22))
  }
  private var nobody: some View {
    Txt(L("ต้องมี oracle ที่ตื่นอยู่ใน session เดียวกันของ herdr ตั้งแต่สองตัว", "It takes two who are awake in one session of herdr"), .body, T.text2).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.horizontal, 30).padding(.vertical, 40)
  }
  /// isOff: somebody of another session is ticked already
  private func circle(_ c: SeatCircle, isOff: Bool) -> some View {
    let isAll = c.all.allSatisfy { p.picked.contains($0.session) }, few = c.all.count <= Self.most
    return VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Txt("\(c.name) \(c.all.count)", .small.weight(.semibold), T.text).fixedSize()
        Txt(isOff ? L("\(c.host) · คนละ session นั่งด้วยกันไม่ได้", "\(c.host) · another session, they cannot sit together") : c.host, .small, T.text2).lineLimit(1)
        Spacer(minLength: 0)
        if !isOff, few { Button(isAll ? L("ไม่เลือกเลย", "None") : L("เลือกทั้งหมด", "All of them")) { p.picked = isAll ? [] : p.picked + c.all.map(\.session).filter { !p.picked.contains($0) } }.buttonStyle(.plain).font(Role.small.weight(.semibold).font).foregroundStyle(T.accent).hand() }
      }.padding(.horizontal, 18).padding(.bottom, 5).frame(height: Self.title, alignment: .bottom)
      ForEach(c.all, id: \.session) { line($0, isOff: isOff).frame(height: Self.row) }
    }
  }
  private static let most = 12
  private func line(_ s: Session, isOff: Bool) -> some View {
    let on = p.picked.contains(s.session), mood = Mood(s), name = desk.names[s.id] ?? s.soul, about = s.about(desk.me), room = desk.rooms.first { r in r.all.contains { $0.session == s.session } }?.name
    let says = room.map { L("อยู่ห้อง \($0)", "sits in \($0)") } ?? (mood == .works ? L("กำลังทำงาน", "at work") : mood == .needs ? L("รอคุณ", "waits for you") : "")
    let ink = room != nil ? T.text2 : mood == .needs ? T.needsText : T.worksText, isFull = !on && p.picked.count >= Self.most
    return Button { if on { p.picked.removeAll { $0 == s.session } } else { p.picked.append(s.session) } } label: {
      HStack(spacing: 11) {
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 19)).foregroundStyle(on ? T.accent : T.text3)
        FaceView(desk.face(s), size: Lane.face - 4)
        VStack(alignment: .leading, spacing: 0) { Txt(name, .row, T.text).lineLimit(1); if !about.isEmpty { Txt(about, .small, T.text2).lineLimit(1) } }
        Spacer(minLength: 6)
        if !says.isEmpty { Txt(says, .small, ink).lineLimit(1).fixedSize() }
      }.padding(.horizontal, 18).frame(maxHeight: .infinity).opacity(isOff || isFull ? 0.4 : 1).contentShape(Rectangle())
    }.buttonStyle(.plain).hand(!isOff && !isFull).disabled(isOff || isFull).accessibilityLabel([name, about, says].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func foot(_ n: Int, _ narrow: Bool) -> some View {
    HStack(spacing: 12) {
      if let t = p.trouble { Txt(t, .small, T.danger).lineLimit(3).fixedSize(horizontal: false, vertical: true) } else {
        Txt(L("เทอร์มินัลย้ายมาอยู่หน้าเดียวกันใน herdr งานไม่หยุด และแยกกลับได้", "Their terminals come onto one page of herdr. Nobody stops, and you can part them again"), .small, T.text2).lineLimit(narrow ? 3 : 2).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
      Button { desk.make(p) } label: {
        HStack(spacing: 7) { if p.isGoing { SpinArc(T.onText, width: 2, part: 0.7).frame(width: 13, height: 13) }; Text(p.isGoing ? L("กำลังย้าย", "Moving them") : n < 2 ? L("สร้างห้อง", "Make it") : L("สร้างห้อง \(n) ตัว", "Make it, with \(n)")) }
      }.buttonStyle(Pill(kind: .primary, height: 44)).disabled(n < 2 || p.isGoing).fixedSize()
    }
  }
}

/// on the page of the rooms, in the place of New session
struct NewRoom: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    Button { desk.planRoom() } label: { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .bold)); if !narrow { Text(L("สร้างห้อง", "New room")) } } }.buttonStyle(Pill(kind: .primary, height: 44)).accessibilityLabel(L("สร้างห้อง", "New room")).disabled(desk.circles.isEmpty)
  }
}
/// what one can do with a room, on its card and in the room itself
struct RoomDeeds: View {
  let desk: Desk, r: SharedRoom
  var isInside = false
  var body: some View {
    if !isInside { Button(L("เปิดห้อง", "Open the room"), systemImage: "arrow.up.forward.square") { desk.enter(r) } }
    Button(L("แยกห้อง ให้ทุกตัวกลับที่เดิม", "Part it: everybody goes home"), systemImage: "rectangle.portrait.and.arrow.right") { desk.part(r) }.disabled(desk.parting != nil)
  }
}
