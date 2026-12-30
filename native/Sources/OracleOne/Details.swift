import OracleCore
import OracleKit
import SwiftUI

/// beside the chat: what stands on its terminal, where it is, and the oracle's other chats
struct DetailsPanel: View {
  let nav: Nav
  var body: some View {
    VStack(spacing: 0) {
      DetailsHead(title: L("รายละเอียด", "Details"), keys: "⌘I") { nav.panel = nil }
      if let c = nav.current, let b = Here.board.body(c.id), let s = Here.board.soul(of: c.id) {
        ScrollView { DetailsBody(b: b, soul: s, chat: c, nav: nav).padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 24) }.id(b.id)
      } else { DetailsEmpty("bubble.left", L("ยังไม่ได้เปิดแชท", "No chat is open"), L("เลือกใครสักคนทางซ้าย", "Pick somebody on the left")).frame(maxHeight: .infinity) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.side)
  }
}

private struct DetailsBody: View {
  let b: OracleCore.Body, soul: Soul, chat: Chat, nav: Nav
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(spacing: 4) {
        FaceView(Here.face(soul), size: 72).padding(.vertical, 6)
        Txt(soul.name, Role(18, .semibold, line: 24, thai: 29), T.text)
        Txt(soul.id, .small, T.text2).textSelection(.enabled)
        HStack(spacing: 6) { StateMark(row: ChatRow(soul, b, nav)); Txt("\(Here.home(b)) · \(BodyState.words(chat.needsYou ? "blocked" : b.status))", .body, T.text) }.padding(.horizontal, 12).padding(.vertical, 5).background(T.ink(0.06), in: .capsule).padding(.top, 4)
      }.frame(maxWidth: .infinity)
      if !b.pane.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          DetailsLabel(L("หน้าจอเทอร์มินัล", "Terminal screen"))
          TerminalText(b: b, least: 9, most: 11).frame(height: 280).background(T.codeBlock, in: .rect(cornerRadius: 12, style: .continuous)).clipShape(.rect(cornerRadius: 12, style: .continuous))
        }
      }
      facts
      if Here.reach.canRest(b.id) {
        // (one press. Where something stops with it that does not come back by itself the question stands here, and the same button answers it)
        let r = Resting.shared, why = r.asks[b.id], wakes = b.isWaking || r.rousing.contains(b.id), isBusy = r.going.contains(b.id) || wakes
        VStack(spacing: 8) {
          if let why { Txt(Resting.question(why), .body, T.needs).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) } else if let t = r.trouble[b.id] { Txt(t, .small, T.danger).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
          Button { Task { if b.pane.isEmpty { await r.wake(b.id, Here.reach) } else { _ = await r.sleep(b.id, Here.reach) } } } label: { Label(wakes ? Resting.waking : b.pane.isEmpty ? Resting.wake : Resting.sleep, systemImage: b.pane.isEmpty || wakes ? Resting.sun : Resting.moon) }.buttonStyle(Pill(height: 32)).disabled(isBusy)
        }.frame(maxWidth: .infinity)
      }
      if soul.bodies.count > 1 { others }
    }
  }
  private var facts: some View {
    let all: [(String, String)] = [
      (L("ที่อยู่", "Place"), b.computer), ("herdr", [b.hsession, b.pane, b.name ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")), (L("worktree", "Worktree"), b.worktree ?? ""),
      (L("โฟลเดอร์", "Folder"), b.cwd), (L("ข้อความล่าสุด", "Last message"), (chat.at?.timeIntervalSince1970 ?? 0) > 0 ? Say.time(chat.at) : ""),
      (L("บทสนทนา", "Transcript"), Here.size(b)), (L("เซสชัน", "Session"), b.session),
    ].filter { !$0.1.isEmpty }
    return DetailsRows(all) { _, f in
      HStack(spacing: 10) { Txt(f.0, .body, T.text2).fixedSize(); Spacer(minLength: 0); Txt(f.1, .body, T.text).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(f.1) }.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 36)
    }
  }
  private var others: some View {
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("\(soul.name) มี \(soul.bodies.count) แชท", "\(soul.name) has \(soul.bodies.count) chats"))
      DetailsRows(Spot.all(soul, nav).flatMap { p in p.rows.map { (p, $0) } }) { _, x in
        let (p, r) = x
        Button { nav.go(r.id) } label: {
          HStack(spacing: 8) {
            StateMark(row: r)
            Txt(p.name, .body.weight(.medium), T.text).lineLimit(1).fixedSize()
            Txt(p.title(r), .body, T.text2).lineLimit(1)
            Spacer(minLength: 0)
            if r.id == b.chat { Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2) }
          }.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 38)
        }.buttonStyle(DetailsPress()).help(r.body.place)
      }
    }
  }
}
