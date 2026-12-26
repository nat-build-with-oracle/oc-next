import OracleCore
import OracleKit
import SwiftUI

/// separate chats with the same oracle: go there, start one, rename, take off the list
struct DetailsTopics: View {
  let nav: Nav, chat: Chat
  @State private var all = false
  var body: some View {
    let home = chat.parent ?? chat.id, topics = nav.store.topics(of: home)
    VStack(alignment: .leading, spacing: 6) {
      FactsHead(title: L("เรื่องที่คุยแยกไว้", "Topics"), count: topics.isEmpty ? nil : topics.count) { IconButton(symbol: "plus", words: L("เรื่องใหม่  ⌘T", "New topic  ⌘T"), size: 24) { nav.newTopic(with: home) } }
      Facts {
        if chat.kind == .topic, let o = nav.store.chat(home) { row(o, L("แชทหลัก", "Main chat")) }
        ForEach(topics.prefix(all ? topics.count : 5)) { row($0, Say.name($0)) }
        if topics.isEmpty { FactButton(label: L("เริ่มเรื่องใหม่", "Start a new topic"), symbol: "plus.bubble", hint: "⌘T") { nav.newTopic(with: home) } }
        if topics.count > 5 { FactButton(label: all ? L("ย่อ", "Show less") : L("อีก \(topics.count - 5) เรื่อง", "\(topics.count - 5) more"), symbol: all ? "chevron.up" : "chevron.down") { all.toggle() } }
      }
    }
  }
  private func row(_ c: Chat, _ name: String) -> some View {
    HStack(spacing: 0) {
      Button { nav.go(c.id) } label: {
        HStack(spacing: 8) {
          Txt(name, Role.preview.weight(c.id == chat.id ? .semibold : .regular), T.text).lineLimit(1)
          if c.needsYou { Image(systemName: "hand.raised.fill").font(.system(size: 11)).foregroundStyle(T.needsText) } else if c.state.isWorking { BusyDots(face: c.face) } else if c.unread { Circle().fill(T.accent).frame(width: 7, height: 7) }
          Spacer(minLength: 4)
          if c.id == chat.id { Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2) } else { Txt(Say.time(c.at), .small, T.text3).monospacedDigit().fixedSize() }
        }.padding(.leading, 12).padding(.trailing, c.kind == .topic ? 4 : 12).frame(minHeight: 38).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityValue(c.unread ? L("ยังไม่อ่าน", "Unread") : "")
      if c.kind == .topic {
        RowMore(nav: nav, chat: c, size: 28).padding(.trailing, 4)
      }
    }.contextMenu { RowMenu(nav: nav, chat: c) }
  }
}

/// the model, how full its memory is, limits, and where it works
struct DetailsEngine: View {
  let nav: Nav, chat: Chat
  @State private var health: Health?
  /// a finished turn changes the numbers
  private struct Ask: Equatable { var session: String?, busy: Bool }
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      FactsHead(title: L("การทำงาน", "How it runs"))
      Facts {
        model
        if let h = health, let part = h.context { context(h, part) }
        if let l = health?.limit { warning("hourglass", l) }
        if let l = health?.login { warning("person.badge.key", l) }
        if let p = chat.place, !p.cwd.isEmpty {
          Fact(label: L("โฟลเดอร์", "Folder"), symbol: "folder") {
            HStack(spacing: 2) {
              Txt(Who.folder(p), .preview, T.text).lineLimit(1).truncationMode(.middle).help(p.cwd)
              IconButton(symbol: "arrow.up.forward.app", words: L("เปิดใน Finder", "Show in Finder"), size: 24) { Mac.reveal(p.cwd) }
              CopyIcon(what: p.cwd, words: L("คัดลอกที่อยู่", "Copy the path"))
            }.padding(.trailing, -6)
          }
          if let b = p.branch, !b.isEmpty { Fact(label: L("branch", "Branch"), symbol: "arrow.triangle.branch") { Txt(b, .preview, T.text).lineLimit(1).truncationMode(.middle).textSelection(.enabled) } }
          if let pane = p.pane { Fact(label: L("หน้าต่าง herdr", "herdr pane"), symbol: "macwindow") { HStack(spacing: 2) { Txt([p.hsession, pane].compactMap { $0 }.joined(separator: " · "), .preview, T.text).lineLimit(1); CopyIcon(what: pane, words: L("คัดลอกชื่อหน้าต่าง", "Copy the pane's name")) }.padding(.trailing, -6) } }
        }
      }
    }.task(id: Ask(session: chat.session, busy: chat.state.isWorking)) { let h = await nav.store.health(chat.id); if !Task.isCancelled { health = h } }
  }

  /// the running one, or the one chosen for the next message
  @ViewBuilder private var model: some View {
    let chosen = nav.store.model(of: chat.id), names = nav.store.models
    let name = chosen.flatMap { c in names.first { $0.id == c }?.name ?? Say.model(c) } ?? health?.model.map { Say.model($0) } ?? Say.model(nil)
    // words typed into a pane reach the model that runs there: a choice would do nothing
    if chat.place?.pane != nil {
      if let m = health?.model { Fact(label: L("โมเดล", "Model"), symbol: "cpu") { Txt(Say.model(m), .preview, T.text).help(chat.kind == .session ? "" : L("ตื่นอยู่ เปลี่ยนโมเดลได้เมื่อให้หลับก่อน", "It is awake. Let it sleep to change the model")) } }
    } else if !names.isEmpty {
      Fact(label: L("โมเดล", "Model"), symbol: "cpu") {
        Menu { ModelChoices(nav: nav, chat: chat) } label: { HStack(spacing: 5) { Text(name); Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)) } }
          .menuStyle(.button).menuIndicator(.hidden).buttonStyle(SoftButton(height: 24)).fixedSize().help(L("ใช้ตั้งแต่ข้อความถัดไป", "From the next message on")).accessibilityLabel(L("โมเดล \(name)", "Model \(name)"))
      }
    }
  }
  private func context(_ h: Health, _ part: Double) -> some View {
    let full = part >= 0.8, percent = "\(Int((part * 100).rounded()))%"
    return VStack(alignment: .leading, spacing: 5) {
      HStack(spacing: 8) {
        Image(systemName: "gauge.with.needle").font(.system(size: 13)).foregroundStyle(T.text3).frame(width: 18).accessibilityHidden(true)
        Txt(L("ความจำที่ใช้ไป", "Context used"), .preview, T.text2)
        Spacer(minLength: 0)
        Txt(percent, Role.preview.weight(.semibold), full ? T.needsText : T.text).monospacedDigit()
        if let u = h.used, let w = h.window { Txt(L("\(Say.thousands(u)) จาก \(Say.thousands(w))", "\(Say.thousands(u)) of \(Say.thousands(w))"), .small, T.text3).monospacedDigit() }
      }
      GeometryReader { g in Capsule().fill(T.ink(0.1)).overlay(alignment: .leading) { Capsule().fill(full ? T.needs : T.text3).frame(width: max(6, g.size.width * min(1, part))) } }.frame(height: 6).padding(.leading, 26)
      if full { Txt(L("ใกล้เต็มแล้ว เริ่มเรื่องใหม่จะตอบได้ดีกว่า", "Almost full. A new topic will answer better"), .small, T.needsText).padding(.leading, 26) }
    }.padding(.horizontal, 12).padding(.vertical, 8).accessibilityElement(children: .combine)
  }
  private func warning(_ symbol: String, _ words: String) -> some View {
    HStack(alignment: .top, spacing: 8) { Image(systemName: symbol).font(.system(size: 13)).frame(width: 18).padding(.top, 2); Txt(words, .preview, T.needsText).fixedSize(horizontal: false, vertical: true) }.foregroundStyle(T.needsText).padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).background(T.needs.opacity(0.1))
  }
}

/// copies, and says so for a moment
struct CopyIcon: View {
  let what: String, words: String
  @State private var done = false
  var body: some View {
    IconButton(symbol: done ? "checkmark" : "doc.on.doc", words: done ? L("คัดลอกแล้ว", "Copied") : words, size: 24) { Mac.copy(what); done = true }
      .task(id: done) { if done { try? await Task.sleep(for: .seconds(1.4)); done = false } }
  }
}

/// what this oracle was given to do; only one that is in a team can take tasks
struct DetailsJobs: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let jobs = nav.store.jobs(of: chat.id).sorted { $0.created > $1.created }
    VStack(alignment: .leading, spacing: 6) {
      FactsHead(title: L("งานที่มอบไว้", "Tasks"), count: jobs.isEmpty ? nil : jobs.count) { IconButton(symbol: "plus", words: L("มอบงานใหม่  ⇧⌘T", "New task  ⇧⌘T"), size: 24) { nav.sheet = .newJob(chat.id) } }
      Facts {
        ForEach(jobs.prefix(4)) { j in
          Button { TasksPlace.shared.show(j, nav) } label: {
            HStack(spacing: 8) { JobSign(state: j.state).frame(width: 18); Txt(j.title, .preview, T.text).lineLimit(1); Spacer(minLength: 4); Txt(Say.job(j.state), .small, j.state == .failed ? T.dangerText : T.text3).fixedSize() }.padding(.horizontal, 12).frame(minHeight: 38).contentShape(Rectangle())
          }.buttonStyle(.plain).hand().help(L("ดูงานนี้", "Look at this task"))
        }
        if jobs.isEmpty { FactButton(label: L("มอบงานให้ \(chat.name)", "Give \(chat.name) a task"), symbol: "checklist") { nav.sheet = .newJob(chat.id) } }
        if jobs.count > 4 { FactButton(label: L("ดูทั้งหมด", "See all"), symbol: "list.bullet") { nav.page = .tasks } }
      }
    }
  }
}

/// what one can switch and change
struct DetailsSwitches: View {
  let nav: Nav, chat: Chat
  /// asked to wake or sleep, not there yet
  @State private var waking: Bool?
  var body: some View {
    let store = nav.store, awake = chat.state != .asleep && chat.state != .failed
    VStack(alignment: .leading, spacing: 6) {
      FactsHead(title: L("แชทนี้", "This chat"))
      Facts {
        if chat.kind != .session { toggle(L("ปักหมุดไว้บนสุด", "Pin to the top"), "pin", chat.pinned) { store.toggle(pin: chat.id) } }
        toggle(L("ปิดเสียงแจ้งเตือน", "Mute notifications"), "bell.slash", chat.muted) { store.toggle(mute: chat.id) }
        if chat.kind != .group, chat.kind != .session, chat.session != nil {
          Fact(label: L("ให้ตื่นไว้ ตอบเร็วขึ้น", "Keep awake, answers faster"), symbol: awake ? "sun.max" : "moon.zzz") {
            if waking != nil, waking != awake { SpinArc(T.text3).frame(width: 14, height: 14) }
            else { Toggle("", isOn: Binding(get: { awake }, set: { on in waking = on; if on { nav.wake(chat.id) } else { nav.sleep(chat.id) } })).labelsHidden().toggleStyle(GreenSwitch()).disabled(chat.state.isWorking || chat.needsYou).accessibilityLabel(L("ให้ตื่นไว้", "Keep awake")).help(chat.state.isWorking || chat.needsYou ? L("ทำงานอยู่ ให้หลับได้เมื่อเสร็จ", "It is at work. It can sleep when it is done") : L("ให้หลับแล้วแชทยังอยู่ พิมพ์เมื่อไหร่ก็ตื่น", "Asleep, the chat stays; a message wakes it")) }
          }
        }
        if chat.kind == .topic { FactButton(label: L("เปลี่ยนชื่อเรื่อง…", "Rename this topic…"), symbol: "pencil") { nav.sheet = .rename(chat.id) } }
        if chat.kind == .oracle || chat.kind == .bot { FactButton(label: L("เปลี่ยนรูปและสี…", "Picture and colour…"), symbol: "paintpalette") { nav.sheet = .look(chat.id) } }
        if chat.kind == .topic || chat.kind == .group { FactButton(label: chat.kind == .topic ? L("ซ่อนเรื่องนี้", "Hide this topic") : L("ซ่อนกลุ่มนี้", "Hide this group"), symbol: "eye.slash") { hideChat(nav, chat) }.help(L("บทสนทนายังอยู่ เอากลับมาได้", "The conversation is kept; you can undo this")) }
      }
    }
    .onChange(of: chat.id) { waking = nil }.onChange(of: awake) { waking = nil }
    // an answer that never comes must not leave a ring turning
    .task(id: waking) { if waking != nil { try? await Task.sleep(for: .seconds(12)); if !Task.isCancelled { waking = nil } } }
  }
  private func toggle(_ label: String, _ symbol: String, _ on: Bool, _ flip: @escaping () -> Void) -> some View {
    Fact(label: label, symbol: symbol) { Toggle("", isOn: Binding(get: { on }, set: { _ in flip() })).labelsHidden().toggleStyle(GreenSwitch()).accessibilityLabel(label).hand() }
  }
}
