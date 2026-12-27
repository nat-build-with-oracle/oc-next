import OracleCore
import OracleKit
import SwiftUI

/// All chats of one oracle, computer by computer. Two of them do not know what the other was told, so the person chooses, and sees by the
/// last words of each which one is meant
struct PlacesPage: View {
  let nav: Nav, lead: CGFloat, showsList: Bool
  var body: some View {
    let soul = Here.board.souls.first { $0.id == nav.about }
    VStack(spacing: 0) {
      HStack { if showsList { ShowList(nav: nav).padding(.leading, lead) }; Spacer(minLength: 0) }.frame(height: 40).background(Color.clear.dragsWindow())
      if let soul {
        ScrollView {
          VStack(alignment: .leading, spacing: 18) {
            head(soul)
            ForEach(Spot.all(soul, nav)) { p in
              VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { Txt(p.name, Role(14, .semibold, line: 20, thai: 22), T.text); if p.session != "default" { Txt(p.session, .body, T.text2) } }.padding(.leading, 2).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) { ForEach(Array(p.rows.enumerated()), id: \.element.id) { i, r in PlaceLine(nav: nav, row: r, title: p.title(r)).overlay(alignment: .top) { if i > 0 { Rectangle().fill(T.ink(0.09)).frame(height: 1) } } } }
                  .clipShape(.rect(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1).allowsHitTesting(false))
              }
            }
          }.frame(maxWidth: 640, alignment: .leading).padding(.horizontal, 20).padding(.bottom, 28).frame(maxWidth: .infinity)
        }
      } else { DetailsEmpty("circle.hexagongrid", L("ไม่อยู่แล้ว", "Not there any more"), L("oracle ตัวนี้ไม่ได้เปิดอยู่ที่ไหนเลย", "This oracle is not open anywhere.")).frame(maxHeight: .infinity) }
    }
  }
  private func head(_ s: Soul) -> some View {
    HStack(spacing: 12) {
      FaceView(Here.face(s), size: 46)
      VStack(alignment: .leading, spacing: 0) {
        Txt(L("\(s.name) มี \(s.bodies.count) แชท", "\(s.name) has \(s.bodies.count) chats"), .title, T.text)
        Txt(L("แต่ละแชทไม่รู้เรื่องของอีกแชท เลือกอันที่จะคุย", "None knows what the other was told. Choose one."), .body, T.text2).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

private struct PlaceLine: View {
  let nav: Nav, row: ChatRow, title: String
  var body: some View {
    let line = row.chat.map { nav.line($0) } ?? ("", .plain), news = row.unread
    Hover("place:" + row.id) { over in
      Button { nav.go(row.id) } label: {
        VStack(alignment: .leading, spacing: 1) {
          HStack(spacing: 7) {
            if row.needs { Circle().fill(T.needsDot).frame(width: 9, height: 9) } else if row.works { SpinArc(T.accent, width: 2, part: 0.7).frame(width: 11, height: 11) }
            Txt(title, Role(15, .semibold, line: 21, thai: 23), T.text).lineLimit(1)
            if news { Circle().fill(T.accent).frame(width: 8, height: 8).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
            Spacer(minLength: 8)
            if case .working(_, let since) = row.chat?.state, RunningClock.knows(since) { RunningClock(since: since).font(Role.time.font).foregroundStyle(T.accentText) }
            else { Txt(Say.time(row.talked > 0 ? Date(timeIntervalSince1970: row.talked / 1000) : row.chat?.at), .time, T.text3).fixedSize() }
          }
          Txt(line.0.isEmpty ? BodyState.words(row.body.status) : line.0, .preview, RowInk.tone(line.1)).lineLimit(1)
        }.padding(.horizontal, 14).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(over ? 0.04 : 0)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().help("\(row.body.place) · \(row.body.pane)\n\(row.body.title)").accessibilityLabel([title, row.body.place, BodyState.words(row.body.status), line.0].joined(separator: ", "))
        .contextMenu { RowMenu(nav: nav, body_: row.body) }
    }
  }
}

/// herdr's words for a pane, in plain ones
@MainActor enum BodyState {
  static func words(_ status: String) -> String {
    switch status {
    case "blocked": L("รอคุณตอบ", "waiting for you")
    case "working": L("กำลังทำ", "working")
    case "done": L("เสร็จแล้ว", "finished")
    case "asleep": L("หลับ", "asleep")
    default: L("ว่าง", "free")
    }
  }
}
