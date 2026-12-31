import OracleKit
import SwiftUI

@MainActor @Observable final class Pages {
  enum Page: String { case way, bots, rules, register }
  var page = Page.way
  var draft = Draft()
  /// whose rules are shown. "": everybody's
  var whose = ""
  /// goto=bots, for a picture or a check
  func step(_ n: String, _ v: String) -> Bool { guard n == "goto", let p = Page(rawValue: v) else { return false }; page = p; return true }
}
struct Root: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        tab(.way, L("ระหว่างทาง", "On the way")); tab(.bots, L("บอต", "Bots")); tab(.rules, L("กติกา", "Rules"))
        Spacer()
        Button("+ " + L("ลงทะเบียนบอต", "Register a bot")) { pages.page = .register }.buttonStyle(Pill(isSmall: true))
      }.padding(.leading, 92).padding(.trailing, 24).frame(height: 60).background { Color.clear.dragsWindow() }
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if let t = office.trouble { Txt(Words.trouble(t), .strong, T.needs).padding(.bottom, 12) }
          switch pages.page {
          case .way: WayPage(office: office)
          case .bots: BotsPage(office: office, pages: pages)
          case .rules: RulesPage(office: office, pages: pages)
          case .register: RegisterPage(office: office, pages: pages)
          }
        }.frame(maxWidth: 860, alignment: .leading).padding(.horizontal, 32).padding(.vertical, 18).frame(maxWidth: .infinity)
      }.thinScrollers()
    }.background(T.page).ignoresSafeArea()
  }
  private func tab(_ p: Pages.Page, _ words: String) -> some View {
    let isOn = pages.page == p || (p == .bots && pages.page == .register)
    return Button { pages.page = p } label: { Txt(words, .strong, isOn ? T.text : T.text2).padding(.horizontal, 15).frame(height: 36).background(isOn ? T.ink(0.08) : .clear, in: .capsule).contentShape(.capsule) }
      .buttonStyle(.plain).hand().accessibilityAddTraits(isOn ? .isSelected : [])
  }
}
struct Head: View {
  let title: String, sub: String
  var body: some View { VStack(alignment: .leading, spacing: 4) { Txt(title, .title, T.text).accessibilityAddTraits(.isHeader); Txt(sub, .sub, T.text2) }.padding(.bottom, 22) }
}

/// what waits, for whom and why
struct WayPage: View {
  let office: PostOffice
  var body: some View {
    let n = office.lanes.reduce(0) { $0 + $1.waits.count }
    Head(title: n == 0 ? L("ไม่มีข้อความรอ", "Nothing waits") : L("\(n) ข้อความกำลังรอ", "\(n) \(n == 1 ? "message waits" : "messages wait")"), sub: L("ส่งให้เองเมื่อถึงจังหวะ ไม่แทรกกลางงาน", "They go by themselves when it is right, never into the middle of work"))
    ForEach(office.lanes) { LaneCard(office: office, lane: $0).padding(.bottom, 12) }
    if !office.left.isEmpty {
      Txt(L("ยังไม่มีคำตอบ", "Without an answer"), .name, T.text).padding(.top, 14).padding(.bottom, 4)
      ForEach(office.left) { m in
        HStack(spacing: 14) {
          MailRow(m: m, more: m.stand == .givenUp ? L("เลิกรอแล้ว", "given up") : L("ได้ยินแล้ว ไม่ได้ตอบ", "heard, no answer"))
          Button(L("ส่งใหม่", "Send again")) { act(.again(m.bot, m.id)) }.buttonStyle(Pill(isSmall: true))
        }.padding(.vertical, 8)
      }
    }
    if office.answered > 0 { Label { Txt(L("วันนี้ตอบแล้ว \(office.answered) ข้อความ", "\(office.answered) answered today"), .body, T.text2) } icon: { Image(systemName: "checkmark").foregroundStyle(T.done) }.padding(.horizontal, 20).padding(.top, 8) }
  }
  private func act(_ d: Deed) { Task { _ = await office.act(d) } }
}
struct LaneCard: View {
  let office: PostOffice, lane: Lane
  var body: some View {
    let tint = Words.tint(lane.doing)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 14) {
        FaceMark(name: lane.name, ring: tint)
        VStack(alignment: .leading, spacing: 0) { Txt(lane.name, .name, T.text); Txt(Words.why(lane), .strong, lane.isHeld ? T.text2 : tint ?? T.text2) }
        Spacer(minLength: 8)
        if !lane.waits.isEmpty {
          if lane.doing == .asleep { Button(L("ปลุกแล้วส่ง", "Wake and send")) { act(.now(lane.id)) }.buttonStyle(Pill(isSmall: true)) }
          else if lane.why == .held || lane.why == .before { Button(L("ส่งเลย", "Send now")) { act(.now(lane.id)) }.buttonStyle(Pill(isSmall: true)) }
          Button(lane.isHeld ? L("ปล่อย", "Let go") : L("พักไว้", "Hold")) { act(.hold(lane.id, !lane.isHeld)) }.buttonStyle(Pill(isSmall: true))
        }
      }
      VStack(spacing: 0) {
        ForEach(lane.open + lane.waits) { m in
          Rectangle().fill(T.line).frame(height: 1)
          MailRow(m: m, more: m.stand == .waits ? nil : m.stand == .given ? L("ส่งแล้ว", "given") : L("ได้ยินแล้ว", "heard")).padding(.vertical, 9)
            .contextMenu { if m.stand == .waits { Button(L("เอาออก", "Take out")) { act(.takeOut(m.bot, m.id)) } } }
        }
      }.padding(.leading, 72).padding(.top, 14)
    }.padding(.horizontal, 20).padding(.vertical, 16).background(T.card, in: .rect(cornerRadius: 20))
  }
  private func act(_ d: Deed) { Task { _ = await office.act(d) } }
}
struct MailRow: View {
  let m: Mail, more: String?
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 14) {
      Text(m.text.replacingOccurrences(of: "\n", with: " ")).font(Role.body.font).foregroundStyle(T.text).lineLimit(1).truncationMode(.tail)
      Spacer(minLength: 8)
      Txt([more, m.who, Words.clock(m.at)].compactMap { $0 }.joined(separator: " · "), .small, T.text3).lineLimit(1).fixedSize()
    }
  }
}

struct BotsPage: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    let all = office.bots, on = all.filter { $0.line == .live }.count
    Head(title: all.isEmpty ? L("ยังไม่มีบอต", "No bots yet") : L("ออนไลน์ \(on) จาก \(all.count) บอต", "\(on) of \(all.count) bots online"), sub: L("ออนไลน์ได้ แม้ oracle จะหลับ", "A bot stays online while its oracle sleeps"))
    ForEach(all) { b in
      let (words, tint) = Words.line(b.line)
      HStack(spacing: 14) {
        FaceMark(name: b.name, ring: tint)
        VStack(alignment: .leading, spacing: 0) {
          Txt(b.bot.title, .name, T.text)
          if case .refused(let why) = b.line { Txt(L("ของ \(b.name) · ", "of \(b.name) · ") + Words.refused(why), .body, T.text2) }
          else { Txt(L("ของ \(b.name) · ", "of \(b.name) · ") + Words.doing(b.doing) + (b.waits > 0 ? L(" · รอ \(b.waits)", " · \(b.waits) \(b.waits == 1 ? "waits" : "wait")") : ""), .body, T.text2) }
        }
        Spacer(minLength: 8)
        if case .refused = b.line { Button(L("ใส่โทเคนใหม่", "New token")) { pages.draft = Draft(bot: b.bot); pages.page = .register }.buttonStyle(Pill(isSmall: true)) }
        else { HStack(spacing: 7) { Circle().fill(tint).frame(width: 8, height: 8); Txt(words, .strong, tint) } }
      }.padding(.horizontal, 20).padding(.vertical, 14).background(T.card, in: .rect(cornerRadius: 18)).padding(.bottom, 10)
    }
    Button { pages.draft = Draft(); pages.page = .register } label: {
      Txt("+ " + L("ลงทะเบียนบอต", "Register a bot"), .strong, T.text).frame(maxWidth: .infinity).frame(height: 62).overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(T.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))).contentShape(.rect)
    }.buttonStyle(.plain).hand()
  }
}

struct RulesPage: View {
  let office: PostOffice, pages: Pages
  var body: some View {
    let id = pages.whose, own = office.rules[id], r = own ?? office.rules[""] ?? Rule()
    Head(title: L("ส่งเมื่อไหร่", "When a message goes"), sub: L("ตั้งครั้งเดียวใช้กับทุกตัว หรือแยกทีละตัว", "For everybody, or for one alone"))
    FlowRow(spacing: 10) {
      Button(L("ทุกตัว", "Everybody")) { pages.whose = "" }.buttonStyle(Pill(isFirst: id.isEmpty))
      ForEach(office.bots) { b in Button(b.name + (office.rules[b.id] == nil ? "" : L(" · ตั้งเอง", " · its own"))) { pages.whose = b.id }.buttonStyle(Pill(isFirst: id == b.id)) }
    }.padding(.bottom, 14)
    row(L("รอให้ทำงานเสร็จก่อน", "Not while it works"), L("ข้อนี้ปิดไม่ได้", "This one cannot be switched off")) { Txt(L("เสมอ", "Always"), .body, T.text2) }
    row(L("ทีละเรื่อง", "One at a time"), L("เรื่องถัดไปรอจนตอบเรื่องแรกแล้ว", "The next waits until the first is answered")) { flip(r, \.oneAtATime, L("ทีละเรื่อง", "One at a time")) }
    row(L("รวมข้อความสั้น ๆ", "Several short ones together"), L("เฉพาะที่มาจากห้องเดียวกัน", "Only from the same room")) { flip(r, \.together, L("รวมข้อความ", "Several together")) }
    row(L("ถ้าหลับอยู่", "When it is asleep"), r.wakes ? L("ปลุกครั้งเดียว ส่งทุกข้อความที่รอ", "Woken once for all that waits") : L("ข้อความรออยู่จนกว่าจะตื่นเอง", "Messages wait until it is awake by itself")) {
      Choice(all: [(false, L("รอจนตื่น", "Wait")), (true, L("ปลุก", "Wake it"))], now: r.wakes) { v in set(r) { $0.wakes = v } }
    }
    row(L("ถ้าติดลิมิต", "At a usage limit"), L("รอจนลิมิตหมด แล้วส่งต่อเอง", "Waits until it ends, then goes on")) { Txt(L("รอ", "Waits"), .body, T.text2) }
    row(L("เลิกรอหลังจาก", "Give up after"), L("ข้อความไม่หาย คุณกดส่งใหม่ได้", "Nothing is lost: you can send it again")) {
      Choice(all: [(6, L("6 ชม.", "6 h")), (24, L("24 ชม.", "24 h")), (72, L("3 วัน", "3 days"))], now: r.hours) { v in set(r) { $0.hours = v } }
    }
    if !id.isEmpty, own != nil { Button(L("ใช้ตามทุกตัว", "As everybody")) { Task { _ = await office.act(.rule(id, nil)) } }.buttonStyle(Pill(isSmall: true)).padding(.top, 14) }
  }
  private func set(_ r: Rule, _ then: (inout Rule) -> Void) { var r = r; then(&r); let id = pages.whose; Task { _ = await office.act(.rule(id, r)) } }
  private func flip(_ r: Rule, _ k: WritableKeyPath<Rule, Bool>, _ words: String) -> some View { Toggle(words, isOn: Binding { r[keyPath: k] } set: { v in set(r) { $0[keyPath: k] = v } }).toggleStyle(.switch).labelsHidden().tint(T.accent) }
  private func row(_ a: String, _ b: String, @ViewBuilder _ end: () -> some View) -> some View {
    VStack(spacing: 0) { Rectangle().fill(T.line).frame(height: 1); HStack(spacing: 20) { VStack(alignment: .leading, spacing: 0) { Txt(a, .name, T.text); Txt(b, .body, T.text2) }; Spacer(minLength: 8); end() }.padding(.vertical, 14) }
  }
}
