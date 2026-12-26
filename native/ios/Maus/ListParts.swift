import OracleCore
import OracleKit
import SwiftUI

extension OracleStore {
  /// no line to the computer: what needs one is grey, so that nothing only seems to work
  var isOff: Bool { if case .offline = connection { return true }; return false }
}
extension Nav {
  /// the text field of the chat beside the list says already that the line is broken
  var saysTrouble: Bool { isSplit && chat != nil && find == nil }
}

/// no line to the computer: what it is, and the one thing that helps
struct TroubleCard: View {
  let trouble: LineTrouble
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let sign = Image(systemName: trouble.symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(T.needs).frame(width: 40, height: 40).background(T.needs.opacity(0.14), in: .circle).accessibilityHidden(true)
    let words = Txt(trouble.words, .preview, T.text).whole(), button = Button(trouble.button, action: trouble.run).buttonStyle(Pill())
    Group {
      if reader.isAccessibilitySize { VStack(alignment: .leading, spacing: 12) { sign; words; button }.frame(maxWidth: .infinity, alignment: .leading) }
      else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 12) { sign; words.frame(idealWidth: 160, maxWidth: .infinity, alignment: .leading); button.fixedSize() }
          // in a list beside a chat the words would stand in five short lines
          HStack(alignment: .top, spacing: 12) { sign; VStack(alignment: .leading, spacing: 10) { words; button }.frame(maxWidth: .infinity, alignment: .leading) }
        }
      }
    }.padding(12).paperCard(ring: T.needs.opacity(0.35)).accessibilityElement(children: .contain)
  }
}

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

/// nothing here: a sign, one line, and at most one thing to do
struct Nothing<Side: View>: View {
  let symbol: String, title: String, why: String, side: Side
  init(_ symbol: String, _ title: String, _ why: String, @ViewBuilder side: () -> Side = { EmptyView() }) { self.symbol = symbol; self.title = title; self.why = why; self.side = side() }
  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: symbol).font(.system(size: 28, weight: .regular)).foregroundStyle(T.text2).frame(width: 72, height: 72).background(T.ink(0.06), in: .circle).padding(.bottom, 8).accessibilityHidden(true)
      Txt(title, .heading, T.text).whole().accessibilityAddTraits(.isHeader)
      Txt(why, .body, T.text2).whole()
      side.padding(.top, 14)
    }.multilineTextAlignment(.center).frame(maxWidth: 380).padding(28).frame(maxWidth: .infinity)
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
