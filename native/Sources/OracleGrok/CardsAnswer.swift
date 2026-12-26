import OracleCore
import OracleKit
import SwiftUI

/// what the oracle wants to do, in full: the command, or the file with its old and new text
struct CardsRequest: View {
  let parts: [AskPart], folder: String?
  @Binding var whole: Bool
  /// darker than the card, so the command stands out as the thing to read
  static let well = Color(light: "#F1F2F4", dark: "#0C0C0C")
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(parts) { p in
        VStack(alignment: .leading, spacing: 2) {
          if let t = Say.part(p.kind) { Txt(t, .section, T.text3) }
          SurfaceText(text: p.kind == .file ? Say.path(p.text, in: folder) : p.text, color: p.kind == .main || p.kind == .file ? T.text : T.text2, whole: $whole).help(p.kind == .file ? p.text : "")
        }
      }
    }
    .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
    .background(Self.well, in: .rect(cornerRadius: 10, style: .continuous))
  }
}

/// Deny on the left, both kinds of Allow on the right. Deny first asks why, in the same place; the reason may stay empty.
struct CardsVerdict: View {
  let ask: Ask, height: CGFloat, hasKeys: Bool
  /// this card itself listens to the keys. They are the menu bar's, but its three items stay grey after the start (the
  /// kit's Commands are not drawn again when a request comes), so the card in the chat answers to them too
  var takesKeys = false
  let offline: Bool
  /// nothing is allowed half read: until a long request is open, the button and the keys open it
  let seen: Bool, read: () -> Void
  let answer: (AskAnswer) -> Void
  @State private var denying = false
  @State private var reason = ""
  var body: some View {
    if denying {
      VStack(alignment: .trailing, spacing: 10) {
        SurfaceField(height: 34) {
          KeyField(L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)"), text: $reason, size: 13, color: T.text, hint: T.text3) { k in
            switch k { case .take: deny(); return true; case .escape: denying = false; return true; default: return false }
          }
        }
        HStack(spacing: 8) {
          Button(L("กลับ", "Back")) { denying = false }.buttonStyle(Capsuled(kind: .plain, height: height)).help("Esc")
          Button(L("ไม่อนุญาต", "Deny"), action: deny).buttonStyle(Capsuled(kind: .accent, height: height)).help(L("บอกเหตุผลนี้กับ oracle  ↩", "Tell the oracle this reason  ↩"))
        }
      }
    } else {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) { no; Spacer(minLength: 4); always(short: false); yes }
        HStack(spacing: 6) { no; Spacer(minLength: 2); always(short: true); yes }
        VStack(alignment: .trailing, spacing: 8) { HStack(spacing: 8) { no; Spacer(minLength: 4); yes }; always(short: false) }
      }.disabled(offline)
    }
  }
  private func deny() { let r = reason.trimmingCharacters(in: .whitespacesAndNewlines); answer(.deny(reason: r.isEmpty ? nil : r)) }
  private func key(_ k: KeyEquivalent, _ m: EventModifiers) -> KeyboardShortcut? { takesKeys ? KeyboardShortcut(k, modifiers: m) : nil }
  private func tip(_ words: String, _ keys: String) -> String { offline ? L("ต่อเซิร์ฟเวอร์ไม่ได้ ตอบได้เมื่อต่อกลับมา", "No connection. You can answer when it is back.") : hasKeys ? "\(words)  \(keys)" : words }
  private var no: some View {
    Button(L("ไม่อนุญาต", "Deny")) { denying = true }.buttonStyle(Capsuled(kind: .bordered, height: height))
      .keyboardShortcut(key("d", [.command, .shift])).help(tip(L("ไม่ให้ทำ และบอกเหตุผลได้", "Do not let it, and say why if you like"), "⇧⌘D"))
  }
  private func always(short: Bool) -> some View {
    Button(Say.always(ask, short: short)) { answer(.allowAlways) }.buttonStyle(Capsuled(kind: .bordered, height: height)).disabled(!seen).keyboardShortcut(seen ? key(.return, [.command, .shift]) : nil)
      .background { if !seen { Button("") { read() }.keyboardShortcut(key(.return, [.command, .shift])).opacity(0).accessibilityHidden(true) } }
      .accessibilityLabel(Say.always(ask)).help(tip(L("ให้ทำ แล้วไม่ถามอีก: ", "Do it, and do not ask again: ") + Say.always(ask), "⇧⌘↩"))
  }
  private var yes: some View { Button(seen ? L("อนุญาต", "Allow") : L("ดูทั้งหมดก่อน", "Read it all first")) { seen ? answer(.allow) : read() }.buttonStyle(Capsuled(kind: .needs, height: height)).keyboardShortcut(key(.return, .command)).help(tip(seen ? L("อนุญาตครั้งนี้ครั้งเดียว", "Allow it this once") : L("เปิดดูจนจบ แล้วค่อยอนุญาต", "Open it to the end, then allow"), "⌘↩")) }
}

/// the choices of a menu: a click answers. A choice that takes words opens a field in its own row.
struct CardsMenu: View {
  let options: [AskOption], height: CGFloat, hasKeys: Bool, offline: Bool
  /// the question has to be opened first
  var isShut = false
  let answer: (AskAnswer) -> Void
  @State private var writing: Int?
  @State private var words = ""
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Group { ForEach(options) { o in if writing == o.id { field(o) } else { row(o) } } }.disabled(isShut)
      HStack(spacing: 8) {
        Button(L("ยกเลิก", "Cancel")) { answer(.cancel) }.buttonStyle(Capsuled(kind: .bordered, height: height)).help(L("ปิดเมนูนี้โดยไม่เลือก", "Close this menu without a choice"))
        Spacer(minLength: 4)
        if isShut { Txt(L("อ่านคำถามให้หมดก่อน", "Read all of the question first"), .small, T.text2).lineLimit(1) }
        else if hasKeys, writing == nil { Txt(L("คลิก หรือกดเลข", "Click, or press a number"), .small, T.text3).lineLimit(1) }
      }.padding(.top, 6)
    }.disabled(offline)
  }
  private func row(_ o: AskOption) -> some View {
    Button { if o.takesText { words = ""; writing = o.id } else { answer(.choose(o.id, text: nil)) } } label: {
      HStack(spacing: 10) {
        number(o.id)
        VStack(alignment: .leading, spacing: 1) {
          Txt(o.label, .preview, T.text)
          if let s = o.sub, !s.isEmpty { Txt(s, .small, T.text2) }
        }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        if o.takesText { Image(systemName: "pencil").font(.system(size: 13)).foregroundStyle(T.text2).accessibilityHidden(true) }
      }.padding(.horizontal, 10).padding(.vertical, 7).frame(minHeight: 40)
    }.buttonStyle(SurfacePress(radius: 10, rest: 0.045)).help(o.takesText ? L("พิมพ์คำตอบเอง", "Type your own answer") : hasKeys && o.id < 10 ? "\(o.label)  \(o.id)" : o.label)
  }
  private func field(_ o: AskOption) -> some View {
    func send() { let w = words.trimmingCharacters(in: .whitespacesAndNewlines); if !w.isEmpty { answer(.choose(o.id, text: w)) } }
    return VStack(alignment: .trailing, spacing: 8) {
      HStack(spacing: 10) {
        number(o.id)
        KeyField(o.label, text: $words, size: 14, color: T.text, hint: T.text3) { k in
          switch k { case .take: send(); return true; case .escape: writing = nil; return true; default: return false }
        }
      }.frame(minHeight: 26)
      HStack(spacing: 8) {
        Button(L("กลับ", "Back")) { writing = nil }.buttonStyle(Capsuled(kind: .plain, height: 26)).help("Esc")
        Button(L("ส่งคำตอบ", "Send"), action: send).buttonStyle(Capsuled(kind: .accent, height: 26)).disabled(words.trimmingCharacters(in: .whitespaces).isEmpty).help("↩")
      }
    }
    .padding(.horizontal, 10).padding(.vertical, 7).background(T.ink(0.045), in: .rect(cornerRadius: 10, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.accent, lineWidth: 1))
  }
  private func number(_ n: Int) -> some View { Text("\(n)").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(T.text).frame(width: 22, height: 22).background(T.ink(0.1), in: .rect(cornerRadius: 6, style: .continuous)) }
}
