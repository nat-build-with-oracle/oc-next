import OracleCore
import OracleKit
import SwiftUI

/// Who this is, what it does now, and everything one can set for this chat: a sheet, or a column where there is room. The
/// same page for an oracle, a topic, a team's bot, a group and a session on the computer; each shows only what it has.
struct DetailsView: View {
  let nav: Nav, close: () -> Void
  var body: some View {
    NavigationStack {
      ScrollView {
        if let c = nav.current {
          VStack(alignment: .leading, spacing: 20) {
            DetailsHead(nav: nav, chat: c)
            DetailsDeeds(nav: nav, chat: c)
            DetailsPlan(nav: nav, chat: c)
            if c.kind == .group { DetailsMembers(nav: nav, chat: c) }
            if c.kind == .oracle || c.kind == .topic { DetailsTopics(nav: nav, chat: c) }
            if c.kind != .group { DetailsEngine(nav: nav, chat: c) }
            if c.bot != nil { DetailsJobs(nav: nav, chat: c) }
            DetailsSwitches(nav: nav, chat: c)
          }.page()
        }
      }
      .background(T.page).navigationTitle(L("รายละเอียด", "Details")).navigationBarTitleDisplayMode(.inline).closes(close)
    }
  }
}

/// the big face, the name, what it is for, what it does now
private struct DetailsHead: View {
  let nav: Nav, chat: Chat
  /// a topic has its oracle's face; a session's cannot be set
  private var looks: ChatID? { switch chat.kind { case .oracle, .bot: chat.id; case .topic: chat.parent; default: nil } }
  var body: some View {
    VStack(spacing: 8) {
      if let looks {
        Button { nav.sheet = .look(looks) } label: {
          ChatFace(chat: chat, size: 88).overlay(alignment: .bottomTrailing) { Image(systemName: "paintpalette.fill").font(.system(size: 13)).foregroundStyle(T.text2).frame(width: 30, height: 30).background(T.raised, in: .circle).overlay(Circle().strokeBorder(T.strongLine)).offset(x: 8, y: 6) }
        }.buttonStyle(.plain).accessibilityLabel(L("เปลี่ยนรูปหรือสี", "Change the picture or colour"))
      } else { ChatFace(chat: chat, size: 88) }
      VStack(spacing: 0) {
        Txt(Say.name(chat), .empty, T.text).textSelection(.enabled).accessibilityAddTraits(.isHeader)
        if !about.isEmpty { Txt(about, .preview, T.text3) }
      }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
      // a group is never asleep: with nobody at work there is nothing to say
      if chat.kind != .group || chat.state.isWorking || chat.needsYou || chat.state == .failed { StateChip(chat: chat) }
    }.frame(maxWidth: .infinity)
  }
  private var about: String {
    let team = Who.team(chat, nav.store)
    return switch chat.kind {
    case .group: [L("กลุ่ม \(chat.members.count) oracle", "Group of \(chat.members.count)"), team ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    case .session: Say.runningHere
    case .topic: RowWords.about(chat, nav.store)
    default: [chat.about ?? "", team ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
  }
}

/// what one comes here for most, as large buttons side by side
private struct DetailsDeeds: View {
  let nav: Nav, chat: Chat
  /// the search opens when the sheet has gone: iOS gives the cursor back to the text field then, and what one types would land there
  @State private var finds = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let all = reader.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
    all {
      deed(L("ค้นหา", "Find"), "magnifyingglass") { if nav.panelIsLayer { finds = true; leave() } else { nav.find = "" } }
      if chat.kind == .oracle || chat.kind == .topic { deed(L("เรื่องใหม่", "New topic"), "plus.bubble") { leave(); nav.newTopic(with: chat.id) } }
      if chat.bot != nil { deed(L("มอบงาน", "New task"), "checklist") { nav.sheet = .newJob(chat.id) } }
      deed(chat.muted ? L("เปิดเสียง", "Unmute") : L("ปิดเสียง", "Mute"), chat.muted ? "bell.slash.fill" : "bell") { nav.store.toggle(mute: chat.id) }
    }.onDisappear { if finds { nav.find = "" } }
  }
  private func deed(_ words: String, _ symbol: String, _ run: @escaping () -> Void) -> some View {
    Button(action: run) {
      VStack(spacing: 4) { Icon(symbol, 19, T.accentText).frame(minHeight: 24); Txt(words, .small.weight(.medium), T.text).lineLimit(1).minimumScaleFactor(0.8) }.padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 64).card(R.row)
    }.buttonStyle(PressStyle())
  }
  /// a sheet gives way to what happens in the chat behind it
  private func leave() { if nav.panelIsLayer { nav.panel = nil } }
}

/// the oracle's own to-do list, while there is something left on it
private struct DetailsPlan: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let c = nav.conversation, live = c?.turn?.plan ?? [], plan = live.isEmpty ? c?.messages.last { $0.author == .oracle }?.plan ?? [] : live, done = plan.filter { $0.state == .done }.count
    if done < plan.count {
      Part(title: L("แผนตอนนี้", "Plan")) { PlanLines(plan: plan, busy: chat.state.isWorking).padding(16) } end: { Txt(L("เสร็จ \(done) จาก \(plan.count)", "\(done) of \(plan.count) done"), .small, T.text3) }
    }
  }
}

private struct DetailsMembers: View {
  let nav: Nav, chat: Chat
  var body: some View {
    Part(L("อยู่ในกลุ่มนี้", "In this group"), count: chat.members.count) {
      ForEach(chat.members) { m in
        if let c = own(m) { WhoRow(nav: nav, chat: c, line: c.state.isWorking || c.needsYou ? Say.line(c).text : c.about ?? Say.state(c), ink: c.needsYou ? T.needsText : T.text3, lead: c.leads) { WorkClock(chat: c) } }
        else { HStack(spacing: 12) { FaceView(m.face, size: 40, corner: Face.soft); Txt(m.name, .body, T.text) }.padding(.horizontal, 14).padding(.vertical, 8) }
      }
    }
  }
  /// the member's own chat: a bot of the team, or the oracle that is this bot
  private func own(_ m: Member) -> Chat? {
    guard let t = chat.team else { return nil }
    let team = nav.store.bots(of: t)
    return team.first { $0.bot == "b:\(t)/\(m.id)" } ?? team.first { $0.name == m.name }
  }
}

/// separate chats with the same oracle: go there, start one, or hold one for more
private struct DetailsTopics: View {
  let nav: Nav, chat: Chat
  @State private var all = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let home = chat.parent ?? chat.id, topics = nav.store.topics(of: home)
    Part(L("เรื่องที่คุยแยกไว้", "Topics"), count: topics.count) {
      if chat.kind == .topic, let o = nav.store.chat(home) { row(o, L("แชทหลัก", "Main chat")) }
      ForEach(all ? topics : Array(topics.prefix(5))) { row($0, Say.name($0)) }
      if topics.count > 5 { DoRow(label: all ? L("ย่อ", "Show less") : L("อีก \(topics.count - 5) เรื่อง", "\(topics.count - 5) more"), symbol: all ? "chevron.up" : "chevron.down") { all.toggle() } }
      DoRow(label: L("เรื่องใหม่", "New topic"), symbol: "plus.bubble", more: topics.isEmpty ? L("แชทแยกกับ oracle ตัวเดิม เริ่มจากศูนย์", "A separate chat with the same oracle, from a clean start") : nil) { if nav.panelIsLayer { nav.panel = nil }; nav.newTopic(with: home) }
    }
  }
  private func row(_ c: Chat, _ name: String) -> some View {
    let on = c.id == chat.id, news = c.needsYou || c.unread || c.state.isWorking || c.state == .failed, isBig = reader.isAccessibilitySize
    let when = Txt(Say.time(c.at), .small, T.text3).monospacedDigit().fixedSize()
    return Button { nav.go(c.id) } label: {
      HStack(spacing: 12) {
        Icon("bubble.left", 16, T.text3).frame(minWidth: 24)
        VStack(alignment: .leading, spacing: 0) {
          Txt(name, on ? .body.weight(.semibold) : .body, T.text).lines(2).multilineTextAlignment(.leading)
          if isBig, !on, !news { when }
        }
        Spacer(minLength: 4)
        if on { Icon("checkmark", 14, T.accentText, .semibold) } else if news { TopicMark(chat: c) } else if !isBig { when }
      }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52)
    }.buttonStyle(PressStyle(radius: 0)).contextMenu { RowMenu(nav: nav, chat: c) }.accessibilityAddTraits(on ? .isSelected : [])
  }
}
