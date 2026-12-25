import OracleCore
import OracleKit
import SwiftUI

/// an oracle's topics: open, rename, hide, and a new one
struct DetailsTopics: View {
  let chat: Chat, nav: Nav
  @State private var all = false
  /// the topic that was just hidden: it can come back right here
  @State private var gone: (id: ChatID, name: String)?
  var body: some View {
    let topics = nav.store.topics(of: chat.id), cut = topics.count > 7 && !all
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("เรื่อง", "Topics") + (topics.isEmpty ? "" : " \(topics.count)")) {
        if topics.count > 7 { DetailsMore(all ? L("ย่อ", "Less") : L("ดูทั้งหมด", "Show all")) { all.toggle() } }
        RoundButton(symbol: "plus", words: L("เรื่องใหม่ ⌘T", "New topic ⌘T"), size: 24) { nav.newTopic(with: chat.id) }
      }
      if topics.isEmpty { DetailsNone(words: L("ยังไม่มีเรื่องแยก กด + เพื่อเริ่มแชทใหม่กับ \(chat.name)", "No topics yet. Press + for another chat with \(chat.name).")) }
      else { DetailsRows(cut ? Array(topics.prefix(6)) : topics) { _, t in row(t) } }
      if let g = gone {
        HStack(spacing: 8) { Txt(L("ซ่อน “\(g.name)” แล้ว", "“\(g.name)” is hidden"), .small, T.text2).lineLimit(1); Spacer(minLength: 0); DetailsMore(L("เอากลับ", "Undo")) { nav.store.unhide(g.id); gone = nil } }.padding(.leading, 12).padding(.top, 2)
      }
    }
  }
  private func row(_ t: Chat) -> some View {
    HStack(spacing: 0) {
      Button { nav.go(t.id) } label: {
        HStack(spacing: 8) {
          Txt(Say.name(t), Role(13, t.unread ? .semibold : .medium, line: 18, thai: 20), T.text).lineLimit(1)
          Spacer(minLength: 0)
          if t.needsYou { Circle().fill(T.needs).frame(width: 8, height: 8).accessibilityLabel(L("รอคุณ", "Waits for you")) }
          else if t.state.isWorking { SpinArc(Tint.of(t.face).name).frame(width: 12, height: 12) }
          else if t.unread { Circle().fill(T.accent).frame(width: 8, height: 8).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
          Txt(Say.time(t.at), .time, T.text3).fixedSize()
        }.padding(.leading, 12).padding(.vertical, 6).padding(.trailing, 4).frame(minHeight: 40)
      }.buttonStyle(DetailsPress()).help(L("เปิดเรื่องนี้", "Open this topic"))
      Image(systemName: "ellipsis").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2).frame(width: 28, height: 28)
        .opensMenu(L("เพิ่มเติมสำหรับ \(Say.name(t))", "More for \(Say.name(t))"), L("เปลี่ยนชื่อ หรือซ่อน", "Rename or hide")) { actions(t) }.padding(.trailing, 6)
    }.contextMenu { actions(t) }
  }
  @ViewBuilder private func actions(_ t: Chat) -> some View {
    Button(L("เปลี่ยนชื่อ…", "Rename…")) { nav.sheet = .rename(t.id) }
    Button(L("ซ่อนจากรายชื่อ", "Hide from the list")) { gone = (t.id, Say.name(t)); nav.store.hide(t.id) }
  }
}

/// one quiet line where a list would be
struct DetailsNone: View {
  let words: String
  var body: some View { Txt(words, .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.035), in: .rect(cornerRadius: 12, style: .continuous)) }
}

/// the tasks of a team's oracle, what is open first
struct DetailsJobs: View {
  let chat: Chat, nav: Nav
  var body: some View {
    let jobs = nav.store.jobs(of: chat.id).sorted(by: TasksState.before)
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("งาน", "Tasks") + (jobs.isEmpty ? "" : " \(jobs.count)")) {
        if jobs.count > 5 { DetailsMore(L("ดูทั้งหมด", "Show all")) { nav.page = .tasks } }
        RoundButton(symbol: "plus", words: L("มอบงานใหม่ ⇧⌘T", "New task ⇧⌘T"), size: 24) { nav.sheet = .newJob(chat.id) }
      }
      if jobs.isEmpty { DetailsNone(words: L("ยังไม่มีงาน กด + เพื่อมอบงานให้ \(chat.name)", "No tasks yet. Press + to give \(chat.name) one.")) }
      else {
        DetailsRows(Array(jobs.prefix(5))) { _, j in
          Button { TasksState.shared.show(j); nav.page = .tasks } label: {
            HStack(spacing: 8) {
              TasksMark(state: j.state, size: 16)
              Txt(j.title, .body, T.text).lineLimit(1)
              Spacer(minLength: 0)
              Txt(Say.job(j.state), .small, j.state == .failed ? T.danger : T.text2).fixedSize()
            }.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 40)
          }.buttonStyle(DetailsPress()).help(j.title)
        }
      }
    }
  }
}

/// who sits in a group; each opens its own chat
struct DetailsMembers: View {
  let chat: Chat, nav: Nav
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("ในกลุ่มนี้", "In this group"))
      DetailsRows(chat.members) { _, m in
        // the room knows its members by their team names; the chat may be an oracle of the list
        let own = nav.store.chats.values.first { $0.bot == "b:\(chat.team ?? "")/\(m.id)" }
        Button { if let own { nav.go(own.id) } } label: {
          HStack(spacing: 10) {
            if let own { RowFace(chat: own, size: 28, ground: T.sheet) } else { FaceView(m.face, size: 28) }
            VStack(alignment: .leading, spacing: 0) {
              Txt(m.name, .name, T.text).lineLimit(1)
              if let a = own?.about { Txt(a, .small, T.text2).lineLimit(1) }
            }
            Spacer(minLength: 0)
            if own?.leads == true { Txt(L("หัวหน้า", "Lead"), .small, T.text2).padding(.horizontal, 8).frame(minHeight: 20).background(T.ink(0.06), in: .capsule) }
            if own != nil { Chevron(open: false) }
          }.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 48)
        }.buttonStyle(DetailsPress()).disabled(own == nil).help(L("คุยกับ \(m.name) สองคน", "Talk to \(m.name) alone"))
      }
    }
  }
}

/// take a topic or a group off the list
struct DetailsHide: View {
  let chat: Chat, nav: Nav
  var body: some View {
    HStack {
      Spacer()
      Button {
        let next = chat.parent
        nav.store.hide(chat.id)
        nav.go(next ?? nav.store.recent.first?.id)
      } label: { Label(chat.kind == .group ? L("ซ่อนกลุ่มนี้จากรายชื่อ", "Hide this group") : L("ซ่อนเรื่องนี้จากรายชื่อ", "Hide this topic"), systemImage: "eye.slash") }
        .buttonStyle(Pill(height: 28)).help(L("ข้อความเดิมยังอยู่ใน purrbot", "Its messages stay in purrbot"))
      Spacer()
    }
  }
}
