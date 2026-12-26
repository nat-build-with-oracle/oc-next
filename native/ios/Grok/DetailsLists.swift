import OracleCore
import OracleKit
import SwiftUI

/// the separate conversations with one oracle, and a new one
struct DetailsTopics: View {
  let nav: Nav, chat: Chat
  @State private var all = false
  private var home: Chat? { chat.kind == .oracle ? chat : chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View {
    if let home {
      let topics = nav.store.topics(of: home.id), long = topics.count > 6
      SheetPart(L("เรื่องที่คุย", "Topics"), count: topics.count) {
        ForEach(all || !long ? topics : Array(topics.prefix(5))) { DetailsTopic(nav: nav, topic: $0) }
        if long { ActLine(all ? L("ย่อ", "Show less") : L("ดูทั้ง \(topics.count) เรื่อง", "Show all \(topics.count)"), all ? "chevron.up" : "chevron.down") { all.toggle() } }
        ActLine(L("เรื่องใหม่", "New topic"), "plus") { nav.newTopic(with: home.id) }.mark(.newTopic)
      }
    }
  }
}
private struct DetailsTopic: View {
  let nav: Nav, topic: Chat
  var body: some View {
    let line = Say.line(topic), here = nav.chat == topic.id
    Button { nav.go(topic.id) } label: {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 0) {
          Txt(Say.name(topic), .row.weight(topic.unread || here ? .semibold : .regular), T.text).few()
          if !line.text.isEmpty { Txt(line.text, .preview, line.tone == .needs ? T.needs : line.tone == .failed ? T.danger : T.text2).few() }
        }
        Spacer(minLength: 4)
        if topic.unread { Badge(count: topic.news) } else { Txt(here ? L("เปิดอยู่", "Open") : Say.time(topic.at), .small, T.text2).monospacedDigit().fixedSize() }
      }.padding(.vertical, 8).frame(minHeight: 56)
    }.buttonStyle(RowPress()).contextMenu { RowMenu(chat: topic, nav: nav) }.accessibilityElement(children: .combine).accessibilityAddTraits(here ? .isSelected : [])
  }
}

/// who sits in a group; a tap opens the talk with that oracle alone
struct DetailsMembers: View {
  let nav: Nav, group: Chat
  var body: some View {
    // purrbot names a member inside its team, the list may show the same oracle under its own id
    let byBot = Dictionary(nav.store.chats.values.compactMap { c in c.bot.map { ($0, c) } }, uniquingKeysWith: { a, _ in a }), speaks = nav.store.conversation(group.id).turn?.name
    SheetPart(L("สมาชิก", "Members"), count: group.members.count) {
      ForEach(group.members) { m in
        if let c = byBot["b:\(group.team ?? "")/\(m.id)"] {
          ChatLine(c, c.work(speaks == m.name ? L("กำลังตอบในกลุ่มนี้", "Answering in this group") : c.state.isWorking || c.needsYou ? Say.line(c).text : c.about) ?? "", color: c.needsYou ? T.needs : T.text2) { nav.go(c.id) } right: {}
        } else { HStack(spacing: 12) { FaceView(m.face, size: 36).frame(width: 40); Txt(m.name, .row.weight(.medium), T.text).few() }.frame(minHeight: 60) }
      }
    }
  }
}

/// tasks given to this oracle. Only oracles in a team can take one, so the others do not show this at all
struct DetailsJobs: View {
  let nav: Nav, chat: Chat
  private var worker: Chat? { let c = chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : chat; return c?.bot == nil ? nil : c }
  var body: some View {
    if let worker {
      let jobs = nav.store.jobs(of: worker.id).sorted { $0.created > $1.created }
      SheetPart(L("งาน", "Tasks"), count: jobs.count) {
        ForEach(jobs.prefix(4)) { j in
          Button { TaskChoice.shared.open = j.id; nav.page = .tasks } label: {
            HStack(spacing: 12) {
              TaskMark(state: j.state)
              VStack(alignment: .leading, spacing: 0) { Txt(j.title, .row, T.text).few(); Txt(Say.job(j.state), .preview, j.state == .failed ? T.danger : T.text2) }
              Spacer(minLength: 4)
              Txt(Say.time(j.ended ?? j.created), .small, T.text2).monospacedDigit().fixedSize()
            }.padding(.vertical, 8).frame(minHeight: 56)
          }.buttonStyle(RowPress()).accessibilityElement(children: .combine)
        }
        if jobs.count > 4 { ActLine(L("ดูทั้ง \(jobs.count) งาน", "All \(jobs.count) tasks"), "checklist") { nav.page = .tasks } }
        ActLine(L("มอบงานใหม่", "New task"), "plus") { nav.sheet = .newJob(worker.id) }
      }
    }
  }
}
