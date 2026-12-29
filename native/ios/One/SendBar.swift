import OracleCore
import OracleKit
import SwiftUI

/// over the text field: how wide the next message goes, and to whom exactly. A tap takes one out, or back in
struct SendBar: View {
  let nav: Nav, to: SendTo
  var body: some View {
    let scope = to.scope ?? .chat, all = SendTo.all(scope, nav)
    VStack(alignment: .leading, spacing: 10) {
      if scope != .all { HStack(spacing: 8) {
        Txt(L("ส่งถึงใครบ้าง", "Send to whom"), .label.weight(.semibold), T.text).accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        RoundButton("xmark", L("ส่งถึงแชทนี้เท่านั้น", "Only this chat"), size: 30) { to.close() }
      }
      FlowRow(spacing: 8) {
        option(.chat, scope)
        option(.everywhere, scope)
        option(.session, scope)
        option(.family, scope)
        option(.familyAll, scope)
      } }
      if to.isWide {
        ScrollView { FlowRow(spacing: 6) { ForEach(all) { target($0, scope) } }.padding(.vertical, 1) }.frame(maxHeight: 176).fixedSize(horizontal: false, vertical: true).scrollBounceBehavior(.basedOnSize)
        if to.isAsked {
          HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle").sign(15).foregroundStyle(T.needs).accessibilityHidden(true)
            Txt(L("คำสั่งนี้จะรันจริงใน \(to.targets(nav).count) แชท กดส่งอีกครั้งเพื่อยืนยัน", "This command runs in \(to.targets(nav).count) chats. Send it once more to do it."), .label, T.needs).whole()
          }
        }
      }
    }.padding(.leading, 16).padding(.trailing, 8).padding(.top, 6).padding(.bottom, 12)
  }
  @ViewBuilder private func option(_ s: SendTo.Scope, _ now: SendTo.Scope) -> some View {
    let on = s == now, n = SendTo.all(s, nav).count
    // what reaches nobody else is no choice
    if s == .chat || on || n > 1 {
      Button { to.set(s) } label: {
        HStack(spacing: 6) {
          Txt(SendTo.words(s, nav), .label.weight(on ? .semibold : .medium), on ? T.onInk : T.text).lineLimit(1)
          if s != .chat { Text("\(n)").role(.small.weight(.medium)).monospacedDigit().foregroundStyle(on ? T.onInk : T.text2) }
        }.padding(.horizontal, 14).frame(minHeight: 40).background(on ? T.text : T.ink(0.08), in: .capsule).contentShape(Capsule())
      }.buttonStyle(.plain).accessibilityLabel("\(SendTo.words(s, nav)) \(n)").accessibilityAddTraits(on ? .isSelected : [])
    }
  }
  private func target(_ r: ChatRow, _ scope: SendTo.Scope) -> some View {
    let on = !to.out.contains(r.id), own = r.soul.id == Here.board.soul(of: nav.chat)?.id, place = Here.spot(r.body, r.soul)
    return Button { to.toggle(r.id) } label: {
      HStack(spacing: 6) {
        Image(systemName: on ? "checkmark.circle.fill" : "circle").sign(14).foregroundStyle(on ? T.accent : T.text2)
        if scope == .session || !own { Txt(r.soul.name, .small.weight(.semibold), on ? T.text : T.text2).lineLimit(1) }
        Txt(place, .small, T.text2).lineLimit(1)
      }.padding(.leading, 9).padding(.trailing, 12).frame(minHeight: 36).background(T.ink(on ? 0.06 : 0), in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.14), lineWidth: 0.5)).contentShape(Capsule())
    }.buttonStyle(.plain).accessibilityLabel("\(r.soul.name) \(place)").accessibilityAddTraits(on ? .isSelected : []).accessibilityHint(on ? L("ไม่ส่งถึงแชทนี้", "Leaves this one out") : L("ส่งถึงแชทนี้ด้วย", "Sends to this one, too"))
  }
}

/// one after another, and onto the next line when there is no room
struct FlowRow: Layout {
  var spacing: CGFloat = 8
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = proposal.width ?? .infinity, p = places(w, subviews)
    return CGSize(width: w.isFinite ? w : p.map(\.maxX).max() ?? 0, height: p.map(\.maxY).max() ?? 0)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (s, r) in zip(subviews, places(b.width, subviews)) { s.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: ProposedViewSize(r.size)) } }
  private func places(_ w: CGFloat, _ subviews: Subviews) -> [CGRect] {
    var at = CGPoint.zero, row: CGFloat = 0
    return subviews.map { s in
      var z = s.sizeThatFits(.unspecified)
      z.width = min(z.width, w)
      if at.x > 0, at.x + z.width > w { at = CGPoint(x: 0, y: at.y + row + spacing); row = 0 }
      defer { at.x += z.width + (z.width > 0 ? spacing : 0); row = max(row, z.height) }
      return CGRect(origin: at, size: z)
    }
  }
}

/// after it went out: to how many, who did not take it, and the way to the answers
struct CastNote: View {
  let nav: Nav, cast: Cast
  var body: some View {
    HStack(spacing: 10) {
      if cast.isOut { Image(systemName: cast.failed.isEmpty ? "checkmark" : "exclamationmark.triangle").sign(14, .semibold).foregroundStyle(cast.failed.isEmpty ? T.success : T.needs).accessibilityHidden(true) }
      else { SpinArc(T.text2, width: 2).frame(width: 16, height: 16) }
      Txt(!cast.isOut ? L("กำลังส่งถึง \(cast.to.count) แชท", "Sending to \(cast.to.count) chats") : cast.failed.isEmpty ? L("ส่งถึง \(cast.to.count) แชทแล้ว", "Sent to \(cast.to.count) chats") : L("ส่งถึง \(cast.to.count - cast.failed.count) จาก \(cast.to.count) แชท", "Sent to \(cast.to.count - cast.failed.count) of \(cast.to.count) chats"), .label, T.text).lineLimit(1)
      Button { nav.about = Casts.page; nav.page = .places } label: { Txt(L("ดูคำตอบ", "See the answers"), .label.weight(.semibold), T.accentText).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain)
      RoundButton("xmark", L("ปิด", "Close"), size: 28) { withAnimation { Casts.shared.isShut = true } }
    }.padding(.leading, 18).padding(.trailing, 2).glassEffect(.regular.tint(T.page.opacity(0.72)), in: .capsule).frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// what everybody answered to the last message that went to several: in one place, as it comes in
struct CastPage: View {
  let nav: Nav
  var body: some View {
    let cast = Casts.shared.last
    PaperPage(L("คำตอบ", "Answers")) {
      if let cast {
        let rows = cast.to.compactMap { id in Here.board.body(id).flatMap { b in Here.board.soul(of: id).map { ChatRow($0, b, nav) } } }, done = rows.count { answer($0, cast) != nil }
        VStack(alignment: .leading, spacing: 4) {
          Txt("“\(cast.text)”", .heading, T.text).lineLimit(5).whole()
          Txt(L("ส่งถึง \(cast.to.count) แชท \(Say.time(cast.at)) · ตอบแล้ว \(done)", "Sent to \(cast.to.count) chats at \(Say.time(cast.at)) · \(done) answered"), .preview, T.text2).whole()
        }.padding(.horizontal, 6)
        PaperBlock { ForEach(rows) { line($0, cast) } }
          .task(id: cast.id) { while !Task.isCancelled { nav.store.peek(cast.to); try? await Task.sleep(for: .seconds(2)) } }
      } else { Nothing("megaphone", L("ยังไม่ได้ส่งถึงหลายแชท", "Nothing sent to several yet"), L("กดรูปโทรโข่งในช่องพิมพ์เพื่อเลือกว่าจะส่งถึงใครบ้าง", "Tap the megaphone at the text field to choose whom.")) }
    }
  }
  /// its words to this message, not to anything before it
  private func answer(_ r: ChatRow, _ cast: Cast) -> String? {
    guard let c = r.chat, let said = c.hand, said > cast.at.addingTimeInterval(-20), let a = c.answer, a.author == .oracle, !a.text.isEmpty else { return nil }
    return a.text
  }
  private func line(_ r: ChatRow, _ cast: Cast) -> some View {
    let said = answer(r, cast), why = cast.failed[r.id]
    let (words, ink): (String, Color) = if let why { (L("ไม่รับข้อความ: \(why)", "Did not take it: \(why)"), T.danger) } else if r.needs { (r.chat.map { Say.line($0).text } ?? L("รอคุณตอบ", "Waiting for you"), T.needs) }
      else if let said { (said, T.text) } else if r.works, let c = r.chat { (nav.line(c).text, T.text2) } else { (L("ยังไม่ตอบ", "No answer yet"), T.text2) }
    return Button { nav.closeLayers(); nav.go(r.id) } label: {
      HStack(alignment: .top, spacing: 12) {
        FaceView(Here.face(r.soul), size: 36)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 6) { Txt(r.soul.name, .name, T.text).lineLimit(1).layoutPriority(1); Txt(Here.spot(r.body, r.soul), .preview, T.text2).lineLimit(1); Spacer(minLength: 6); StateMark(row: r) }
          Txt(words, .preview, ink).lineLimit(5).multilineTextAlignment(.leading).whole()
        }
      }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
    }.buttonStyle(Press(shape: Rectangle())).accessibilityLabel([r.soul.name, Here.spot(r.body, r.soul), words].joined(separator: ", "))
  }
}
