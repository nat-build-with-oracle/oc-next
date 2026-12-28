import OracleCore
import OracleKit
import SwiftUI

/// what the open chat is about: its terminal, where it is, and the oracle's other chats. A sheet, or a column where there is room
struct DetailsView: View {
  let nav: Nav
  var body: some View {
    PaperPage(L("รายละเอียด", "Details")) {
      if let c = nav.current, let b = Here.board.body(c.id), let s = Here.board.soul(of: c.id) {
        who(c, b, s)
        if !b.pane.isEmpty {
          VStack(alignment: .leading, spacing: 8) {
            Txt(L("หน้าจอเทอร์มินัล", "Terminal screen"), .label.weight(.semibold), T.text2).padding(.horizontal, 16).accessibilityAddTraits(.isHeader)
            TerminalText(b: b, least: 9, most: 12).frame(height: 280).background(T.codeBlock, in: .rect(cornerRadius: T.corner, style: .continuous)).clipShape(.rect(cornerRadius: T.corner, style: .continuous))
          }
        }
        PaperBlock { ForEach(facts(c, b), id: \.0) { f in Fact(name: f.0, value: f.1) } }
        if s.bodies.count > 1 { PaperBlock(L("\(s.name) มี \(s.bodies.count) แชท", "\(s.name) has \(s.bodies.count) chats")) { ForEach(Spot.all(s, nav).flatMap { p in p.rows.map { (p, $0) } }, id: \.1.id) { p, r in PlaceLine(nav: nav, row: r, title: p.rows.count > 1 || r.body.worktree != nil ? "\(p.name) · \(p.title(r))" : p.name) } } }
      } else { Nothing("bubble.left", L("ยังไม่ได้เปิดแชท", "No chat is open"), L("เลือกแชทจากรายชื่อก่อน", "Pick one from the list first")) }
    }.id(nav.chat)
  }
  private func who(_ c: Chat, _ b: OracleCore.Body, _ s: Soul) -> some View {
    VStack(spacing: 2) {
      FaceView(Here.face(s), size: 84).padding(.bottom, 8)
      Txt(s.name, .heading, T.text).whole().accessibilityAddTraits(.isHeader)
      Txt(s.id, .preview, T.text2).whole()
      HStack(spacing: 8) { StateMark(row: ChatRow(s, b, nav)); Txt("\(Here.home(b)) · \(BodyState.words(c.needsYou ? "blocked" : b.status))", .label, T.text) }.padding(.horizontal, 16).padding(.vertical, 7).background(T.ink(0.07), in: .capsule).padding(.top, 8).accessibilityElement(children: .combine)
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
  }
  private func facts(_ c: Chat, _ b: OracleCore.Body) -> [(String, String)] {
    [(L("ที่อยู่", "Place"), b.computer), ("herdr", [b.hsession, b.pane, b.name ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")), ("Worktree", b.worktree ?? ""), (L("โฟลเดอร์", "Folder"), b.cwd),
      (L("ข้อความล่าสุด", "Last message"), (c.at?.timeIntervalSince1970 ?? 0) > 0 ? Say.time(c.at) : ""), (L("บทสนทนา", "Transcript"), b.size > 0 ? ByteCountFormatter.string(fromByteCount: Int64(b.size), countStyle: .file) : ""), (L("เซสชัน", "Session"), b.session)].filter { !$0.1.isEmpty }
  }
}

/// a tap copies it
private struct Fact: View {
  let name: String, value: String
  @State private var copied = false
  var body: some View {
    Button { Clip.copy(value); copied = true; Task { try? await Task.sleep(for: .seconds(1.4)); copied = false } } label: {
      PaperLine(name) { Txt(copied ? L("คัดลอกแล้ว", "Copied") : value, .preview, T.text2).lineLimit(1).truncationMode(.middle) }
    }.buttonStyle(Press(shape: Rectangle())).accessibilityHint(L("คัดลอก", "Copies it"))
  }
}

/// everything that waits for the person, to answer one after the other
struct NeedsView: View {
  let nav: Nav
  var body: some View {
    let waits = nav.store.needsYou.map(Here.dress), asks = waits.flatMap { c in c.asks.map { (ask: $0, chat: c) } }
    PaperPage(L("รอคุณตอบ", "Waiting for you")) {
      if let t = LineTrouble.now(nav.store) { TroubleCard(trouble: t) }
      if waits.isEmpty { Nothing("checkmark", L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), L("คำถามจาก oracle จะมาอยู่ตรงนี้ ตอบได้เลย", "Questions from your oracles show up here, to answer right away.")) }
      else {
        VStack(spacing: 12) {
          ForEach(asks, id: \.ask.id) { AskCard(ask: $0.ask, chat: $0.chat, nav: nav, place: .list).transition(.opacity.combined(with: .scale(scale: 0.96))) }
          // it waits, and what it asks could not be read: only its chat can tell
          ForEach(waits.filter(\.asks.isEmpty)) { c in if let b = Here.board.body(c.id), let s = Here.board.soul(of: c.id) { ChatRowView(nav: nav, row: ChatRow(s, b, nav)).padding(.horizontal, -16) } }
        }.animation(.snappy(duration: 0.3), value: asks.map(\.ask.id))
      }
    }
  }
}
