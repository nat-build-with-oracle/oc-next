import OracleCore
import OracleKit
import SwiftUI

// A chat that is open to a friend, at the person's side. A strip under its head, the same in every tab, says who is there, by which way, and the one thing to do now; while the card is not open it stands on
// the page, so that nobody forgets it. What the friend would like to say waits over the field, and goes in by the person's own press alone

extension Desk {
  /// Whose chat it is. After a /clear another session goes on at that place, and there the person reads that it is over
  func session(of sh: ShareNow) -> Session? {
    let all = machines.flatMap { $0.sessions + $0.asleep }
    if let s = all.first(where: { $0.id == sh.chat }) { sharedAt[sh.id] = s; return s }
    return sharedAt[sh.id].map { was in all.first { Watch.seatName($0) == Watch.seatName(was) } ?? was }
  }
  /// those that belong under the head of this card: of its place, or of all its places while they are read together
  func shares(on w: Watch) -> [ShareNow] {
    guard !shares.isEmpty, let s = w.session else { return [] }
    let ids = w.isAll ? Set(spots(of: s).map(\.id)).union([s.id]) : [s.id]
    return shares.filter { sh in session(of: sh).map { ids.contains($0.id) } ?? false }
  }
  /// and those whose chat is not open
  var sharesApart: [ShareNow] { guard !shares.isEmpty else { return [] }; let there = Set(cards.flatMap(shares(on:)).map(\.id)); return shares.filter { !there.contains($0.id) } }
  /// (Where nothing of the page is seen they stand in the card that was opened last: somebody reads along, and the sign for it is never out of sight)
  func sharesBeside(_ w: Watch) -> [ShareNow] { shares.isEmpty || cards.last !== w || !(isPhone || ground(width).isFull) ? [] : sharesApart }

  /// false: it did not work, and it says why where it was pressed. (Wrong figures say so at the boxes)
  @discardableResult func does(_ what: ShareDeed.What, _ sh: ShareNow, _ said: String? = nil) async -> Bool {
    guard let sharing else { return false }
    let at = what == .sends ? said ?? sh.id : sh.id
    if what != .sees { shareTrouble[at] = nil }
    do { try await sharing.does(ShareDeed(what, sh.id, said)); return true } catch {
      if what != .sees, error as? PurrError != .noFigures { shareTrouble[at] = Self.words(of: error) }
      return false
    }
  }
  /// a link that nobody came in with: it is closed, and there is nothing to tell about it
  func cancels(_ sh: ShareNow) { Task { if await does(.stops, sh) { await does(.forgets, sh) } } }
  func justCopied(_ sh: ShareNow) { copiedLink = sh.id; Task { try? await Task.sleep(for: .seconds(4)); if copiedLink == sh.id { copiedLink = nil } } }

  /// what stands at a tile and a face. asks: somebody waits there for the person
  enum Eye { case sees, rests, asks }
  fileprivate var eyesNow: [String: Eye] {
    guard !shares.isEmpty else { return [:] }
    return Dictionary(shares.filter { $0.stand != .over }.map { ($0.chat, $0.stand == .rests ? .rests : $0.stand == .knocks || $0.words.contains { $0.isGoing != true } ? .asks : .sees) }, uniquingKeysWith: { a, _ in a })
  }
}

/// one friend and one chat
struct ShareStrip: View {
  let desk: Desk, sh: ShareNow
  /// the card under whose head it stands. nil: on the page, or on the card of another chat. There it says whose chat it is, and leads to it
  var w: Watch? = nil
  /// a phone with its keyboard up: one line, unless there is something to type
  var isLow = false
  @State private var typed = ""
  @State private var isWrong = false
  /// the figures are on their way, and the cursor goes back into the field of the chat when they were right
  @State private var isOpening = false
  @Environment(\.isPhone) private var phone
  private var f: String { sh.friend }

  var body: some View {
    let s = desk.session(of: sh), name = s.map { desk.names[$0.id] ?? $0.soul } ?? "", low = isLow && sh.stand != .knocks && desk.asksHour != sh.id
    VStack(alignment: .leading, spacing: 9) {
      HStack(spacing: 8) {
        if w == nil, let s { Button { desk.read(s) } label: { who(name, low).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityHint(L("เปิดแชท", "Opens the chat")) } else { who(name, low) }
        deeds(s, name).fixedSize()
      }
      if sh.stand == .knocks { door }
      if desk.asksHour == sh.id, isIn { hour(name) }
      if let t = desk.shareTrouble[sh.id] { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true) }
    }.padding(.horizontal, 14).padding(.vertical, low ? 4 : 9).frame(maxWidth: .infinity, alignment: .leading)
      // (it takes its height at once: while that glides, the chat under it is laid out in many sizes, and loses its end)
      .accessibilityElement(children: .contain).accessibilityLabel(L("แชร์กับ \(f)", "Shared with \(f)"))
      .onChange(of: sh.stand) { was, now in (typed, isWrong, isOpening) = ("", false, false); if was == .knocks, now == .here || now == .away, let w, !Hand.hasTouch { w.focus.take() } }
      // (the strip has another height now, or a line has come into the chat: whoever stood at its end stands there again)
      .onChange(of: "\(sh.stand) \(sh.eyes?.count ?? 0) \(desk.asksHour == sh.id)", initial: true) { if let w, w.scroller.atBottom { Task { try? await Task.sleep(for: .milliseconds(120)); w.scroller.jump(animated: false) } } }
      .sensoryFeedback(.success, trigger: isIn) { !$0 && $1 }.sensoryFeedback(.error, trigger: isWrong) { !$0 && $1 }
  }
  private var isIn: Bool { sh.stand == .here || sh.stand == .away }

  // ── who, and how ──
  private func who(_ name: String, _ low: Bool) -> some View {
    let t = words(name)
    return HStack(spacing: 10) {
      faces(low ? 22 : 28)
      VStack(alignment: .leading, spacing: 0) {
        Txt(t.title, .row.weight(.semibold), t.ink).lineLimit(low ? 1 : 2).fixedSize(horizontal: false, vertical: true)
        if !low {
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            if sh.stand == .here, sh.isDirect == true, sh.types != true { Circle().fill(T.done).frame(width: 7, height: 7).accessibilityHidden(true) }
            Txt(t.about, .small, t.isBad ? T.danger : T.text2).lineLimit(3).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      Spacer(minLength: 0)
    }.accessibilityElement(children: .combine)
  }
  /// the person's face and the friend's. Whoever is not there at this moment is grey
  private func faces(_ side: CGFloat) -> some View {
    let isThere = sh.stand == .here || sh.stand == .knocks, wasIn = isIn || sh.stand == .rests, ground = w == nil ? T.well : T.float
    return HStack(spacing: -side * 0.3) {
      if wasIn { FaceView(.person(desk.hostName), size: side).padding(2).background(ground, in: .circle) }
      FaceView(.person(f), size: side).grayscale(isThere ? 0 : 1).opacity(isThere ? 1 : 0.55).padding(2).background(ground, in: .circle)
    }.padding(-2).accessibilityHidden(true)
  }
  private func hour(_ s: Double?) -> String { s.map { let d = Date(timeIntervalSince1970: $0); return Calendar.current.isDateInToday(d) ? Say.hour(d) : Say.day(d) } ?? "" }
  private func words(_ name: String) -> (title: String, ink: Color, about: String, isBad: Bool) {
    // (Whoever cannot come in because this Mac does not reach the server is not to blame for it)
    let cut = sh.isCutOff == true && sh.stand != .over ? Hand.hasTouch ? L("Mac ของคุณต่อตัวกลางไม่ได้ กำลังลองใหม่ให้เอง", "Your Mac does not reach the server. It tries again by itself") : L("Mac นี้ต่อตัวกลางไม่ได้ กำลังลองใหม่ให้เอง", "This Mac does not reach the server. It tries again by itself") : nil
    func says(_ title: String, _ about: String, _ ink: Color = T.text, _ isBad: Bool = false) -> (String, Color, String, Bool) { (title, ink, cut ?? about, cut != nil || isBad) }
    // on the page it says whose chat it is
    let of = w == nil && !name.isEmpty ? L("แชทกับ \(name) · ", "Your chat with \(name) · ") : ""
    if w == nil, sh.stand != .rests, let first = sh.words.first(where: { $0.isGoing != true }) { return says(L(around("", f, "เสนอข้อความให้ \(name)"), "\(f) suggests something for \(name)"), "“\(Transcript.oneLine(first.text, 90))”", T.needsText) }
    switch sh.stand {
    case .waits where sh.isFull == true: return says(L("คนอื่นมีลิงก์นี้ด้วย", "Others have this link, too"), of + L(around("มีคนเปิดจนเต็ม", f, "เข้าไม่ได้แล้ว ยกเลิก แล้วส่งลิงก์ใหม่ด้วยทางอื่น"), "So many opened it that \(f) cannot come in. Cancel it, and send a new one by another way"), T.danger, true)
    case .waits: return says(L(around("รอ", f), "Waiting for \(f)"), of + (desk.copiedLink == sh.id ? L(around("คัดลอกแล้ว ส่งให้", f, "ได้เลย"), "Copied. Now send it to \(f)") : sh.until.map { L("ลิงก์ใช้ได้ถึง\(Say.until(Date(timeIntervalSince1970: $0))) ถ้าไม่ปิดแอป", "The link is good until \(Say.until(Date(timeIntervalSince1970: $0))), while \(Inviting.app) is open") } ?? ""))
    case .knocks: return says(L(around("", f, "อยู่หน้าประตู"), "\(f) is at the door"), isWrong ? L("เลขไม่ตรง ถามอีกครั้ง", "That is not the number. Ask again") : of + (isOpening ? L("กำลังเปิดประตู", "Opening the door") : L(around("พิมพ์เลขหกตัวที่", f, "บอกคุณ"), "Type the six figures \(f) tells you")), T.needsText, isWrong)
    case .here:
      let way = sh.isDirect == true ? L("ต่อตรง", "direct") : L("ผ่านตัวกลาง อ่านไม่ได้", "through a server that cannot read it")
      return says(w == nil ? L(around("", f, "อยู่ในแชทกับ \(name)"), "\(f) is in your chat with \(name)") : L(around("", f, "อยู่ในแชทนี้"), "\(f) is in this chat"), sh.types == true ? L("กำลังพิมพ์", "is writing") : begins(name) ?? free + way)
    // (the number was right, and their app has to come back to the front first)
    case .away where sh.left == nil: return says(L(around("", f, "กำลังเข้ามา"), "\(f) is coming in"), of + L("เลขถูกแล้ว", "The number was right"))
    case .away: return says(L(around("", f, "ไม่อยู่ตั้งแต่ \(hour(sh.left))"), "\(f) is away since \(hour(sh.left))"), of + (begins(name) ?? free + L("กลับมาได้ ถ้ายังไม่ปิดแอป", "Free to come back while \(Inviting.app) is open")))
    case .rests: return says(L(around("", f, "ไม่เห็นอะไรใหม่"), "\(f) sees nothing new"), of + L("พักตั้งแต่ \(hour(sh.rested))", "Paused since \(hour(sh.rested))"))
    case .over: return says(over, of + seen)
    }
  }
  private var free: String { sh.free.map { L("ส่งเองได้ถึง \(hour($0)) · ", "may send until \(hour($0)) · ") } ?? "" }
  /// what the person writes just now does not go out yet, and they would think that it does
  private func begins(_ name: String) -> String? {
    guard sh.opens == true else { return nil }
    let who = name.isEmpty ? L("AI", "the AI") : name
    return L("ยังไม่เห็นอะไรจนกว่า \(who) จะว่าง", "Sees nothing until \(who) is done")
  }
  private var over: String {
    switch sh.why {
    case "left": L(around("", f, "ออกจากแชทแล้ว"), "\(f) has left the chat")
    case "moved": L("แชทนี้เริ่มใหม่แล้ว การแชร์จึงจบ", "This chat began anew, and is not shared any more")
    case "late": L(around("", f, "ไม่ได้มาภายในหนึ่งวัน ลิงก์จึงปิดไป"), "\(f) did not come within a day, so the link is closed")
    case "code": L("เลขผิดหกครั้ง ลิงก์จึงปิดไป", "Six wrong numbers, so the link is closed")
    case "time": L("แชร์ครบสิบสองชั่วโมง จึงหยุดให้เอง", "Twelve hours are over, so it has stopped by itself")
    case "key": L("ตัวกลางยังไม่ให้ Mac นี้แชร์แชท", "The server does not let this Mac share chats")
    case "site": L("ที่อยู่ของตัวกลางที่ตั้งไว้ใช้ไม่ได้", "What is set for the server is no address")
    default: L(around("หยุดแชร์กับ", f, "แล้ว"), "No longer shared with \(f)")
    }
  }
  private var seen: String {
    guard let n = sh.seen, n > 0 else { return L(around("", f, "ยังไม่เห็นข้อความไหนเลย"), "\(f) has not seen a single message") }
    return L(around("", f, "เห็นไป \(n) ข้อความ สิ่งที่เห็นแล้วเอาคืนไม่ได้"), "\(f) saw \(n == 1 ? "1 message" : "\(n) messages"), and that cannot be taken back")
  }

  // ── what one can do ──
  @ViewBuilder private func deeds(_ s: Session?, _ name: String) -> some View {
    HStack(spacing: 6) {
      if w == nil, sh.stand != .rests, let s, sh.words.contains(where: { $0.isGoing != true }) { Button(L("อ่าน", "Read it")) { desk.read(s) }.buttonStyle(Pill(kind: .primary, height: 32)) }
      switch sh.stand {
      case .waits:
        let isIt = desk.copiedLink == sh.id
        round(isIt ? "checkmark" : "doc.on.doc", L("คัดลอกลิงก์อีกครั้ง", "Copy the link again")) { Clip.copy(Inviting.letter(sh, from: desk.hostName, to: name)); desk.justCopied(sh) }
        Button(L("ยกเลิก", "Cancel")) { desk.cancels(sh) }.buttonStyle(Pill(height: 32))
      case .knocks: Button(L("ยกเลิก", "Cancel")) { desk.cancels(sh) }.buttonStyle(Pill(height: 32)).help(L("ปิดลิงก์นี้ ไม่ให้ใครเข้า", "Closes this link, and nobody comes in"))
      case .here, .away: more; stop
      case .rests: Button(L("แชร์ต่อ", "Go on")) { does(.goesOn) }.buttonStyle(Pill(kind: .primary, height: 32)); stop
      case .over: round("xmark", L("ปิด", "Close")) { does(.forgets) }
      }
    }
  }
  private func does(_ what: ShareDeed.What, _ said: String? = nil) { Task { await desk.does(what, sh, said) } }
  /// at once, and without a question: that way nothing can go wrong
  private var stop: some View {
    Button { does(.stops) } label: { Txt(L("หยุดแชร์", "Stop"), .small.weight(.semibold), T.danger).fixedSize().padding(.horizontal, 12).frame(height: 32).background(T.ink(0.08), in: .capsule).contentShape(Capsule().inset(by: phone ? -6 : 0)) }.buttonStyle(.plain).hand().accessibilityLabel(L("หยุดแชร์กับ \(f)", "Stop sharing with \(f)"))
  }
  private var more: some View {
    Menu {
      Button { does(.rests) } label: { Label(L("พักไว้ก่อน", "Pause"), systemImage: "pause.circle") }
      if sh.free != nil { Button { does(.frees, "0") } label: { Label(L("กลับไปให้ฉันกดส่งต่อ", "I send it on myself again"), systemImage: "hand.raised") } }
      else if sh.suggests { Button { desk.asksHour = sh.id } label: { Label(L(around("ให้", f, "ส่งเองหนึ่งชั่วโมง…"), "Let \(f) send for an hour…"), systemImage: "bolt") } }
    } label: { sign("ellipsis") }.menuIndicator(.hidden).buttonStyle(.plain).hand().accessibilityLabel(L(around("พัก หรือให้", f, "ส่งเอง"), "Pause, or let \(f) send"))
  }
  private func sign(_ symbol: String) -> some View { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).frame(width: 32, height: 32).background(T.ink(0.08), in: .circle).contentShape(Circle().inset(by: phone ? -6 : 0)) }
  private func round(_ symbol: String, _ words: String, _ then: @escaping () -> Void) -> some View { Button(action: then) { sign(symbol) }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words) }

  // ── the door ──
  private var door: some View {
    VStack(alignment: .leading, spacing: 7) {
      // (whoever is in the middle of a sentence to the oracle keeps the cursor: the figures of the friend are not worth the words that would be lost)
      Figures(said: $typed, label: L(around("เลขหกตัวของ", f), "The six figures of \(f)"), isOff: isOpening, takes: w.map { !$0.focus.hasCursor || $0.draft.isEmpty } ?? (desk.active.map { $0.draft.isEmpty } ?? true)) { said in
        guard !isOpening else { return }
        isOpening = true
        Task { let isRight = await desk.does(.types, sh, said); if !isRight { (typed, isWrong) = ("", desk.shareTrouble[sh.id] == nil) }; isOpening = false }
      }.onChange(of: typed) { if !typed.isEmpty { isWrong = false } }
      if let n = sh.came, n > 1 { Txt(L(around("มี \(n) คนมาด้วยลิงก์นี้ เลขจะบอกเองว่าใครคือ", f), "\(n) have come with this link. The number tells which one is \(f)"), .small, T.text2).fixedSize(horizontal: false, vertical: true) }
    }
  }

  // ── an hour without a press ──
  private func hour(_ name: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Txt(L(around("", f, "จะสั่ง \(name) ทำได้ทุกอย่างที่มันทำได้บนเครื่องของคุณ โดยคุณไม่ได้กด"), "\(f) can then have \(name) do anything it can do on your computers, without a press of yours"), .body, T.text).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 8) {
        Button(L("ให้หนึ่งชั่วโมง", "For an hour")) { desk.asksHour = nil; does(.frees, "3600") }.buttonStyle(Pill(height: 34)).accessibilityLabel(L(around("ให้", f, "ส่งเองหนึ่งชั่วโมง"), "Let \(f) send for an hour"))
        Button(L("ไม่ ฉันกดเอง", "No, I press")) { desk.asksHour = nil }.buttonStyle(Pill(kind: .primary, height: 34))
      }
    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 16, style: .continuous)).transition(.opacity)
  }
}

/// Six boxes, and under them the one field that hears the keys: figures of either script, typed or pasted, with gaps or dashes between them. Whoever has just written to a friend in Thai still has that keyboard
/// on, and there the key with the 4 is a ภ: it means the 4 all the same. The sixth figure does it, and there is no button
private struct Figures: View {
  @Binding var said: String
  let label: String, isOff: Bool, takes: Bool, then: (String) -> Void
  @FocusState private var has: Bool
  private static let thai: [Unicode.Scalar: Character] = ["ๅ": "1", "ภ": "4", "ถ": "5", "\u{E38}": "6", "\u{E36}": "7", "ค": "8", "ต": "9", "จ": "0"]
  /// a dash is the 3 of that keyboard, and a stroke its 2. On any other one, and in what is pasted, they stand between the figures and mean nothing
  private static var isThai: Bool {
    #if os(macOS)
    NSTextInputContext.current?.selectedKeyboardInputSource?.localizedCaseInsensitiveContains("thai") == true
    #else
    false
    #endif
  }
  static func read(_ new: String, after old: String) -> String {
    let was = Array(old.unicodeScalars), now = Array(new.unicodeScalars)
    if now.count == was.count + 1, now.starts(with: was), let k = now.last, let n = thai[k] ?? (isThai ? ["/": "2", "-": "3"][k] : nil) { return String((old + String(n)).prefix(6)) }
    return String(new.unicodeScalars.compactMap { u in Character(u).wholeNumberValue.flatMap { (0...9).contains($0) ? Character("\($0)") : nil } }.prefix(6))
  }
  var body: some View {
    let all = Array(said), tall: CGFloat = Hand.hasTouch ? 50 : 42
    ZStack {
      TextField("", text: $said).textFieldStyle(.plain).focused($has).multilineTextAlignment(.center).opacity(0.02).accessibilityLabel(label)
        #if os(iOS)
        .keyboardType(.numberPad)
        #endif
      HStack(spacing: 13) {
        ForEach(0..<3, id: \.self) { p in
          HStack(spacing: 6) {
            ForEach(2 * p..<2 * p + 2, id: \.self) { i in
              Text(i < all.count ? String(all[i]) : " ").font(.system(size: 21, weight: .semibold)).monospacedDigit().foregroundStyle(T.text).frame(maxWidth: 44).frame(height: tall).background(T.float, in: .rect(cornerRadius: 11, style: .continuous)).background(T.ink(0.06), in: .rect(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(T.ink(has && i == all.count ? 0.7 : 0.2), lineWidth: has && i == all.count ? 1.5 : 1))
            }
          }
        }
      }.opacity(isOff ? 0.5 : 1).allowsHitTesting(false).accessibilityHidden(true)
    }.frame(maxWidth: 320, alignment: .leading).contentShape(Rectangle()).onTapGesture { has = true }
      .onChange(of: said) { was, now in let n = Self.read(now, after: was); if n != now { said = n } else if n.count == 6 { then(n) } }
      // (the keys of a screen never come up unasked)
      .onAppear { if takes, Hand.hasKeys { Task { has = true } } }
  }
}

// ── what the friend would like to say ──

/// Over the field: the friend's words for the oracle, one at a time, the oldest first. The person's own press sends them and nothing else does
struct Suggested: View {
  let desk: Desk, w: Watch, s: Session, name: String
  var body: some View {
    // (while it rests nothing goes in: nobody would look for it in the chat, and the friend is told nothing. And one question at a time)
    if let sh = desk.shared(s), sh.stand != .rests, desk.asksHour != sh.id, let first = sh.words.first { SuggestedOne(desk: desk, w: w, sh: sh, it: first, name: name, more: sh.words.count - 1).id(first.id).transition(.opacity) }
  }
}
private struct SuggestedOne: View {
  let desk: Desk, w: Watch, sh: ShareNow, it: ShareNow.Words, name: String, more: Int
  /// It has just come up, perhaps under a finger that was on its way to something else: so long it hears no press. The next one is deaf again
  private static let deaf = ProcessInfo.processInfo.environment["OC_NEXT_DEAF"].flatMap(Double.init) ?? 0.6
  @State private var since = Date.now
  @State private var hears = false
  /// a long one is read first, and then it can be sent
  @State private var isWhole = false
  var body: some View {
    let isLong = Self.isLong(it.text), isFolded = isLong && !isWhole, isGoing = it.isGoing == true
    VStack(alignment: .leading, spacing: 9) {
      HStack(spacing: 8) {
        FaceView(.person(sh.friend), size: 24)
        Txt(L(around("", sh.friend, "เสนอ"), "\(sh.friend) suggests"), .row.weight(.semibold), T.text).lineLimit(1)
        Txt(Say.hour(Date(timeIntervalSince1970: it.at)), .small, T.text2).monospacedDigit().fixedSize()
        Spacer(minLength: 0)
        if more > 0 { Txt(L("รออีก \(more)", "\(more) more"), .small, T.text2).fixedSize() }
      }
      if isLong, isWhole { ScrollView { words.thinScrollers() }.frame(height: 230) } else { words.lineLimit(isFolded ? 5 : nil) }
      if let t = it.trouble.map(Say.problem) ?? desk.shareTrouble[it.id] { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true) }
      if isGoing { HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(L("กำลังส่งให้ \(name)", "On its way to \(name)"), .body, T.worksText).lineLimit(1) }.frame(minHeight: 36) } else {
        ViewThatFits(in: .horizontal) { deeds(isFolded, name, true); deeds(isFolded, name, false); deeds(isFolded, nil, false) }
      }
    }.padding(13).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(T.needs.opacity(isGoing ? 0 : 0.45), lineWidth: 1).allowsHitTesting(false))
      .accessibilityElement(children: .contain).accessibilityLabel(L("\(sh.friend) เสนอข้อความ", "A suggestion of \(sh.friend)"))
      .task(id: isWhole) { (since, hears) = (.now, false); try? await Task.sleep(for: .seconds(Self.deaf)); if !Task.isCancelled { hears = true } }
  }
  private var words: some View {
    // (only drawn: nothing in it can be pressed, and nothing is opened or fetched)
    Text(SuggestMarks.of(it.text)).font(Role.chat.font).foregroundStyle(T.text).lineSpacing(3).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
  }
  /// to: whom it goes to, where there is room for the name. isWide: and for the words of the second one
  private func deeds(_ isFolded: Bool, _ to: String?, _ isWide: Bool) -> some View {
    HStack(spacing: 8) {
      Button { press { if isFolded { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { isWhole = true } } else { Task { await desk.does(.sends, sh, it.id) } } } } label: {
        HStack(spacing: 7) { Image(systemName: isFolded ? "chevron.down" : "arrow.up").font(.system(size: 13, weight: .bold)); Text(isFolded ? L("อ่านให้หมดก่อน", "Read all of it") : to.map { L("ส่งให้ \($0)", "Send to \($0)") } ?? L("ส่ง", "Send")) }
      }.buttonStyle(Pill(kind: .primary, height: 36)).accessibilityLabel(isFolded ? L("อ่านให้หมดก่อน", "Read all of it") : L("ส่งให้ \(name)", "Send to \(name)"))
      // (then they are the person's own words, and nobody else's name stands before them)
      Button { press { w.draft = w.draft.allSatisfy(\.isWhitespace) ? it.text : w.draft + "\n" + it.text; Task { await desk.does(.drops, sh, it.id) }; w.focus.call() } } label: { if isWide { Text(L("แก้ก่อน", "Edit")) } else { Image(systemName: "pencil").font(.system(size: 14, weight: .semibold)) } }
        .buttonStyle(Pill(height: 36)).help(L("เอามาแก้ในช่องพิมพ์ แล้วส่งเป็นคำของคุณเอง", "Into your field, to send as your own words")).accessibilityLabel(L("แก้ก่อน", "Edit"))
      Button(L("ไม่ส่ง", "Not")) { press { Task { await desk.does(.drops, sh, it.id) } } }.buttonStyle(Pill(height: 36))
      // (no key: neither Return, nor the space bar for whoever goes from button to button with Tab. With the keys alone it is Edit, and then one's own Return)
    }.focusable(false).disabled(!hears)
  }
  private func press(_ then: () -> Void) { if since.timeIntervalSinceNow < -Self.deaf { then() } }
  /// more than about seven lines of a card
  private static func isLong(_ t: String) -> Bool { t.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, ($1.count + 37) / 38) } > 7 }
}

/// Web addresses, paths and commands in somebody else's words get a line under them: these are what one looks at twice before an oracle hears them. It marks what looks like one, and says nothing about the rest
enum SuggestMarks {
  private static let all = try! NSRegularExpression(pattern: [
    #"`[^`\n]+`"#, #"\bhttps?://\S+"#, #"(?<![\w@./-])(?:[a-z0-9-]+\.)+[a-z]{2,}(?:/\S*)?"#, #"(?<![\w/])(?:~|\.{1,2})?/[\w.~@-]+(?:/[\w.~@-]*)*"#,
    #"(?<!\S)--?[A-Za-z][\w-]*(?:=\S+)?"#, #"&&|\|\||\$\([^)\n]*\)?|\|\s*(?:sh|bash|zsh)\b"#, #"(?m)^\s*!\s*\S[^\n]*"#,
    #"\b(?:sudo|rm|curl|wget|ssh|scp|chmod|chown|pkill|npm|npx|pip3?|brew|git|gh|docker|launchctl|osascript|defaults|eval)\s+\S+"#,
  ].joined(separator: "|"), options: .caseInsensitive)
  static func ranges(_ s: String) -> [Range<String.Index>] { all.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s) } }
  @MainActor static func of(_ s: String) -> AttributedString {
    var a = AttributedString(s)
    for r in ranges(s) { if let at = Range(r, in: a) { a[at].underlineStyle = Text.LineStyle(pattern: .solid, color: T.needs) } }
    return a
  }
}

// ── the quiet signs ──

/// at a tile, and at a face: somebody else sees this chat. Orange only when they wait for the person
struct EyeSign: View {
  let eye: Desk.Eye
  var size: CGFloat = 10
  var body: some View {
    Image(systemName: eye == .rests ? "eye.slash.fill" : "eye.fill").font(.system(size: size, weight: .semibold)).foregroundStyle(eye == .asks ? T.needsText : T.text2).accessibilityLabel(eye.words)
  }
}
extension Desk.Eye {
  @MainActor var words: String { switch self { case .asks: L("เพื่อนรอคุณอยู่ในแชทนี้", "A friend waits for you in this chat"); case .rests: L("แชร์กับเพื่อน พักไว้", "Shared with a friend, paused"); case .sees: L("แชร์กับเพื่อนอยู่", "Shared with a friend") } }
}
/// round, on the edge of a face
struct EyeBadge: View {
  let eye: Desk.Eye
  var body: some View { EyeSign(eye: eye, size: 9.5).frame(width: 20, height: 20).background(T.chosen, in: .circle).padding(2).background(T.page, in: .circle) }
}
/// In the chat itself: from here on the friend reads what is said, or does not
struct EyeLine: View {
  let friend: String, sees: Bool
  var body: some View {
    let ink = sees ? T.done : T.text3
    HStack(spacing: 10) {
      rule(ink)
      Image(systemName: sees ? "eye" : "eye.slash").font(.system(size: 12, weight: .semibold)).foregroundStyle(ink)
      Txt(sees ? L(around("", friend, "เห็นตั้งแต่ตรงนี้"), "\(friend) sees from here on") : L(around("ตั้งแต่ตรงนี้", friend, "ไม่เห็น"), "\(friend) does not see what follows"), .small.weight(.semibold), ink).lineLimit(1).fixedSize()
      rule(ink)
    }.padding(.vertical, 6).accessibilityElement(children: .combine)
  }
  private func rule(_ ink: Color) -> some View { Rectangle().fill(ink.opacity(0.5)).frame(height: 1) }
}
extension Desk {
  /// before which messages the friend's eyes begin, and after which they end for a while: by the id of the message
  func eyeLines(_ w: Watch) -> (from: [String: String], to: [String: String]) {
    guard !shares.isEmpty else { return ([:], [:]) }
    var from: [String: String] = [:], to: [String: String] = [:]
    for sh in shares(on: w) where sh.stand != .over { for e in sh.eyes ?? [] { if e.sees { from[e.at] = sh.friend } else { to[e.at] = sh.friend } } }
    return (from, to)
  }
  /// "ถึง Solis · แอนเห็นด้วย": whoever writes there knows who reads it, too. nil: nobody else does
  func seenToo(_ s: Session, _ all: [Spot] = []) -> String? {
    let ids = all.isEmpty ? [s.id] : all.map(\.id)
    guard let sh = shares.first(where: { ids.contains($0.chat) && $0.stand != .over && $0.stand != .rests }) else { return nil }
    if sh.opens == true { return L(around("", sh.friend, "ยังไม่เห็น"), "\(sh.friend) does not see it yet") }
    return sh.stand == .waits || sh.stand == .knocks ? L(around("", sh.friend, "จะเห็นด้วย"), "\(sh.friend) will see it") : L(around("", sh.friend, "เห็นด้วย"), "\(sh.friend) sees it, too")
  }
}

/// What goes on beside the views while a chat is open to a friend, and nothing at all while none is. (A view of its own: who writes and who comes changes the shares twice a second, and the page is not drawn for that)
struct ShareWatch: View {
  let desk: Desk
  var body: some View {
    let all = desk.shares, eyes = desk.eyesNow, isOn = all.contains { $0.stand != .over }, isLive = all.contains { $0.stand == .here || $0.stand == .knocks || $0.opens == true }, waits = all.reduce(0) { $0 + ($1.stand == .knocks ? 1 : 0) + $1.words.count }
    Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
      .onChange(of: eyes, initial: true) { if desk.eyes != eyes { desk.eyes = eyes } }
      // (a link that nobody has opened, a pause and a friend who is away are no reason to ask all computers every four seconds)
      .onChange(of: isLive, initial: true) { if desk.isShared != isLive { desk.isShared = isLive } }
      .onChange(of: waits) { was, now in if now > was { calls() } }
      // Whoever reads along at this Mac has the sign before their eyes: that is said now and then. Else a share rests by itself after two hours, and it shall, when nobody is there
      .task(id: isOn) {
        while isOn, !Task.isCancelled {
          try? await Task.sleep(for: .seconds(300))
          if Task.isCancelled || !desk.isSeen || !Self.isThere { continue }
          for sh in desk.shares where sh.stand == .here || sh.stand == .away { await desk.does(.sees, sh) }
        }
      }
  }
  /// somebody stands at the door or has said something, and the person may be in the app in which the link was sent: the icon in the Dock moves once
  private func calls() {
    #if os(macOS)
    if !Boot.shared.isStage, !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }
    #endif
  }
  private static var isThere: Bool {
    #if os(macOS)
    NSApp.isActive && CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) < 300
    #else
    UIApplication.shared.applicationState == .active
    #endif
  }
}
