import OracleCore
import OracleKit
import SwiftUI

/// one chat: who, where, and what it said to the person last
struct ChatRowView: View {
  let nav: Nav, row: ChatRow
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let on = nav.isOpen(row.id), news = row.unread && !on, place = Here.spot(row.body, row.soul), job = Here.job(row.body), home = job == nil ? place : Here.home(row.body), l = line
    Button { nav.go(row.id) } label: {
      HStack(spacing: 14) {
        OraclePicture(face: Here.face(row.soul), size: 44, needs: row.needs, works: row.works, asleep: row.body.pane.isEmpty, ground: on ? T.raised : T.side)
        VStack(alignment: .leading, spacing: 1) {
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Txt(row.soul.name, .name, T.text).lineLimit(1).layoutPriority(1)
            Txt(home, .preview, T.text2).lineLimit(1)
            if row.pinned { Image(systemName: "pin.fill").font(.system(size: 11, weight: .medium)).foregroundStyle(T.text2).accessibilityLabel(L("ปักหมุดไว้", "Pinned")) }
            Spacer(minLength: 6)
            RowTime(row: row)
          }
          HStack(spacing: 7) {
            if let job { Txt(job, .preview.weight(.medium), T.text).lineLimit(1).frame(maxWidth: 130, alignment: .leading).fixedSize(horizontal: true, vertical: false) }
            if l.tone == .working { CalmStep(words: l.text, role: .preview, color: T.text2).lineLimit(1) }
            else { Txt(l.text, .preview, l.tone == .needs ? T.needs : l.tone == .failed ? T.danger : news ? T.text : T.text2).lineLimit(reader.isAccessibilitySize ? 3 : 1) }
            Spacer(minLength: 0)
            if news { Circle().fill(T.accent).frame(width: 10, height: 10).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
          }
        }
      }.padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 9).frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
    }
    .buttonStyle(.row(on: on)).padding(.horizontal, 8)
    .accessibilityElement(children: .ignore).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    .accessibilityLabel([row.soul.name, place, news ? L("ใหม่", "new") : "", row.needs ? L("รอคุณตอบ", "waiting for you") : "", l.text].filter { !$0.isEmpty }.joined(separator: ", "))
    .rowActions(nav, row)
  }
  private var line: (text: String, tone: Say.Tone) { row.chat.map { nav.line($0) } ?? ("", .plain) }
}

/// since when it works, or when one talked there last
struct RowTime: View {
  let row: ChatRow
  /// only where there was a talk: a tree does not say when an oracle nobody spoke with did something
  var onlyTalks = false
  var body: some View {
    if case .working(_, let since) = row.chat?.state, !row.needs, RunningClock.knows(since) { RunningClock(since: since).role(.small).foregroundStyle(T.text2).fixedSize() }
    else if row.talked > 0 || !onlyTalks { Txt(Say.time(row.talked > 0 ? Date(timeIntervalSince1970: row.talked / 1000) : row.chat?.at), .small, T.text2).lineLimit(1).fixedSize() }
  }
}

/// one oracle by its name, and the computers it is on. One that has several chats shows them first
struct SoulLine: View {
  let nav: Nav, soul: Soul
  var body: some View {
    let here = soul.bodies.filter { nav.team == nil || $0.host == nav.team }, hosts = soul.hosts, many = here.count > 1, on = here.count == 1 && nav.isOpen(here[0].chat)
    let place = hosts.count > 2 ? L("\(hosts.count) เครื่อง", "\(hosts.count) computers") : hosts.joined(separator: " · ")
    Button { nav.open(soul) } label: {
      HStack(spacing: 12) {
        OraclePicture(face: Here.face(soul), size: 32, needs: here.contains { $0.status == "blocked" }, works: here.contains { $0.status == "working" }, asleep: here.allSatisfy { $0.pane.isEmpty }, ground: on ? T.raised : T.side).frame(width: 44)
        Txt(soul.name, .body, T.text).lineLimit(1).layoutPriority(1)
        Spacer(minLength: 4)
        ViewThatFits(in: .horizontal) { Txt(place, .preview, T.text2).lineLimit(1).fixedSize(); Txt("\(hosts.count)", .preview, T.text2).fixedSize() }
        if many { Chevron(open: false) }
      }.padding(.leading, 14).padding(.trailing, 14).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
    }
    .buttonStyle(.row(T.small, on: on)).padding(.horizontal, 8)
    .accessibilityLabel([soul.name, place, many ? L("\(here.count) แชท", "\(here.count) chats") : ""].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityAddTraits(on ? .isSelected : [])
    .contextMenu { if here.count == 1 { RowMenu(nav: nav, row: ChatRow(soul, here[0], nav)) } }
  }
}

/// a face, and the one thing about it that counts: it waits (a dot), it works (a ring), it sleeps (paler). Free is no news: no mark
struct OraclePicture: View {
  let face: Face, size: CGFloat, needs: Bool, works: Bool, asleep: Bool, ground: Color
  var body: some View {
    FaceView(face, size: size).opacity(asleep ? 0.5 : 1)
      .overlay { if works, !needs { SpinArc(Tint.of(face).name, width: size > 40 ? 2.5 : 2, part: 0.7, seconds: 1.6).padding(size > 40 ? -5 : -4) } }
      .overlay(alignment: .bottomTrailing) { if needs { Circle().fill(T.needsDot).frame(width: 12, height: 12).padding(2).background(ground, in: .circle).offset(x: 3, y: 3) } }
      .accessibilityHidden(true)
  }
}

/// herdr's own marks: half full at work, a check when it has finished, a ring when it is free, full when it waits for the person
struct StateMark: View {
  let row: ChatRow
  private var look: (String, Color) {
    if row.needs { return ("circle.fill", T.needsDot) }
    switch row.body.status {
    case "working": return ("circle.lefthalf.filled", T.working)
    case "done": return ("checkmark", T.done)
    case "asleep": return ("moon.zzz", T.text2)
    default: return ("circle", T.success)
    }
  }
  var body: some View {
    let (symbol, ink) = look
    Image(systemName: symbol).sign(14, symbol == "checkmark" ? .bold : .medium).foregroundStyle(ink).frame(width: 18, height: 18).accessibilityLabel(BodyState.words(row.needs ? "blocked" : row.body.status))
  }
}

/// what one can do with a chat besides opening it
struct RowMenu: View {
  let nav: Nav, row: ChatRow
  @Environment(\.openWindow) private var openWindow
  @Environment(\.supportsMultipleWindows) private var windows
  var body: some View {
    Group {
      Button(row.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้บนสุด", "Pin to the top"), systemImage: row.pinned ? "pin.slash" : "pin") { withAnimation { nav.store.toggle(pin: Talked.key(row.body)) } }
      if row.unread { Button(L("ทำเป็นอ่านแล้ว", "Mark as read"), systemImage: "envelope.open") { nav.store.markRead(row.id) } }
      if windows { Button(L("เปิดในหน้าต่างใหม่", "Open in new window"), systemImage: "macwindow.badge.plus") { openWindow(id: "chat", value: row.id) } }
      Button(L("คัดลอกที่อยู่", "Copy its place"), systemImage: "doc.on.doc") { Clip.copy("\(row.body.place) \(row.body.pane)") }
      Rest(nav: nav, row: row)
      if !row.body.pane.isEmpty {
        Section {
          Button(L("worktree ใหม่…", "New worktree…"), systemImage: "arrow.triangle.branch") { nav.sheet = .branch(row.soul.id, from: row.id) }
          if row.body.worktree != nil { Button(L("ปิดงานนี้…", "Close this worktree…"), systemImage: "xmark.circle") { nav.sheet = .close(row.id) } }
        }
      }
    }.tint(T.text)
  }
  /// a purrbot there can wake it, or let it sleep
  struct Rest: View {
    let nav: Nav, row: ChatRow
    var body: some View {
      if Here.reach.canRest(row.body.id) {
        let up = !row.body.pane.isEmpty
        Button(up ? L("ให้หลับ", "Let it sleep") : L("ปลุก", "Wake it"), systemImage: up ? "moon.zzz" : "sunrise") {
          Task { do { if up { try await Here.reach.sleep(row.body.id) } else { try await Here.reach.wake(row.body.id) } } catch { nav.store.conversation(row.id).problem = error.localizedDescription } }
        }.disabled(row.works)
      }
    }
  }
}
extension View {
  /// what a row does when it is held or swiped
  func rowActions(_ nav: Nav, _ row: ChatRow) -> some View {
    contextMenu { RowMenu(nav: nav, row: row) }
      .swipeActions(edge: .leading, allowsFullSwipe: true) { if row.unread { Button(L("อ่านแล้ว", "Read"), systemImage: "envelope.open") { nav.store.markRead(row.id) }.tint(T.swipeRead) } }
      .swipeActions(edge: .trailing, allowsFullSwipe: false) { Button(row.pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin"), systemImage: row.pinned ? "pin.slash" : "pin") { withAnimation { nav.store.toggle(pin: Talked.key(row.body)) } }.tint(T.swipePin) }
  }
}
