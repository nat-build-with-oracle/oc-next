import OracleCore
import OracleKit
import SwiftUI

/// To whom the next message goes: this chat, or several at once. The keys are those of the terminal (herdr-ask and herdr-wtcast). ⌘J opens it,
/// ⌘J again takes the oracle on every computer, once more its whole herdr session, once more this chat alone. ⌘L takes the side jobs along, ⌘L
/// again the other computers, too
@MainActor @Observable final class SendTo {
  enum Scope { case chat, everywhere, session, family, familyAll }
  private(set) var scope: Scope?
  /// taken out with a click
  private(set) var out: Set<ChatID> = []
  /// a command for several chats was asked for once; the next Return runs it
  private(set) var isAsked = false
  var isWide: Bool { scope.map { $0 != .chat } ?? false }

  func press(_ family: Bool) {
    set(family ? (scope == .family ? .familyAll : .family) : scope == nil || scope == .family || scope == .familyAll || scope == .session ? .chat : scope == .chat ? .everywhere : .session)
  }
  func set(_ s: Scope?) { scope = s; out = []; isAsked = false }
  func close() { set(nil) }
  func toggle(_ id: ChatID) { isAsked = false; if out.remove(id) == nil { out.insert(id) } }
  /// what was written has changed: a command has to be asked for anew
  func changed() { isAsked = false }

  /// everybody a scope reaches, the open chat first; one conversation in two panes only once
  static func all(_ s: Scope, _ nav: Nav) -> [ChatRow] {
    guard let me = Here.board.body(nav.chat), let soul = Here.board.soul(of: nav.chat) else { return [] }
    let main = soul.bodies.filter { $0.worktree == nil && !$0.pane.isEmpty }, family = soul.bodies.filter { $0.place == me.place }
    let bodies: [OracleCore.Body] = switch s {
    case .chat: [me]
    case .everywhere: [me] + main
    case .session: [me] + Here.reach.session(of: me)
    case .family: [me] + family
    case .familyAll: [me] + family + main
    }
    var seen: Set<String> = []
    let rows = bodies.filter { !$0.pane.isEmpty && seen.insert($0.session).inserted }.compactMap { b in Here.board.soul(of: b.chat).map { ChatRow($0, b, nav) } }
    return Array(rows.prefix(1)) + rows.dropFirst().sorted { ($0.soul.name.lowercased(), $0.body.host, $0.id) < ($1.soul.name.lowercased(), $1.body.host, $1.id) }
  }
  func targets(_ nav: Nav) -> [ChatRow] { scope.map { Self.all($0, nav).filter { !out.contains($0.id) } } ?? [] }

  static func words(_ s: Scope, _ nav: Nav) -> String {
    let name = Here.board.soul(of: nav.chat)?.name ?? "", session = Here.board.body(nav.chat)?.hsession ?? ""
    return switch s {
    case .chat: L("แชทนี้", "This chat")
    case .everywhere: L("\(name) ทุกเครื่อง", "\(name) everywhere")
    case .session: L("ทั้ง session \(session)", "Whole session \(session)")
    case .family: L("ตัวหลัก + งานแยก", "With side jobs")
    case .familyAll: L("ตัวหลัก + งานแยก + เครื่องอื่น", "With side jobs, everywhere")
    }
  }

  func send(_ nav: Nav) {
    guard isWide else { close(); return nav.send() }
    guard let c = nav.conversation, let me = Here.board.body(c.id), let soul = Here.board.soul(of: c.id), let scope else { return }
    let to = targets(nav), text = c.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !to.isEmpty else { return }
    // a command has to arrive bare to be one. In many chats at once it is asked for twice: "/clear" cannot be taken back
    let command = text.hasPrefix("/") && text.dropFirst().first?.isLetter == true
    if command, !isAsked { isAsked = true; return }
    let from = "\(me.host) \(me.hsession) \(me.pane)", repo = (soul.id as NSString).lastPathComponent
    let tag = switch scope { case .family, .familyAll: "[⌘L from \(from) → all \(repo)] "; case .session: "[⌘J from \(from) → session] "; default: "[⌘J from \(from) → remote] " }
    let quote = c.quote.map { q in q.text.split(separator: "\n", omittingEmptySubsequences: false).prefix(6).map { "> \($0)" }.joined(separator: "\n") + "\n\n" } ?? ""
    c.draft = ""
    c.quote = nil
    close()
    Casts.shared.send(command ? text : tag + quote + text, shown: text, to: to.map(\.id))
  }
}

/// one message that went to several chats, and what became of it
struct Cast: Identifiable {
  let id = UUID()
  let text: String, at: Date, to: [ChatID]
  /// where it was not taken, and why
  var failed: [ChatID: String] = [:]
  /// how many panes have answered whether they took it
  var told = 0
  var isOut: Bool { told == to.count }
}

@MainActor @Observable final class Casts {
  static let shared = Casts()
  static let page = "cast"
  fileprivate(set) var last: Cast?
  /// its line over the text field was closed
  var isShut = false

  func send(_ words: String, shown: String, to: [ChatID]) {
    let cast = Cast(text: shown, at: .now, to: to), reach = Here.reach
    (last, isShut) = (cast, false)
    // four at a time on each computer: ssh lets only so many share one connection
    let lines = Dictionary(grouping: to.compactMap { id in Here.board.body(id).map { (chat: id, body: $0.id, at: $0.account) } }, by: \.at).values
    for line in lines {
      Task {
        await withTaskGroup(of: (ChatID, String?).self) { g in
          var rest = line.makeIterator()
          func next() { if let x = rest.next() { g.addTask { do { try await reach.type(words, into: x.body); return (x.chat, nil) } catch { return (x.chat, error.localizedDescription) } } } }
          for _ in 0..<4 { next() }
          for await (chat, why) in g { next(); tell(cast, chat, why) }
        }
      }
    }
  }
}

extension Casts {
  private func tell(_ c: Cast, _ chat: ChatID, _ why: String?) { guard last?.id == c.id else { return }; last?.told += 1; if let why { last?.failed[chat] = why } }
}

/// over the text field: how wide the next message goes, and to whom exactly
struct SendBar: View {
  let nav: Nav, to: SendTo
  var body: some View {
    let scope = to.scope ?? .chat, all = SendTo.all(scope, nav), wideFamily = scope == .familyAll
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .top, spacing: 6) {
        FlowRow(spacing: 6) {
          option(.chat, scope)
          option(.everywhere, scope)
          option(.session, scope)
          option(wideFamily ? .familyAll : .family, scope)
        }
        RoundButton(symbol: "xmark", words: L("ส่งถึงแชทนี้เท่านั้น Esc", "Only this chat Esc"), size: 24) { to.close(); nav.focus.take() }
      }
      if to.isWide {
        ScrollView { FlowRow(spacing: 5) { ForEach(all) { r in target(r, scope) } }.padding(.vertical, 1) }.frame(maxHeight: 108).fixedSize(horizontal: false, vertical: true).scrollBounceBehavior(.basedOnSize)
        if to.isAsked {
          HStack(spacing: 7) {
            Image(systemName: "exclamationmark.triangle").font(.system(size: 12, weight: .medium)).foregroundStyle(T.needs).accessibilityHidden(true)
            Txt(L("คำสั่งนี้จะรันจริงใน \(to.targets(nav).count) แชท กด ↩ อีกครั้งเพื่อยืนยัน", "This command runs in \(to.targets(nav).count) chats. Press ↩ once more to do it."), .body.weight(.medium), T.needs).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }.padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 10).sheetCard(16)
  }
  private func option(_ s: SendTo.Scope, _ now: SendTo.Scope) -> some View {
    let on = s == now, n = SendTo.all(s, nav).count, keys = switch s { case .chat: "⌘J"; case .everywhere: "⌘J ⌘J"; case .session: "⌘J ⌘J ⌘J"; case .family: "⌘L"; case .familyAll: "⌘L ⌘L" }
    return Button { to.set(s); nav.focus.take() } label: {
      HStack(spacing: 5) {
        Text(SendTo.words(s, nav)).font(.system(size: 13, weight: on ? .semibold : .medium)).lineLimit(1)
        if s != .chat { Text("\(n)").font(.system(size: 12, weight: .medium)).monospacedDigit().opacity(0.75) }
      }.foregroundStyle(on ? T.onPrimary : T.text).padding(.horizontal, 10).frame(height: 26).background(on ? T.primary : T.ink(0.07), in: .capsule).contentShape(Capsule())
    }.buttonStyle(.plain).hand().fixedSize().help(keys).accessibilityLabel("\(SendTo.words(s, nav)) \(n)").accessibilityAddTraits(on ? .isSelected : [])
  }
  /// one of them: a click takes it out, or back in
  private func target(_ r: ChatRow, _ scope: SendTo.Scope) -> some View {
    let on = !to.out.contains(r.id), own = r.soul.id == Here.board.soul(of: nav.chat)?.id, place = Here.spot(r.body, r.soul)
    return Button { to.toggle(r.id); nav.focus.take() } label: {
      HStack(spacing: 5) {
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 11, weight: .medium)).foregroundStyle(on ? T.accent : T.text3)
        if scope == .session || !own { Txt(r.soul.name, .small.weight(.medium), on ? T.text : T.text3).lineLimit(1) }
        Txt(place, .small, on ? T.text2 : T.text3).lineLimit(1)
      }.padding(.leading, 6).padding(.trailing, 9).frame(height: 24).background(T.ink(on ? 0.05 : 0), in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.12), lineWidth: 0.5)).contentShape(Capsule())
    }.buttonStyle(.plain).hand().fixedSize().help(on ? L("ไม่ส่งถึงแชทนี้", "Leave this one out") : L("ส่งถึงแชทนี้ด้วย", "Send to this one, too")).accessibilityLabel("\(r.soul.name) \(place)").accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// after it went out: to how many, who did not take it, and the way to the answers
struct CastNote: View {
  let nav: Nav, cast: Cast
  var body: some View {
    HStack(spacing: 8) {
      if cast.isOut { Image(systemName: cast.failed.isEmpty ? "checkmark" : "exclamationmark.triangle").font(.system(size: 12, weight: .semibold)).foregroundStyle(cast.failed.isEmpty ? T.success : T.needs).accessibilityHidden(true) }
      else { SpinArc(T.text2, width: 1.5).frame(width: 12, height: 12) }
      Txt(!cast.isOut ? L("กำลังส่งถึง \(cast.to.count) แชท", "Sending to \(cast.to.count) chats") : cast.failed.isEmpty ? L("ส่งถึง \(cast.to.count) แชทแล้ว", "Sent to \(cast.to.count) chats") : L("ส่งถึง \(cast.to.count - cast.failed.count) จาก \(cast.to.count) แชท", "Sent to \(cast.to.count - cast.failed.count) of \(cast.to.count) chats"), .small, T.text).lineLimit(1)
      Button(L("ดูคำตอบ", "See the answers")) { nav.about = Casts.page; nav.page = .places }.buttonStyle(Pill(kind: .quiet, height: 24))
      RoundButton(symbol: "xmark", words: L("ปิด", "Close"), size: 24) { Casts.shared.isShut = true }
    }.padding(.leading, 12).padding(.trailing, 4).frame(minHeight: 32).background(T.sheet, in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.14), lineWidth: 0.5)).padding(.leading, 12)
  }
}

/// what everybody answered to the last message that went to several: in one place, as it comes in
struct CastPage: View {
  let nav: Nav, lead: CGFloat, showsList: Bool
  var body: some View {
    let cast = Casts.shared.last
    VStack(spacing: 0) {
      HStack { if showsList { ShowList(nav: nav).padding(.leading, lead) }; Spacer(minLength: 0) }.frame(height: 40).background(Color.clear.dragsWindow())
      if let cast {
        let rows = cast.to.compactMap { id in Here.board.body(id).flatMap { b in Here.board.soul(of: id).map { ChatRow($0, b, nav) } } }, done = rows.count { answer($0, cast) != nil }
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
              Txt("“\(cast.text)”", .title, T.text).lineLimit(4).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
              Txt(L("ส่งถึง \(cast.to.count) แชท \(Say.time(cast.at)) · ตอบแล้ว \(done)", "Sent to \(cast.to.count) chats at \(Say.time(cast.at)) · \(done) answered"), .body, T.text2)
            }
            VStack(spacing: 0) { ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in line(r, cast).overlay(alignment: .top) { if i > 0 { Rectangle().fill(T.ink(0.09)).frame(height: 1) } } } }
              .clipShape(.rect(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1).allowsHitTesting(false))
          }.frame(maxWidth: 720, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 28).frame(maxWidth: .infinity)
        }
        .task(id: cast.id) { while !Task.isCancelled { nav.store.peek(cast.to); try? await Task.sleep(for: .seconds(2)) } }
      } else { DetailsEmpty("paperplane", L("ยังไม่ได้ส่งถึงหลายแชท", "Nothing sent to several yet"), L("กด ⌘J ในช่องพิมพ์เพื่อเลือกว่าจะส่งถึงใครบ้าง", "Press ⌘J at the text field to choose whom.")).frame(maxHeight: .infinity) }
    }
  }
  /// its words to this message, not to anything before it
  private func answer(_ r: ChatRow, _ cast: Cast) -> String? {
    guard let c = r.chat, let said = c.hand, said > cast.at.addingTimeInterval(-20), let a = c.answer, a.author == .oracle, !a.text.isEmpty else { return nil }
    return a.text
  }
  private func line(_ r: ChatRow, _ cast: Cast) -> some View {
    let said = answer(r, cast), why = cast.failed[r.id]
    let (words, ink): (String, Color) = if let why { (L("ไม่รับข้อความ: \(why)", "Did not take it: \(why)"), T.danger) } else if r.needs { (r.chat.map { Say.line($0).text } ?? L("รอคุณตอบ", "Waiting for you"), RowInk.needs) }
      else if let said { (said, T.text) } else if r.works, let c = r.chat { (nav.line(c).text, T.text2) } else { (L("ยังไม่ตอบ", "No answer yet"), T.text3) }
    return Hover("cast:" + r.id) { over in
      Button { nav.go(r.id) } label: {
        HStack(alignment: .top, spacing: 10) {
          FaceView(Here.face(r.soul), size: 28).padding(.top, 1)
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
              Txt(r.soul.name, .name.weight(.semibold), T.text).lineLimit(1)
              Txt(Here.spot(r.body, r.soul), .body, T.text2).lineLimit(1)
              Spacer(minLength: 6)
              StateMark(row: r)
            }
            Txt(words, .preview, ink).lineLimit(4).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
          }
        }.padding(.horizontal, 14).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(over ? 0.04 : 0)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().help(L("เปิดแชทนี้", "Open this chat")).accessibilityLabel([r.soul.name, Here.spot(r.body, r.soul), words].joined(separator: ", "))
    }
  }
}
