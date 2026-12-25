import OracleCore
import OracleKit
import SwiftUI

/// ⌘I: who this is, what it does now, and everything one can set for this chat. The same panel for an oracle, a topic,
/// a team's bot, a group and a session that runs on this Mac; each shows only what it has.
struct DetailsPanel: View {
  let nav: Nav

  var body: some View {
    VStack(spacing: 0) {
      PageHeader(title: L("รายละเอียด", "Details")) { IconButton(symbol: "xmark", words: L("ปิดแผงนี้  ⌘I", "Close this panel  ⌘I")) { nav.panel = nil } }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if let c = nav.current {
            DetailsHead(nav: nav, chat: c)
            if !c.asks.isEmpty { VStack(spacing: 10) { ForEach(c.asks) { AskCard(ask: $0, chat: c, nav: nav, place: .panel) } } }
            DetailsPlan(nav: nav, chat: c)
            if c.kind == .group { DetailsMembers(nav: nav, chat: c) }
            if c.kind == .oracle || c.kind == .topic { DetailsTopics(nav: nav, chat: c) }
            if c.kind != .group { DetailsEngine(nav: nav, chat: c).id(c.id) }
            if c.bot != nil { DetailsJobs(nav: nav, chat: c) }
            DetailsSwitches(nav: nav, chat: c)
          } else { Txt(L("เลือกแชทก่อน แล้วรายละเอียดจะอยู่ตรงนี้", "Pick a chat and its details show here"), .preview, T.text3).frame(maxWidth: .infinity).padding(.top, 60) }
        }.padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 20)
      }.scrollIndicators(.never) // a mouse's wide scroller would push the content aside
    }
  }
}

/// the big face, the name, what it is for, what it does now
private struct DetailsHead: View {
  let nav: Nav, chat: Chat
  @State private var over = false
  /// a topic has its oracle's face; a session's cannot be set
  private var looks: ChatID? { switch chat.kind { case .oracle, .bot: chat.id; case .topic: chat.parent; default: nil } }
  var body: some View {
    VStack(spacing: 8) {
      if let looks {
        Button { nav.sheet = .look(looks) } label: {
          ChatFace(chat: chat, size: 72).overlay(alignment: .bottomTrailing) { Image(systemName: "pencil").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2).frame(width: 24, height: 24).background(T.raised, in: .circle).overlay(Circle().strokeBorder(T.strongLine)).offset(x: 7, y: 5) }
        }.buttonStyle(.plain).hand().help(L("เปลี่ยนรูปหรือสี", "Change the picture or colour")).accessibilityLabel(L("เปลี่ยนรูปหรือสี", "Change the picture or colour"))
      } else { ChatFace(chat: chat, size: 72) }
      VStack(spacing: 2) {
        Txt(Say.name(chat), .empty, T.text).multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        if let about { Txt(about, .preview, T.text3).multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
      }
      StateChip(chat: chat)
    }.frame(maxWidth: .infinity).padding(.top, 8)
  }
  private var about: String? {
    let team = chat.team.flatMap { t in nav.store.teams.first { $0.id == t }?.name }
    return switch chat.kind {
    case .topic: chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") }
    case .group: [L("กลุ่ม \(chat.members.count) oracle", "Group of \(chat.members.count)"), team].compactMap { $0 }.joined(separator: " · ")
    case .session: L("กำลังรันบนเครื่องนี้", "Running on this Mac")
    default: [chat.about, team].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
  }
}

/// the oracle's own to-do list, while there is something left on it
private struct DetailsPlan: View {
  let nav: Nav, chat: Chat
  @State private var all = false
  var body: some View {
    let c = nav.conversation, live = c?.turn?.plan ?? []
    let plan = live.isEmpty ? (c?.messages.last { $0.author == .oracle }?.plan ?? []) : live, done = plan.filter { $0.state == .done }.count
    if !plan.isEmpty, done < plan.count {
      VStack(alignment: .leading, spacing: 6) {
        FactsHead(title: L("แผนตอนนี้", "Plan")) { Txt(L("เสร็จ \(done) จาก \(plan.count)", "\(done) of \(plan.count) done"), .small, T.text3) }
        Facts {
          ForEach(plan.prefix(all ? plan.count : 6)) { t in
            PlanLine(todo: t, busy: chat.state.isWorking).padding(.horizontal, 12).padding(.vertical, 6)
          }
        }
        if plan.count > 6 { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด", "Show all")) { all.toggle() }.buttonStyle(SoftButton(height: 24)) }
      }
    }
  }
}

private struct DetailsMembers: View {
  let nav: Nav, chat: Chat
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      FactsHead(title: L("อยู่ในกลุ่มนี้", "In this group"), count: chat.members.count)
      Facts {
        ForEach(chat.members) { m in
          if let c = find(m) { WhoRow(nav: nav, chat: c, line: c.state.isWorking || c.needsYou ? Say.line(c).text : c.about ?? Say.state(c), ink: c.needsYou ? T.needsText : T.text3, lead: c.leads) { if c.state.isWorking { BusyDots(face: c.face) } } }
          else { HStack(spacing: 10) { FaceView(m.face, size: 32, corner: Face.soft); Txt(m.name, .preview, T.text) }.padding(.horizontal, 12).padding(.vertical, 6) }
        }
      }
    }
  }
  /// the member's own chat: a bot of the team, or the oracle that is this bot
  private func find(_ m: Member) -> Chat? {
    guard let t = chat.team else { return nil }
    let team = nav.store.bots(of: t)
    return team.first { $0.bot == "b:\(t)/\(m.id)" } ?? team.first { $0.name == m.name }
  }
}
