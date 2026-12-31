import OracleCore
import OracleKit
import SwiftUI

// What nobody has read yet, in one place. A press on "16 done, unread" in the head brings it in the place of the list; a second press, Esc, the way home or any other page takes it away. Whoever has finished stands there, the
// last to speak on top, with the last words; a press opens the chat beside it, and it is read. (An older family of our apps had such a page, and it was the best of them)
//
// It shows what is here anyway: OracleCore/Unread.swift says where that comes from, where it begins, and what becomes of herdr's own mark. Nothing is asked for it, and while it is closed nothing of it exists. The number
// in the head, the ticks and this list are made of the same set, so none of them can say something else than the others.

/// the list, for as long as it is open
@MainActor @Observable final class Pile {
  /// Who was opened from here last stays, grey, while that chat stands open: one sees where one is, and nobody else moves under the pointer
  var opened: String?
  /// what "All read" took away: for a moment it can come back
  var taken: Taken?
  struct Taken { let id = UUID(); let steps: [ReadStep], unheard: Set<String> }
  /// so long it can, seconds
  static let keeps = 12.0
}
/// one of them
struct PileRow: Identifiable { let session: Session, line: LastLine?, said: Double, isRead: Bool; var id: String { session.id } }

extension Desk {
  private var store: OracleStore { Boot.shared.store }

  /// Who has finished, and has something for the person that nobody has read. Of one whose words nobody knows (on a Mac without Oracle One) herdr's word alone counts, until the chat is opened here
  var unread: Set<String> {
    let now = Finished(souls: reach.board.souls, news: store.news, unheard: unheard)
    if let f = finished, f.of == now { return f.all }
    var all: Set<String> = []
    for o in now.souls { for b in o.bodies where b.status == "done" { if now.news.known.contains(b.id) ? now.news.new.contains(b.id) : !now.unheard.contains(b.id) { all.insert(b.id) } } }
    finished = (now, all)
    return all
  }
  /// (asked for with every row of the page: the same lists compare by their storage alone)
  struct Finished: Equatable { let souls: [Soul], news: News, unheard: Set<String> }

  /// Is this chat before the person's eyes now, in a window in front? Or was it, when these very lines stood there already: Oracle One notes them up to 20 seconds later
  private func isBeingRead(_ id: String, _ to: SavedLast) -> Bool {
    isSeen && store.isFront && (watches + (seats?.all ?? [])).contains { $0.shows(id) } || Watch.readTo[id].map(to.isRead) == true
  }
  private struct Window { weak var desk: Desk? }
  private static var windows: [Window] = []
  /// Its page is on the screen: from now on the store asks it who is being read. (An iPad may have several windows, and what is read in one of them is read)
  func watchesReading() {
    Self.windows = Self.windows.filter { $0.desk != nil && $0.desk !== self } + [Window(desk: self)]
    store.isBeingRead = { id, to in Self.windows.contains { $0.desk?.isBeingRead(id, to) == true } }
    store.seesNews()
  }

  var piled: [PileRow] {
    let unread = unread, here = pile?.opened
    return machines.flatMap(\.sessions).filter { unread.contains($0.id) || $0.id == here && isLooked($0) }
      .map { PileRow(session: $0, line: store.line($0.id), said: said($0), isRead: !unread.contains($0.id)) }.sorted { ($0.said, $1.id) > ($1.said, $0.id) }
  }
  /// a press on the number in the head. From a page that is about something else it leads to the list
  func turnsPile() {
    if pile != nil { pile = nil } else { if !page.isList { back() }; pile = Pile() }
  }
  func opens(_ r: PileRow) { pile?.opened = r.id; if looked(r.session) == nil { read(r.session) } }
  func clears(_ s: Session) { if store.news.known.contains(s.id) { store.markRead([s.id]) } else { unheard.insert(s.id) } }
  /// All that stand there. And whoever was looked at in the terminal and still has a dot in Oracle One: that is read, too, and nobody would take the dot away
  func clearsPile() {
    let all = unread, marks = files.state.marks, dots = machines.flatMap(\.sessions).filter { Mood($0) == .free && marks[$0.chat] != nil }.map(\.id), silent = all.subtracting(store.news.known)
    let steps = store.markRead(all.union(dots).intersection(store.news.new))
    unheard.formUnion(silent)
    pile?.opened = nil
    pile?.taken = Pile.Taken(steps: steps, unheard: silent)
  }
  func bringsPileBack() {
    guard let t = pile?.taken else { return }
    pile?.taken = nil
    unheard.subtract(t.unheard)
    store.markUnread(t.steps)
  }
  /// Esc is meant for whatever lies on top, and last for this list
  var isPileOnTop: Bool { active == nil && horn == nil && seek == nil && opener == nil && many == nil && plan == nil && seats == nil && asksSleep == nil && sprout == nil && slate.near == nil && shelf.card == nil && !pad.hasIdea && menu.open == nil }
}

/// "16 done, unread" in the head can be pressed. It is exactly as large as the words were, because the bar beside it is worked out by them; the ground under it is seen under the pointer, and while the list is open
struct UnreadMood<Words: View>: View {
  let desk: Desk, count: Int
  @ViewBuilder let words: () -> Words
  var body: some View {
    let on = desk.pile != nil, name = "\(count) \(Mood.done.words)"
    if count == 0, !on { words().accessibilityElement(children: .combine) } else {
      Hover("unread") { over in
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { desk.turnsPile() } } label: { words().contentShape(Rectangle().inset(by: Hand.hasTouch ? -11 : -6)) }.buttonStyle(.plain).hand()
          .background { Capsule().fill(T.ink(on ? 0.11 : over ? 0.06 : 0)).frame(height: Hand.hasTouch ? 36 : 30).padding(.horizontal, -9) }
          .help(on ? L("กลับไปที่รายการ", "Back to the list") : L("ดูว่าแต่ละตัวพูดอะไรไว้", "See what each of them said"))
          .accessibilityLabel(name).accessibilityValue(on ? L("กางอยู่", "unfolded") : "").accessibilityAddTraits(on ? .isSelected : [])
      }
    }
  }
}

struct UnreadPage: View {
  let desk: Desk, pile: Pile
  /// who stood there when the pointer came: whoever speaks meanwhile waits until it has gone, and nobody moves under it
  @State private var still: Set<String>?
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let all = desk.piled, count = all.count { !$0.isRead }, shown = still.map { s in all.filter { s.contains($0.id) } } ?? all
    VStack(alignment: .leading, spacing: 0) {
      head(count).padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 12)
      // (only the rows that somebody sees are laid out)
      if all.isEmpty { empty } else { LazyVStack(spacing: 4) { ForEach(shown) { Row(desk: desk, r: $0) } }.onHover { still = $0 ? Set(all.map(\.id)) : nil }.moves(.easeOut(duration: 0.18), shown.map(\.id)) }
    }.padding(.horizontal, narrow ? 8 : 24).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
      .accessibilityElement(children: .contain).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read yet"))
      .background { if desk.isPileOnTop { Button("") { desk.pile = nil }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) } }
      .task(id: pile.taken?.id) { guard let id = pile.taken?.id else { return }; try? await Task.sleep(for: .seconds(Pile.keeps)); if !Task.isCancelled, pile.taken?.id == id { pile.taken = nil } }
  }
  private func head(_ count: Int) -> some View {
    HStack(spacing: 9) {
      RoundedRectangle(cornerRadius: 3).fill(count > 0 ? T.done : T.free).frame(width: 8, height: 16)
      Txt(L("ยังไม่ได้อ่าน", "Not read yet"), .crew, T.text).lineLimit(1).fixedSize().accessibilityAddTraits(.isHeader)
      if count > 0 { Txt("\(count)", .crew.weight(.regular), T.text2).monospacedDigit().fixedSize() }
      Spacer(minLength: 8)
      // (in the place of the button that did it, where the hand still is)
      if pile.taken != nil { Button(L("เอากลับ", "Undo")) { desk.bringsPileBack() }.buttonStyle(Pill(height: Hand.hasTouch ? 36 : 32)) }
      else if count > 0 { Button(L("อ่านหมดแล้ว", "All read")) { desk.clearsPile() }.buttonStyle(Pill(height: Hand.hasTouch ? 36 : 32)) }
    }.frame(height: Hand.hasTouch ? 36 : 32)
  }
  private var empty: some View {
    VStack(spacing: 6) {
      Image(systemName: "checkmark").font(.system(size: 30, weight: .medium)).foregroundStyle(T.text3).padding(.bottom, 6).accessibilityHidden(true)
      Txt(L("อ่านหมดแล้ว", "All of it is read"), .crew, T.text)
      Txt(L("ใครพูดอะไรใหม่จะมาอยู่ตรงนี้", "Whatever is said next stands here"), .body, T.text2).multilineTextAlignment(.center)
    }.frame(maxWidth: .infinity).padding(.vertical, 70)
  }
}

/// who, which work, on which computer, when, and up to two lines of what was said
private struct Row: View {
  let desk: Desk, r: PileRow
  @Environment(\.isNarrow) private var narrow
  #if os(macOS)
  private static let face: CGFloat = 40, least: CGFloat = 32
  #else
  private static let face: CGFloat = 44, least: CGFloat = 38
  #endif
  var body: some View {
    let s = r.session, name = desk.names[s.id] ?? s.soul, work = s.about(desk.me), at = desk.at(s), ago = r.said > 0 ? Desk.ago(r.said) : ""
    Hover("unread:" + s.id) { over in
      Button { desk.opens(r) } label: {
        HStack(alignment: .top, spacing: narrow ? 12 : 14) {
          FaceView(desk.face(s), size: Self.face).opacity(r.isRead ? 0.6 : 1)
          VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
              Txt(name, .row.weight(.semibold), r.isRead ? T.text2 : T.text).lineLimit(1).layoutPriority(1)
              if !narrow { place(work, at) }
              Spacer(minLength: 8)
              Txt(ago, .small, T.text2).monospacedDigit().lineLimit(1).fixedSize().opacity(narrow && hasButton(over) ? 0 : 1)
            }
            if narrow { place(work, at) }
            // (beside them it is kept free for the button, so that nothing is put into other lines when that comes. A narrow page has no room for that: there it comes in the place of the time)
            Txt(words, .body, ink).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: narrow ? nil : Self.least, alignment: .topLeading).padding(.trailing, narrow ? 0 : Hand.hasTouch ? 52 : 112)
          }
        }.padding(.horizontal, 16).padding(.vertical, 13).background(T.ink(over ? 0.055 : r.isRead ? 0.08 : 0), in: .rect(cornerRadius: 18, style: .continuous)).contentShape(.rect(cornerRadius: 18, style: .continuous))
      }.holdable().hand().holds(desk, s).accessibilityLabel([name, work, at, ago, words].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityValue(r.isRead ? L("อ่านแล้ว", "read") : "").accessibilityAction(named: L("อ่านแล้ว", "Read")) { desk.clears(s) }
        .overlay(alignment: narrow ? .topTrailing : .bottomTrailing) { if hasButton(over) { button(s) } }
        .swiped(desk, "unread:" + s.id, r.isRead ? [] : [RowDeed(id: "read", symbol: "checkmark", words: L("อ่านแล้ว", "Read"), ink: RGB("#227A85").color) { desk.clears(s) }])
    }
  }
  /// A pointer brings it out. A finger has it always where there is room, and behind the row (RowSwipe.swift) everywhere
  private func hasButton(_ over: Bool) -> Bool { !r.isRead && (Hand.hasTouch ? !narrow : over) }
  private var words: String { r.line.map { $0.text.isEmpty ? L("ทำเสร็จแล้ว ไม่ได้พูดอะไร", "Finished, and said nothing") : $0.text } ?? L("เปิดแชทเพื่อดูว่าพูดอะไรไว้", "Open the chat to see what it said") }
  private var ink: Color { r.isRead || r.line?.text.isEmpty != false ? T.text2 : r.line?.failed == true ? T.danger : T.text }
  /// the work gives way, and the computer is always read
  private func place(_ work: String, _ at: String) -> some View {
    HStack(spacing: 0) { if !work.isEmpty { Txt(work, .small, T.text2).lineLimit(1).truncationMode(.tail) }; Txt((work.isEmpty ? "" : " · ") + at, .small, T.text2).lineLimit(1).fixedSize() }
  }
  @ViewBuilder private func button(_ s: Session) -> some View {
    let words = L("อ่านแล้ว", "Read")
    #if os(macOS)
    Button { desk.clears(s) } label: { HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 10.5, weight: .bold)); Text(words) } }.buttonStyle(Pill(height: narrow ? 26 : 30)).accessibilityLabel(words).padding(.trailing, 16).padding(.vertical, narrow ? 10 : 13)
    #else
    // (round and quiet: there is one in every row)
    Button { desk.clears(s) } label: { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(T.text2).frame(width: 36, height: 36).background(T.ink(0.07), in: .circle).frame(width: 52, height: 52).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(words).padding(.trailing, 8).padding(.bottom, 5)
    #endif
  }
}
