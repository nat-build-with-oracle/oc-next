import OracleCore
import OracleKit
import SwiftUI

/// the side panel about the open body: where it is, what stands on its terminal, and the same oracle's other places
struct DetailsPanel: View {
  let nav: Nav
  var body: some View {
    VStack(spacing: 0) {
      DetailsHead(title: L("รายละเอียด", "Details"), keys: "⌘I") { nav.panel = nil }
      if let c = nav.current, let b = Here.board.body(c.id), let s = Here.board.soul(of: c.id) {
        ScrollView { DetailsBody(b: b, soul: s, chat: c, nav: nav).padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 24) }.id(b.id)
      } else { DetailsEmpty("bubble.left", L("ยังไม่ได้เปิดแชท", "No chat is open"), L("เลือก oracle ทางซ้าย", "Pick an oracle on the left")).frame(maxHeight: .infinity) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.side)
  }
}

private struct DetailsBody: View {
  let b: OracleCore.Body, soul: Soul, chat: Chat, nav: Nav
  @State private var busy = false
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(spacing: 4) {
        FaceView(Here.face(soul), size: 72).padding(.vertical, 6)
        Txt(soul.name, Role(18, .semibold, line: 24, thai: 29), T.text)
        Txt(soul.id, .small, T.text2).textSelection(.enabled)
        HStack(spacing: 6) { BodyDot(status: b.status); Txt("\(b.host) · \(BodyDot.words(b.status))", .body, T.text) }.padding(.horizontal, 12).padding(.vertical, 5).background(T.ink(0.06), in: .capsule).padding(.top, 4)
      }.frame(maxWidth: .infinity)
      if b.isTwin {
        HStack(alignment: .top, spacing: 8) {
          Image(systemName: "rectangle.on.rectangle").foregroundStyle(T.needs).padding(.top, 2)
          Txt(L("การสนทนาเดียวกันนี้เปิดอยู่สองที่ ถ้าพิมพ์ทั้งสองที่ แต่ละที่จะไม่รู้เรื่องของอีกที่", "This same conversation is open in two places. Write in only one: neither hears what the other is told."), .small, T.text).fixedSize(horizontal: false, vertical: true)
        }.padding(12).background(T.needs.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
      }
      ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav, place: .panel) }
      if !b.pane.isEmpty { BodyScreen(b: b) }
      facts
      if Here.reach.canRest(b.id) {
        let up = !b.pane.isEmpty
        Button(up ? L("ให้หลับ", "Let it sleep") : L("ปลุก", "Wake it")) {
          busy = true
          Task { do { if up { try await Here.reach.sleep(b.id) } else { try await Here.reach.wake(b.id) } } catch { nav.conversation?.problem = error.localizedDescription }; busy = false }
        }.buttonStyle(Pill(height: 32)).disabled(busy || b.status == "working").frame(maxWidth: .infinity)
      }
      if soul.bodies.count > 1 { places }
    }
  }
  private var facts: some View {
    let all: [(String, String)] = [
      (L("ที่อยู่", "Place"), b.computer), ("herdr", [b.hsession, b.pane, b.name ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")), (L("worktree", "Worktree"), b.worktree ?? ""),
      (L("โฟลเดอร์", "Folder"), b.cwd), (L("ข้อความล่าสุด", "Last written"), b.changed > 0 ? Say.time(Date(timeIntervalSince1970: b.changed / 1000)) : ""),
      (L("บทสนทนา", "Transcript"), b.size > 0 ? ByteCountFormatter.string(fromByteCount: Int64(b.size), countStyle: .file) : ""), (L("เซสชัน", "Session"), b.session),
    ].filter { !$0.1.isEmpty }
    return DetailsRows(all) { _, f in
      HStack(spacing: 10) { Txt(f.0, .body, T.text2).fixedSize(); Spacer(minLength: 0); Txt(f.1, .body, T.text).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(f.1) }.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 36)
    }
  }
  private var places: some View {
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("อยู่ \(soul.bodies.count) ที่", "Lives in \(soul.bodies.count) places"))
      DetailsRows(soul.bodies) { _, x in
        Button { nav.go(x.chat) } label: {
          HStack(spacing: 8) {
            BodyDot(status: x.status)
            VStack(alignment: .leading, spacing: 0) { Txt(x.pane.isEmpty ? x.host : x.place, .body, T.text).lineLimit(1).truncationMode(.middle); Txt(x.worktree ?? x.title, .small, T.text2).lineLimit(1) }
            Spacer(minLength: 0)
            if x.id == b.id { Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2) }
          }.padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 44)
        }.buttonStyle(DetailsPress())
      }
    }
  }
}
