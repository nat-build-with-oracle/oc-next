import OracleCore
import OracleKit
import SwiftUI

/// The one place to type. Over it, only while there is something to say: trouble, waiting messages, names after an "@".
/// What goes along with the message (a quote, files) lies inside.
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  @State private var sent = 0
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    VStack(spacing: 8) {
      if let t = LineTrouble.now(nav.store) { TroubleRow(trouble: t).padding(.leading, 12) }
      else if let p = c.problem, !p.isEmpty { Told(symbol: "exclamationmark.triangle", words: Say.problem(p), color: T.danger, closes: true) { IconKey("xmark", L("ปิด", "Close"), size: 14) { c.problem = nil } }.padding(.leading, 12) }
      if !c.queue.isEmpty { QueueView(nav: nav, c: c, chat: chat) }
      if !nav.mentions.isEmpty { MentionList(nav: nav) }
      capsule
    }
    .padding(.horizontal, 12).readingWidth(720 + 24).padding(.top, 8).padding(.bottom, 8)
    .sensoryFeedback(.impact(weight: .light), trigger: sent)
  }

  private var capsule: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let q = c.quote { ComposerQuote(quote: q) { c.quote = nil } }
      if !c.files.isEmpty { ComposerFiles(c: c, isOff: isOff) }
      // the keys stand in the middle of the last line, however large the reader's text is
      let line = ComposerField.line(Role.scaled(Role.chat.size, reader)), high = max(44, line)
      HStack(alignment: .bottom, spacing: 4) {
        AttachMenu(nav) { Sign("plus", 20, T.text).dynamicTypeSize(...DynamicTypeSize.accessibility1).touchable().frame(height: high) }
        ComposerField(text: $c.draft, focus: nav.focus, placeholder: hint, size: Role.chat.size, color: T.text, hint: T.text2, keys: keys) { nav.store.attach($0, to: c.id) }
          .padding(.vertical, (high - line) / 2)
        if c.canStop { RoundKey(symbol: "stop.fill", words: L("หยุดคำตอบนี้", "Stop this answer"), kind: c.canSend ? .quiet : .ink) { nav.store.stopTurn(c.id) }.mark(.stop).frame(height: high) }
        if !c.canStop || c.canSend { RoundKey(symbol: c.sendsWhenUp && isOff ? "clock" : "arrow.up", words: sendWords, kind: .blue, turns: c.sendsWhenUp && !isOff, run: send).disabled(!c.canSend).mark(.send).frame(height: high) }
      }.padding(5)
    }
    .background(T.field, in: .rect(cornerRadius: 27, style: .continuous)).contentShape(.rect(cornerRadius: 27)).onTapGesture { nav.focus.call() }
  }
  /// while something goes on: what one types now comes after it. The kit's sentences for that and for a topic are too long for a phone
  private var hint: String {
    if c.isBusy || !chat.asks.isEmpty { return L("ข้อความถัดไป", "Next message") }
    guard chat.kind == .topic else { return Say.placeholder(chat, busy: false) }
    return c.isEmpty ? L("ข้อความแรก", "First message") : L("พิมพ์ในเรื่องนี้", "Message in this topic")
  }
  private var isOff: Bool { !nav.store.connection.isOnline }
  private var sendWords: String {
    if c.sendsWhenUp { return isOff ? L("จะไปเองเมื่อต่อติด", "Goes out when connected") : L("จะไปเองเมื่อไฟล์พร้อม", "Goes out when the file is ready") }
    return c.isBusy ? L("ส่ง จะไปต่อคิวให้", "Send, it waits its turn") : L("ส่ง", "Send")
  }
  private var keys: ComposerKeys { var k = nav.keys; k.send = send; return k }
  private func send() { guard c.canSend else { return }; nav.send(); sent += 1 }
}

/// the round keys in the text field: 38 to look at, 44 to touch
private struct RoundKey: View {
  enum Kind { case blue, ink, quiet }
  let symbol: String, words: String, kind: Kind
  /// it was pressed, and a file is still on its way
  var turns = false
  let run: () -> Void
  @Environment(\.isEnabled) private var on
  var body: some View {
    let (ground, ink): (Color, Color) = switch kind {
    case .blue: on ? (T.accent, T.onAccent) : (T.ink(0.1), T.text2)
    case .ink: (T.badge, T.onBadge)
    case .quiet: (T.ink(0.1), T.text)
    }
    Button(action: run) {
      Image(systemName: symbol).font(.system(size: symbol == "stop.fill" ? 14 : 18, weight: .semibold)).foregroundStyle(ink).opacity(turns ? 0 : 1).frame(width: 38, height: 38).background(ground, in: .circle).overlay { if turns { SpinArc(ink).frame(width: 18, height: 18) } }.touchable().contentShape(.hoverEffect, .circle).hoverEffect(.lift)
    }.buttonStyle(Dims()).accessibilityLabel(words)
  }
}

/// the message one answers
private struct ComposerQuote: View {
  let quote: Quote, close: () -> Void
  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      VStack(alignment: .leading, spacing: 0) {
        Txt(L("ตอบ \(quote.name)", "Reply to \(quote.name)"), .section, T.text)
        Txt(quote.text, .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      }.padding(.top, 12).accessibilityElement(children: .combine)
      Spacer(minLength: 4)
      IconKey("xmark", L("ไม่ตอบข้อความนี้", "Do not quote it"), size: 14, action: close)
    }.padding(.leading, 18).padding(.trailing, 5)
  }
}

/// pictures and files that go with the next message
private struct ComposerFiles: View {
  let c: Conversation
  /// no connection: they wait for it, and go up then
  let isOff: Bool
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(c.files) { f in
          // a photo that still comes out of iCloud is a square that waits by itself; what is here goes up to the computer
          let loads = f.path.isEmpty, goesUp = loads && (f.local != nil || !f.isImage)
          Group {
            if f.isImage { Picture(f, width: 72, height: 72, radius: 12).opacity(goesUp ? 0.4 : 1).overlay { if goesUp { GoesUp(waits: isOff) } } }
            else { FileLine(file: f, goesUp: goesUp, waits: isOff).frame(maxWidth: 280).frame(height: 72) }
          }
            .padding(.top, 10).padding(.trailing, 10)
            .overlay(alignment: .topTrailing) {
              Button { c.files.removeAll { $0.id == f.id } } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(T.onBadge).frame(width: 22, height: 22).background(T.badge, in: .circle).overlay(Circle().strokeBorder(T.field, lineWidth: 2).padding(-2)).touchable()
              }.buttonStyle(Dims()).accessibilityLabel(L("เอา \(f.name) ออก", "Remove \(f.name)")).offset(x: 9, y: -9)
            }
            .accessibilityElement(children: .contain).accessibilityLabel(!loads ? f.name : isOff ? L("\(f.name) จะอัปโหลดเมื่อต่อติด", "\(f.name), goes up when connected") : L("กำลังอัปโหลด \(f.name)", "Uploading \(f.name)"))
        }
      }.padding(.horizontal, 16).padding(.top, 6)
    }.scrollBounceBehavior(.basedOnSize, axes: .horizontal).fixedSize(horizontal: false, vertical: true)
  }
}

/// "@" in a group: whom to ask
private struct MentionList: View {
  let nav: Nav
  var body: some View {
    let all = nav.mentions
    VStack(spacing: 0) {
      ForEach(Array(all.prefix(5).enumerated()), id: \.element.id) { i, m in
        if i > 0 { Hair().padding(.leading, 56) }
        Button { nav.focus.complete(m.name) } label: {
          HStack(spacing: 12) { FaceView(m.face, size: 28); Txt(m.name, .row, T.text).few(); Spacer(minLength: 0) }.padding(.horizontal, 16).frame(minHeight: 48)
            // the one Return takes, on a real keyboard
            .background(ComposerFocus.hasKeys && i == min(nav.mentionIndex, all.count - 1) ? T.ink(0.07) : .clear)
        }.buttonStyle(RowPress())
      }
    }.background(T.raised).clipShape(.rect(cornerRadius: 22, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(T.line))
  }
}
