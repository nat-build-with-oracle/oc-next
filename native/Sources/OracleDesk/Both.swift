import OracleCore
import OracleKit
import SwiftUI

// Two who stand side by side have one field more, under both: what is written there goes to each of them, as ⌘J of herdr does it. Their own fields stay as they are.

/// what is being written to both
@MainActor @Observable final class Both {
  var draft = "" { didSet { if draft != oldValue { isAsked = false; slash.index = 0 } } }
  /// a command does something at once, and in two terminals: it goes out with the second press only
  var isAsked = false
  let focus = ComposerFocus(), slash = Slash(), voice = Voice()
  /// pictures and files that go to all of them. Each is brought to the Mac once, whoever hears it
  private(set) var bags: [Watch.Bag] = [] { didSet { isAsked = false } }
  /// it was sent, and waits until all of them are there
  fileprivate(set) var isGoing = false
  var problem: String?
  var showsSent = false
  var isEmpty: Bool { draft.allSatisfy(\.isWhitespace) && bags.isEmpty }
  private var hasRoom: Bool { problem = bags.count < 10 ? nil : Say.problem(PurrError.tooMany.message); return problem == nil && !isGoing }
  func attach(_ urls: [URL], _ reach: any Reaching) { for u in urls { attach(u.lastPathComponent, u, reach) { u } } }
  func attach(_ name: String, _ local: URL?, _ reach: any Reaching, _ fetch: @escaping @Sendable () async -> URL?) { if hasRoom { bags.append(Watch.Bag(name, local, reach, fetch)) } }
  func drop(_ b: Watch.Bag) { guard !isGoing else { return }; b.stops(); bags.removeAll { $0.id == b.id } }
  fileprivate func takes() -> [Watch.Bag] { defer { (draft, problem, bags) = ("", nil, []) }; return bags }
}
extension Both: TakesSent {
  var sentAgain: Set<String> { Watch.sentAgain(bags) }
  func attach(_ p: SentPicture, _ reach: any Reaching) { if hasRoom { bags.append(Watch.Bag(p.title, nil, reach, sent: p.name, size: p.bytes) { await Boot.shared.store.shown(p.file(small: false)) }) } }
}

extension Desk {
  /// Side by side, with nothing between them
  var hasBoth: Bool { horn == nil && filled == nil && tear == nil && opened.count == 2 && (joined != nil || !hasPage(width)) }
  /// from left to right. Whoever asks something takes no words now
  var bothHear: [Watch] { opened.filter { $0.asks == nil && $0.session.map { Mood($0) != .needs } == true }.sorted { $0.edge == .left && $1.edge == .right } }
  func called(_ w: Watch) -> String { w.session.map { names[$0.id] ?? $0.soul } ?? "" }
  func tellBoth() {
    guard hasBoth else { return }
    tells(both, bothHear) { $0.map(self.called).joined(separator: " + ") }
  }
  /// What stands in one field goes to several, with its pictures. whom: the words in front of it say who else hears them, so nobody answers as if it were the only one
  func tells(_ b: Both, _ to: [Watch], whom: @escaping ([Watch]) -> String) {
    let text = b.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !b.isGoing, !b.isEmpty, !to.isEmpty else { return }
    if Horn.isCommand(text), to.count > 1, !b.isAsked { b.isAsked = true; return }
    func go(_ to: [Watch]) {
      let words = Horn.isCommand(text) || to.count == 1 ? text : "[⌘J from Oracle Desk → \(whom(to))] \(text)".trimmingCharacters(in: .whitespaces), with = b.takes()
      for w in to { w.says(words, with: with, reach) }
    }
    guard !b.bags.isEmpty else { return go(to) }
    // (all of them have to be there first: one that does not get there is seen in this field, and nobody has heard half of it)
    let who = to.map { ($0, $0.session?.session) }
    (b.isGoing, b.problem) = (true, nil)
    Task {
      var isThere = true
      for bag in b.bags { do { _ = try await bag.arrives() } catch { isThere = false } }
      b.isGoing = false
      guard isThere else { return b.problem = L("บางไฟล์ยังไปไม่ถึง แตะที่ไฟล์เพื่อลองอีกครั้ง หรือเอาออกแล้วส่ง ยังไม่ได้ส่งให้ใคร", "Not every file got there. Press it to try again, or take it out. Nothing was sent yet") }
      // (meanwhile somebody may have begun to ask something, or another chat stands there)
      let now = who.filter { w, s in w.session?.session == s && w.asks == nil }.map(\.0), lost = who.count - now.count
      guard !now.isEmpty else { return b.problem = L("ตอนนี้ทุกตัวรอคำตอบของคุณอยู่ ยังไม่ได้ส่ง", "All of them wait for an answer now. Nothing was sent") }
      go(now)
      if lost > 0 { b.problem = L("อีก \(lost) ตัวไม่ได้ยิน เพราะเพิ่งมีคำถามถึงคุณ", "\(lost) of them did not hear it: they have just asked you something") }
    }
  }
}

struct BothBox: View {
  let desk: Desk
  static let tall: CGFloat = OneField.tall
  var body: some View {
    let to = desk.bothHear
    let hint = switch to.count { case 2: L("ถึงทั้งคู่: \(desk.called(to[0])) กับ \(desk.called(to[1]))", "To both: \(desk.called(to[0])) and \(desk.called(to[1]))"); case 1: L("ถึง \(desk.called(to[0])) อีกตัวรอคำตอบอยู่", "To \(desk.called(to[0])). The other one waits for an answer"); default: L("ทั้งคู่รอคำตอบของคุณอยู่", "Both wait for your answer") }
    OneField(desk: desk, b: desk.both, to: to, hint: hint, ask: L("คำสั่งนี้จะทำทันทีทั้งสองที่ กดส่งอีกครั้งเพื่อยืนยัน", "This runs at once in both. Send it once more to be sure"), label: L("ส่งให้ทั้งคู่", "Send to both")) { desk.tellBoth() }
      .accessibilityElement(children: .contain).accessibilityLabel(L("ส่งให้ทั้งคู่", "Say it to both"))
  }
}

/// One field whose words go to several: to both who stand side by side, or to a room (Room.swift). It does what the field of a chat does: pictures and files, by hand, pasted or dropped,
/// the voice, and on an iPad what comes up when the empty field is held
struct OneField: View {
  let desk: Desk, b: Both, to: [Watch], hint: String, ask: String, label: String, send: () -> Void
  static let tall: CGFloat = 48
  @State private var dropping = false
  private var v: Voice { b.voice }
  private func says(_ t: String) { b.draft = Voice.behind(b.draft, t) }
  var body: some View {
    @Bindable var b = b
    let size = Role.chat.size, line = ComposerField.line(size), nobody = to.isEmpty, off = b.isEmpty || nobody || b.isGoing, accounts = to.compactMap { $0.session?.account }, speaks = v.step != .rests
    let hit: CGFloat = desk.isPhone ? 44 : 36, low = (Self.tall - hit) / 2
    var keys: ComposerKeys { var k = ComposerKeys { send() }; k.escape = { b.focus.drop(); return true }; Slash.into(&k, desk, accounts, b.slash, $b.draft); return k }
    VStack(alignment: .leading, spacing: 8) {
      if b.isAsked { Txt(ask, .small.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.top, 10) }
      if let p = b.problem { Txt(p, .small, T.danger).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.top, 10) }
      if let t = v.trouble { Txt(t, .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.top, 10).task(id: t) { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { v.trouble = nil } } }
      SlashList(desk: desk, accounts: accounts, slash: b.slash, focus: b.focus, words: $b.draft)
      if !b.bags.isEmpty { ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(b.bags) { bag in BagView(b: bag) { b.drop(bag) } } }.padding(.horizontal, 12).thinScrollers() }.scrollIndicators(.hidden).fixedSize(horizontal: false, vertical: true).padding(.top, 12) }
      HStack(alignment: .bottom, spacing: desk.isPhone ? 0 : 6) {
        if speaks {
          Button { v.drops() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text2).frame(width: hit, height: hit).contentShape(Circle()) }.buttonStyle(.plain).hand().padding(.bottom, low).help(L("ทิ้งที่พูด", "Throw it away")).accessibilityLabel(L("ทิ้งที่พูด", "Throw it away"))
          Listening(v: v).frame(height: Self.tall)
        } else {
          FieldPlus(desk: desk, attach: { b.attach($0, desk.reach) }, fetch: { b.attach($0, nil, desk.reach, $1) }, done: { b.focus.take() }, sent: { b.showsSent = true }).frame(width: hit, height: hit).padding(.bottom, low).disabled(nobody || b.isGoing).opacity(nobody || b.isGoing ? 0.35 : 1)
          ComposerField(text: $b.draft, focus: b.focus, placeholder: hint, size: size, color: T.text, hint: T.text3, maxHeight: line * 6, keys: keys, onFiles: { b.attach($0, desk.reach) }).padding(.vertical, (Self.tall - line) / 2).disabled(nobody || b.isGoing)
        }
        if !speaks, !b.isEmpty, v.hasSpoken { FieldEar(desk: desk, v: v, hit: hit, isMore: true, says: says).padding(.bottom, low) }
        if speaks || b.isEmpty && desk.hasEar && !nobody { FieldEar(desk: desk, v: v, hit: hit, says: says).padding(.bottom, low) } else {
          Button { send() } label: {
            HStack(spacing: 5) { if b.isGoing { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 14, height: 14) } else { Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)) }; Text("\(to.count)").font(.system(size: 14, weight: .bold)).monospacedDigit() }.foregroundStyle(off ? T.text3 : b.isAsked ? .white : T.onText).padding(.horizontal, 13).frame(height: 36).background(off ? T.ink(0.1) : b.isAsked ? T.needs : T.text, in: .capsule).contentShape(Capsule())
          }.buttonStyle(.plain).hand(!off).disabled(off).padding(.bottom, (Self.tall - 36) / 2).help(label).accessibilityLabel(label)
        }
      }.padding(.horizontal, 6)
    }
    .background(T.float, in: .rect(cornerRadius: Self.tall / 2, style: .continuous)).overlay(PillRim(speaks ? T.danger : T.ink(b.focus.hasCursor || dropping ? 0.55 : 0.16), lineWidth: speaks || b.focus.hasCursor || dropping ? 1.5 : 1, corner: Self.tall / 2).allowsHitTesting(false))
    .takesFiles(over: $dropping) { if !to.isEmpty { b.attach($0, desk.reach); b.focus.take() } }
    .onChange(of: b.draft.isEmpty) { if b.draft.isEmpty { v.hasSpoken = false } }.onDisappear { v.drops() }.sensoryFeedback(.impact(weight: .medium), trigger: speaks)
    .sheet(isPresented: $b.showsSent) { SentPage(w: b, reach: desk.reach) }
    #if os(iOS)
    .modifier(FieldMoons(desk: desk, b: b, isOpen: !to.isEmpty && !b.isGoing))
    #endif
  }
}
