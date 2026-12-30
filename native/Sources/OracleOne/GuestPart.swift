import OracleCore
import OracleKit
import SwiftUI

/// On the card about an app that draws its page by itself: that it does, whose program that is, and what stands round it. The yes to the app is the yes to this program, too: the hash
/// on the button is made of its source as well. The second yes is macOS's own, and is asked where it draws, in Oracle Desk
struct GuestPart: View {
  let plugin: Plugin, folder: URL
  /// the version before drew by itself, too, with another program
  let isOther: Bool
  var body: some View {
    if let g = plugin.guest, !plugin.guestPlaces.isEmpty {
      let n = g.split(separator: 10, omittingEmptySubsequences: false).count
      HStack(alignment: .top, spacing: 14) {
        Image(systemName: "paintbrush.pointed").font(.system(size: 16)).foregroundStyle(T.text2).frame(width: 24, height: 20).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Txt(L("วาดหน้าของมันเอง", "Draws its page by itself"), .cardTitle, T.text)
          Txt(L("บน Mac มันวาดหน้าของมันเองด้วยโปรแกรม Swift \(n) บรรทัด Mac นี้คอมไพล์จากซอร์สที่คุณเปิดอ่านได้ แล้วรันแยกจากแอปของเรา เห็นได้เท่าที่ปลั๊กอินตัวนี้เห็น ไม่มากกว่านั้น", "On a Mac it draws its page with a Swift program of \(n) lines. This Mac compiles it from the source, which you can read, and runs it apart from our app. It sees no more than this plugin does."), .body, T.text2).fixedSize(horizontal: false, vertical: true)
          Txt(L("หน้าของมันเปิดจากหน้าแอปของ Oracle Desk ครั้งแรกที่เปิด macOS จะถามคุณอีกหนึ่งครั้ง", "You open its page from Apps in Oracle Desk. The first time, macOS asks you once more."), .body, T.text2).fixedSize(horizontal: false, vertical: true)
          if isOther { Txt(L("โปรแกรมนี้ต่างจากรุ่นที่ใช้อยู่", "This program is another one than in the version you use"), .body.weight(.semibold), T.needs).fixedSize(horizontal: false, vertical: true) }
        }.frame(maxWidth: .infinity, alignment: .leading)
        Button(L("ซอร์ส", "Source")) { Mac.reveal(folder.appending(path: Plugin.guestSource).path) }.buttonStyle(Pill(height: 30)).accessibilityLabel(L("ซอร์สของสิ่งที่มันวาด", "The source of what it draws"))
      }.padding(.leading, 13).padding(.trailing, 14).padding(.vertical, 11).background(T.ink(0.045), in: .rect(cornerRadius: 12, style: .continuous))
    }
  }
}
