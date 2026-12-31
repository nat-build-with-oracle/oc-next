import OracleKit
import SwiftUI

/// what is filled in so far. The token leaves it as soon as it was handed on
struct Draft {
  var bot: Bot?, name = "", folder = "", token = "", people = "", isAlone = false, others: Int?, trouble: String?, isDone = false
  init(bot: Bot? = nil) { self.bot = bot; if let bot { (name, folder) = (bot.title, bot.folder) } }
}

/// step by step, all of them seen at once
struct RegisterPage: View {
  let office: PostOffice, pages: Pages
  @State private var isBusy = false
  private static let developers = URL(string: "https://discord.com/developers/applications")!
  var body: some View {
    @Bindable var pages = pages
    let d = pages.draft, who = office.homes.first { $0.folder == d.folder }?.name ?? (d.folder.isEmpty ? nil : (d.folder as NSString).lastPathComponent)
    if d.isDone { done } else {
      Head(title: who.map { L("ลงทะเบียนบอตของ \($0)", "Register a bot for \($0)") } ?? L("ลงทะเบียนบอต", "Register a bot"), sub: L("4 ขั้น", "4 steps"))
      step(1, d.token.isEmpty ? .now : .done, L("สร้างบอตในหน้านักพัฒนาของ Discord", "Make the bot on Discord's page for developers"), L("เปิด Message Content ในหน้านั้นด้วย", "Switch on Message Content there, too"), beside: { Button(L("เปิดหน้านั้น", "Open the page")) { Mac.open(Self.developers) }.buttonStyle(Pill(isSmall: true)) }) { EmptyView() }
      step(2, !d.token.isEmpty && !d.folder.isEmpty ? .done : .now, L("เป็นบอตของใคร และโทเคน", "Whose bot it is, and its token"), L("เก็บใน Keychain ของเครื่องนี้ที่เดียว", "The token is kept in the Keychain of this Mac and nowhere else"), beside: { EmptyView() }) {
        if d.bot == nil {
          FlowRow(spacing: 8) { ForEach(office.homes, id: \.folder) { h in Button(h.name) { pages.draft.folder = h.folder; if pages.draft.name.isEmpty { pages.draft.name = h.name }; look(h.folder) }.buttonStyle(Pill(isFirst: h.folder == d.folder, isSmall: true)) } }
        }
        SecureField(L("วางโทเคนตรงนี้", "Paste the token here"), text: $pages.draft.token).textFieldStyle(.plain).font(Role.sub.font).padding(.horizontal, 16).frame(height: 46).background(T.well, in: .rect(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(T.accent, lineWidth: 1.5))
        if let n = d.others, n > 0 { Txt(L("มีปลั๊กอิน Discord ทำงานอยู่ในโฟลเดอร์นี้แล้ว ปิดตัวนั้นก่อน", "A Discord plugin runs in this folder already: end that one first"), .strong, T.danger) }
        else { Txt(L("บอตนี้ต่ออยู่ที่อื่นด้วยหรือเปล่า ถ้าใช่ มันจะตอบสองครั้ง แอปมองเห็นแค่เครื่องนี้", "Does this bot run somewhere else, too? Then it answers twice. The app sees only this Mac"), .strong, T.needs) }
        Toggle(L("ไม่ได้ต่อที่อื่น", "Nowhere else"), isOn: $pages.draft.isAlone).font(Role.body.font)
      }
      step(3, d.people.isEmpty ? .later : .done, L("ใครคุยกับบอตนี้ได้", "Who may write to it"), L("เริ่มจากคุณคนเดียว ใส่เลขผู้ใช้ Discord ของคุณ", "You alone, to begin with: your user number in Discord"), beside: { EmptyView() }) {
        TextField("", text: $pages.draft.people, prompt: Text(L("เช่น 123456789012345678", "for example 123456789012345678")).foregroundStyle(T.text3)).accessibilityLabel(L("เลขผู้ใช้ Discord", "User number in Discord")).textFieldStyle(.plain).font(Role.body.font.monospacedDigit()).padding(.horizontal, 16).frame(height: 42).background(T.well, in: .rect(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(T.line, lineWidth: 1))
      }
      if let t = d.trouble { Txt(Words.trouble(t), .strong, T.danger).padding(.bottom, 10) }
      Button(L("ลงทะเบียน", "Register")) { go() }.buttonStyle(Pill(isFirst: true)).disabled(isBusy || d.token.isEmpty || d.folder.isEmpty || d.people.isEmpty || !d.isAlone || (d.others ?? 0) > 0).padding(.leading, 52).padding(.bottom, 18)
      step(4, .later, L("เชิญบอตเข้าเซิร์ฟเวอร์", "Invite it to a server"), L("ลิงก์ขอสิทธิ์เท่าที่ต้องใช้ มาหลังลงทะเบียน", "The link asks only for what it needs, and comes after this"), beside: { EmptyView() }) { EmptyView() }
    }
  }
  @ViewBuilder private var done: some View {
    Head(title: L("ลงทะเบียนแล้ว", "It is registered"), sub: L("เหลือเชิญเข้าเซิร์ฟเวอร์", "Now invite it to a server"))
    Txt(L("ลิงก์ของ Discord ต้องใช้ Application ID จากหน้านักพัฒนา", "Discord's link needs the Application ID from its page for developers"), .body, T.text2).padding(.bottom, 14)
    Invite()
    Button(L("ดูบอตทั้งหมด", "All bots")) { pages.draft = Draft(); pages.page = .bots }.buttonStyle(Pill()).padding(.top, 14)
  }
  private func look(_ folder: String) { pages.draft.others = nil; Task { let n = await office.others(in: folder); if pages.draft.folder == folder { pages.draft.others = n } } }
  private func go() {
    let d = pages.draft, token = d.token
    isBusy = true
    Task {
      let id = d.bot?.id ?? (d.folder as NSString).lastPathComponent, b = Bot(id: id, title: d.name.isEmpty ? id : d.name, folder: d.folder)
      let t = await office.act(.register(b, token: token, people: d.people.split { $0 == "," || $0 == " " }.map(String.init)))
      isBusy = false; pages.draft.trouble = t
      if t == nil { pages.draft.token = ""; pages.draft.isDone = true }
    }
  }
  private enum At { case done, now, later }
  private func step(_ n: Int, _ at: At, _ a: String, _ b: String, @ViewBuilder beside: () -> some View, @ViewBuilder _ more: () -> some View) -> some View {
    VStack(spacing: 0) {
      Rectangle().fill(T.line).frame(height: 1)
      HStack(alignment: .top, spacing: 18) {
        ZStack { Circle().fill(at == .done ? T.done : at == .now ? T.accent : T.ink(0.08)); if at == .done { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(T.onText) } else { Text("\(n)").font(Role.strong.font).foregroundStyle(at == .now ? .white : T.text) } }.frame(width: 34, height: 34)
        VStack(alignment: .leading, spacing: 10) { HStack { VStack(alignment: .leading, spacing: 0) { Txt(a, .name, T.text); Txt(b, .body, T.text2) }; Spacer(minLength: 8); beside() }; more() }
      }.padding(.vertical, 16)
    }
  }
}
/// the link that invites a bot, with what it may do: see rooms, write, write in threads and open them, files, read what was said, react
struct Invite: View {
  @State private var id = ""
  static let may: UInt64 = 1 << 10 | 1 << 11 | 1 << 15 | 1 << 16 | 1 << 6 | 1 << 35 | 1 << 38
  static func link(_ id: String) -> URL? { id.range(of: "^[0-9]{15,20}$", options: .regularExpression) == nil ? nil : URL(string: "https://discord.com/oauth2/authorize?client_id=\(id)&scope=bot&permissions=\(may)") }
  var body: some View {
    HStack(spacing: 12) {
      TextField("Application ID", text: $id).textFieldStyle(.plain).font(Role.body.font.monospacedDigit()).padding(.horizontal, 16).frame(height: 42).background(T.well, in: .rect(cornerRadius: 13))
      Button(L("เปิดลิงก์เชิญ", "Open the link")) { if let u = Self.link(id) { Mac.open(u) } }.buttonStyle(Pill(isFirst: true)).disabled(Self.link(id) == nil)
    }
  }
}
