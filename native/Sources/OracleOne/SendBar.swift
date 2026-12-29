import OracleCore
import OracleKit
import SwiftUI

/// over the text field: how wide the next message goes, and to whom exactly
struct SendBar: View {
  let nav: Nav, to: SendTo
  var body: some View {
    let scope = to.scope ?? .chat, all = SendTo.all(scope, nav), wideFamily = scope == .familyAll
    VStack(alignment: .leading, spacing: 8) {
      if scope != .all { HStack(alignment: .top, spacing: 6) {
        FlowRow(spacing: 6) {
          option(.chat, scope)
          option(.everywhere, scope)
          option(.session, scope)
          option(wideFamily ? .familyAll : .family, scope)
        }
        RoundButton(symbol: "xmark", words: L("ส่งถึงแชทนี้เท่านั้น Esc", "Only this chat Esc"), size: 24) { to.close(); nav.focus.take() }
      } }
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
    let on = s == now, n = SendTo.all(s, nav).count, keys = switch s { case .chat: "⌘J"; case .everywhere: "⌘J ⌘J"; case .session: "⌘J ⌘J ⌘J"; case .family: "⌘L"; case .familyAll: "⌘L ⌘L"; case .all: "" }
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
