import OracleCore
import OracleKit
import SwiftUI

// The one toolbar, and what stands beside it (docs/design-lab.md, "The bar"): the list, with the way it is grouped now, Tasks, Canvas, one app if the person keeps it there, and the nine
// dots. It is worked out once for all pages: nothing in it moves because one went somewhere else, and nothing comes into it by itself.

/// what the bar has room for in a window of this width
struct BarPlan: Equatable {
  enum Words { case none, list, all }
  /// where words stand: at the list, or at all of them. isBelow: it has a line of its own, and fills it
  var words = Words.none, isBelow = false
  /// what is left for the moods beside it: they need two lines in it, at most
  var beside: CGFloat = 0
  /// the word at the list is as wide as the longest of its four ways, whichever it is. So the bar is as long on every page
  var word: CGFloat = 0
  @MainActor static var dots: String { L("แอป", "Apps") }
  #if os(macOS)
  static let icon: CGFloat = 36, sign: CGFloat = 12.5, arrow: CGFloat = 12
  #else
  static let icon: CGFloat = 44, sign: CGFloat = 15, arrow: CGFloat = 14
  #endif
  static let gap: CGFloat = 2
  static func side(_ narrow: Bool) -> CGFloat { narrow ? 24 : 40 }
  @MainActor static func number(_ n: Int) -> CGFloat { n > 0 ? 6 + Ruler.width("\(n)", Role.small.size, .bold) : 0 }
  @MainActor static func words(_ s: String) -> CGFloat { 6 + Ruler.width(s, Role.small.size, .medium) }

  /// the narrowest place in which they stand in two lines
  static func half(_ all: [CGFloat], _ gap: CGFloat) -> CGFloat {
    func line(_ some: ArraySlice<CGFloat>) -> CGFloat { some.reduce(0, +) + gap * CGFloat(max(0, some.count - 1)) }
    return all.indices.map { k in max(line(all[...k]), line(all[(k + 1)...])) }.min() ?? 0
  }

  @MainActor init(_ bar: PackBar, moods: [CGFloat], width: CGFloat) {
    let narrow = width < 600, inside = min(1100, width) - 2 * Self.side(narrow), room = inside - Self.half(moods, MoodLine.gap(narrow)) - 12
    word = bar.ways.map { Self.words($0.name) }.max() ?? 0
    // (the list with its arrow, the others, the dots)
    let bare = 4 + Self.arrow + CGFloat(bar.others.count + 2) * (Self.icon + Self.gap) - Self.gap + (bar.others.map(\.badge) + [bar.asks]).map(Self.number).reduce(0, +)
    let named = bare + word, whole = named + (bar.others.map(\.name) + [Self.dots]).map(Self.words).reduce(0, +)
    isBelow = narrow || bare > room
    let space = isBelow ? inside : room
    words = whole <= space ? .all : named <= space ? .list : .none
    beside = isBelow ? inside : inside - (words == .all ? whole : words == .list ? named : bare) - 12
  }
}

struct PackSwitch: View {
  let desk: Desk, plan: BarPlan
  @Namespace private var space
  var body: some View {
    let bar = desk.bar, lit = bar.lit(desk.page)
    HStack(spacing: BarPlan.gap) {
      if let p = bar.list { list(p, bar.ways, lit == p.id) }
      ForEach(bar.others) { p in
        if let page = p.page {
          one(p.symbol, p.name, page, lit == p.id, p.badge, p.isNew, p.colour).contextMenu { PackMenu(desk: desk, id: p.id) }.transition(.scale(scale: 0.4).combined(with: .opacity))
            .help([p.name, p.about.isEmpty ? nil : p.about, "⌘" + (p.level?.key ?? "7")].compactMap { $0 }.joined(separator: " · "))
        }
      }
      one("circle.grid.3x3.fill", BarPlan.dots, .apps, lit == nil, bar.asks, false, nil).help(L("แอปทั้งหมด · ⌘0", "All apps · ⌘0"))
    }.padding(2).background(T.ink(0.07), in: .capsule).fixedSize(horizontal: !plan.isBelow, vertical: true)
      // (only the bar: the page itself is there at once. No spring: it would settle for half a second, and lay out the whole page in each frame of it)
      .moves(.easeOut(duration: 0.18), "\(desk.page.id) \(desk.level) \(bar.others.map(\.id))")
  }
  /// The list has one sign. A press goes back to it as it was; and while one is there it says in which ways it can be grouped
  private func list(_ p: Pack, _ ways: [Pack], _ on: Bool) -> some View {
    let face = sign(p.symbol, p.name, on, 0, false, p.colour, plan.words == .none ? 0 : plan.word, isList: true), hint = on ? L("จัดกลุ่มแบบอื่น", "Group it in another way") : L("กลับไปที่รายการ", "Back to the list")
    // (a menu is taken no farther than its frame: on a phone that is 44 points high, and what one sees of it stays as it is)
    let more: CGFloat = desk.isPhone ? (44 - Hand.level) / 2 : 0
    return Hover { over in
      Group {
        if on { Menu { Ways(desk: desk, all: ways) } label: { face.padding(.vertical, more).contentShape(Rectangle()) }.menuIndicator(.hidden).menuStyle(.button).buttonStyle(Whole()).transition(.identity) }
        else { Button { desk.back() } label: { face.padding(.vertical, more).contentShape(Rectangle()) }.buttonStyle(.plain).contextMenu { Ways(desk: desk, all: ways) }.transition(.identity) }
      }.background { ground(on, over, p.colour, plan.words != .none).padding(.vertical, more) }.hand().help(hint).accessibilityLabel(p.name).accessibilityHint(hint).accessibilityAddTraits(on ? .isSelected : []).padding(.vertical, -more)
    }
  }
  private func one(_ symbol: String, _ name: String, _ page: Page, _ on: Bool, _ n: Int, _ isNew: Bool, _ colour: PackColour?) -> some View {
    Hover { over in
      Button { desk.show(page) } label: { sign(symbol, name, on, n, isNew, colour, plan.words == .all ? BarPlan.words(name) : 0) }.buttonStyle(.plain)
        .background { ground(on, over, colour, plan.words == .all) }.hand().accessibilityLabel(Pack.heard(name, n, isNew && !on)).accessibilityAddTraits(on ? .isSelected : [])
    }
  }
  /// under the one that is open: it moves from one sign to the other
  @ViewBuilder private func ground(_ on: Bool, _ over: Bool, _ colour: PackColour?, _ hasWord: Bool) -> some View {
    if on { Capsule().fill(colour.map { hasWord ? $0.underWords : $0.fill } ?? T.text).matchedGeometryEffect(id: "open", in: space) } else if over { Capsule().fill(T.ink(0.07)) }
  }
  /// word: how wide its place is; 0: there is none
  private func sign(_ symbol: String, _ name: String, _ on: Bool, _ n: Int, _ isNew: Bool, _ colour: PackColour?, _ word: CGFloat, isList: Bool = false) -> some View {
    let ink = !on ? T.text2 : colour == nil ? T.onText : .white, wide = BarPlan.icon + BarPlan.number(n) + word + (isList ? BarPlan.arrow : 0)
    return HStack(spacing: 6) {
      // (a blue dot over its sign, that takes no room: so nothing moves when it goes)
      Image(systemName: PackIcon.known(symbol)).font(.system(size: BarPlan.sign, weight: .medium)).frame(width: BarPlan.sign * 1.36).overlay(alignment: .topTrailing) { if isNew, n == 0, !on { Circle().fill(PackIcon.news).frame(width: 7, height: 7).offset(x: 4, y: -3) } }
      if word > 0 { Text(name).font(.system(size: Role.small.size, weight: .medium)).lineLimit(1).fixedSize().frame(width: isList ? word - 6 : nil, alignment: .leading) }
      if n > 0 { Text("\(n)").font(.system(size: Role.small.size, weight: .bold)).monospacedDigit().foregroundStyle(on ? ink : T.needsText).fixedSize() }
      // (only there is a press a choice. Its place is always kept)
      if isList { Image(systemName: "chevron.down").font(.system(size: BarPlan.sign * 0.64, weight: .bold)).frame(width: BarPlan.arrow - 6).opacity(on ? 1 : 0).accessibilityHidden(true) }
    }.foregroundStyle(ink).frame(width: plan.isBelow ? nil : wide).frame(minWidth: plan.isBelow ? wide : nil, maxWidth: plan.isBelow ? .infinity : nil).frame(height: Hand.level).contentShape(Rectangle().inset(by: -5))
  }
}
/// (a plain one takes a press on its letters alone)
private struct Whole: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle().inset(by: -5)) } }
/// in which ways the list can be grouped
private struct Ways: View {
  let desk: Desk, all: [Pack]
  var body: some View {
    ForEach(all) { p in
      if let l = p.level { Toggle(isOn: Binding(get: { desk.page == .level(l) }, set: { _ in desk.show(l) })) { Label(p.name, systemImage: p.symbol).labelStyle(.titleAndIcon) }.keyboardShortcut(KeyEquivalent(Character(l.key))) }
    }
  }
}
extension Level {
  /// ⌘1 to ⌘6, and ⌘7 for the one app that is kept in the bar
  var key: String { isApp ? "7" : "\(1 + (Level.allCases.firstIndex(of: self) ?? 0))" }
}

/// How many work, are through, are free, and wait: the same line on every page, beside the bar. On the page of an app in a narrow window only what presses
struct MoodLine: View {
  let desk: Desk, all: [Session], lost: Int
  var isShort = false
  @Environment(\.isNarrow) private var narrow
  static func gap(_ narrow: Bool) -> CGFloat { narrow ? 18 : 20 }
  private static let order = [Mood.works, .done, .free, .needs]
  private static func silent(_ n: Int) -> String { L("\(n) เครื่องไม่ตอบ", n == 1 ? "1 computer does not answer" : "\(n) computers do not answer") }
  /// how wide each of them is, for the bar
  static func widths(_ all: [Session], _ lost: Int, _ reader: DynamicTypeSize) -> [CGFloat] {
    let r = Role.body.scaled(reader)
    return order.map { m in 21 + Ruler.width("\(all.count(m))", r.size, .semibold) + Ruler.width(m.words, r.size, m == .needs ? .semibold : .regular) } + (lost > 0 ? [Ruler.width(silent(lost), r.size)] : [])
  }
  var body: some View {
    FlowRow(spacing: Self.gap(narrow), line: 6) {
      ForEach(Self.order, id: \.self) { m in
        let n = all.count(m), presses = m == .needs && n > 0
        if !isShort || presses {
          let told = HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(m.ink).frame(width: 8, height: 16)
            HStack(spacing: 5) { Txt("\(n)", .body.weight(.semibold), presses ? T.needsText : T.text); Txt(m.words, .body.weight(presses ? .semibold : .regular), presses ? T.needsText : T.text2) }
          }.fixedSize()
          if m == .done { UnreadMood(desk: desk, count: n) { told } } else { told.accessibilityElement(children: .combine) }
        }
      }
      if lost > 0 { Txt(Self.silent(lost), .body, T.danger).fixedSize() }
    }
  }
}

// ── the head of Apps, and of the page of an app ──

/// What stands in the head in the place of "38 sessions" while Apps or the page of an app is open. room: how much of the line is its own
struct PageFigures: View {
  let desk: Desk, room: CGFloat
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    if case .pack(let id) = desk.page { AppFigures(desk: desk, id: id, room: room) } else {
      let all = desk.packs, n = all.count { !$0.isOnShelf && $0.plugin?.state != .waits }, waits = desk.bar.asks, isNew = desk.isNewcomer(all)
      HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
        LargeNumber(words: "\(n)", size: narrow ? Role.totalNarrow : .total)
        VStack(alignment: .leading, spacing: 0) {
          // (on a phone two buttons stand beside it)
          Txt(L("แอปบนโต๊ะ", (n == 1 ? "app" : "apps") + (narrow ? "" : " on your desk")), .beside, T.text).lineLimit(1).minimumScaleFactor(0.7)
          Txt(waits > 0 ? L("\(waits) อันรอคุณ", waits == 1 ? "1 waits for you" : "\(waits) wait for you") : isNew ? L("มากับแอปทั้งหมด", "all of them came with it") : L("ไม่มีอันไหนรอ", "nothing waits"), .beside.weight(waits > 0 ? .semibold : .regular), waits > 0 ? T.needsText : T.text2).lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.bottom, narrow ? 2 : 8)
      }.accessibilityElement(children: .combine)
    }
  }
}
/// The one number over a page. It rolls when it becomes another one. What stands behind a figure is small: "3 h 12 min", "18.4 kWh"
private struct LargeNumber: View {
  let words: String, size: Role
  /// it has units of its own, as a time does
  var isTime = false
  var unit: String?
  private struct Piece { var words: String, isLarge: Bool }
  private static func pieces(_ words: String, _ isTime: Bool, _ unit: String?) -> [Piece] {
    (isTime ? words.split(separator: " ").map { Piece(words: String($0), isLarge: $0.first?.isNumber ?? false) } : [Piece(words: words, isLarge: true)]) + (unit.map { [Piece(words: $0, isLarge: false)] } ?? [])
  }
  private static let small: CGFloat = 0.36, tight: CGFloat = 0.038
  /// the gap before a piece, in the size of the figures
  private static func gap(_ i: Int, _ p: Piece) -> CGFloat { i == 0 ? 0 : p.isLarge ? 0.2 : 0.08 }
  static func width(_ words: String, _ size: Role, _ isTime: Bool, _ unit: String?) -> CGFloat {
    pieces(words, isTime, unit).enumerated().map { i, p in gap(i, p) * size.size + (p.isLarge ? Ruler.width(p.words, size.size, size.weight) - tight * size.size * CGFloat(p.words.count) : Ruler.width(p.words, size.size * small, .semibold)) }.reduce(0, +)
  }
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 0) {
      ForEach(Array(Self.pieces(words, isTime, unit).enumerated()), id: \.offset) { i, p in
        Text(p.words).font(.system(size: p.isLarge ? size.size : size.size * Self.small, weight: size.weight)).tracking(p.isLarge ? -size.size * Self.tight : 0).padding(.leading, Self.gap(i, p) * size.size)
      }
    }.foregroundStyle(T.text).lineLimit(1).fixedSize().padding(.vertical, (size.line - size.size * 1.2) / 2)
      .contentTransition(.numericText()).moves(.easeOut(duration: ProcessInfo.processInfo.isLowPowerModeEnabled ? 0 : 0.3), words)
  }
}
/// The app's own number. Without one its icon and its name stand there, large, and the mark with them
private struct AppFigures: View {
  let desk: Desk, id: String, room: CGFloat
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let seen = desk.shelf.view(id, .page), whole = narrow ? Role.totalNarrow : .total
    if narrow, seen != nil, seen?.parts?.head == nil { EmptyView() } else {
      // (as high as the number of every other page, whatever stands in it: so nothing below it goes up or down)
      Text("0").figures(whole).hidden().frame(maxWidth: .infinity).overlay(alignment: .bottomLeading) {
        if let h = seen?.parts?.head { if h.value.isTime { TimelineView(.everyMinute) { figures(h, whole, $0.date) } } else { figures(h, whole, .now) } }
        // (not known yet: for a moment nothing stands there, and nothing jumps when it comes)
        else if seen != nil || desk.pack(id) == nil { AppSign(desk: desk, id: id, isLarge: true) }
      }
    }
  }
  private func figures(_ h: Parts.Head, _ whole: Role, _ now: Date) -> some View {
    let words = Say.value(h.value, now), gap: CGFloat = narrow ? 12 : 16, isTime = h.value.isTime, wide = LargeNumber.width(words, whole, isTime, h.unit), all = [h.about, h.sub].compactMap { $0 }, beside = all.map { Ruler.width($0, .beside) }.max() ?? 0
    // (where there is too little for both, the words give first, down to 0.7, and then the number)
    let s = beside > 0 ? min(1, max(0.7, (room - gap - wide) / beside)) : 1, r = Role.beside, role = Role((r.size * s * 2).rounded(.down) / 2, r.weight, line: (r.line * s).rounded(), thai: (r.thai * s).rounded())
    // (measured again: small letters stand further apart)
    let least = min(room * 0.6, (all.map { Ruler.width($0, role) }.max() ?? 0) + 4), k = min(1, max(0.34, (room - gap - least) / max(1, wide)))
    return HStack(alignment: .bottom, spacing: gap) {
      LargeNumber(words: words, size: Role(whole.size * k, whole.weight, line: whole.line * k, thai: whole.line * k), isTime: isTime, unit: h.unit)
      VStack(alignment: .leading, spacing: 0) {
        if let a = h.about { Txt(a, role, T.text).lineLimit(1) }
        if let s = h.sub { Txt(s, role.weight(h.ink == nil ? .regular : .semibold), h.ink.map { T.parts.ink($0).words } ?? T.text2).lineLimit(1) }
      }.padding(.bottom, narrow ? 2 : 8 * k).frame(width: least, alignment: .leading)
    }.accessibilityElement(children: .combine)
  }
}
extension Parts.Value { fileprivate var isTime: Bool { if case .words = self { false } else { true } } }

/// Icon, name and "Plugin · id", drawn by us, on every page of an app. A press brings its menu
struct AppSign: View {
  let desk: Desk, id: String
  var isLarge = false
  @Environment(\.isNarrow) private var narrow
  @State private var spot = PressedAt()
  /// how much of the line it takes at its right end
  static func width(_ p: Pack?, _ id: String) -> CGFloat { 44 + 13 + max(min(190, Ruler.width(p?.name ?? id, .crew)) + 18, Ruler.width(mark(id), .small)) }
  static func mark(_ id: String) -> String { L("ปลั๊กอิน · ", "Plugin · ") + id }
  var body: some View {
    let p = desk.pack(id), size: CGFloat = isLarge ? 84 : narrow ? 36 : 44, mark = Txt(Self.mark(id), isLarge ? .body : .small, T.text2).lineLimit(1)
    HStack(spacing: isLarge ? 18 : narrow ? 10 : 13) {
      PackIcon(p?.symbol ?? "puzzlepiece", p?.colour ?? .of(id), size: size, state: p?.plugin?.next == nil ? .on : .newer, corner: desk.corner(p), ground: T.page).marks(spot)
      if narrow && !isLarge { menu(p, .crew); Spacer(minLength: 8); mark }
      else { VStack(alignment: .leading, spacing: 1) { menu(p, isLarge ? .title : .crew); mark } }
    }.padding(.bottom, isLarge ? 6 : 0)
  }
  private func menu(_ p: Pack?, _ role: Role) -> some View {
    Menu { PackMenu(desk: desk, id: id, at: spot.onScreen) } label: {
      HStack(spacing: 7) { Txt(p?.name ?? id, role, T.text).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: role.size * 0.62, weight: .semibold)).foregroundStyle(T.text2) }.frame(maxWidth: isLarge ? 420 : 210, alignment: .leading).fixedSize(horizontal: true, vertical: false).contentShape(Rectangle().inset(by: -8))
    }.menuIndicator(.hidden).buttonStyle(.plain).hand().accessibilityLabel(L("เมนูของ\(p?.name ?? id)", "Menu of \(p?.name ?? id)"))
  }
}

// ── what the pages of apps share ──

/// Where something stands in the window. It changes with every turn of the wheel, and only a press wants to know it: so nobody is drawn anew for it
@MainActor final class PressedAt {
  var at: CGRect?
  /// as Oracle One knows the place, for its card to grow out of it. Nowhere on a device
  var onScreen: [Double]? {
    #if os(macOS)
    at.flatMap(ShelfWay.onScreen)
    #else
    nil
    #endif
  }
}
extension View {
  func marks(_ s: PressedAt) -> some View { onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { s.at = $0 } }
}
extension Desk {
  /// nothing here was made for this person yet
  func isNewcomer(_ all: [Pack]) -> Bool { shelf.isKnown && all.allSatisfy { $0.plugin?.isOurs ?? true } }
  /// whoever made it signs its icon. Ours are not signed
  /// (one that nobody we know has made says so, or it would look like ours)
  func corner(_ p: Pack?) -> PackIcon.Corner? { p?.plugin.flatMap { $0.isOurs ? nil : $0.file != nil ? .symbol("doc.fill") : soul($0.maker).map { .face($0.face) } ?? .symbol("questionmark") } }
  /// What is new goes to the end, and stays where it is from then on. One that is put away and comes back stands where it was. Our own stand together, and each has its place from the
  /// beginning
  func settle() {
    // (an older one of this app put some of ours here by itself, before their yes: that is forgotten)
    for p in shelf.all where p.isOurs && !p.isFree && places.placed[p.id] == true { places.placed[p.id] = nil }
    var o = places.order
    for p in packs where !o.contains(p.id) {
      if p.plugin == nil { o.insert(p.id, at: (o.lastIndex { Level(rawValue: $0) != nil } ?? -1) + 1) } else if p.isPlaced { o.append(p.id) }
    }
    if o != places.order { places.order = o }
  }
  /// an icon that is pressed: its page, else its card
  func press(_ p: Pack, _ spot: PressedAt) { if let page = p.page, p.isPlaced { show(page) } else { shelf.open(p.id, at: spot.onScreen) } }
  /// the Mac that runs the apps, as a device calls it
  var home: String { reach.board.accounts.first { $0.account.isHere }?.host ?? "Mac" }
}

/// A name at a word: what one types in Apps. It is forgotten when one goes somewhere else
@MainActor @Observable final class AppFind {
  static let one = AppFind()
  var words = ""
  /// the field is there on a phone, too; and it has the keys
  var isOpen = false
  var wantsKeys = false
  /// "+ New app" was pressed: what one says to an oracle stands on top
  var asksForOne = false
  /// and it was copied
  var isTaken = false
  /// it shall stand in the menu of this one (OracleMenu.swift)
  var whose: String?
  func close() { (words, isOpen, wantsKeys, asksForOne, isTaken, whose) = ("", false, false, false, false, nil) }
  func fits(_ p: Pack) -> Bool {
    let w = words.trimmingCharacters(in: .whitespaces)
    guard !w.isEmpty else { return true }
    let name = p.plugin?.name, about = p.plugin?.about
    return [p.name, p.id, p.about, name?.th, name?.en, about?.th, about?.en].contains { $0?.range(of: w, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
  }
}
struct FindField: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  @FocusState private var on: Bool
  var body: some View {
    @Bindable var find = AppFind.one
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2)
      TextField(L("หาแอป", "Find an app"), text: $find.words, prompt: Text(L("หาแอป", "Find an app")).foregroundStyle(T.text2)).textFieldStyle(.plain).font(Role.body.font).focused($on).autocorrectionDisabled().submitLabel(.go)
        // (Return opens what one was looking for)
        .onSubmit { if !find.words.isEmpty, let p = desk.packs.first(where: { find.fits($0) && $0.isPlaced && $0.page != nil }) { desk.show(p.page!) } }
      if !find.words.isEmpty || narrow {
        Button { find.close(); on = false } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 14)).foregroundStyle(T.text2).frame(width: 26, height: 26).contentShape(Rectangle().inset(by: -9)) }.buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).accessibilityLabel(L("ล้างคำค้น", "Clear"))
      }
    }.padding(.leading, 12).padding(.trailing, 5).frame(height: Hand.level + 4).background(T.ink(0.07), in: .capsule).overlay(PillRim(T.ink(on ? 0.28 : 0), lineWidth: 1.5)).contentShape(Capsule()).onTapGesture { on = true }
      .onChange(of: find.wantsKeys, initial: true) { if find.wantsKeys { on = true; find.wantsKeys = false } }
  }
}
