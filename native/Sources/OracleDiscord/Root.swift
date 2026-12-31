import OracleKit
import SwiftUI

@MainActor @Observable final class Pages {
  enum Page: String { case way, bots, rules, register }
  /// (a token that was typed and not sent stays nowhere)
  var page = Page.way { didSet { if page != .register { draft.token = "" } } }
  var draft = Draft()
  /// whose rules are shown. "": everybody's
  var whose = ""
  /// The one way to the page of registration: a new bot begins with nothing in it. of: another token for this bot
  func register(of bot: Bot? = nil) {
    if bot == nil, page == .register, draft.bot == nil, !draft.isDone { return }
    draft = Draft(bot: bot); page = .register
  }
  /// what is left to do for a bot that is registered: its invitation, and that it may answer without asking
  func invite(_ bot: Bot) { draft = Draft(bot: bot); draft.isDone = true; page = .register }
  /// goto=bots, for a picture or a check. And for pictures alone: state=hard, at=people (MadeUp)
  func step(_ n: String, _ v: String) -> Bool {
    switch n {
    case "goto": guard let p = Page(rawValue: v) else { return false }; if p == .register { register() } else { page = p }; return true
    case "whose": whose = v; return true
    case "state": return MadeUp.shown?.state(v) ?? false
    case "at": return MadeUp.shown?.fill(v, self) ?? false
    default: return false
    }
  }
}
/// a line of the menu bar. The window may be closed: the bots go on without it, and then it comes back first
struct MenuLine: View {
  let words: String, key: KeyEquivalent, then: () -> Void
  @Environment(\.openWindow) private var openWindow
  var body: some View { Button(words) { openWindow(id: "main"); then() }.keyboardShortcut(key) }
}
struct Root: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        tab(.way, L("ระหว่างทาง", "On the way")); tab(.bots, L("บอต", "Bots")); tab(.rules, L("กติกา", "Rules"))
        Spacer(minLength: 8)
        Button("+ " + L("ลงทะเบียนบอต", "Register a bot")) { pages.register() }.buttonStyle(Pill(isSmall: true))
      }.padding(.leading, 92).padding(.trailing, 24).frame(height: 60).background { Color.clear.dragsWindow() }
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if let t = office.trouble { TroubleLine(office: office, what: t, isRegister: pages.page == .register) }
          switch pages.page {
          case .way: WayPage(office: office, pages: pages)
          case .bots: BotsPage(office: office, pages: pages)
          case .rules: RulesPage(office: office, pages: pages)
          case .register: RegisterPage(office: office, pages: pages)
          }
        }.frame(maxWidth: 860, alignment: .leading).padding(.horizontal, 32).padding(.vertical, 18).frame(maxWidth: .infinity).thinScrollers()
        // (every page begins at its top)
      }.id(pages.page)
    }.background(T.page).ignoresSafeArea()
  }
  private func tab(_ p: Pages.Page, _ words: String) -> some View {
    let isOn = pages.page == p || (p == .bots && pages.page == .register)
    return Button { pages.page = p } label: { Txt(words, .strong, isOn ? T.text : T.text2).lineLimit(1).fixedSize().padding(.horizontal, 15).frame(height: 36).background(isOn ? T.ink(0.08) : .clear, in: .capsule).contentShape(.capsule) }
      .buttonStyle(.plain).hand().accessibilityAddTraits(isOn ? .isSelected : [])
  }
}
/// what is wrong with the whole of it, above every page, and a way out where a person has one
struct TroubleLine: View {
  let office: PostOffice, what: String, isRegister: Bool
  var body: some View {
    let isOff = what == "off"
    HStack(spacing: 14) {
      Txt(isOff && isRegister ? L("รุ่นทดลองนี้ยังไม่ต่อ Discord จริง อย่าเพิ่งใส่โทเคนจริง", "This prototype does not connect to the real Discord: do not put in a real token yet") : Words.trouble(what), .strong, isOff ? T.text2 : T.needs).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      if ["bun", "silent", "config", "log"].contains(what) { Button(L("ลองใหม่", "Try again")) { Task { _ = await office.act(.retry) } }.buttonStyle(Pill(isSmall: true)) }
    }.padding(.horizontal, 20).padding(.vertical, 12).background(T.card, in: .rect(cornerRadius: 16)).padding(.bottom, 20)
  }
}
struct Head: View {
  let title: String, sub: String
  var body: some View { VStack(alignment: .leading, spacing: 4) { Txt(title, .title, T.text).accessibilityAddTraits(.isHeader); Txt(sub, .sub, T.text2) }.fixedSize(horizontal: false, vertical: true).padding(.bottom, 22) }
}

/// what waits, for whom and why
struct WayPage: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    let n = office.lanes.reduce(0) { $0 + $1.waits.count }, bots = office.bots
    if bots.isEmpty {
      Head(title: L("ยังไม่มีบอต", "No bots yet"), sub: L("ลงทะเบียนตัวแรก แล้วข้อความจาก Discord จะมาอยู่ตรงนี้", "Register the first one, and what comes from Discord stands here"))
      Button("+ " + L("ลงทะเบียนบอต", "Register a bot")) { pages.register() }.buttonStyle(Pill(isFirst: true))
    } else {
      // (nothing comes in: then "nothing waits" would sound as if all were well)
      let isDead = !bots.contains { $0.line == .live || $0.line == .connecting }
      Head(title: n == 0 ? L("ไม่มีข้อความรอ", "Nothing waits") : L("\(n) ข้อความกำลังรอ", "\(n) \(n == 1 ? "message waits" : "messages wait")"),
        sub: isDead ? L("ตอนนี้ไม่มีบอตตัวไหนออนไลน์ ข้อความใหม่ยังไม่เข้ามา", "No bot is online just now, so nothing new comes in") : L("ส่งให้เองเมื่อถึงจังหวะ ไม่แทรกกลางงาน", "They go by themselves when it is right, never into the middle of work"))
      if isDead { Button(L("ดูบอต", "See the bots")) { pages.page = .bots }.buttonStyle(Pill()).padding(.bottom, 22) }
    }
    ForEach(office.lanes) { LaneCard(office: office, lane: $0).padding(.bottom, 12) }
    if !office.left.isEmpty {
      Txt(L("ยังไม่มีคำตอบ", "Without an answer"), .name, T.text).padding(.top, 14).padding(.bottom, 10).accessibilityAddTraits(.isHeader)
      VStack(spacing: 0) {
        ForEach(Array(office.left.enumerated()), id: \.element.key) { i, m in
          if i > 0 { Rectangle().fill(T.line).frame(height: 1) }
          LeftRow(office: office, m: m)
        }
      }.padding(.horizontal, 20).padding(.vertical, 6).background(T.card, in: .rect(cornerRadius: 20)).padding(.bottom, 12)
    }
    if office.answered > 0 { Label { Txt(L("วันนี้ตอบแล้ว \(office.answered) ข้อความ", "\(office.answered) answered today"), .body, T.text2) } icon: { Image(systemName: "checkmark").foregroundStyle(T.done) }.padding(.horizontal, 20).padding(.top, 8) }
  }
}
extension Mail { /// (two bots in one room have the same message)
  var key: String { bot + "/" + id } }
/// one that was given up, or heard without an answer. It says whose it was: that is where it goes again
struct LeftRow: View {
  let office: PostOffice, m: Mail
  var body: some View {
    let b = office.bots.first { $0.id == m.bot }
    HStack(spacing: 14) {
      FaceMark(name: b?.name ?? m.bot, face: b?.face, ring: nil, size: 34).padding(.horizontal, 9)
      VStack(alignment: .leading, spacing: 1) {
        Txt(m.text.replacingOccurrences(of: "\n", with: " "), .body, T.text).lineLimit(1).truncationMode(.tail)
        Txt([b?.name ?? m.bot, m.stand == .givenUp ? L("รอนานเกินไป ยังไม่ได้ส่ง", "waited too long, never given") : L("อ่านแล้ว ไม่ได้ตอบ", "heard, no answer"), m.who, Words.clock(m.at)].joined(separator: " · "), .small, T.text3).lineLimit(1).truncationMode(.tail)
      }
      Spacer(minLength: 8)
      Button(L("ส่งใหม่", "Send again")) { act(.again(m.bot, m.id)) }.buttonStyle(Pill(isSmall: true))
      Cross(words: L("เอาออกจากรายการ", "Take it off the list")) { act(.takeOut(m.bot, m.id)) }
    }.padding(.vertical, 9)
  }
  private func act(_ d: Deed) { Task { _ = await office.act(d) } }
}
struct LaneCard: View {
  let office: PostOffice, lane: Lane
  var body: some View {
    // (only what was given and not heard grows old: for nothing else the page looks at the clock)
    if lane.open.contains(where: { $0.stand == .given }) { TimelineView(.periodic(from: .now, by: 20)) { card($0.date) } } else { card(.now) }
  }
  @ViewBuilder private func card(_ now: Date) -> some View {
    let tint = Words.tint(lane, now)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 14) {
        FaceMark(name: lane.name, face: lane.face, ring: tint)
        VStack(alignment: .leading, spacing: 0) { Txt(lane.name, .name, T.text); Txt(Words.why(lane, now), .strong, lane.isHeld && lane.open.isEmpty ? T.text2 : tint ?? T.text2) }.fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        button(now)
      }.contentShape(.rect).contextMenu { more }
      VStack(spacing: 0) {
        ForEach(lane.open + lane.waits) { m in
          Rectangle().fill(T.line).frame(height: 1)
          HStack(spacing: 14) {
            MailRow(m: m, more: m.stand == .waits ? nil : m.stand == .given ? L("ส่งแล้ว", "given") : L("อ่านแล้ว", "heard"))
            if Words.isLost(m, lane.doing, now) { Button(L("ส่งใหม่", "Send again")) { act(.again(m.bot, m.id)) }.buttonStyle(Pill(isSmall: true)) }
          }.padding(.leading, 72).padding(.vertical, 9)
            .modifier(Edge(isShown: m.stand == .waits) { Cross(words: L("เอาออก", "Take out")) { act(.takeOut(m.bot, m.id)) } })
            .contextMenu { if m.stand == .waits { Button(L("เอาออก", "Take out")) { act(.takeOut(m.bot, m.id)) } } }
        }
      }.padding(.top, 14)
    }.padding(.horizontal, 20).padding(.vertical, 16).background(T.card, in: .rect(cornerRadius: 20))
  }
  /// One thing to press: what brings this one further. The rest is in the menu of the card
  @ViewBuilder private func button(_ now: Date) -> some View {
    let isLost = lane.open.contains { Words.isLost($0, lane.doing, now) }, canLook = Sister.one.canOpen
    if lane.isHeld { Button(L("เลิกพัก", "Let go")) { act(.hold(lane.id, false)) }.buttonStyle(Pill(isSmall: true)) }
    else if lane.doing == .asks { if canLook { Button(L("ดูคำถาม", "See the question")) { act(.look(lane.id)) }.buttonStyle(Pill(isSmall: true)) } }
    else if isLost || lane.doing == .typing || lane.doing == .signedOut { if canLook { Button(L("เปิดดู", "Have a look")) { act(.look(lane.id)) }.buttonStyle(Pill(isSmall: true)) } }
    else if lane.waits.isEmpty || lane.why == .waking { EmptyView() }
    else if lane.doing == .asleep { Button(L("ปลุกแล้วส่ง", "Wake and send")) { act(.now(lane.id)) }.buttonStyle(Pill(isSmall: true)) }
    else if lane.why == .before, case .free = lane.doing { Button(L("ส่งเลย", "Send now")) { act(.now(lane.id)) }.buttonStyle(Pill(isSmall: true)) }
    else { Button(L("พักไว้", "Hold")) { act(.hold(lane.id, true)) }.buttonStyle(Pill(isSmall: true)) }
  }
  @ViewBuilder private var more: some View {
    if !lane.waits.isEmpty { Button(lane.doing == .asleep ? L("ปลุกแล้วส่ง", "Wake and send") : L("ส่งเลยเมื่อว่าง", "Send as soon as it is free")) { act(.now(lane.id)) } }
    Button(lane.isHeld ? L("เลิกพัก", "Let go") : L("พักไว้", "Hold")) { act(.hold(lane.id, !lane.isHeld)) }
    if Sister.one.canOpen { Button(L("เปิดแชทใน Oracle One", "Open its chat in Oracle One")) { act(.look(lane.id)) } }
  }
  private func act(_ d: Deed) { Task { _ = await office.act(d) } }
}
struct MailRow: View {
  let m: Mail, more: String?
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 14) {
      Txt(m.text.replacingOccurrences(of: "\n", with: " "), .body, T.text).lineLimit(1).truncationMode(.tail)
      Spacer(minLength: 8)
      Txt([more, m.who, Words.clock(m.at)].compactMap { $0 }.joined(separator: " · "), .small, T.text3).lineLimit(1).fixedSize()
    }
  }
}

struct BotsPage: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    let all = office.bots, on = all.filter { $0.line == .live }.count
    if all.isEmpty { Head(title: L("ยังไม่มีบอต", "No bots yet"), sub: L("บอตหนึ่งตัวเป็นของ oracle หนึ่งตัว", "Each bot belongs to one oracle")) }
    else { Head(title: L("ออนไลน์ \(on) จาก \(all.count) บอต", "\(on) of \(all.count) bots online"), sub: L("เปิดแอปนี้ไว้ บอตก็ออนไลน์ แม้ oracle จะหลับ ปิดหน้าต่างได้", "Online while this app is open, also when the oracle sleeps. The window may be closed")) }
    ForEach(all) { BotRow(office: office, pages: pages, b: $0).padding(.bottom, 10) }
    Button { pages.register() } label: {
      Txt("+ " + L("ลงทะเบียนบอต", "Register a bot"), .strong, T.text).frame(maxWidth: .infinity).frame(height: 62).overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(T.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))).contentShape(.rect)
    }.buttonStyle(.plain).hand()
  }
}
struct BotRow: View {
  let office: PostOffice, pages: Pages, b: BotNow
  private static let page = URL(string: "https://discord.com/developers/applications/select/bot")!
  var body: some View {
    let (words, tint) = Words.line(b.line), fault: Words.Fault? = if case .refused(let why) = b.line { Words.fault(why) } else { nil }
    HStack(spacing: 14) {
      FaceMark(name: b.name, face: b.face, ring: tint)
      VStack(alignment: .leading, spacing: 0) {
        Txt(b.bot.title, .name, T.text)
        Txt(L("ของ \(b.name)", "of \(b.name)") + " · " + (fault.map(Words.refused) ?? (b.line == .deaf ? L("ออนไลน์ แต่ข้อความไม่เข้าแอปนี้", "Online, but its messages do not reach this app") : (b.isHeld ? L("คุณพักไว้", "Held by you") : Words.doing(b.doing)) + (b.waits > 0 ? L(" · มี\u{a0}\(b.waits)\u{a0}ข้อความรอ", " · \(b.waits)\u{a0}\(b.waits == 1 ? "waits" : "wait")") : ""))), .body, T.text2)
        if case .content = fault {
          FlowRow(spacing: 8) {
            Button(L("เปิดหน้า Discord", "Open Discord's page")) { Mac.open(Self.page) }.buttonStyle(Pill(isSmall: true))
            Button(L("เปิดแล้ว ลองใหม่", "It is on, try again")) { retry() }.buttonStyle(Pill(isSmall: true))
          }.padding(.top, 8)
        }
      }.fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 8)
      switch fault {
      case .token, .some(.none): Button(L("ใส่โทเคนใหม่", "New token")) { pages.register(of: b.bot) }.buttonStyle(Pill(isSmall: true))
      case .pipe, .program: Button(L("ลองใหม่", "Try again")) { retry() }.buttonStyle(Pill(isSmall: true))
      case .content: EmptyView()
      case nil:
        if b.line == .deaf { Button(L("ลองใหม่", "Try again")) { retry() }.buttonStyle(Pill(isSmall: true)) }
        // (nothing may be waiting, and then no other page says that it is held)
        else if b.isHeld { Button(L("เลิกพัก", "Let go")) { Task { _ = await office.act(.hold(b.id, false)) } }.buttonStyle(Pill(isSmall: true)) }
        else { HStack(spacing: 7) { Circle().fill(tint).frame(width: 8, height: 8); Txt(words, .strong, tint).fixedSize() }.accessibilityElement(children: .combine) }
      }
    }.modifier(Edge { Menu { more } label: { Image(systemName: "ellipsis").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2).frame(width: 20, height: 28).contentShape(.rect) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().accessibilityLabel(L("เพิ่มเติม", "More")) })
      .padding(.horizontal, 20).padding(.vertical, 14).background(T.card, in: .rect(cornerRadius: 18)).contextMenu { more }
  }
  @ViewBuilder private var more: some View {
    Button(L("เชิญเข้าเซิร์ฟเวอร์…", "Invite to a server…")) { pages.invite(b.bot) }
    Button(L("ใส่โทเคนใหม่…", "New token…")) { pages.register(of: b.bot) }
    Button(L("กติกาของตัวนี้", "Its rules")) { pages.whose = b.id; pages.page = .rules }
  }
  private func retry() { Task { _ = await office.act(.retry) } }
}

struct RulesPage: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    let id = pages.whose, own = office.rules[id], r = own ?? office.rules[""] ?? Rule()
    Head(title: L("ส่งเมื่อไหร่", "When a message goes"), sub: L("ตั้งครั้งเดียวใช้กับทุกตัว หรือแยกทีละตัว", "For everybody, or for one alone"))
    FlowRow(spacing: 10) {
      Button(L("ทุกตัว", "Everybody")) { pages.whose = "" }.buttonStyle(Pill(isFirst: id.isEmpty))
      ForEach(office.bots) { b in Button(sign(b) + b.name + (office.rules[b.id] == nil ? "" : L(" · ตั้งเอง", " · its own"))) { pages.whose = b.id }.buttonStyle(Pill(isFirst: id == b.id)) }
    }.padding(.bottom, 14)
    row(L("รอให้ทำงานเสร็จก่อน", "Not while it works"), L("ข้อนี้ปิดไม่ได้", "This one cannot be switched off")) { Txt(L("เสมอ", "Always"), .body, T.text2) }
    row(L("ทีละเรื่อง", "One at a time"), L("เรื่องถัดไปรอจนตอบเรื่องแรกแล้ว", "The next waits until the first is answered")) { flip(r, \.oneAtATime, L("ทีละเรื่อง", "One at a time")) }
    row(L("รวมข้อความสั้น ๆ", "Several short ones together"), L("เฉพาะที่มาจากห้องเดียวกัน", "Only from the same room")) { flip(r, \.together, L("รวมข้อความ", "Several together")) }
    row(L("ถ้าหลับอยู่", "When it is asleep"), r.wakes ? L("ปลุกครั้งเดียว ส่งทุกข้อความที่รอ", "Woken once for all that waits") : L("ข้อความรอจนกว่าจะตื่นเอง", "Messages wait until it is awake by itself")) {
      Choice(all: [(false, L("รอจนตื่น", "Wait")), (true, L("ปลุก", "Wake it"))], now: r.wakes) { v in set(r) { $0.wakes = v } }
    }
    row(L("ถ้าติดลิมิต", "At a usage limit"), L("พอลิมิตรีเซ็ตแล้วจะส่งต่อให้เอง", "Waits until it resets, then goes on")) { Txt(L("รอ", "Waits"), .body, T.text2) }
    row(L("เลิกรอหลังจาก", "Give up after"), L("เก็บไว้ให้อีก 7 วัน คุณกดส่งใหม่ได้", "Kept for 7 more days: you can send it again")) {
      Choice(all: [(6, L("6 ชม.", "6 h")), (24, L("24 ชม.", "24 h")), (72, L("3 วัน", "3 days"))], now: r.hours) { v in set(r) { $0.hours = v } }
    }
    if !id.isEmpty, own != nil { Button(L("กลับไปใช้แบบเดียวกับทุกตัว", "Back to everybody's rules")) { Task { _ = await office.act(.rule(id, nil)) } }.buttonStyle(Pill(isSmall: true)).padding(.top, 14) }
  }
  /// its face, where that is one sign
  private func sign(_ b: BotNow) -> String { guard let f = b.face, f.image == nil, let u = f.emoji.unicodeScalars.first, !CharacterSet.alphanumerics.contains(u) else { return "" }; return f.emoji + " " }
  private func set(_ r: Rule, _ then: (inout Rule) -> Void) { var r = r; then(&r); let id = pages.whose; Task { _ = await office.act(.rule(id, r)) } }
  private func flip(_ r: Rule, _ k: WritableKeyPath<Rule, Bool>, _ words: String) -> some View { Toggle(words, isOn: Binding { r[keyPath: k] } set: { v in set(r) { $0[keyPath: k] = v } }).toggleStyle(Flip()) }
  private func row(_ a: String, _ b: String, @ViewBuilder _ end: () -> some View) -> some View {
    VStack(spacing: 0) { Rectangle().fill(T.line).frame(height: 1); HStack(spacing: 20) { VStack(alignment: .leading, spacing: 0) { Txt(a, .name, T.text); Txt(b, .body, T.text2) }.fixedSize(horizontal: false, vertical: true); Spacer(minLength: 8); end() }.padding(.vertical, 14) }
  }
}
