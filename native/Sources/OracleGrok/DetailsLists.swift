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
      let topics = nav.store.topics(of: home.id), shown = all || topics.count <= 7 ? topics[...] : topics.prefix(6)
      VStack(alignment: .leading, spacing: 6) {
        SurfaceTitle(L("เรื่องที่คุย", "Topics"), count: topics.count)
        SurfaceBox {
          ForEach(shown) { t in
            DetailsTopic(nav: nav, topic: t)
          }
          if topics.count > 7 { SurfaceLine(words: all ? L("ย่อ", "Show less") : L("ดูทั้ง \(topics.count) เรื่อง", "Show all \(topics.count)")) { all.toggle() } }
          SurfaceLine(words: L("เรื่องใหม่", "New topic"), symbol: "plus") { nav.newTopic(with: home.id) }.help(L("เริ่มคุยเรื่องใหม่แยกจากแชทหลัก  ⌘T", "A new, separate conversation  ⌘T"))
        }
      }
    } else if chat.kind == .group {
      SurfaceBox { SurfaceLine(words: L("ซ่อนกลุ่มนี้", "Hide this group"), symbol: "eye.slash") { ListModel.shared.hide(chat, nav) }.help(L("เอาออกจากรายชื่อ ข้อความยังอยู่", "Take it off the list. Its messages stay.")) }
    }
  }
}
private struct DetailsTopic: View {
  let nav: Nav, topic: Chat
  var body: some View {
    let line = Say.line(topic), here = nav.chat == topic.id
    HStack(spacing: 0) {
      Button { nav.go(topic.id) } label: {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 1) {
            Txt(Say.name(topic), here || topic.unread ? .button.weight(.semibold) : .button, T.text).lineLimit(1)
            if !line.text.isEmpty { Txt(line.text, .small, line.tone.ink).lineLimit(1) }
          }
          Spacer(minLength: 4)
          if topic.unread { Badge(count: topic.news) } else if here { Txt(L("เปิดอยู่", "Open"), .small, T.text2).fixedSize() } else { Txt(Say.time(topic.at), .small, T.text2).monospacedDigit().fixedSize() }
        }.padding(.leading, 12).padding(.vertical, 6).frame(minHeight: 46)
      }.buttonStyle(SurfacePress())
      Menu { choices } label: { Image(systemName: "ellipsis").font(.system(size: 13)).foregroundStyle(T.text2).frame(width: 30, height: 30).contentShape(Rectangle()) }
        .menuStyle(.button).buttonStyle(SurfacePress(radius: 8)).menuIndicator(.hidden).fixedSize().padding(.horizontal, 4).help(L("เปลี่ยนชื่อ หรือซ่อน", "Rename or hide")).accessibilityLabel(L("เพิ่มเติม: \(Say.name(topic))", "More: \(Say.name(topic))"))
    }.contextMenu { choices }
  }
  @ViewBuilder private var choices: some View {
    Button(L("เปลี่ยนชื่อ…", "Rename…"), systemImage: "pencil") { nav.sheet = .rename(topic.id) }
    Button(topic.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุด", "Pin"), systemImage: "pin") { nav.store.toggle(pin: topic.id) }
    Divider()
    Button(L("ซ่อนจากรายชื่อ", "Hide from the list"), systemImage: "eye.slash") { ListModel.shared.hide(topic, nav) }
  }
}

/// who sits in a group; a click opens the talk with that oracle alone
struct DetailsMembers: View {
  let nav: Nav, group: Chat
  var body: some View {
    // purrbot names a member inside its team, the list may show the same oracle under its own id
    let byBot = Dictionary(nav.store.chats.values.compactMap { c in c.bot.map { ($0, c) } }, uniquingKeysWith: { a, _ in a })
    VStack(alignment: .leading, spacing: 6) {
      SurfaceTitle(L("สมาชิก", "Members"), count: group.members.count)
      SurfaceBox {
        ForEach(group.members) { m in
          if let c = byBot["b:\(group.team ?? "")/\(m.id)"] {
            SurfaceRow(chat: c, sub: c.state.isWorking || c.needsYou ? Say.line(c).text : c.about, tone: c.needsYou ? T.needs : T.text2) { nav.go(c.id) } right: {
              if c.leads { Txt(L("หัวหน้า", "Lead"), .small, T.text2).fixedSize() }
            }.help(L("คุยกับ \(m.name) โดยตรง", "Talk to \(m.name) directly"))
          } else { HStack(spacing: 10) { FaceView(m.face, size: 28); Txt(m.name, .button, T.text).lineLimit(1) }.padding(.horizontal, 12).frame(minHeight: 48) }
        }
      }
    }
  }
}

/// tasks given to this oracle. Only oracles in a team can take one, so the others do not show this at all.
struct DetailsJobs: View {
  let nav: Nav, chat: Chat
  private var worker: Chat? { let c = chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : chat; return c?.bot == nil ? nil : c }
  var body: some View {
    if let worker {
      let jobs = nav.store.jobs(of: worker.id).sorted { $0.created > $1.created }
      VStack(alignment: .leading, spacing: 6) {
        SurfaceTitle(L("งาน", "Tasks"), count: jobs.count)
        SurfaceBox {
          ForEach(jobs.prefix(5)) { j in
            Button { TasksChoice.shared.open = j.id; nav.page = .tasks } label: {
              HStack(spacing: 10) {
                TasksMark(state: j.state).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) { Txt(j.title, .button, T.text).lineLimit(1); Txt(Say.job(j.state), .small, j.state == .failed ? T.danger : T.text2) }
                Spacer(minLength: 4)
                Txt(Say.time(j.ended ?? j.created), .small, T.text2).monospacedDigit().fixedSize()
              }.padding(.leading, 12).padding(.trailing, 10).padding(.vertical, 6).frame(minHeight: 46)
            }.buttonStyle(SurfacePress()).help(L("ดูงานนี้", "See this task"))
          }
          if jobs.count > 5 { SurfaceLine(words: L("ดูทั้ง \(jobs.count) งาน", "All \(jobs.count) tasks")) { nav.page = .tasks } }
          SurfaceLine(words: L("มอบงานใหม่", "New task"), symbol: "plus") { nav.sheet = .newJob(worker.id) }.help(L("ให้ \(Say.name(worker)) ทำแล้วกลับมาบอกผล", "\(Say.name(worker)) does it and reports back"))
        }
      }
    }
  }
}
