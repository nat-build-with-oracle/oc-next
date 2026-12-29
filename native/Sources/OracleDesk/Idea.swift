import OracleCore
import OracleKit
import SwiftUI

/// A thought comes on any page: "+ Idea" at the foot of the page, wherever one is, opens a small field over it. What is written there goes the same way as on the page
/// Tasks, and there one sees what became of it. (In the list on that page the field stands on top, and the button is not needed; the board has its columns there.) It stands in the middle: at the right every row has a
/// + of its own, for a new session, and at both sides stand faces.
struct Idea: View {
  let desk: Desk
  var body: some View {
    GeometryReader { g in
      // whoever is looked at stands beside the page; in a small window over its foot, and there is no room for this
      let aside = desk.aside(g.size.width), isHere = desk.showsIdea && (aside > 0 || !(desk.corner.isBeside || desk.horn != nil)), isOpen = desk.pad.hasIdea && isHere, side: CGFloat = g.size.width < 600 ? 12 : 20
      ZStack(alignment: .bottom) {
        Color.clear.contentShape(Rectangle()).onTapGesture { close() }.allowsHitTesting(isOpen).accessibilityHidden(true)
        if isOpen { card.frame(width: max(280, min(560, g.size.width - aside - 2 * side))).padding(.bottom, side).transition(.scale(scale: 0.3, anchor: .bottom).combined(with: .opacity)) }
        else if isHere { button.padding(.bottom, side).transition(.opacity) }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(desk.front == .left ? .leading : .trailing, aside).moves(.spring(duration: 0.3, bounce: 0.12), "\(isOpen) \(isHere) \(aside)")
        .onChange(of: isHere) { if !isHere { close() } }
    }
  }
  private func close() { desk.pad.hasIdea = false }
  private var button: some View {
    Button { desk.pad.hasIdea = true } label: {
HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 17, weight: .bold)); Text(L("ไอเดีย", "Idea")).font(.system(size: 16, weight: .semibold)) }
        .foregroundStyle(T.onText).padding(.leading, 18).padding(.trailing, 22).frame(height: 48).background(T.text, in: .capsule).shadow(color: .black.opacity(0.3), radius: 14, y: 5).contentShape(Capsule())
    }.buttonStyle(.plain).hand().keyboardShortcut("n", modifiers: [.command, .shift]).help(L("จดไอเดีย ⇧⌘N", "Write an idea down ⇧⌘N")).accessibilityLabel(L("จดไอเดีย", "Write an idea down"))
  }
  private var card: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Txt(L("ไอเดีย", "Idea"), .crew, T.text)
        Spacer(minLength: 8)
        Button { close() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.press, height: Hand.press).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).help(L("ปิด (esc)", "Close (esc)")).accessibilityLabel(L("ปิด", "Close"))
      }.padding(.leading, 20).padding(.trailing, 6).padding(.top, 4)
      JotField(desk: desk, isAsked: true).padding(.horizontal, 8)
      HStack(spacing: 8) {
        if desk.pad.jotted > 0 { Image(systemName: "checkmark.circle.fill").font(.system(size: 14)).foregroundStyle(T.done) }
        Txt(words, .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        Button(L("ดูทั้งหมด", "See all")) { close(); desk.show(.tasks) }.buttonStyle(Pill(height: 32)).fixedSize()
      }.padding(.leading, 20).padding(.trailing, 12).padding(.vertical, 10).frame(minHeight: Hand.press + 8)
    }.background(T.bar, in: .rect(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: .black.opacity(0.35), radius: 26, y: 10)
      .accessibilityElement(children: .contain).accessibilityLabel(L("จดไอเดีย", "Write an idea down"))
  }
  /// what becomes of it
  private var words: String {
    let n = desk.pad.jotted, who = desk.files.reader.map { desk.soul(called: $0).name }
    let then = !desk.pad.sorts ? L("เก็บเป็นสิ่งที่ต้องทำ", "kept as a task") : who.map { L("\($0) จะอ่านให้", "\($0) will read it") } ?? L("ยังไม่มีใครอ่าน เลือกได้ในหน้าสิ่งที่ต้องทำ", "nobody reads yet: choose one on the page Tasks")
    return n == 0 ? then.prefix(1).uppercased() + then.dropFirst() : L("จดแล้ว\(n > 1 ? " \(n) เรื่อง" : "") · \(then)", "\(n > 1 ? "\(n) written down" : "Written down") · \(then)")
  }
}

extension Desk { var showsIdea: Bool { opener == nil && held == nil && !isCarrying && (level != .tasks || pad.isBoard && !pad.isOver) } }

/// For the left thumb: the same as the bar above, one press after the other. It says where one is; a press goes on to the next, and held it shows them all
struct Turner: View {
  let desk: Desk
  var body: some View {
    GeometryReader { g in
      let aside = desk.aside(g.size.width), isHere = desk.opener == nil && desk.held == nil && !desk.isCarrying && !desk.pad.hasIdea && !(desk.level == .tasks && desk.pad.isOver) && (aside > 0 || !(desk.corner.isBeside || desk.horn != nil)), side: CGFloat = g.size.width < 600 ? 12 : 20
      // (over a face that stands at that corner)
      let lift: CGFloat = desk.faces.contains { $0.side == .left && $0.high > 0.8 } ? Hand.bubble + 20 : 0
      ZStack(alignment: .bottomLeading) {
        Color.clear.allowsHitTesting(false)
        if isHere { button(g.size.width - aside >= 600).padding(side).padding(.bottom, lift).padding(.leading, desk.front == .left ? aside : 0).transition(.opacity) }
      }.moves(.spring(duration: 0.3, bounce: 0.12), "\(isHere) \(aside) \(lift)")
    }
  }
  private func button(_ words: Bool) -> some View {
    let l = desk.level, next = l.next
    return Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.show(next) } } label: {
      HStack(spacing: 9) {
        Image(systemName: l.symbol).font(.system(size: 18, weight: .semibold)).frame(width: 24)
        if words { Text(l.words).font(.system(size: 15, weight: .semibold)).fixedSize() }
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2)
      }.foregroundStyle(T.text).padding(.horizontal, 16).frame(height: 48).background(T.bar, in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.16), lineWidth: 1)).shadow(color: .black.opacity(0.28), radius: 12, y: 4).contentShape(Capsule())
    }.buttonStyle(.plain).hand().contextMenu { ForEach(Level.allCases, id: \.self) { x in Button { desk.show(x) } label: { Label(x.words, systemImage: x.symbol) } } }
      .help(L("ถัดไป: \(next.words)", "Next: \(next.words)")).accessibilityLabel(L("ตอนนี้ดู\(l.words) กดเพื่อไป\(next.words)", "Shows \(l.words). Press for \(next.words)"))
  }
}

extension Level { var next: Level { let all = Level.allCases; return all[(all.firstIndex(of: self)! + 1) % all.count] } }
