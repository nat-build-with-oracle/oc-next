import CoreImage.CIFilterBuiltins
import OracleCore
import OracleKit
import SwiftUI

// "Share with a friend": one name, two choices, and a link that is good for this one friend. What they will see stands there in the person's own words before anything is made. What comes after that stands
// under the head of the chat (ShareStrip.swift). The views know the protocol Sharing alone: on a Mac this app does it itself, for an iPad the Oracle One of the Mac

extension Desk {
  /// Whoever opens chats to a friend here: this app itself on a Mac, the Mac's Oracle One for an iPad. nil: nobody, and nothing on the page offers it
  var sharing: (any Sharing)? {
    #if os(macOS)
    let s = (reach as? any Sharing) ?? Boot.shared.sharing
    #else
    let s = (reach as? any Sharing) ?? madeUpSharing
    #endif
    return s?.canShare == true ? s : nil
  }
  var shares: [ShareNow] { sharing?.shares ?? [] }
  /// (one that sleeps would have to be woken for the friend, and only of Claude Code do we know how its transcript is to be read)
  /// (not in the App Store's one before the meeting place is open to everybody: a link made there would lead nowhere)
  func canShare(_ s: Session) -> Bool { !StoreEdition.isOn && !s.isAsleep && s.agent == "claude" && !s.pane.isEmpty && sharing != nil }
  /// the one that goes on at this place; nil: this chat is the person's own
  func shared(_ s: Session) -> ShareNow? { shares.first { $0.stand != .over && $0.chat == s.id } }
  /// The row in its menu. A chat is open to one friend at a time: while it is, the row leads to it, where the strip says all the rest
  func invites(_ s: Session) {
    guard shared(s) == nil else { return read(s) }
    horn = nil
    inviting = Inviting(s, self)
  }
  static func words(of e: any Error) -> String {
    let why = (e as? PurrError)?.message ?? e.localizedDescription
    return switch why {
    case PurrError.manyShares.message: L("แชร์อยู่สี่แชทแล้ว หยุดสักแชทก่อน", "Four chats are shared already. Stop one of them first.")
    case PurrError.oddServer.message: L("ที่อยู่ของตัวกลางที่ตั้งไว้ใช้ไม่ได้ ต้องเป็น https และไม่มีอะไรต่อท้าย", "What is set for the server is no address. It has to be https, with nothing behind the name.")
    case PurrError.noShare.message: L("ตอนนี้แชร์แชทนี้ไม่ได้", "This chat cannot be shared now.")
    default: Say.problem(why)
    }
  }
  /// What the friend reads as the name of whoever asks them in. A guess from the computer until the person has another one, which is kept
  var hostName: String {
    if let hostKept { return hostKept }
    #if os(macOS)
    // (whoever looks around among the made-up computers is one of theirs)
    if !Boot.shared.store.isDemo, let n = NSFullUserName().split(separator: " ").first { return String(n) }
    #endif
    return OracleStore.title(me)
  }
}

extension Face {
  /// somebody who is no oracle: two letters of their name, on a colour that the name itself brings along
  static func person(_ name: String) -> Face { Face(emoji: letters(name), color: OracleStore.colour(name)) }
  /// "Solis" So, "Night Watch" NW, "แอน" แอ
  static func letters(_ name: String) -> String {
    let w = name.split(separator: " ")
    return w.count > 1 ? w.prefix(2).map { $0.prefix(1).uppercased() }.joined() : name.prefix(1).uppercased() + name.dropFirst().prefix(1).lowercased()
  }
}
/// A name between other words: in Thai one of Thai letters stands without a gap, and any other one with a gap at both sides
func around(_ before: String, _ name: String, _ after: String = "") -> String {
  func isThai(_ c: Character?) -> Bool { c.map { String($0).isThai } ?? false }
  return before + (before.isEmpty || isThai(name.first) ? "" : " ") + name + (after.isEmpty || isThai(name.last) ? "" : " ") + after
}

/// the card while it is open: one chat, and a friend who has no link yet
@MainActor @Observable final class Inviting: Identifiable {
  let s: Session, name: String
  var friend = ""
  /// What the person said last there, and how much came after it. nil: it is still being read
  private(set) var start: ShareStart?
  /// the friend sees nothing of that, and begins with the person's next words
  var isNext = false
  /// the friend may write, and the person sends it on. Else they only look
  var writes = true
  /// the link: made with the first press on one of the buttons, and the same for the others
  private(set) var made: ShareNow?
  private(set) var isBusy = false
  private(set) var trouble: String?
  /// as a picture for a camera, for a friend in the same room
  var showsCode = false
  /// nobody was asked in from here before: once it says what a friend can see of the person's line
  let isFirst: Bool
  @ObservationIgnored private let desk: Desk
  init(_ s: Session, _ desk: Desk) { (self.s, self.desk, name, isFirst) = (s, desk, desk.names[s.id] ?? s.soul, !desk.toldAddress) }
  /// (without a name there is no link: it stands at every word of theirs, and they are not asked for it)
  var hasName: Bool { friend.contains { $0.isLetter || $0.isNumber } }
  var who: String { hasName ? ShareWords.name(friend) : L("เพื่อน", "your friend") }
  var host: String { desk.hostKept ?? start?.host ?? desk.hostName }

  func reads() async {
    guard let sharing = desk.sharing else { return }
    // (nothing was said there yet: then there is only what comes)
    do { let at = try await sharing.start(of: s.id); (start, trouble) = (at, nil); if at.at == nil { isNext = true } } catch { trouble = Desk.words(of: error) }
  }
  /// nil: it did not work, and `trouble` says why
  func link() async -> ShareNow? {
    if let made { return made }
    guard hasName, !isBusy, let sharing = desk.sharing else { return nil }
    isBusy = true
    defer { isBusy = false }
    // (what the card has not shown yet nobody has agreed to)
    if !isNext, start == nil { await reads(); return nil }
    do {
      let host = host
      made = try await sharing.share(ShareAsk(chat: s.id, title: name, letters: Face.letters(name), colour: desk.face(s).color, host: host, friend: friend, suggests: writes, at: isNext ? nil : start?.at))
      (trouble, desk.toldAddress) = (nil, true)
      if desk.hostKept == nil { desk.hostKept = host }
    } catch { trouble = Desk.words(of: error) }
    return made
  }
  /// a share lives in an app, and ends with it: here in this one, on a device in the one of its Mac
  static var app: String { Hand.hasTouch ? "Oracle One" : L("แอปนี้", "this app") }
  /// What is sent to the friend: who asks them in to what, and until when; then the link on a line of its own. The app finds it in there, whatever is copied along
  static func letter(_ sh: ShareNow, from host: String, to chat: String) -> String {
    let until = sh.until.map { Say.date(Date(timeIntervalSince1970: $0)) } ?? L("พรุ่งนี้", "tomorrow")
    return L("\(host) ชวนคุณเข้าแชทกับ \(chat) ด้วยลิงก์นี้ ใช้ได้คนเดียว ถึง\(until)", "\(host) invites you to a chat with \(chat), by a link for you alone that is good until \(until)") + "\n" + sh.link
  }
}
extension Say {
  /// for somebody who reads it on another day: "วันศุกร์ที่ 1 ม.ค. 23:50", "Fri 1 Jan, 23:50"
  static func date(_ d: Date) -> String {
    let f = DateFormatter()
    (f.calendar, f.locale, f.dateFormat) = (Calendar(identifier: .gregorian), Locale(identifier: Prefs.shared.lang == .th ? "th_TH" : "en_GB"), Prefs.shared.lang == .th ? "EEEEที่ d MMM HH:mm" : "EEE d MMM, HH:mm")
    return f.string(from: d)
  }
  /// "พรุ่งนี้ 23:50", "tomorrow 23:50": for whoever reads it now
  static func until(_ d: Date) -> String { let c = Calendar.current; return c.isDateInToday(d) ? L("วันนี้ ", "today ") + hour(d) : c.isDateInTomorrow(d) ? L("พรุ่งนี้ ", "tomorrow ") + hour(d) : day(d) }
}

/// over the page, as the question before somebody sleeps
struct ShareAlert: View {
  let desk: Desk
  var body: some View {
    ZStack { if let i = desk.inviting { Veil(); InviteCard(desk: desk, i: i).id(i.id).transition(Motion.isLess ? .opacity : .scale(scale: 0.96).combined(with: .opacity)) } }.moves(.easeOut(duration: 0.18), desk.inviting?.id)
  }
}

private struct InviteCard: View {
  let desk: Desk, i: Inviting
  private enum Field { case friend, host }
  @FocusState private var cursor: Field?
  /// one's own name while it is being written anew
  @State private var own: String?
  @State private var sheet = SystemSheet()
  private static let tall: CGFloat = Hand.hasTouch ? 52 : 46

  var body: some View {
    // (over the keyboard of a phone there is less room than it needs: then it scrolls)
    GeometryReader { g in
      ScrollView {
        card.frame(maxWidth: 420).padding(16).frame(maxWidth: .infinity, minHeight: g.size.height).background { Color.clear.contentShape(Rectangle()).onTapGesture(perform: closes).accessibilityHidden(true) }
      }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.never)
    }
    .task { await i.reads() }
    .onAppear { if Hand.hasKeys { Task { cursor = .friend } } }
    // (the friend stands at the door already, with the picture of the link: the figures are typed under the head of the chat)
    .onChange(of: desk.shares.first { $0.id == i.made?.id }?.stand) { _, now in if now == .knocks { goes() } }
  }
  private var card: some View {
    @Bindable var i = i
    return VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 13) {
        FaceView(desk.face(i.s), size: 44)
        VStack(alignment: .leading, spacing: 0) {
          let title = L("แชร์แชทนี้กับเพื่อน", "Share this chat with a friend")
          ViewThatFits(in: .horizontal) { Txt(title, .beside, T.text).lineLimit(1); Txt(title, .crew, T.text).lineLimit(1); Txt(title, .crew, T.text).fixedSize(horizontal: false, vertical: true) }
          Txt(L("เห็นเฉพาะแชทนี้ อย่างอื่นไม่เห็น", "Only this chat, nothing else of yours"), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        Button(action: closes) { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.hasTouch ? 44 : 30, height: Hand.hasTouch ? 44 : 30).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).accessibilityLabel(L("ปิด", "Close")).padding(.trailing, -8)
      }
      if i.showsCode, let made = i.made { code(made) } else {
        field; rows
        // (a net with holes: whoever relies on it has to know)
        Txt(L("แอปซ่อนรหัสที่จำได้ แต่ไม่ครบทุกแบบ", "Passwords that the app knows are hidden, but not every kind"), .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
      }
      if let t = i.trouble { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
      HStack(spacing: 10) {
        Button { Task { if let sh = await i.link() { Clip.copy(letter(sh)); desk.justCopied(sh); goes() } } } label: {
          HStack(spacing: 9) { if i.isBusy { SpinArc(T.onText, width: 2, part: 0.7).frame(width: 15, height: 15) } else { Image(systemName: "link").font(.system(size: 15, weight: .semibold)) }; Text(L("คัดลอกลิงก์", "Copy the link")) }.frame(maxWidth: .infinity)
        }.buttonStyle(Broad(isMain: true, height: Self.tall))
        round("square.and.arrow.up", L("ส่งลิงก์ผ่านแอปอื่น…", "Send the link with another app…")) { if let sh = await i.link() { sheet.shows(letter(sh)) } }.background(SystemSheet.Spot(sheet))
        round("qrcode", i.showsCode ? L("ซ่อน QR", "Hide the QR code") : L("โชว์ QR ให้เพื่อนที่อยู่ตรงนี้", "A QR code, for a friend beside you"), isOn: i.showsCode) { if i.showsCode { i.showsCode = false } else if await i.link() != nil { cursor = nil; i.showsCode = true } }
      }.disabled(!i.hasName || i.isBusy)
      VStack(spacing: 3) {
        Txt(L("ใช้ได้คนเดียว หนึ่งวัน ถ้าไม่ปิดแอป และคุณเป็นคนเปิดประตูเอง", "For one person and one day, while \(Inviting.app) is open. You open the door yourself"), .small, T.text2)
        // (once in the life of the app: after the first link the person knows)
        if i.isFirst { Txt(L("เพื่อนเห็นที่อยู่อินเทอร์เน็ตของคุณได้", "Your friend can see your internet address"), .small, T.text2) }
      }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
    }.padding(20).background { RoundedRectangle(cornerRadius: 28, style: .continuous).fill(T.float).shadow(color: .black.opacity(0.3), radius: 26, y: 10) }.overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(T.ink(0.14), lineWidth: 1).allowsHitTesting(false))
      .moves(.easeOut(duration: 0.18), i.showsCode)
      .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityLabel(L("แชร์แชทนี้กับเพื่อน", "Share this chat with a friend"))
  }
  private func letter(_ sh: ShareNow) -> String { Inviting.letter(sh, from: i.host, to: i.name) }
  private func closes() { desk.inviting = nil }
  /// to the chat: there stands who has not come yet, who is at the door, and the way back
  private func goes() { closes(); desk.read(i.s) }

  // ── the one field ──
  private var field: some View {
    @Bindable var i = i
    let isFixed = i.made != nil
    return HStack(spacing: 10) {
      Txt(L("ชื่อเพื่อน", "Your friend's name"), .row, T.text2).fixedSize()
      TextField("", text: $i.friend).textFieldStyle(.plain).multilineTextAlignment(.trailing).font(.system(size: Role.row.size + 1, weight: .semibold)).foregroundStyle(T.text).focused($cursor, equals: .friend).disabled(isFixed)
        .onSubmit { Task { if let sh = await i.link() { Clip.copy(letter(sh)); desk.justCopied(sh); goes() } } }.accessibilityLabel(L("ชื่อเพื่อน", "Your friend's name"))
    }.padding(.horizontal, 16).frame(height: Self.tall + 2).background(T.ink(0.06), in: .rect(cornerRadius: 16, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.ink(cursor == .friend ? 0.4 : 0.14), lineWidth: 1).allowsHitTesting(false))
      .contentShape(Rectangle()).onTapGesture { if !isFixed { cursor = .friend } }.opacity(isFixed ? 0.6 : 1)
  }
  // ── the two choices, and one's own name ──
  private var rows: some View {
    @Bindable var i = i
    return VStack(alignment: .leading, spacing: 0) {
      row(L("เห็นตั้งแต่", "Sees the chat"), seen) {
        choice(i.isNext ? L("ข้อความถัดไปของฉัน", "from my next words on") : L("ข้อความล่าสุดของฉัน", "from my last message")) {
          Picker("", selection: $i.isNext) { Text(L("ข้อความล่าสุดของฉัน", "from my last message")).tag(false); Text(L("ข้อความถัดไปของฉัน", "from my next words on")).tag(true) }
        }.disabled(i.start?.at == nil)
      }
      line
      row(L("เขียนได้ไหม", "Writes"), i.writes ? L(around("คำของ", i.who, "รอคุณกดก่อนถึง \(i.name)"), "\(i.who)'s words wait for your press") : L(around("", i.who, "อ่านได้อย่างเดียว"), "\(i.who) reads along, and that is all")) {
        choice(i.writes ? L("ได้ ฉันกดส่งต่อ", "yes, I send it on") : L("ดูอย่างเดียว", "only watches")) {
          Picker("", selection: $i.writes) { Text(L("ได้ ฉันกดส่งต่อ", "yes, I send it on")).tag(true); Text(L("ดูอย่างเดียว", "only watches")).tag(false) }
        }
      }
      line
      row(L("คุณคือ", "You are"), nil) {
        if let own {
          TextField("", text: Binding { own } set: { self.own = $0 }).textFieldStyle(.plain).multilineTextAlignment(.trailing).font(Role.row.font).foregroundStyle(T.text).focused($cursor, equals: .host).onSubmit(keeps).onAppear { Task { cursor = .host } }
            .onChange(of: cursor) { was, _ in if was == .host { keeps() } }.accessibilityLabel(L("ชื่อของคุณที่เพื่อนเห็น", "Your name, as your friend reads it"))
        } else {
          Button { own = i.host } label: { HStack(spacing: 7) { Txt(i.host, .row, T.accentText).lineLimit(1); Image(systemName: "pencil").font(.system(size: 12, weight: .semibold)).foregroundStyle(T.accentText) }.contentShape(Rectangle().inset(by: -8)) }
            .buttonStyle(.plain).hand().help(L("ชื่อที่เพื่อนเห็น กดเพื่อเปลี่ยน", "As your friend reads it. Press to change it")).accessibilityLabel(L("คุณคือ \(i.host) กดเพื่อเปลี่ยน", "You are \(i.host). Change it"))
        }
      }
    }.padding(.horizontal, 16).background(T.ink(0.05), in: .rect(cornerRadius: 18, style: .continuous)).disabled(i.made != nil).opacity(i.made == nil ? 1 : 0.6)
  }
  /// the person's own words: only they can tell whether these are for somebody else
  private var seen: String {
    if i.isNext { return L(around("ก่อนหน้านั้น", i.who, "ไม่เห็น"), "Nothing that was said before") }
    guard let at = i.start else { return i.trouble == nil ? L("กำลังอ่าน", "Reading") : L("ยังอ่านแชทไม่ได้", "The chat could not be read") }
    let said = at.text.isEmpty ? L("รูปที่คุณส่ง", "The picture you sent") : L("“\(Transcript.oneLine(at.text, 70))”", "“\(Transcript.oneLine(at.text, 70))”")
    return said + (at.more == 0 ? "" : L(" และอีก \(at.more) ข้อความ", " and \(at.more) more"))
  }
  private func row(_ words: String, _ about: String?, @ViewBuilder _ value: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      HStack(spacing: 10) { Txt(words, .row.weight(.semibold), T.text).fixedSize(); Spacer(minLength: 0); value() }
      if let about { Txt(about, .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
    }.padding(.vertical, 10).frame(minHeight: Hand.hasTouch ? 50 : 42)
  }
  private var line: some View { Rectangle().fill(T.line).frame(height: 1).padding(.trailing, -16) }
  private func choice(_ words: String, @ViewBuilder _ all: () -> some View) -> some View {
    Menu { all().pickerStyle(.inline).labelsHidden() } label: {
      HStack(spacing: 7) { ViewThatFits(in: .horizontal) { Txt(words, .row, T.accentText); Txt(words, .small, T.accentText); Txt(words.replacing(#/^from /#, with: ""), .small, T.accentText) }.lineLimit(1); Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.accentText) }.contentShape(Rectangle().inset(by: -8))
    }.menuIndicator(.hidden).buttonStyle(.plain).hand().accessibilityLabel(words)
  }
  private func keeps() {
    if let n = own, n.contains(where: { $0.isLetter || $0.isNumber }) { desk.hostKept = ShareWords.name(n) }
    own = nil
  }

  // ── the link as a picture ──
  private func code(_ sh: ShareNow) -> some View {
    VStack(spacing: 10) {
      LinkCode(sh.link).frame(width: 232, height: 232).padding(14).background(.white, in: .rect(cornerRadius: 18, style: .continuous))
      Txt(L(around("ให้", i.who, "ส่องด้วยกล้อง"), "Let \(i.who) point a camera at it"), .body, T.text2).multilineTextAlignment(.center)
    }.frame(maxWidth: .infinity).padding(.vertical, 6)
  }
  private func round(_ symbol: String, _ words: String, isOn: Bool = false, _ then: @escaping () async -> Void) -> some View {
    Button { Task { await then() } } label: { Image(systemName: symbol).font(.system(size: 17, weight: .medium)).frame(width: Self.tall) }.buttonStyle(Broad(isMain: false, height: Self.tall, isOn: isOn)).fixedSize().help(words).accessibilityLabel(words)
  }
  private struct Broad: ButtonStyle {
    let isMain: Bool, height: CGFloat
    var isOn = false
    func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed, isFull: isMain || isOn, height: height) }
    private struct Drawn<L: View>: View {
      let label: L, pressed: Bool, isFull: Bool, height: CGFloat
      @Environment(\.isEnabled) private var can
      var body: some View { label.font(.system(size: Role.row.size + 1, weight: .semibold)).lineLimit(1).foregroundStyle(isFull ? T.onText : T.text).frame(height: height).background(isFull ? T.text : T.ink(0.1), in: .capsule).opacity(!can ? 0.35 : pressed ? 0.8 : 1).contentShape(Capsule()).hand() }
    }
  }
}

/// The link for a camera: black on white whatever the page looks like, each square of it a whole number of points
private struct LinkCode: View {
  let words: String
  @State private var image: CGImage?
  init(_ words: String) { self.words = words }
  var body: some View {
    ZStack { if let image { Image(decorative: image, scale: 1).interpolation(.none).resizable() } }.accessibilityElement().accessibilityLabel(L("QR ของลิงก์", "The link as a QR code")).task(id: words) {
      let f = CIFilter.qrCodeGenerator()
      (f.message, f.correctionLevel) = (Data(words.utf8), "M")
      if let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) { image = CIContext().createCGImage(out, from: out.extent) }
    }
  }
}

/// what the system offers for some words: Messages, Mail, AirDrop and whatever else is there. It comes out of the button that was pressed
@MainActor private final class SystemSheet {
  #if os(macOS)
  private weak var at: NSView?
  struct Spot: NSViewRepresentable {
    let s: SystemSheet
    init(_ s: SystemSheet) { self.s = s }
    func makeNSView(context: Context) -> NSView { let v = NSView(); s.at = v; return v }
    func updateNSView(_ v: NSView, context: Context) { s.at = v }
  }
  func shows(_ words: String) {
    // (nothing opens on the screen in a check)
    if Boot.shared.isStage { print("OFFERED \(words)"); return }
    if let at { NSSharingServicePicker(items: [words]).show(relativeTo: at.bounds, of: at, preferredEdge: .minY) }
  }
  #else
  private weak var at: UIView?
  struct Spot: UIViewRepresentable {
    let s: SystemSheet
    init(_ s: SystemSheet) { self.s = s }
    func makeUIView(context: Context) -> UIView { let v = UIView(); s.at = v; return v }
    func updateUIView(_ v: UIView, context: Context) { s.at = v }
  }
  func shows(_ words: String) {
    guard let at, var top = at.window?.rootViewController else { return }
    while let next = top.presentedViewController { top = next }
    let sheet = UIActivityViewController(activityItems: [words], applicationActivities: nil)
    // (on an iPad it hangs at the button)
    if let p = sheet.popoverPresentationController { (p.sourceView, p.sourceRect) = (at, at.bounds) }
    top.present(sheet, animated: true)
  }
  #endif
}
