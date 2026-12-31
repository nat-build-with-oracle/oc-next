import OracleCore
import OracleKit
import SwiftUI

// Two who stand side by side have one field more, under both: what is written there goes to each of them, as ⌘J of herdr does it. Their own fields stay as they are.

/// what is being written to both
@MainActor @Observable final class Both {
  var draft = "" { didSet { if draft != oldValue { isAsked = false; slash.index = 0 } } }
  /// a command does something at once, and in two terminals: it goes out with the second press only
  var isAsked = false
  let focus = ComposerFocus(), slash = Slash()
}

extension Desk {
  /// Side by side, with nothing between them
  var hasBoth: Bool { horn == nil && filled == nil && tear == nil && opened.count == 2 && (joined != nil || !hasPage(width)) }
  /// from left to right. Whoever asks something takes no words now
  var bothHear: [Watch] { opened.filter { $0.asks == nil && $0.session.map { Mood($0) != .needs } == true }.sorted { $0.edge == .left && $1.edge == .right } }
  func called(_ w: Watch) -> String { w.session.map { names[$0.id] ?? $0.soul } ?? "" }
  func tellBoth() {
    let text = both.draft.trimmingCharacters(in: .whitespacesAndNewlines), to = bothHear
    guard hasBoth, !text.isEmpty, !to.isEmpty else { return }
    if Horn.isCommand(text), to.count > 1, !both.isAsked { both.isAsked = true; return }
    // (words say that they went to both: an oracle need not answer as if it were the only one)
    let words = Horn.isCommand(text) || to.count == 1 ? text : "[⌘J from Oracle Desk → \(to.map(called).joined(separator: " + "))] \(text)"
    both.draft = ""
    for w in to { w.says(words, reach) }
  }
}

struct BothBox: View {
  let desk: Desk
  static let tall: CGFloat = OneField.tall
  var body: some View {
    let to = desk.bothHear
    let hint = switch to.count { case 2: L("ถึงทั้งคู่: \(desk.called(to[0])) กับ \(desk.called(to[1]))", "To both: \(desk.called(to[0])) and \(desk.called(to[1]))"); case 1: L("ถึง \(desk.called(to[0])) อีกตัวรอคำตอบอยู่", "To \(desk.called(to[0])). The other one waits for an answer"); default: L("ทั้งคู่รอคำตอบของคุณอยู่", "Both wait for your answer") }
    OneField(desk: desk, b: desk.both, to: to, hint: hint, ask: L("คำสั่งนี้จะทำทันทีทั้งสองที่ กดส่งอีกครั้งเพื่อยืนยัน", "This runs at once in both. Send it once more to be sure"), label: L("ส่งให้ทั้งคู่", "Send to both")) { desk.tellBoth() }
      .accessibilityElement(children: .contain).accessibilityLabel(L("ส่งให้ทั้งคู่", "Say it to both"))
  }
}

/// one field whose words go to several: to both who stand side by side, or to a room (Room.swift)
struct OneField: View {
  let desk: Desk, b: Both, to: [Watch], hint: String, ask: String, label: String, send: () -> Void
  static let tall: CGFloat = 48
  var body: some View {
    @Bindable var b = b
    let size = Role.chat.size, line = ComposerField.line(size), off = b.draft.allSatisfy(\.isWhitespace) || to.isEmpty, accounts = to.compactMap { $0.session?.account }
    var keys: ComposerKeys { var k = ComposerKeys { send() }; k.escape = { b.focus.drop(); return true }; Slash.into(&k, desk, accounts, b.slash, $b.draft); return k }
    VStack(alignment: .leading, spacing: 8) {
      if b.isAsked { Txt(ask, .small.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 14).padding(.top, 10) }
      SlashList(desk: desk, accounts: accounts, slash: b.slash, focus: b.focus, words: $b.draft)
      HStack(alignment: .bottom, spacing: 10) {
        Image(systemName: "megaphone.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(T.text2).frame(height: Self.tall)
        ComposerField(text: $b.draft, focus: b.focus, placeholder: hint, size: size, color: T.text, hint: T.text3, maxHeight: line * 6, keys: keys, onFiles: { _ in }).padding(.vertical, (Self.tall - line) / 2).disabled(to.isEmpty)
        Button { send() } label: {
          HStack(spacing: 5) { Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)); Text("\(to.count)").font(.system(size: 14, weight: .bold)).monospacedDigit() }.foregroundStyle(off ? T.text3 : b.isAsked ? .white : T.onText).padding(.horizontal, 13).frame(height: 36).background(off ? T.ink(0.1) : b.isAsked ? T.needs : T.text, in: .capsule).contentShape(Capsule())
        }.buttonStyle(.plain).hand(!off).disabled(off).padding(.bottom, (Self.tall - 36) / 2).help(label).accessibilityLabel(label)
      }.padding(.leading, 18).padding(.trailing, 6)
    }
    .background(T.float, in: .rect(cornerRadius: Self.tall / 2, style: .continuous)).overlay(PillRim(T.ink(b.focus.hasCursor ? 0.55 : 0.16), lineWidth: b.focus.hasCursor ? 1.5 : 1, corner: Self.tall / 2).allowsHitTesting(false))
  }
}
