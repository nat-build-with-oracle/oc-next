import OracleKit
import SwiftUI

/// what is filled in so far. The token leaves it as soon as it was handed on, and when the page is left
/// bot: one that is there already
struct Draft {
  var bot: Bot?, name = "", folder = "", token = "", people = "", isAlone = false, others: Int?, trouble: String?, isDone = false
  init(bot: Bot? = nil) { self.bot = bot; if let bot { (name, folder) = (bot.title, bot.folder) } }
}

/// step by step, all of them seen at once. Discord's own words for its pages and buttons stay English: there they are
struct RegisterPage: View {
  let office: PostOffice, pages: Pages
  @State private var isBusy = false
  private static let developers = URL(string: "https://discord.com/developers/applications")!
  private var isOff: Bool { office.trouble == "off" }
  var body: some View { if pages.draft.isDone { done } else if let b = pages.draft.bot { another(b) } else { new } }

  // ── a new bot ──
  @ViewBuilder private var new: some View {
    @Bindable var pages = pages
    let d = pages.draft, homes = office.homes, isTwo = d.isAlone && !d.token.isEmpty && !d.folder.isEmpty
    Head(title: d.folder.isEmpty ? L("ลงทะเบียนบอต", "Register a bot") : L("ลงทะเบียนบอตของ \(d.name)", "Register a bot for \(d.name)"), sub: homes.isEmpty ? L("ไม่พบ oracle ที่ยังไม่มีบอตในเครื่องนี้ เปิด oracle ขึ้นมาก่อน แล้วชื่อจะขึ้นตรงนี้", "No oracle without a bot was found on this Mac. Open one, and its name appears here") : d.folder.isEmpty ? L("บอตนี้เป็นของใคร", "Whose bot is it?") : L("4 ขั้น", "4 steps"))
    if !homes.isEmpty {
      FlowRow(spacing: 8) { ForEach(homes, id: \.folder) { h in Button(h.name) { choose(h) }.buttonStyle(Pill(isFirst: h.folder == d.folder, isSmall: true)).accessibilityAddTraits(h.folder == d.folder ? .isSelected : []) } }.padding(.bottom, 20)
    }
    step(1, d.token.isEmpty ? .now : .done, L("สร้างบอตในหน้านักพัฒนาของ Discord", "Make the bot on Discord's page for developers"), L("กด Create App แล้วไปหน้า Bot เปิด Message Content ตรง Privileged Gateway Intents", "Create App, then the page Bot: switch on Message Content under Privileged Gateway Intents"), beside: { Button(L("เปิดหน้านั้น", "Open the page")) { Mac.open(Self.developers) }.buttonStyle(Pill(isSmall: true)) }) { EmptyView() }
    step(2, isTwo ? .done : d.token.isEmpty ? .later : .now, L("วางโทเคน", "Paste the token"), isTwo ? L("เก็บไว้ใน Keychain ของเครื่องนี้ที่เดียว", "It stays in this Mac's Keychain only") : L("หน้า Bot กด Reset Token แล้วก๊อปทันที Discord ให้ดูครั้งเดียว", "On the page Bot press Reset Token and copy it at once: Discord shows it only once"), beside: { if isTwo { Button(L("แก้", "Change")) { pages.draft.isAlone = false }.buttonStyle(Pill(isSmall: true)) } }) {
      if !isTwo {
        token
        if let n = d.others, n > 0 { Txt(L("มีปลั๊กอิน Discord ทำงานอยู่ในโฟลเดอร์ของตัวนี้ ปิดก่อน แล้วกดอีกที", "A Discord plugin runs in its folder already: end that one first, then press again"), .strong, T.danger).fixedSize(horizontal: false, vertical: true) }
        else { Txt(L("บอตนี้ต่ออยู่ที่อื่นด้วยหรือเปล่า ถ้าใช่จะตอบซ้ำสองครั้ง", "Does this bot run somewhere else, too? Then it answers twice"), .strong, T.needs).fixedSize(horizontal: false, vertical: true) }
        if !d.token.isEmpty, d.folder.isEmpty, !homes.isEmpty { Txt(L("เลือกข้างบนก่อนว่าบอตนี้เป็นของใคร", "Choose above whose bot it is"), .body, T.text2) }
        Button(L("ไม่ได้ต่อที่อื่น ไปต่อ", "Nowhere else, go on")) { goOn() }.buttonStyle(Pill(isFirst: true)).disabled(d.token.isEmpty || d.folder.isEmpty || isBusy || isOff)
      }
    }
    step(3, isTwo ? .now : .later, L("ใครคุยกับบอตนี้ได้", "Who may write to it"), L("เริ่มจากคุณคนเดียว", "You alone, to begin with"), beside: { EmptyView() }) {
      if isTwo {
        TextField("", text: $pages.draft.people, prompt: Text(L("เลขผู้ใช้ Discord ของคุณ", "Your user number in Discord")).foregroundStyle(T.text3)).font(Role.body.font.monospacedDigit()).modifier(Well(isNow: true)).accessibilityLabel(L("เลขผู้ใช้ Discord ของคุณ", "Your user number in Discord")).onSubmit { if isReady { go() } }
        Txt(L("ใน Discord เปิด User Settings → Advanced → Developer Mode แล้วคลิกขวาที่ชื่อตัวเอง เลือก Copy User ID", "In Discord: User Settings, Advanced, switch on Developer Mode. Then right-click yourself, Copy User ID"), .body, T.text2).fixedSize(horizontal: false, vertical: true)
        if !d.people.isEmpty, !isPeople(d.people) { Txt(Words.trouble("people"), .strong, T.needs) }
        trouble
        Button(isBusy ? L("กำลังลงทะเบียน…", "Registering…") : L("ลงทะเบียน", "Register")) { go() }.buttonStyle(Pill(isFirst: true)).disabled(!isReady)
      }
    }
    step(4, .later, L("เชิญบอตเข้าเซิร์ฟเวอร์", "Invite it to a server"), L("ลิงก์ขอสิทธิ์เท่าที่ต้องใช้", "A link that asks only for what it needs"), beside: { EmptyView() }) { EmptyView() }
  }
  @ViewBuilder private var token: some View {
    @Bindable var pages = pages
    SecureField(L("วางโทเคนตรงนี้", "Paste the token here"), text: $pages.draft.token).font(Role.sub.font).modifier(Well(isNow: true)).accessibilityLabel(L("โทเคนของบอต", "The bot's token")).disabled(isOff)
    if let t = pages.draft.trouble, ["token", "twice"].contains(t) { Txt(Words.trouble(t), .strong, T.danger).fixedSize(horizontal: false, vertical: true) }
    Txt(L("เก็บไว้ใน Keychain ของเครื่องนี้ที่เดียว", "It stays in this Mac's Keychain only"), .body, T.text2)
  }
  @ViewBuilder private var trouble: some View { if let t = pages.draft.trouble, !["token", "twice"].contains(t) { Txt(Words.trouble(t), .strong, T.danger).fixedSize(horizontal: false, vertical: true) } }

  // ── another token for one that is there: who may write to it, and its rules, are not touched ──
  @ViewBuilder private func another(_ b: Bot) -> some View {
    Head(title: L("โทเคนใหม่ของ \(b.title)", "New token for \(b.title)"), sub: L("คนที่คุยได้และกติกายังเหมือนเดิม", "Who may write to it and its rules stay as they are"))
    step(1, pages.draft.token.isEmpty ? .now : .done, L("ขอโทเคนใหม่ที่ Discord", "Get a new one from Discord"), L("เลือกแอปของบอตนี้ หน้า Bot กด Reset Token ตัวเก่าจะใช้ไม่ได้อีก", "Choose the app of this bot, then on the page Bot press Reset Token. The old one is of no use after that"), beside: { Button(L("เปิดหน้านั้น", "Open the page")) { Mac.open(Self.developers) }.buttonStyle(Pill(isSmall: true)) }) { EmptyView() }
    step(2, pages.draft.token.isEmpty ? .later : .now, L("วางโทเคน", "Paste the token"), L("ก๊อปทันที Discord ให้ดูครั้งเดียว", "Copy it at once: Discord shows it only once"), beside: { EmptyView() }) {
      token
      trouble
      HStack(spacing: 10) {
        Button(isBusy ? L("กำลังต่อใหม่…", "Connecting…") : L("ใช้โทเคนนี้", "Use this token")) { use(b) }.buttonStyle(Pill(isFirst: true)).disabled(pages.draft.token.isEmpty || isBusy || isOff)
        Button(L("ไม่เปลี่ยนแล้ว", "Leave it")) { pages.page = .bots }.buttonStyle(Pill())
      }
    }
  }

  // ── registered: two things that only the person can do ──
  @ViewBuilder private var done: some View {
    let d = pages.draft, line = "\"Bash(\(office.command) answer:*)\""
    Head(title: d.bot.map { L("เชิญ \($0.title)", "Invite \($0.title)") } ?? L("ลงทะเบียนแล้ว", "It is registered"), sub: L("เหลือสองอย่างที่คุณต้องทำเอง", "Two things are left for you"))
    step(1, .now, L("เชิญบอตเข้าเซิร์ฟเวอร์", "Invite it to a server"), L("คุณต้องมีสิทธิ์ Manage Server ที่นั่น", "You need Manage Server there"), beside: { EmptyView() }) {
      Invite()
      Txt(L("Application ID อยู่ในหน้า General Information ของแอปใน Discord", "The Application ID stands on the page General Information of the app at Discord"), .body, T.text2).fixedSize(horizontal: false, vertical: true)
    }
    step(2, .now, L("ให้ตอบได้เลย ไม่ต้องถามคุณทุกครั้ง", "Let it answer without asking you"), L("ใส่บรรทัดนี้ใน permissions.allow ของไฟล์ .claude/settings.local.json ในโฟลเดอร์ของตัวนี้", "Put this line into permissions.allow in .claude/settings.local.json in its folder"), beside: { EmptyView() }) {
      Text(line).font(.system(size: 13.5, design: .monospaced)).foregroundStyle(T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 13).background(T.well, in: .rect(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(T.line, lineWidth: 1))
      Copy(words: line)
    }
    Button(L("ดูบอตทั้งหมด", "All bots")) { pages.draft = Draft(); pages.page = .bots }.buttonStyle(Pill()).padding(.leading, 52).padding(.top, 4)
  }

  // ── what the buttons do ──
  private func choose(_ h: (name: String, folder: String)) {
    pages.draft.folder = h.folder; pages.draft.name = h.name; pages.draft.isAlone = false; pages.draft.trouble = nil; pages.draft.others = nil
    Task { let n = await office.others(in: h.folder); if pages.draft.folder == h.folder { pages.draft.others = n } }
  }
  /// (looked at anew: the person may just have ended the other one)
  private func goOn() {
    let f = pages.draft.folder
    isBusy = true
    Task { let n = await office.others(in: f); isBusy = false; if pages.draft.folder == f { pages.draft.others = n; pages.draft.isAlone = n == 0; pages.draft.trouble = nil } }
  }
  private func people(_ s: String) -> [String] { s.split { $0 == "," || $0.isWhitespace }.map(String.init) }
  /// (Discord's numbers have 17 letters and more, those of its first days a few less)
  private func isPeople(_ s: String) -> Bool { let all = people(s); return !all.isEmpty && all.allSatisfy { $0.range(of: "^[0-9]{15,20}$", options: .regularExpression) != nil } }
  private var isReady: Bool { let d = pages.draft; return !isBusy && !isOff && d.isAlone && !d.token.isEmpty && !d.folder.isEmpty && isPeople(d.people) }
  private func go() {
    let d = pages.draft
    hand { await office.act(.register(Bot(id: "", title: d.name, folder: d.folder), token: d.token, people: people(d.people))) } then: { pages.draft.isDone = true }
  }
  private func use(_ b: Bot) { let t = pages.draft.token; hand { await office.act(.token(b.id, t)) } then: { pages.page = .bots } }
  private func hand(_ what: @escaping () async -> String?, then: @escaping () -> Void) {
    isBusy = true
    Task {
      let t = await what()
      isBusy = false; pages.draft.trouble = t
      if t == nil { pages.draft.token = ""; then() } else if let t, ["token", "twice"].contains(t) { pages.draft.isAlone = false }
    }
  }
  private enum At { case done, now, later }
  private func step(_ n: Int, _ at: At, _ a: String, _ b: String, @ViewBuilder beside: () -> some View, @ViewBuilder _ more: () -> some View) -> some View {
    VStack(spacing: 0) {
      Rectangle().fill(T.line).frame(height: 1)
      HStack(alignment: .top, spacing: 18) {
        ZStack { Circle().fill(at == .done ? T.done : at == .now ? T.accent : T.ink(0.08)); if at == .done { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(T.onText) } else { Text("\(n)").font(Role.strong.font).foregroundStyle(at == .now ? .white : T.text) } }.frame(width: 34, height: 34)
        VStack(alignment: .leading, spacing: 10) { HStack { VStack(alignment: .leading, spacing: 0) { Txt(a, .name, T.text); Txt(b, .body, T.text2) }.fixedSize(horizontal: false, vertical: true); Spacer(minLength: 8); beside() }; more() }
      }.padding(.vertical, 16)
    }
  }
}
/// says for a moment that it was done
struct Copy: View {
  let words: String
  @State private var isDone = false
  var body: some View {
    Button(isDone ? L("ก๊อปแล้ว", "Copied") : L("ก๊อป", "Copy")) { Mac.copy(words); isDone = true; Task { try? await Task.sleep(for: .seconds(2)); isDone = false } }.buttonStyle(Pill(isSmall: true))
  }
}
/// the link that invites a bot, with what it may do: see rooms, write, write in threads and open them, files, read what was said, react
struct Invite: View {
  @State private var id = ""
  static let may: UInt64 = 1 << 10 | 1 << 11 | 1 << 15 | 1 << 16 | 1 << 6 | 1 << 35 | 1 << 38
  static func link(_ id: String) -> URL? { let id = id.trimmingCharacters(in: .whitespaces); return id.range(of: "^[0-9]{15,20}$", options: .regularExpression) == nil ? nil : URL(string: "https://discord.com/oauth2/authorize?client_id=\(id)&scope=bot&permissions=\(may)") }
  var body: some View {
    HStack(spacing: 12) {
      TextField("", text: $id, prompt: Text("Application ID").foregroundStyle(T.text3)).font(Role.body.font.monospacedDigit()).modifier(Well()).accessibilityLabel("Application ID")
      Button(L("เปิดลิงก์เชิญ", "Open the link")) { if let u = Self.link(id) { Mac.open(u) } }.buttonStyle(Pill(isFirst: true)).disabled(Self.link(id) == nil)
    }
  }
}
