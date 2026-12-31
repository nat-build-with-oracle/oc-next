import OracleCore
import OracleKit
import SwiftUI

// The friend's side: somebody else's chat, seen from here. A page of its own, which knows nothing of the person's own computers, and of which only the middle changes: invited, at the door, in the chat, over.
// What comes here is a stranger's. Words stay words: they are never read as a transcript of ours (one could name a file of this disk in it), nothing in them is loaded or opened by itself, and only as much is laid
// out as somebody looks at. Nothing of it is written down on this device.

/// Over the whole window, whatever stands there: the page of the computers, or the first screen of a device that knows none
struct UnderVisit: ViewModifier {
  /// there is something of the person's own behind it, to which they can go meanwhile
  let hasOwn: Bool
  func body(content: Content) -> some View {
    let all = Visits.shared, on = all.isShown
    // (not drawn either: rings that turn under a page that nobody sees through would cost a device as much as those one sees)
    // (said only when it is so: "not hidden" out here would bring back what the page itself hides from a screen reader)
    content.opacity(on ? 0 : 1).allowsHitTesting(!on).accessibilityHidden(true, isEnabled: on)
      .overlay { if on { VisitPage(hasOwn: hasOwn).transition(.opacity) } }
      .overlay(alignment: .topLeading) { if !on, let v = all.now { BackToVisit(who: Who(v)) { all.isAside = false }.transition(.opacity) } }
      .moves(.easeOut(duration: 0.18), on)
  }
}
extension View {
  /// a friend's chat, when one is open, lies over this
  func under(visit hasOwn: Bool) -> some View { modifier(UnderVisit(hasOwn: hasOwn)) }
}

/// whose chat it is: as the link says it, and once one is in as the other side says it under its seal
@MainActor struct Who: @MainActor Equatable {
  let host: String?, chat: String?, you: String?, oracle: Face, person: Face
  init(_ v: ShareVisit) { let f = v.friend; self.init(host: f.host.isEmpty ? v.card?.host : f.host, chat: f.chat.isEmpty ? v.card?.chat : f.chat, you: f.me.isEmpty ? v.card?.you : f.me, letters: f.letters, colour: f.colour) }
  init(_ l: OracleShare.ShareLink) { self.init(host: l.card?.host, chat: l.card?.chat, you: l.card?.you, letters: "", colour: "") }
  private init(host: String?, chat: String?, you: String?, letters: String, colour: String) {
    func some(_ s: String?) -> String? { s.flatMap { $0.allSatisfy(\.isWhitespace) ? nil : $0 } }
    (self.host, self.chat, self.you) = (some(host), some(chat), some(you))
    let c = colour.isEmpty ? OracleStore.colour(self.chat ?? "AI") : colour
    oracle = Face(emoji: letters.isEmpty ? String((self.chat ?? "AI").prefix(2)) : letters, color: c)
    // (three of them are on this page, each in one colour: the oracle in its own, whoever shares, and in Own the friend)
    person = Face(emoji: self.host.map { String($0.prefix(2)) } ?? "?", color: c.uppercased() == Self.purple ? "#4A6FD0" : Self.purple)
  }
  private static let purple = "#8A4F9D"
  var h: String { host ?? L("เพื่อน", "Your friend") }
  var c: String { chat ?? "AI" }
}

private struct VisitPage: View {
  let hasOwn: Bool
  private var all: Visits { .shared }
  var body: some View {
    ZStack(alignment: .top) {
      if let v = all.now {
        // (what is asked over it leaves what one was writing there, and where one was reading)
        let isUnder = all.odd != nil || all.next != nil
        ShareRoom(v: v, hasOwn: hasOwn).id(v.id).opacity(isUnder ? 0 : 1).allowsHitTesting(!isUnder).accessibilityHidden(true, isEnabled: isUnder)
      }
      if let o = all.odd { odd(o) } else if let l = all.next, let v = all.now { other(Who(l), Who(v)) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background { T.page.ignoresSafeArea() }
      #if os(macOS)
      .ignoresSafeArea()
      #endif
  }
  private func odd(_ o: Visits.Odd) -> some View {
    let s = ShareSays.odd(o)
    return Middle(close: nil) {
      Image(systemName: o == .newer ? "arrow.down.app" : "link").font(.system(size: 34, weight: .medium)).foregroundStyle(T.text2).frame(height: 64).accessibilityHidden(true)
      Says(s.title, more: s.more)
      Button(ShareSays.close) { all.closes() }.buttonStyle(Broad()).keyboardShortcut(.cancelAction).padding(.top, 24)
      #if os(macOS)
      if o == .newer { Link(destination: ShareSays.home) { Quiet("desk.buildwithoracle.com") }.buttonStyle(.plain).hand() }
      #endif
    }
  }
  private func other(_ w: Who, _ mine: Who) -> some View {
    Middle(close: nil) {
      BothFaces(who: w, size: 84)
      Says(ShareSays.invites(w.host, w.chat), more: ShareSays.otherMore(mine.host))
      Button(ShareSays.stay(mine.host)) { all.closes() }.buttonStyle(Broad()).keyboardShortcut(.cancelAction).padding(.top, 24)
      Button(ShareSays.go) { all.turns() }.buttonStyle(Broad(isMain: false)).padding(.top, 10)
    }
  }
}

struct ShareRoom: View {
  let v: ShareVisit, hasOwn: Bool
  /// so long somebody waits with a number on their screen, until they are told to pass it on once more; in seconds. A check has less time
  static var patience = 120.0
  var body: some View {
    let who = Who(v)
    ZStack {
      switch v.stand {
      // (its day is over: nobody has to knock to hear that)
      case .invited: if let u = v.card?.until, u < Date.now.timeIntervalSince1970 { OverPage(v: v, who: who, why: .used, hasOwn: hasOwn) } else { invited(who) }
      case .door(let code): DoorPage(v: v, who: who, code: code)
      case .inside: TalkPage(v: v, who: who, hasOwn: hasOwn)
      case .over(let why): OverPage(v: v, who: who, why: why, hasOwn: hasOwn)
      }
    }
    .onChange(of: v.stand) { if let s = ShareSays.hears(v.stand, who.host, who.chat) { AccessibilityNotification.Announcement(s).post() } }
    #if os(iOS)
    .sensoryFeedback(.success, trigger: v.stand == .inside) { $1 }
    #endif
  }
  private func invited(_ who: Who) -> some View {
    Middle(close: { Visits.shared.closes() }) {
      BothFaces(who: who, size: 84)
      Txt(ShareSays.invites(who.host, who.chat), .beside, T.text).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader).padding(.top, 20)
      Txt(ShareSays.what(who.host, who.chat), .body, T.text).fixedSize(horizontal: false, vertical: true).padding(.top, 14)
      Button(ShareSays.asks) { v.asks() }.buttonStyle(Broad()).keyboardShortcut(.defaultAction).padding(.top, 26)
      if let y = who.you { Txt(ShareSays.name(y), .small, T.text2).padding(.top, 10) }
      Rectangle().fill(T.line).frame(height: 1).padding(.top, 22)
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(systemName: "hand.raised").font(.system(size: 12, weight: .semibold)).foregroundStyle(T.text2).accessibilityHidden(true)
        Txt(ShareSays.careful, .small, T.text2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
      }.padding(.top, 14)
    }
  }
}

// ── at the door ──

private struct DoorPage: View {
  let v: ShareVisit, who: Who, code: String?
  @State private var isLate = false
  @State private var hasCopied = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    Middle(close: { Visits.shared.closes() }) {
      if let code { figures(code.enumerated().map { ($0.offset > 0 && $0.offset % 2 == 0 ? " " : "") + String($0.element) }.joined()) }
      else if let q = v.quiet { nobody(q) }
      else {
        BothFaces(who: who, size: 64)
        HStack(spacing: 10) { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 15, height: 15).accessibilityHidden(true); Txt(ShareSays.looksFor(who.host), .body, T.text) }.padding(.top, 22)
      }
    }.task(id: code) { isLate = false; guard code != nil else { return }; try? await Task.sleep(for: .seconds(ShareRoom.patience)); if !Task.isCancelled { isLate = true } }
  }
  @ViewBuilder private func figures(_ n: String) -> some View {
    BothFaces(who: who, size: 64)
    Txt(ShareSays.tell(who.host), .beside, T.text).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader).padding(.top, 20)
    Text(n).font(.system(size: 60 * min(1.3, Role.factor(reader)), weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(T.text).lineLimit(1).minimumScaleFactor(0.5).textSelection(.enabled).padding(.top, 10)
      .accessibilityLabel(n.filter { $0 != " " }.map(String.init).joined(separator: " "))
    passesOn(ShareSays.number(n), ShareSays.sendNumber(who.host), ShareSays.copyNumber).padding(.top, 18)
    // (with a number on the screen the other Mac has answered. What it waits for is a person)
    Group {
      switch v.quiet {
      case .away(let d): Txt(ShareSays.doorAway(who.host, d), .body, T.text)
      case .noNet, .full: Txt(ShareSays.doorNoNet, .body, T.text)
      case nil: Txt(isLate ? ShareSays.stillWaits(who.host) : ShareSays.waitsFor(who.host), .body, T.text)
      }
    }.fixedSize(horizontal: false, vertical: true).padding(.top, 24)
    Txt(ShareSays.stays, .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
  }
  @ViewBuilder private func nobody(_ q: ShareVisit.Quiet) -> some View {
    BothFaces(who: who, size: 64, isGone: true)
    switch q {
    case .away:
      Says(ShareSays.asleep(who.host), more: ShareSays.asleepMore(until))
      passesOn(ShareSays.wakeWord(), ShareSays.sendWord(who.host), ShareSays.copyWord).padding(.top, 24)
      Txt(L("“\(ShareSays.wakeWord())”", "“\(ShareSays.wakeWord())”"), .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
    case .noNet: Says(ShareSays.noNet, more: ShareSays.noNetMore)
    case .full: Says(ShareSays.full, more: ShareSays.fullMore(who.host))
    }
  }
  /// (out of a link that anybody may have written: a day that makes sense, or none)
  private var until: Date? { v.card?.until.flatMap { let d = Date(timeIntervalSince1970: $0); return d > .now && d.timeIntervalSinceNow < 8 * 86400 ? d : nil } }
  /// words for the other one: a phone hands them to whatever the two write in, and stays in front meanwhile; a Mac copies them
  @ViewBuilder private func passesOn(_ words: String, _ sends: String, _ copies: String) -> some View {
    #if os(iOS)
    SwiftUI.ShareLink(item: words) { Label(sends, systemImage: "square.and.arrow.up") }.buttonStyle(Broad())
    #else
    Button { Clip.copy(words); hasCopied = true; Task { try? await Task.sleep(for: .seconds(2)); hasCopied = false } } label: { Label(hasCopied ? ShareSays.copied : copies, systemImage: hasCopied ? "checkmark" : "doc.on.doc") }.buttonStyle(Broad())
    #endif
  }
}

// ── over ──

private struct OverPage: View {
  let v: ShareVisit, who: Who, why: ShareVisit.Over, hasOwn: Bool
  @State private var hasCopied = false
  var body: some View {
    let s = ShareSays.over(why, who.host, lost: v.lost), draft = Visits.shared.draft
    Middle(close: nil) {
      BothFaces(who: who, size: 64, isGone: true)
      Says(s.title, more: s.more)
      Button(why == .used ? ShareSays.close : ShareSays.done) { Visits.shared.closes() }.buttonStyle(Broad()).keyboardShortcut(.defaultAction).padding(.top, 24)
      // (words that somebody was writing when it ended are theirs)
      if !draft.allSatisfy(\.isWhitespace) { Button { Clip.copy(draft); hasCopied = true } label: { Quiet(hasCopied ? ShareSays.copied : ShareSays.copyDraft) }.buttonStyle(.plain).hand() }
      else if why != .used, !hasOwn { Link(destination: ShareSays.home) { Quiet(ShareSays.ownAI) }.buttonStyle(.plain).hand() }
    }.background { Button("") { Visits.shared.closes() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
  }
}

// ── in the chat ──

private struct TalkPage: View {
  let v: ShareVisit, who: Who, hasOwn: Bool
  @State private var scroller = ChatScroller()
  @State private var focus = ComposerFocus()
  /// so many of the last rows are laid out; and how much of the long ones, by their number
  @State private var shown = Self.some
  @State private var parts: [Int: Int] = [:]
  /// older ones were asked for before this row. Once: a host who only says that there are more is not asked for ever
  @State private var asked: Int?
  @State private var note: String?
  @State private var asksLeave = false
  /// the line has been gone for longer than a moment
  @State private var isGone = false
  private static let some = 40
  private var f: ShareFriend { v.friend }
  var body: some View {
    let all = seen, hasMore = all.count < f.rows.count || f.hasOlder && asked != f.rows.first?.n
    VStack(spacing: 0) {
      head
      Rectangle().fill(T.line).frame(height: 1)
      ChatScroll(scroller, hasOlder: hasMore, short: .top, fills: true, loadOlder: older) {
        VStack(alignment: .leading, spacing: 14) {
          if hasMore { Txt(ShareSays.older, .small, T.text2).frame(maxWidth: .infinity, minHeight: 30) } else { from }
          ForEach(lines(all)) { l in
            // (the last words of one's own, until they are answered: they got there)
            LineOf(l: l, who: who, parts: parts[l.id] ?? 1, isSent: l.row.by == .guest && l.id == f.rows.last?.n, isFree: f.isFree) { parts[l.id, default: 1] += 1; scroller.stay() }.equatable().message("r\(l.id)")
          }
          ForEach(f.mine) { m in Own(m: m, who: who, isAway: f.isAway, isFree: f.isFree) { back(m) } away: { f.forgets(m.id) }.message(m.id) }
          mood
        }.scrollTargetLayout().padding(.horizontal, 18).padding(.vertical, 14).frame(maxWidth: 676, alignment: .leading).frame(maxWidth: .infinity)
      }.frame(maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
          if !scroller.atBottom, scroller.below > 300 {
            Button { scroller.jump() } label: { Image(systemName: "arrow.down").font(.system(size: 15, weight: .semibold)).foregroundStyle(T.text).frame(width: 40, height: 40).background(T.bar, in: .circle).overlay(Circle().strokeBorder(T.ink(0.12), lineWidth: 0.5)).frame(width: 48, height: 48).contentShape(Circle()) }
              .buttonStyle(.plain).hand().help(ShareSays.newest).accessibilityLabel(ShareSays.newest).padding(.trailing, 12).padding(.bottom, 4).transition(.opacity)
          }
        }.moves(.easeOut(duration: 0.15), scroller.below > 300)
      foot
    }
    .task(id: f.isAway) { if f.isAway { try? await Task.sleep(for: .seconds(1.5)); if !Task.isCancelled { isGone = true } } else { isGone = false; asked = nil } }
    .task { ShareSteps.field = focus; focus.take() }
    .alert(ShareSays.leaves(who.h), isPresented: $asksLeave) { Button(ShareSays.stayHere, role: .cancel) {}; Button(ShareSays.leave, role: .destructive) { Visits.shared.leaves() } } message: { Text(ShareSays.leavesMore) }
  }

  // ── its head ──
  private var head: some View {
    let isBack = !isGone, works = f.mood == .works && isBack && !f.rests
    return HStack(spacing: 11) {
      if hasOwn {
        Button { Visits.shared.isAside = true } label: { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)).foregroundStyle(T.text).frame(width: 30, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(ShareSays.own).accessibilityLabel(ShareSays.own).padding(.leading, -6)
      }
      FaceView(who.oracle, size: 38).padding(4).overlay { if works { SpinArc(T.works, width: 2.5, part: 0.7, seconds: 1.6) } }.accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) {
        Txt(who.c, .crew, T.text).lineLimit(1)
        Txt(ShareSays.whose(who.h) + " · " + (isBack ? ShareSays.way(f.isDirect) : ShareSays.comesBack), .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      Spacer(minLength: 8)
      Button(ShareSays.leave) { asksLeave = true }.buttonStyle(Pill(height: 34))
    }.headText().padding(.horizontal, 16).padding(.top, Self.top).padding(.bottom, 9)
      #if os(macOS)
      .background { Color.clear.dragsWindow() }
      #endif
  }
  #if os(macOS)
  /// under the window's own buttons
  private static let top: CGFloat = 42
  #else
  private static let top: CGFloat = 8
  #endif

  // ── the words ──
  /// The last ones, as many as are wanted, and no more text than a page bears: a host may have sent any number of any length
  private var seen: ArraySlice<ShareRow> {
    var left = shown * 3000, n = 0
    for r in f.rows.reversed() { n += 1; left -= Cut.weight(r.text) + 100; if n >= shown || left < 0 { break } }
    return f.rows.suffix(n)
  }
  private func lines(_ all: ArraySlice<ShareRow>) -> [LineOf.One] {
    var before: ShareRow?
    return all.map { r in
      let at = Cut.time(r.at), was = before.flatMap { Cut.time($0.at) }, isLater = if let at, let was { at.timeIntervalSince(was) > 900 } else { false }
      defer { before = r }
      return LineOf.One(row: r, at: at, isFirst: before?.by != r.by || isLater, isNewDay: at.map { a in was.map { !Calendar.current.isDate(a, inSameDayAs: $0) } ?? !Calendar.current.isDateInToday(a) } ?? false)
    }
  }
  /// what is here already comes at once; what the other side has is asked for
  private func older() { if seen.count < f.rows.count { shown += Self.some } else if f.hasOlder, asked != f.rows.first?.n { asked = f.rows.first?.n; shown += Self.some; f.older() } }
  /// a stranger to all this reads here what it is
  private var from: some View {
    VStack(alignment: .leading, spacing: 3) {
      Txt(ShareSays.from, .small.weight(.semibold), T.text)
      Txt(ShareSays.isAI(who.h, who.c), .small, T.text2); Txt(ShareSays.goes(who.h, who.c, writes: f.suggests, free: f.isFree), .small, T.text2)
      if f.rows.isEmpty, !f.isAway { Txt(ShareSays.nothingYet, .small, T.text2) }
    }.fixedSize(horizontal: false, vertical: true).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 16, style: .continuous)).accessibilityElement(children: .combine)
  }
  @ViewBuilder private var mood: some View {
    if !isGone, !f.rests {
      switch f.mood {
      case .works: HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14).accessibilityHidden(true); Txt(ShareSays.works(who.c), .body, T.worksText) }
      // (not in orange: it does not wait for whoever reads this)
      case .asks: still("questionmark.circle", ShareSays.asking(who.h, who.c) + (f.mine.contains { $0.fate == "waits" } ? "\n" + ShareSays.waitsToo : ""))
      case .asleep: still("moon.zzz", ShareSays.sleeps(who.c))
      case .done, .free: EmptyView()
      }
    }
  }
  private func still(_ symbol: String, _ words: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true); Txt(words, .body, T.text2).fixedSize(horizontal: false, vertical: true) } }

  // ── its foot ──
  private var draft: String { Visits.shared.draft }
  private var tooMany: Int { max(0, draft.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.count - ShareWords.most) }
  private var isFull: Bool { f.mine.count { $0.fate == "waits" || $0.fate == "going" } >= 5 }
  private var foot: some View {
    VStack(alignment: .leading, spacing: 8) {
      if isGone { bar("wifi.slash", { if case .away(let d) = v.quiet { ShareSays.macGone(who.h, d) } else { ShareSays.lineGone } }()) } else if f.rests { bar("pause.circle", ShareSays.rests(who.h)) } else if !f.suggests, !f.host.isEmpty { bar("eye", ShareSays.watches(who.h)) }
      if f.suggests {
        if tooMany > 0 { small(ShareSays.tooLong(tooMany), T.danger) } else if let note { small(note, T.text2) } else if isFull, !draft.isEmpty { small(ShareSays.enough(who.h), T.text2) } else if f.isFree { small(ShareSays.freeNow(who.h, who.c), T.text2) }
        field
      }
    }.padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 12).frame(maxWidth: 688).frame(maxWidth: .infinity)
  }
  private func bar(_ symbol: String, _ words: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text2).accessibilityHidden(true); Txt(words, .small, T.text).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }
      .padding(.horizontal, 14).padding(.vertical, 9).background(T.ink(0.07), in: .rect(cornerRadius: 14, style: .continuous)).accessibilityElement(children: .combine)
  }
  private func small(_ words: String, _ ink: Color) -> some View { Txt(words, .small, ink).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8) }
  private var field: some View {
    let size = Role.chat.size, line = ComposerField.line(size), tall: CGFloat = 46, hit: CGFloat = Hand.hasTouch ? 44 : 36, isEmpty = draft.allSatisfy(\.isWhitespace), isOff = isEmpty || tooMany > 0 || isFull || f.rests
    let words = ShareSays.field(who.h, who.c, free: f.isFree)
    return HStack(alignment: .bottom, spacing: 6) {
      ComposerField(text: Binding(get: { draft }, set: { Visits.shared.draft = $0; if !$0.isEmpty { v.types() } }), focus: focus, placeholder: words, size: size, color: T.text, hint: T.text3, maxHeight: line * 5, keys: ComposerKeys { sends() }, onFiles: { _ in tells(ShareSays.wordsOnly) }).padding(.vertical, (tall - line) / 2)
      Button { sends() } label: { Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(isOff ? T.text3 : T.onText).frame(width: 34, height: 34).background(isOff ? T.ink(0.1) : T.text, in: .circle).frame(width: hit, height: hit).contentShape(Circle()) }
        .buttonStyle(.plain).hand(!isOff).disabled(isOff).accessibilityLabel(ShareSays.send).padding(.bottom, (tall - hit) / 2)
    }.padding(.leading, 18).padding(.trailing, (tall - hit) / 2).frame(minHeight: tall).fixedSize(horizontal: false, vertical: true).background(T.ink(0.06), in: .rect(cornerRadius: tall / 2, style: .continuous)).overlay(PillRim(T.ink(0.14), lineWidth: 1, corner: tall / 2))
  }
  private func sends() {
    #if os(iOS)
    // (what a keyboard or a dictation still holds counts, too)
    if let now = focus.commits(), now != draft { Visits.shared.draft = now }
    #endif
    guard tooMany == 0, !isFull, !f.rests, v.suggests(draft) else { return }
    Visits.shared.draft = ""; scroller.jump()
  }
  /// one that was not sent: its words stand in the field again, before whatever is written there by now
  private func back(_ m: ShareFriend.Mine) { let d = Visits.shared.draft; Visits.shared.draft = d.allSatisfy(\.isWhitespace) ? m.text : m.text + "\n\n" + d; f.forgets(m.id); focus.call() }
  private func tells(_ s: String) { note = s; Task { try? await Task.sleep(for: .seconds(4)); if note == s { note = nil } } }
}

/// words out of a stranger's hand: as much of them as somebody looks at, and nothing that turns a line round
enum Cut {
  /// so many bytes, and so many lines: each line is a piece to lay out, and three thousand of them held everything up for two seconds
  static let most = 12_000, lines = 300
  /// what a message costs on the page, as if it were bytes
  static func weight(_ t: String) -> Int { let p = t.utf8.prefix(most); return p.count + 120 * min(lines, p.lazy.count { $0 == 0x0A }) }
  static func words(_ t: String, parts: Int) -> (words: String, isCut: Bool) {
    let all = t.utf8, parts = max(1, parts), room = all.index(all.startIndex, offsetBy: most * parts, limitedBy: all.endIndex) ?? all.endIndex
    var end = room, near: String.Index?, n = 0
    for i in all[..<room].indices where all[i] == 0x0A { n += 1; near = i; if n >= lines * parts { end = i; break } }
    guard end < all.endIndex else { return (plain(t), false) }
    // (at the end of a line, where there is one not too far up; else at the end of a letter)
    if n < lines * parts { if let near, all.distance(from: near, to: end) < most / 3 { end = near } else { while end > all.startIndex, all[end] & 0xC0 == 0x80 { end = all.index(before: end) } } }
    return (plain(String(t[..<end])), true)
  }
  /// A table that nobody could read: as many places as its widest line has, in each of its lines. It is shown as it was written
  static func isTooWide(_ t: String) -> Bool {
    var widest = 0, rows = 0, here = 0
    for b in t.utf8 { if b == 0x7C { here += 1 } else if b == 0x0A { widest = max(widest, here); rows += here > 0 ? 1 : 0; here = 0 } }
    return max(widest, here) * (rows + 1) > 1200
  }
  private static func isOdd(_ u: Unicode.Scalar) -> Bool { switch u.value { case 0x09, 0x0A: false; case 0..<0x20, 0x7F..<0xA0, 0x061C, 0x200E, 0x200F, 0x2028...0x202E, 0x2066...0x2069, 0xFEFF, 0xFFF9...0xFFFB: true; default: false } }
  static func plain(_ t: String) -> String { t.unicodeScalars.contains(where: isOdd) ? String(String.UnicodeScalarView(t.unicodeScalars.filter { !isOdd($0) })) : t }
  /// in milliseconds. One that cannot be is none: a calendar would count its way to the year three hundred million
  static func time(_ at: Double?) -> Date? { at.flatMap { abs($0 / 1000 - Date.now.timeIntervalSince1970) < 366 * 86400 ? Date(timeIntervalSince1970: $0 / 1000) : nil } }
}

/// one thing that was said, as the other side shows it
private struct LineOf: View, @MainActor Equatable {
  struct One: Identifiable, Equatable { let row: ShareRow, at: Date?, isFirst: Bool, isNewDay: Bool; var id: Int { row.n } }
  let l: One, who: Who, parts: Int, isSent: Bool, isFree: Bool, more: () -> Void
  static func == (a: Self, b: Self) -> Bool { a.l == b.l && a.who == b.who && a.parts == b.parts && a.isSent == b.isSent && a.isFree == b.isFree }
  var body: some View {
    let r = l.row
    switch r.by {
    case .host:
      VStack(alignment: .leading, spacing: 5) {
        by(who.person, who.h, files: r.pics)
        words { bubble($0, who.person.color) }
      }.padding(.trailing, 40)
    case .oracle:
      VStack(alignment: .leading, spacing: 8) {
        by(who.oracle, who.c, steps: r.did)
        words { w in if Cut.isTooWide(w) { Txt(w, .chat, T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } else { MarkdownView(w, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) } }
      }
    case .guest:
      VStack(alignment: .trailing, spacing: 5) {
        words { bubble($0, Own.colour) }
        if isSent { Fate(symbol: "checkmark", words: isFree ? L("ส่งให้ \(who.c) แล้ว", "Sent to \(who.c)") : ShareSays.sent(who.h, who.c)) }
      }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
    case .gap:
      HStack(spacing: 12) { Rectangle().fill(T.line).frame(height: 1); Txt(ShareSays.gap(who.h, r.did), .small, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).layoutPriority(1); Rectangle().fill(T.line).frame(height: 1) }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    case .other: Txt(ShareSays.other(who.c), .small, T.text2).fixedSize(horizontal: false, vertical: true)
    }
  }
  /// who, when, and in small letters what is left out here
  @ViewBuilder private func by(_ f: Face, _ name: String, files: Int? = nil, steps: Int? = nil) -> some View {
    let left = files.map(ShareSays.files) ?? steps.map(ShareSays.steps)
    if l.isFirst || left != nil {
      HStack(spacing: 7) {
        if l.isFirst {
          FaceView(f, size: 22)
          Txt(name, .small.weight(.semibold), T.text).lineLimit(1)
          if let at = l.at { Txt(l.isNewDay ? Say.day(at) : Say.hour(at), .small, T.text2).monospacedDigit().lineLimit(1).fixedSize() }
        }
        if let left { HStack(spacing: 4) { Image(systemName: files != nil ? "paperclip" : "checkmark").font(.system(size: 9.5, weight: .bold)).foregroundStyle(T.text2); Txt(left, .small, T.text2).lineLimit(1) }.padding(.horizontal, 8).padding(.vertical, 2).background(T.ink(0.06), in: .capsule) }
      }.accessibilityElement(children: .combine)
    }
  }
  @ViewBuilder private func words(@ViewBuilder _ draw: (String) -> some View) -> some View {
    if !l.row.text.isEmpty {
      let c = Cut.words(l.row.text, parts: parts)
      draw(c.words)
      if c.isCut { Button(ShareSays.readOn, action: more).buttonStyle(Pill(height: 32)) }
    }
  }
}
@MainActor private func bubble(_ words: String, _ colour: String) -> some View {
  let c = RGB(colour)
  return Txt(words, .chat, T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 15).padding(.vertical, 9).background(Color(light: RGB.white.mixed(c, 0.20), dark: RGB("#1B1B1D").mixed(c, 0.34)), in: .rect(cornerRadius: 20, style: .continuous))
}

/// words of one's own that are not in the chat yet, and what became of them
private struct Own: View {
  static let colour = "#2F7F8E"
  let m: ShareFriend.Mine, who: Who, isAway: Bool, isFree: Bool, again: () -> Void, away: () -> Void
  init(m: ShareFriend.Mine, who: Who, isAway: Bool, isFree: Bool, again: @escaping () -> Void, away: @escaping () -> Void) { (self.m, self.who, self.isAway, self.isFree, self.again, self.away) = (m, who, isAway, isFree, again, away) }
  var body: some View {
    let isNo = m.fate == "no"
    VStack(alignment: .trailing, spacing: 6) {
      bubble(m.text, Self.colour).opacity(isNo ? 0.55 : 1)
      switch m.fate {
      case "no":
        Fate(symbol: "xmark", words: ShareSays.not(who.h))
        HStack(spacing: 8) { Button(ShareSays.away, action: away).buttonStyle(Pill(kind: .plain, height: 32)); Button(ShareSays.again, action: again).buttonStyle(Pill(height: 32)) }
      case "sent": Fate(symbol: "checkmark", words: ShareSays.sent(who.h, who.c))
      case "waits": Fate(symbol: "clock", words: isFree ? ShareSays.going : ShareSays.waits(who.h))
      default: Fate(symbol: "clock", words: isAway ? ShareSays.goesLater : ShareSays.going)
      }
    }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
  }
}
private struct Fate: View {
  let symbol: String, words: String
  var body: some View { HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2).accessibilityHidden(true); Txt(words, .small, T.text2).fixedSize(horizontal: false, vertical: true) } }
}

// ── the parts ──

/// one thing in the middle of the page and nothing beside it. Where it does not fit (large letters, a small window) it scrolls
private struct Middle<C: View>: View {
  let close: (() -> Void)?, content: C
  init(close: (() -> Void)?, @ViewBuilder content: () -> C) { (self.close, self.content) = (close, content()) }
  var body: some View {
    ScrollView { VStack(spacing: 0) { content }.multilineTextAlignment(.center).frame(maxWidth: 400).padding(.horizontal, 24).padding(.vertical, 24).frame(maxWidth: .infinity).thinScrollers() }
      .scrollBounceBehavior(.basedOnSize).defaultScrollAnchor(.center, for: .alignment)
      #if os(macOS)
      .overlay(alignment: .top) { Color.clear.frame(height: 40).dragsWindow() }
      #endif
      .overlay(alignment: .topTrailing) {
        if let close {
          Button(action: close) { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(T.text2).frame(width: 40, height: 40).background(T.ink(0.08), in: .circle).frame(width: 44, height: 44).contentShape(Circle()) }
            .buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).help(ShareSays.close).accessibilityLabel(ShareSays.close).padding(.top, 10).padding(.trailing, 12)
        }
      }
  }
}
/// what it is, and what one can do about it
private struct Says: View {
  let title: String, more: String
  init(_ t: String, more: String) { (title, self.more) = (t, more) }
  var body: some View {
    Txt(title, .beside, T.text).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader).padding(.top, 20)
    Txt(more, .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
  }
}
private struct Quiet: View {
  let words: String
  init(_ w: String) { words = w }
  var body: some View { Txt(words, .small, T.accentText).fixedSize(horizontal: false, vertical: true).frame(minHeight: 44).contentShape(Rectangle()).padding(.top, 6) }
}
/// the oracle, and at its shoulder whoever shares it
private struct BothFaces: View {
  let who: Who, size: CGFloat
  var isGone = false
  var body: some View {
    let small = size * 0.42
    FaceView(who.oracle, size: size).overlay(alignment: .bottomTrailing) { if who.host != nil { FaceView(who.person, size: small).background { Circle().fill(T.page).padding(-3) }.offset(x: 8, y: 4) } }.saturation(isGone ? 0.4 : 1).opacity(isGone ? 0.6 : 1).accessibilityHidden(true)
  }
}
/// the one button of a page, as wide as its words; and one beside it that is quieter
private struct Broad: ButtonStyle {
  var isMain = true
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, isDown: c.isPressed, isMain: isMain) }
  private struct Drawn<B: View>: View {
    let label: B, isDown: Bool, isMain: Bool
    @State private var over = false
    @Environment(\.dynamicTypeSize) private var reader
    var body: some View {
      let r = Role.row.scaled(reader), tall: CGFloat = Hand.hasTouch ? 50 : 44, shape = RoundedRectangle(cornerRadius: tall / 2, style: .circular)
      label.font(.system(size: r.size, weight: .semibold)).multilineTextAlignment(.center).foregroundStyle(isMain ? T.onText : T.text).padding(.horizontal, 18).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: tall)
        .background(isMain ? T.text : T.ink(0.1), in: shape).overlay(shape.fill(isMain ? T.onText.opacity(over ? 0.12 : 0) : T.ink(over ? 0.06 : 0)))
        .scaleEffect(isDown ? 0.98 : 1).contentShape(shape).hand().onHover { over = $0 }
    }
  }
}
/// over the person's own page: the way back into the chat
private struct BackToVisit: View {
  let who: Who, go: () -> Void
  var body: some View {
    Button(action: go) {
      HStack(spacing: 8) { FaceView(who.oracle, size: 22); Txt(ShareSays.back(who.host, who.chat), .small.weight(.semibold), T.text).lineLimit(1); Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(T.text2) }
        .padding(.leading, 6).padding(.trailing, 12).frame(height: Hand.hasTouch ? 40 : 32).background(T.bar, in: .capsule).overlay(PillRim(T.ink(0.12), lineWidth: 0.5)).contentShape(Capsule())
    }.buttonStyle(.plain).hand().frame(maxWidth: 300, alignment: .leading).headText()
      #if os(macOS)
      .padding(.leading, 96).padding(.top, 10).ignoresSafeArea()
      #else
      .padding(.leading, 14).padding(.top, 6)
      #endif
  }
}

// ── for a check ──

/// what a script does with it, on a Mac and in a simulator, where nobody presses anything: visit (what there is), visit=ask, visit=say WORDS, visit=older, visit=aside, visit=leave, visit=close, visit=turn, visit=keys (the cursor into the field, with the keyboard); copied=WORDS (as if they had been copied, a Mac); patience=SECONDS;
/// beat=SECONDS (the longest moment in which the app did nothing else); holds=WORDS TURNED ROUND (does the memory of this app hold them anywhere? A Mac)
@MainActor enum ShareSteps {
  static weak var field: ComposerFocus?
  static func step(_ n: String, _ v: String) async -> Bool {
    let all = Visits.shared, p = v.split(separator: " ", maxSplits: 1).map(String.init)
    switch n {
    case "patience": ShareRoom.patience = Double(v) ?? 120
    // (so long is a second of waiting: in a check two hours without the other Mac are some seconds)
    case "pace": ShareLines.pace = Double(v) ?? 1
    case "beat": await beat(Double(v) ?? 1)
    #if os(macOS)
    case "copied": all.pretends = v; all.opensCopied()
    case "holds": print("HOLDS \(Memory.count(v))")
    #endif
    case "visit":
      switch p.first {
      case "ask": all.now?.asks()
      case "say": print("SAID \(all.now?.suggests(p.last ?? "") == true)")
      case "older": all.now?.friend.older()
      case "aside": all.isAside = true
      case "leave": all.leaves()
      case "close": all.closes()
      case "turn": all.turns()
      case "keys": field?.call()
      default:
        // (visit=WORDS of a task is another one: Steps.swift)
        if !v.isEmpty { return false }
        guard let f = all.now?.friend, let s = all.now?.stand else { print("VISIT none odd=\(all.odd.map { "\($0)" } ?? "-")"); break }
        print("VISIT \(s) quiet=\(all.now?.quiet.map { "\($0)" } ?? "-") away=\(f.isAway) direct=\(f.isDirect) rows=\(f.rows.count) mine=\(f.mine.map(\.fate)) mood=\(f.mood) rests=\(f.rests) free=\(f.isFree) older=\(f.hasOlder) next=\(all.next != nil) odd=\(all.odd.map { "\($0)" } ?? "-") shown=\(all.isShown)")
      }
    default: return false
    }
    return true
  }
  /// a clock on the main thread: when it comes late, something held it up
  private static func beat(_ seconds: Double) async {
    let c = ContinuousClock(), end = c.now + .seconds(seconds); var last = c.now, most = Duration.zero, n = 0
    while c.now < end { try? await Task.sleep(for: .milliseconds(5)); let now = c.now; most = max(most, now - last); last = now; n += 1 }
    print("BEAT longest \(Int(most / .milliseconds(1))) ms, \(n) beats")
  }
}
#if os(macOS)
/// this app's own memory, looked through for some words, as one letter a byte and as two. They come turned round and are compared so: else the search would find itself
private enum Memory {
  static func count(_ turned: String) -> Int {
    let forms = [Array(turned.utf8), Array(turned.data(using: .utf16BigEndian) ?? Data())]
    var at: mach_vm_address_t = 0, hits = 0
    while true {
      var size: mach_vm_size_t = 0, info = vm_region_basic_info_data_64_t(), n = mach_msg_type_number_t(MemoryLayout<vm_region_basic_info_data_64_t>.size / 4), o: mach_port_t = 0
      let r = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { mach_vm_region(mach_task_self_, &at, &size, VM_REGION_BASIC_INFO_64, $0, &n, &o) } }
      guard r == KERN_SUCCESS else { return hits }
      // (what can be written: words of others are nowhere else)
      if info.protection & VM_PROT_READ != 0, info.protection & VM_PROT_WRITE != 0, size < 1 << 31 {
        var copy: vm_offset_t = 0, got: mach_msg_type_number_t = 0
        if mach_vm_read(mach_task_self_, at, size, &copy, &got) == KERN_SUCCESS {
          let from = UnsafePointer<UInt8>(bitPattern: UInt(copy))!, all = Int(got)
          for f in forms where !f.isEmpty && f.count <= all {
            let last = f.count - 1, end = all - f.count; var i = 0
            while i <= end, let h = memchr(from + i, Int32(f[last]), end - i + 1) {
              i = UnsafeRawPointer(h) - UnsafeRawPointer(from)
              var k = 1; while k <= last, from[i + k] == f[last - k] { k += 1 }
              if k > last { hits += 1 }
              i += 1
            }
          }
          vm_deallocate(mach_task_self_, copy, vm_size_t(got))
        }
      }
      at += size
    }
  }
}
#endif
