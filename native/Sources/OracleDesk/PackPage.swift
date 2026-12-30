import OracleCore
#if os(macOS)
import OracleGuest
#endif
import OracleKit
import SwiftUI

// The page of an app, under the head that PageFigures draws (docs/design-lab.md, "The page of an app"). It is asked for only while it is on the screen.
// Its parts are drawn by us. On a Mac an app may draw this place by itself instead (PluginGuest.swift), and the parts stand there wherever that cannot be shown.

struct PackPage: View {
  let desk: Desk, id: String, width: CGFloat
  @Environment(\.isNarrow) private var narrow
  /// it has been asked for a while, and nobody has said anything
  @State private var isLate = false
  var body: some View {
    let seen = desk.shelf.view(id, .page), side = PluginTiles.side(narrow), app = desk.pack(id), name = app?.name ?? id
    Group {
      #if os(macOS)
      if let g = app?.plugin?.guest, g.places.contains(.page), let seen {
        GuestPlace(id, name: name, guest: g, place: .page, value: seen.guest, lang: Prefs.shared.lang.rawValue, height: Self.high(width - 2 * side), isSeen: desk.isSeen, look: T.parts, does: { desk.does($0, k) }) { parts(seen, name, side) }
      } else { parts(seen, name, side) }
      #else
      parts(seen, name, side)
      #endif
    }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, side).padding(.top, 18).padding(.bottom, 24).shelved(desk.shelf, id, .page)
      .overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
      .task { try? await Task.sleep(for: .seconds(4)); isLate = !Task.isCancelled }
  }
  private var k: PluginShelf.Key { PluginShelf.Key(id: id, place: .page, size: nil) }
  /// how high a face of its own is: so that one sees all of it, whatever the window
  static func high(_ width: CGFloat) -> CGFloat { min(500, max(400, width * 0.62)) }
  private func parts(_ seen: PluginSeen?, _ name: String, _ side: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if let p = seen?.parts, !p.parts.isEmpty { PartsPage(p, width: width - 2 * side, look: T.parts, agent: { desk.agent($0, in: seen) }, does: { desk.does($0, k) }) }
      else if let s = seen?.stopped { said("pause.circle", L("\(name) หยุดอยู่", "\(name) has stopped"), Say.stopped(s), T.needs) { Button(L("ลองอีกครั้ง", "Try again")) { desk.shelf.again(k) }.buttonStyle(Pill(height: Hand.act)) } }
      else if let s = seen { if s.parts == nil { said("tray", L("รอข้อมูลแรก", "Waits for its first number"), L("oracle ตัวไหนส่งมาก็ได้", "Any oracle can bring it"), T.text2) { EmptyView() } } }
      else if isLate { said("moon.zzz", L("Oracle One ไม่ตอบ", "Oracle One does not answer"), L("มันเป็นตัวที่รัน\(name) เปิดไว้บน Mac แล้วหน้านี้จะมาเอง", "It runs \(name). Open it on your Mac, and this page comes by itself"), T.text2) { EmptyView() } }
      else { Color.clear.frame(height: 120) }
    }
  }
  private func said(_ symbol: String, _ title: String, _ words: String, _ ink: Color, @ViewBuilder _ button: () -> some View) -> some View {
    HStack(spacing: 14) {
      Image(systemName: symbol).font(.system(size: 20)).foregroundStyle(ink).frame(width: 28).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 1) { Txt(title, .crew, T.text); Txt(words, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
      Spacer(minLength: 8)
      button()
    }.padding(.horizontal, 16).padding(.vertical, 18).background(T.well, in: .rect(cornerRadius: 20, style: .continuous))
  }
}
extension Hand {
  /// a button with words in a box: the same everywhere. hasCard: Oracle One can show its card here, and only a press on that is a yes
  #if os(macOS)
  static let act: CGFloat = 34, hasCard = true
  #else
  static let act: CGFloat = 44, hasCard = false
  #endif
}
