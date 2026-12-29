import OracleCore
import OracleKit
import SwiftUI

/// All chats of one oracle, computer by computer. Two of them do not know what the other was told, so the person chooses, and sees by the last
/// words of each which one is meant
struct PlacesPage: View {
  let nav: Nav
  var body: some View {
    let soul = Here.board.souls.first { $0.id == nav.about }
    PaperPage(soul.map { L("แชทของ \($0.name)", "Chats of \($0.name)") } ?? "") {
      if let soul {
        HStack(spacing: 14) {
          FaceView(Here.face(soul), size: 56)
          VStack(alignment: .leading, spacing: 1) {
            Txt(L("\(soul.name) มี \(soul.bodies.count) แชท", "\(soul.name) has \(soul.bodies.count) chats"), .heading, T.text).whole().accessibilityAddTraits(.isHeader)
            Txt(L("แต่ละแชทไม่รู้เรื่องของอีกแชท เลือกอันที่จะคุย", "None knows what the other was told. Choose one."), .preview, T.text2).whole()
          }
        }.padding(.horizontal, 6)
        let all = Everywhere.places(soul, nav).count
        if all > 1 { Button { nav.closeLayers(); nav.goAll(soul) } label: { Label(L("อ่านรวมทั้ง \(all) ที่ และพิมพ์ถึงทุกที่", "All \(all) in one, and write to all"), systemImage: "square.stack").frame(maxWidth: .infinity) }.buttonStyle(Pill(kind: .ink)) }
        ForEach(Spot.all(soul, nav)) { p in PaperBlock([p.name, p.session == "default" ? "" : p.session].filter { !$0.isEmpty }.joined(separator: "  ")) { ForEach(p.rows) { PlaceLine(nav: nav, row: $0, title: p.title($0)) } } }
      } else { Nothing("circle.hexagongrid", L("ไม่อยู่แล้ว", "Not there any more"), L("oracle ตัวนี้ไม่ได้เปิดอยู่ที่ไหนเลย", "This oracle is not open anywhere.")) }
    }
  }
}

/// one of them: its state, what it is about, and its last words to the person
struct PlaceLine: View {
  let nav: Nav, row: ChatRow, title: String
  var body: some View {
    let l = row.chat.map { nav.line($0) } ?? ("", .plain), on = row.id == nav.chat
    Button { nav.closeLayers(); nav.go(row.id) } label: {
      HStack(alignment: .top, spacing: 10) {
        StateMark(row: row).padding(.top, 3)
        VStack(alignment: .leading, spacing: 1) {
          HStack(spacing: 7) {
            Txt(title, .name, T.text).lineLimit(1)
            if row.unread { Circle().fill(T.accent).frame(width: 9, height: 9).accessibilityLabel(L("ยังไม่ได้อ่าน", "Not read")) }
            Spacer(minLength: 8)
            RowTime(row: row)
          }
          Txt(l.0.isEmpty ? BodyState.words(row.body.status) : l.0, .preview, l.1 == .needs ? T.needs : l.1 == .failed ? T.danger : T.text2).lineLimit(2).multilineTextAlignment(.leading)
        }
        if on { Image(systemName: "checkmark").sign(14, .semibold).foregroundStyle(T.accentText).padding(.top, 5).accessibilityLabel(L("เปิดอยู่", "Open now")) }
      }.padding(.horizontal, 16).padding(.vertical, 11).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
    }.buttonStyle(Press(shape: Rectangle())).accessibilityLabel([title, row.body.place, BodyState.words(row.needs ? "blocked" : row.body.status), l.0].joined(separator: ", ")).contextMenu { RowMenu(nav: nav, row: row) }
  }
}
