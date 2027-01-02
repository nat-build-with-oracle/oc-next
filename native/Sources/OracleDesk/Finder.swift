import OracleCore
import OracleKit
import SwiftUI

// Somebody is found by name, on every page: ⌘K, or the magnifier beside "New session". The line on top shows only who is at work; everybody else is a few letters away here.

/// what was typed, and which line Return takes
@MainActor @Observable final class Seek {
  var words: String { didSet { if words != oldValue { at = 0 } } }
  var at = 0
  /// words that go along to whoever is chosen. They stand in the field there: nothing is sent before the person sends it
  let carries: String?
  /// and files, which another app shared (HandedIn.swift)
  let files: [URL]
  init(_ words: String = "", carries: String? = nil, files: [URL] = []) { (self.words, self.carries, self.files) = (words, carries, files) }
  /// what stands in the empty field
  @MainActor var asks: String { carries == nil ? L("พิมพ์ชื่อ oracle", "Type the name of an oracle") : files.isEmpty ? L("ส่งต่อให้ใคร", "Forward to whom?") : files.count == 1 ? L("ส่ง \(files[0].lastPathComponent) ให้ใคร", "Who gets \(files[0].lastPathComponent)?") : L("ส่ง \(files.count) ไฟล์ให้ใคร", "Who gets these \(files.count) files?") }
}

/// One line of what was found: an oracle with all its places, or a page or an app. hit: where in its name the typed letters stand
struct Found: Identifiable {
  /// visit: an invitation to somebody else's chat was pasted
  enum What { case oracle(Busy), asleep(Session), app(Pack), visit(Visits.Read) }
  let what: What, name: String
  var hit: Range<String.Index>?
  /// on top while nothing is typed: who is at work, who said something within a day, everybody else, and who sleeps
  var part = 0
  var id: String { switch what { case .oracle(let b): "oracle " + b.id; case .asleep(let s): "asleep " + s.id; case .app(let p): "app " + p.id; case .visit: "visit" } }
}

/// Letters as one compares them: small, without the marks over and under them, without spaces and signs. In Thai the marks of tone go; a vowel is a letter, wherever it stands
struct Letters {
  private var all: [Unicode.Scalar] = [], at: [Int] = [], begins: Set<Int> = []
  private let text: String
  init(_ s: String) {
    text = s
    var fresh = true
    for (i, c) in s.enumerated() {
      let kept = String(c).lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { x in
        (0x0E30...0x0E3A).contains(x.value) || x.properties.isAlphabetic && x.properties.generalCategory != .nonspacingMark || x.properties.numericType != nil
      }
      if kept.isEmpty { fresh = true; continue }
      if fresh { begins.insert(all.count); fresh = false }
      all += kept; at += kept.map { _ in i }
    }
  }
  var isEmpty: Bool { all.isEmpty }
  /// How well the others fit in here: 0 at its beginning, 1 at the beginning of a word, 2 inside; and where
  func fits(_ q: Letters) -> (how: Int, where: Range<String.Index>)? {
    guard !q.isEmpty, q.all.count <= all.count else { return nil }
    let spots = (0...(all.count - q.all.count)).filter { i in q.all.indices.allSatisfy { all[i + $0] == q.all[$0] } }
    guard let i = spots.first(where: begins.contains) ?? spots.first else { return nil }
    let from = text.index(text.startIndex, offsetBy: at[i]), to = text.index(text.startIndex, offsetBy: at[i + q.all.count - 1] + 1)
    return (i == 0 ? 0 : begins.contains(i) ? 1 : 2, from..<to)
  }
}

extension Desk {
  func seeks(_ words: String = "") { guard opener == nil else { return }; menu.close(); pad.hasIdea = false; seek = Seek(words) }

  /// what was said here is to go to somebody else: to whom?
  func passesOn(_ words: String) { guard opener == nil else { return }; menu.close(); pad.hasIdea = false; seek = Seek(carries: words) }
  /// (words do not go to an app)
  func found(_ s: Seek) -> [Found] { let all = found(s.words); if case .visit? = all.first?.what, s.carries != nil { return [] }; return s.carries == nil ? all : all.filter { if case .app = $0.what { false } else { true } } }

  /// Everybody once: those at work as they stand in their line, then who said something within a day, the last first, then the others by name
  private func everybody() -> [(Busy, Int)] {
    let at = ordered, late = recent(besides: at), known = Set((at + late).map(\.id)), names = names
    let rest = once(machines.flatMap { m in m.sessions.map { Placed(session: $0, machine: m) } }).filter { !known.contains($0.id) }.map { ($0, (names[$0.first.id] ?? "").lowercased()) }.sorted { ($0.1, $0.0.id) < ($1.1, $1.0.id) }.map(\.0)
    return at.map { ($0, 0) } + late.map { ($0, 1) } + rest.map { ($0, 2) }
  }
  /// what fits best stands on top. By its name; then by its repository, a worktree, and what it is called in herdr; then by its computer and account
  func found(_ words: String) -> [Found] {
    // (a link has letters that fit somebody by chance: it is one line, and nothing beside it)
    if let r = Visits.reads(words) { return [Found(what: .visit(r), name: { switch r { case .good(let l): ShareSays.invites(l.card?.host, l.card?.chat); case .odd(let o): ShareSays.odd(o).title } }())] }
    let q = Letters(words), some = words.split(separator: " ").map { Letters(String($0)) }.filter { !$0.isEmpty }, names = names, me = me
    let all = everybody().map { b, part in (b, part, names[b.first.id] ?? b.first.soul) }
    let asleep = machines.flatMap(\.asleep).map { ($0, names[$0.id] ?? $0.soul) }.sorted { ($0.1.lowercased(), $0.0.id) < ($1.1.lowercased(), $1.0.id) }
    guard !q.isEmpty else { return all.map { Found(what: .oracle($0), name: $2, part: $1) } + asleep.map { Found(what: .asleep($0), name: $1, part: 3) } }
    func how(_ q: Letters, _ b: Busy, _ name: String) -> (Int, Range<String.Index>?)? { how(q, b.id, spots(of: b.first).map(\.session), name) }
    func how(_ q: Letters, _ id: String, _ places: [Session], _ name: String) -> (Int, Range<String.Index>?)? {
      if let f = Letters(name).fits(q) { return (f.how, f.where) }
      func best(_ s: [String?]) -> Int? { s.compactMap { $0.flatMap { Letters($0).fits(q)?.how } }.min() }
      if let h = best([id] + places.flatMap { [$0.name, $0.worktree, $0.job(me)] }) { return (3 + h, nil) }
      return best(places.flatMap { [$0.host, $0.user, $0.hsession] }).flatMap { $0 < 2 ? (6 + $0, nil) : nil }
    }
    var out: [(Int, Found)] = all.compactMap { b, part, name in
      if let h = how(q, b, name) { return (h.0, Found(what: .oracle(b), name: name, hit: h.1, part: part)) }
      // ("solis attic": each word by itself)
      guard some.count > 1 else { return nil }
      let each = some.map { how($0, b, name) }
      return each.contains { $0 == nil } ? nil : (9, Found(what: .oracle(b), name: name, hit: each.compactMap { $0?.1 }.first, part: part))
    }
    // (behind the same name awake)
    out += asleep.compactMap { s, name in
      let k = reach.board.soul(of: s.chat)?.id ?? s.soul
      if let h = how(q, k, [s], name) { return (h.0, Found(what: .asleep(s), name: name, hit: h.1, part: 3)) }
      guard some.count > 1 else { return nil }
      let each = some.map { how($0, k, [s], name) }
      return each.contains { $0 == nil } ? nil : (9, Found(what: .asleep(s), name: name, hit: each.compactMap { $0?.1 }.first, part: 3))
    }
    out += packs.compactMap { p in Letters(p.name).fits(q).map { (20 + $0.how, Found(what: .app(p), name: p.name, hit: $0.where)) } ?? Letters(p.id).fits(q).map { (22 + $0.how, Found(what: .app(p), name: p.name)) } }
    return out.enumerated().sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }.map(\.element.1)
  }
  /// the same as a click on the face: all its places at once. Whoever stands there already stays
  func take(_ f: Found, beside: Bool = Desk.isAside) {
    let carries = seek?.carries, files = seek?.files ?? []
    seek = nil
    defer { if let carries, let w = lands(f) { w.takesIn(carries, files, reach) } }
    switch f.what {
    case .asleep(let s): seeksOut(s); read(s, beside: beside)
    case .oracle(let b): seeksOut(b.first); if horn == nil, let w = looked(b) { w.focus.call() } else { readMain(b.first, beside: beside) }
    case .app(let p): if let page = p.page { show(page) } else { shelf.open(p.id, at: nil) }
    case .visit(let r): Visits.shared.shows(r)
    }
  }
}

extension Desk {
  /// the card of the one that was chosen
  func lands(_ f: Found) -> Watch? { switch f.what { case .oracle(let b): looked(b); case .asleep(let s): looked(s); case .app, .visit: nil } }
}

/// over the page, near its top: a field, and under it everybody who fits
struct Finder: View {
  let desk: Desk
  @Bindable var seek: Seek
  @FocusState private var on: Bool
  @Environment(\.dynamicTypeSize) private var reader
  /// where the chosen line stands, for its menu
  @State private var at = PressedAt()
  var body: some View {
    GeometryReader { g in
      let narrow = g.size.width < 600, all = desk.found(seek), top: CGFloat = narrow ? 10 : min(96, g.size.height * 0.11)
      ZStack(alignment: .top) {
        Veil { desk.seek = nil }
        VStack(spacing: 0) {
          field(all)
          Rectangle().fill(T.line).frame(height: 1)
          if all.isEmpty { Txt(L("ไม่มีใครชื่อนี้", "Nobody is called that"), .body, T.text2).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 18) } else { list(all, most: g.size.height - top - Self.high - (narrow ? 12 : 40)) }
        }
        .background(T.bar, in: .rect(cornerRadius: 24, style: .continuous)).clipShape(.rect(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: .black.opacity(0.35), radius: 26, y: 10)
        .frame(width: max(280, min(600, g.size.width - (narrow ? 20 : 80)))).padding(.top, top)
        .accessibilityElement(children: .contain).accessibilityLabel(L("หา oracle", "Find an oracle"))
      }
    }
    // (also when the field has lost the keys)
    .background { Button("") { if !desk.menuKey(.escape) { desk.seek = nil } }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    // (beside whoever is open)
    .background { Button("") { let all = desk.found(seek); if all.indices.contains(seek.at) { desk.take(all[seek.at], beside: true) } }.keyboardShortcut(.return, modifiers: .command).opacity(0).accessibilityHidden(true) }
    .task { on = true }
  }
  private static let high: CGFloat = 58
  /// as high as the reader's text needs it. (Beyond half as large again it stops: over a keyboard only one name would be left)
  private static let largest = DynamicTypeSize.accessibility1
  private var larger: CGFloat { max(1, Role.factor(min(reader, Self.largest))) }
  private var row: CGFloat { (Hand.row + 14) * max(1, larger * 0.9) }
  private var title: CGFloat { 30 * larger }
  private func field(_ all: [Found]) -> some View {
    HStack(spacing: 11) {
      Image(systemName: seek.carries == nil ? "magnifyingglass" : "arrowshape.turn.up.right").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text2)
      TextField(L("พิมพ์ชื่อ oracle", "Type the name of an oracle"), text: $seek.words, prompt: Text(seek.asks).foregroundStyle(T.text2)).textFieldStyle(.plain).font(.system(size: 19)).foregroundStyle(T.text).focused($on).autocorrectionDisabled().submitLabel(.go)
        .onSubmit { if all.indices.contains(seek.at) { desk.take(all[seek.at]) } else { on = true } }
        .onKeyPress(keys: [.upArrow, .downArrow, .escape], phases: [.down, .repeat]) { k in
          if k.key == .escape { if !desk.menuKey(.escape) { desk.seek = nil } } else if !all.isEmpty { seek.at = min(all.count - 1, max(0, seek.at + (k.key == .downArrow ? 1 : -1))) }
          return .handled
        }
        // (the menu of the chosen one, by the keys: → while nothing is typed that one could go along, and ⇧⌘↩ always. ⌘↩ opens them beside whoever is open)
        .onKeyPress(keys: [.rightArrow, .return], phases: .down) { k in
          guard k.key == .rightArrow ? seek.words.isEmpty : k.modifiers.isSuperset(of: [.command, .shift]), all.indices.contains(seek.at), case .oracle(let b) = all[seek.at].what, let box = at.at else { return .ignored }
          desk.openMenu(b.first, from: .row, box: box, at: CGPoint(x: box.minX + 60, y: box.midY), isFinger: false); _ = desk.menu.lift()
          return .handled
        }
        #if os(iOS)
        .textInputAutocapitalization(.never)
        #endif
      Button { if seek.words.isEmpty { desk.seek = nil } else { seek.words = ""; on = true } } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 17)).foregroundStyle(T.text2).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(seek.words.isEmpty ? L("ปิด", "Close") : L("ล้าง", "Clear"))
    }.padding(.leading, 20).padding(.trailing, 7).frame(height: Self.high)
  }
  private func list(_ all: [Found], most: CGFloat) -> some View {
    // (a title over each part while nothing is typed)
    let titled = seek.words.isEmpty ? Set(all.indices.filter { $0 == 0 || all[$0].part != all[$0 - 1].part }) : [], full = CGFloat(all.count) * row + CGFloat(titled.count) * title + 14
    return ScrollViewReader { to in
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(Array(all.enumerated()), id: \.element.id) { i, f in
            if titled.contains(i) { Txt([L("กำลังทำงาน", "At work"), L("ล่าสุด", "Lately"), L("ที่เหลือ", "Everybody else"), L("หลับอยู่", "Asleep")][f.part], .small.weight(.semibold), T.text2).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).frame(height: title, alignment: .bottom) }
            FoundRow(desk: desk, f: f, isAt: i == seek.at) { desk.take(f) }.frame(height: row).onGeometryChange(for: CGRect.self) { [space = Desk.space] in $0.frame(in: .named(space)) } action: { if i == seek.at { at.at = $0 } }.id(f.id)
              // (only a pointer that moves chooses: the list goes by under one that rests)
              .onContinuousHover { if case .active = $0, seek.at != i { seek.at = i } }
          }
        }.padding(7).thinScrollers()
      }.frame(height: min(full, max(row * 2, min(most, row * 8 + 40)))).scrollDismissesKeyboard(.never).dynamicTypeSize(...Self.largest)
        .onChange(of: seek.at) { if all.indices.contains(seek.at) { to.scrollTo(all[seek.at].id) } }
        .onChange(of: seek.words) { if let f = all.first { to.scrollTo(f.id, anchor: .top) } }
    }
  }
}

/// an oracle in the list has its menu, as everywhere
private struct HoldsFound: ViewModifier {
  let desk: Desk, f: Found
  @ViewBuilder func body(content: Content) -> some View { if case .oracle(let b) = f.what { content.holdable().holds(desk, b.first).accessibilityLabel([f.name, b.first.about(desk.me).isEmpty || Mood(b.first) == .needs ? Mood(b.first).words : b.first.about(desk.me)].joined(separator: ", ")) } else { content.buttonStyle(.plain) } }
}
private struct FoundRow: View {
  let desk: Desk, f: Found, isAt: Bool, take: () -> Void
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    Button(action: take) {
      HStack(spacing: 12) {
        switch f.what {
        case .oracle(let b): oracle(b)
        case .asleep(let s):
          SleepFace(face: desk.face(s), size: 32, ground: T.bar, isWaking: s.isWaking).frame(width: 40, height: 40)
          VStack(alignment: .leading, spacing: 1) { name.opacity(0.7); Txt(Resting.shared.trouble[s.id] ?? (s.isWaking ? Resting.waking : L("หลับ", "asleep") + (s.slept.map { " · " + Resting.since($0) } ?? "") + (s.about(desk.me).isEmpty ? "" : " · " + s.about(desk.me))), .small, Resting.shared.trouble[s.id] != nil ? T.danger : s.isWaking ? T.worksText : T.text3).lineLimit(1) }.layoutPriority(1)
          Spacer(minLength: 8)
          Txt(desk.at(s), .small, T.text3).lineLimit(1).padding(.trailing, Hand.level + 8)
        case .visit(let r):
          Image(systemName: "link").font(.system(size: 16, weight: .semibold)).foregroundStyle(T.text).frame(width: 34, height: 34).background(T.ink(0.1), in: .circle).frame(width: 40)
          VStack(alignment: .leading, spacing: 1) { name; Txt({ switch r { case .good: ShareSays.opensPage; case .odd(let o): ShareSays.odd(o).more } }(), .small, T.text2).lineLimit(1) }
          Spacer(minLength: 8)
        case .app(let p):
          PackIcon(p.symbol, p.colour, size: 34).frame(width: 40)
          VStack(alignment: .leading, spacing: 1) { name; Txt(p.about, .small, T.text2).lineLimit(1) }
          Spacer(minLength: 8)
        }
      }.padding(.leading, 10).padding(.trailing, 14).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.ink(isAt ? 0.1 : 0), in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
    }.modifier(HoldsFound(desk: desk, f: f)).hand().accessibilityAddTraits(isAt ? .isSelected : [])
      .overlay(alignment: .trailing) { rest.padding(.trailing, 8) }
      .contextMenu { if case .asleep(let s) = f.what { Button { desk.wake(s) } label: { Label(Resting.wake, systemImage: Resting.sun) } } }
  }
  /// on the line that is chosen: the moon, or the sun
  @ViewBuilder private var rest: some View {
    let side = Hand.level + 8
    if case .asleep(let s) = f.what { if s.isWaking { SpinArc(T.works, width: 2, part: 0.6).frame(width: 18, height: 18).padding(.trailing, 8) } else { WakeRound(desk: desk, s: s, size: side) } }
    else if let s = one {
      let r = Resting.shared, going = r.going.contains(s.id)
      Button { desk.letSleep(s) } label: { Image(systemName: Resting.moon).font(.system(size: side * 0.4, weight: .semibold)).foregroundStyle(T.text).frame(width: side, height: side).background(T.ink(0.1), in: .circle).overlay { if going { SpinArc(T.works, width: 2, part: 0.35, seconds: 1.4) } }.contentShape(Circle()) }.buttonStyle(.plain).hand().help(Resting.sleep).accessibilityLabel(L("ให้ \(f.name) หลับ", "Let \(f.name) sleep"))
    }
  }
  /// somebody in one place, on the chosen line: that one can sleep with a press here
  private var one: Session? { if isAt, case .oracle(let b) = f.what, desk.spots(of: b.first).count == 1, desk.canSleep(b.first) { b.first } else { nil } }
  private var name: some View {
    let role = Role.crew.scaled(reader)
    var s = AttributedString(f.name)
    if let h = f.hit, let from = AttributedString.Index(h.lowerBound, within: s), let to = AttributedString.Index(h.upperBound, within: s) { s[from..<to].font = role.font.weight(.heavy) }
    return Text(s).font(role.weight(f.hit == nil ? .semibold : .regular).font).foregroundStyle(T.text).lineLimit(1)
  }
  @ViewBuilder private func oracle(_ b: Busy) -> some View {
    let s = b.first, mood = Mood(s), places = desk.spots(of: s), hosts = hosts(places), said = desk.said(s), about = s.about(desk.me)
    FaceView(desk.face(s), size: 32).frame(width: 40, height: 40).overlay { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.35, seconds: 1.6) } else if mood == .needs { Circle().strokeBorder(mood.ink, lineWidth: 2) } }
    VStack(alignment: .leading, spacing: 1) {
      name
      if let q = isAt ? Resting.shared.trouble[s.id] : nil { Txt(q, .small.weight(.semibold), T.needsText).lineLimit(1).minimumScaleFactor(0.8) }
      else { Txt(mood == .needs || about.isEmpty ? mood.words : about, .small, mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1) }
    }.layoutPriority(1)
    Spacer(minLength: 8)
    VStack(alignment: .trailing, spacing: 1) {
      Txt(hosts, .small, T.text2).lineLimit(1)
      // (whoever is at work has a ring, and says at the left what it does)
      if mood != .works, mood != .needs, said > 0 { Txt(Desk.ago(said), .small, T.text3).lineLimit(1) }
    }.padding(.trailing, one == nil ? 0 : Hand.level + 8)
  }
  /// "attic", or "attic +2"
  private func hosts(_ all: [Spot]) -> String { var seen: Set<String> = []; let one = all.map(\.at).filter { seen.insert($0).inserted }; return one.count > 1 ? "\(one[0]) +\(one.count - 1)" : one.first ?? "" }
}

/// the way in for a finger and the pointer
struct SeekButton: View {
  let desk: Desk
  @State private var over = false
  var body: some View {
    Button { desk.seeks() } label: { Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold)).foregroundStyle(T.text).frame(width: 44, height: 44).background(T.ink(over ? 0.13 : 0.08), in: .circle).contentShape(Circle()) }
      .buttonStyle(.plain).hand().onHover { over = $0 }.help(L("หา oracle ⌘K", "Find an oracle ⌘K")).accessibilityLabel(L("หา oracle", "Find an oracle"))
  }
}
