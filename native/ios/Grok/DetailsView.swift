import OracleCore
import OracleKit
import SwiftUI

/// about the open chat: who it is, what goes on now, and everything one can set
struct DetailsView: View {
  let nav: Nav
  var body: some View {
    Sheeted(L("รายละเอียด", "Details"), close: { nav.panel = nil }) {
      if let c = nav.current {
        SheetPage {
          DetailsWho(nav: nav, chat: c)
          DetailsNow(nav: nav, chat: c)
          if c.kind == .group { DetailsMembers(nav: nav, group: c) } else { DetailsFacts(nav: nav, chat: c) }
          DetailsTopics(nav: nav, chat: c)
          DetailsJobs(nav: nav, chat: c)
          if c.kind == .topic || c.kind == .group { ActLine(L("ซ่อนจากรายชื่อ", "Hide from the list"), "eye.slash") { Hidden.shared.hide(c, nav) } }
        }.id(c.id)
      } else { Txt(L("เลือกแชทก่อน", "Pick a chat first"), .preview, T.text2).frame(maxWidth: .infinity, maxHeight: .infinity) }
    }
  }
}

/// face, name, what it does, and four things to do with the chat
private struct DetailsWho: View {
  let nav: Nav, chat: Chat
  /// the search opens when the sheet has gone: until then iOS still gives the cursor back to the text field, and what one looks for would
  /// be written into the message
  @State private var finds = false
  private var home: Chat? { chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View {
    VStack(spacing: 20) {
      VStack(spacing: 4) {
        RowFace(chat: chat, size: 80).padding(.bottom, 10)
        Txt(Say.name(chat), .title, T.text).lineLimit(3).accessibilityAddTraits(.isHeader)
        if let home { Button(L("เรื่องกับ \(home.name)", "Topic with \(home.name)")) { nav.go(home.id) }.buttonStyle(Capsuled(kind: .bare)) }
        else if let a = about, !a.isEmpty { Txt(a, .preview, T.text2).lineLimit(4) }
      }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
      HStack(alignment: .top, spacing: 4) {
        if chat.kind != .session { key(chat.pinned ? "pin.fill" : "pin", chat.pinned ? L("ปักอยู่", "Pinned") : L("ปักหมุด", "Pin"), on: chat.pinned) { nav.store.toggle(pin: chat.id) } }
        key(chat.muted ? "bell.slash.fill" : "bell.slash", chat.muted ? L("ปิดเสียงอยู่", "Muted") : L("ปิดเสียง", "Mute"), on: chat.muted) { nav.store.toggle(mute: chat.id) }
        key("magnifyingglass", L("ค้นหา", "Find")) { if nav.panelIsLayer { finds = true; nav.closeLayers() } else { nav.find = "" } }
        switch chat.kind {
        case .oracle, .bot: key("paintpalette", L("หน้าตา", "Look")) { nav.sheet = .look(chat.id) }
        case .topic: key("pencil", L("ชื่อ", "Name")) { nav.sheet = .rename(chat.id) }
        default: EmptyView()
        }
      }
    }.onDisappear { if finds { nav.find = "" } }
  }
  private var about: String? {
    switch chat.kind {
    case .group: L("กลุ่ม \(chat.members.count) oracle", "Group of \(chat.members.count) oracles")
    case .session: L("เริ่มจากเทอร์มินัลบนคอมของคุณ", "Started in a terminal on your computer")
    case .bot: [nav.store.teams.first { $0.id == chat.team }?.name, chat.about].compactMap { $0 }.joined(separator: " · ")
    default: chat.about
    }
  }
  private func key(_ symbol: String, _ words: String, on: Bool = false, _ run: @escaping () -> Void) -> some View {
    Button(action: run) {
      VStack(spacing: 6) { Sign(symbol, 19, T.text).frame(minHeight: 24); Txt(words, .small, on ? T.text : T.text2).lineLimit(1).minimumScaleFactor(0.7) }
        .padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 64).background(on ? T.ink(0.08) : .clear, in: .rect(cornerRadius: 16, style: .continuous))
    }.buttonStyle(RowPress(radius: 16)).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// what this oracle does at this moment, with its clock and its plan
private struct DetailsNow: View {
  let nav: Nav, chat: Chat
  private var turn: LiveTurn? { nav.store.conversation(chat.id).turn }
  var body: some View {
    SheetPart(L("ตอนนี้", "Now")) {
      if chat.needsYou { waits } else {
        VStack(alignment: .leading, spacing: 12) {
          state
          if let p = turn?.plan, !p.isEmpty { PlanLines(plan: p) }
          if nav.store.conversation(chat.id).canStop { Button(L("หยุด", "Stop")) { nav.store.stopTurn(chat.id) }.buttonStyle(Capsuled()) }
        }.padding(.vertical, 8).frame(minHeight: 44)
      }
    }
  }
  /// a request is answered in the chat, which lies behind this sheet or beside it: here one line says so and leads there
  private var waits: some View {
    Button { nav.closeLayers(); nav.scroller.jump() } label: {
      HStack(spacing: 12) { Txt(Say.line(chat).text, .row, T.needs).multilineTextAlignment(.leading).lineLimit(3); Spacer(minLength: 4); Sign("chevron.right", 12, T.text3, weight: .medium) }.padding(.vertical, 8).frame(minHeight: 44)
    }.buttonStyle(RowPress()).accessibilityElement(children: .combine).accessibilityHint(L("ไปตอบในแชท", "Answer it in the chat"))
  }
  @ViewBuilder private var state: some View {
    switch chat.state {
    case .working(let d, let since):
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Beat(role: .row)
        Txt(chat.doing(nav) ?? Say.doing(d), .row, T.text).lineLimit(4).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        Clock(since: since)
      }
    case .failed:
      let t = Say.failure(Transcript.failure(from: chat.last?.text ?? ""), chat.who(nav.store))
      VStack(alignment: .leading, spacing: 2) { Txt(t.title, .row, T.danger); Txt(t.why, .preview, T.text2).fixedSize(horizontal: false, vertical: true) }
    default:
      Pair(spacing: 8) {
        Txt(chat.kind == .group && chat.state == .asleep ? L("ไม่มีใครกำลังตอบ", "Nobody is answering") : Say.state(chat), .row, T.text).frame(maxWidth: .infinity, alignment: .leading)
        if let at = chat.at, chat.last != nil { Txt(L("ล่าสุด \(Say.time(at))", "Last \(Say.time(at))"), .preview, T.text2).monospacedDigit() }
      }
    }
  }
}
