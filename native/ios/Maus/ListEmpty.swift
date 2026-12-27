import OracleCore
import OracleKit
import SwiftUI

/// "hidden", and back with one tap
struct UndoLine: View {
  let nav: Nav
  var body: some View {
    ZStack {
      if let h = ListUndo.shared.hidden {
        HStack(spacing: 8) {
          Txt(L("ซ่อน \(h.name) แล้ว", "\(h.name) is hidden"), .preview, T.text).lineLimit(2)
          Spacer(minLength: 4)
          Button(L("เลิกซ่อน", "Undo")) { withAnimation { ListUndo.shared.undo(nav) } }.font(.body.weight(.semibold)).foregroundStyle(T.accentText).frame(minHeight: 44)
        }.padding(.horizontal, 20).glassEffect(.regular, in: .capsule).padding(.horizontal, 20).padding(.bottom, 8).transition(.opacity.combined(with: .offset(y: 12)))
      }
    }.animation(.snappy(duration: 0.25), value: ListUndo.shared.hidden)
  }
}

/// connected, and no oracle to talk to
struct NobodyYet: View {
  let nav: Nav
  var body: some View {
    if nav.store.connection.isOnline {
      Nothing("bubble.left.and.bubble.right", L("ยังไม่มี oracle", "No oracles yet"), L("โฟลเดอร์ที่คุณใช้ Claude Code บนคอม จะขึ้นที่นี่เอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in on your computer show up here by themselves while purrbot runs.")) {
        Button(L("ดูอีกครั้ง", "Look again")) { Task { await nav.store.refresh() } }.buttonStyle(Pill(kind: .ink))
      }.padding(.top, 60)
    }
  }
}

/// the list is on its way: quiet rows where the chats will stand
struct ListWaits: View {
  @State private var late = false
  var body: some View {
    VStack(spacing: 0) {
      ForEach(0..<6) { i in
        HStack(spacing: 14) {
          Circle().fill(T.ink(0.07)).frame(width: 52, height: 52)
          VStack(alignment: .leading, spacing: 10) { Capsule().fill(T.ink(0.08)).frame(width: [120, 90, 140, 100, 130, 80][i], height: 13); Capsule().fill(T.ink(0.05)).frame(width: [220, 180, 240, 150, 200, 230][i], height: 11) }
          Spacer(minLength: 0)
        }.padding(.horizontal, 22).frame(minHeight: 72)
      }
    }
    // a quick answer never blinks
    .opacity(late ? 1 : 0).task { try? await Task.sleep(for: .seconds(0.3)); withAnimation { late = true } }
    .accessibilityElement().accessibilityLabel(L("กำลังโหลดรายชื่อ", "Loading the list"))
  }
}
