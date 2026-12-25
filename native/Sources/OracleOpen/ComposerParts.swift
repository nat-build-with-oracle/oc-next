import OracleCore
import OracleKit
import SwiftUI

/// messages in line. Not sent yet: dashed all around, and it says when they go
struct QueueCard: View {
  let nav: Nav, c: Conversation, chat: Chat, offline: Bool
  @State private var all = false
  var body: some View {
    let q = c.queue, shown = all || q.count <= 4 ? q : Array(q.prefix(3))
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 6) {
        Image(systemName: "clock").font(.system(size: 11)).foregroundStyle(T.text3)
        Txt(L("ยังไม่ได้ส่ง", "Not sent yet"), .small.weight(.semibold), T.text2).fixedSize()
        Txt(offline ? L("ไปเองเมื่อต่อได้", "Goes when online") : !chat.asks.isEmpty ? L("ไปเองเมื่อคุณตอบด้านบน", "Goes when you have answered above") : L("ไปเองเมื่อว่าง", "Goes when it is free"), .small, T.text3).lineLimit(1)
      }.padding(.horizontal, 12).frame(minHeight: 28)
      ForEach(Array(shown.enumerated()), id: \.element.id) { i, item in
        HStack(spacing: 4) {
          Text("\(i + 1)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text3).frame(width: 16, alignment: .leading)
          if !item.files.isEmpty { Image(systemName: "paperclip").font(.system(size: 11)).foregroundStyle(T.text3) }
          Txt(item.text.isEmpty ? item.files.map(\.name).joined(separator: ", ") : Transcript.oneLine(item.text), .preview, T.text).lineLimit(1).help(item.text)
          Spacer(minLength: 6)
          IconButton(symbol: "pencil", words: L("แก้ เอากลับไปที่ช่องพิมพ์", "Edit: back into the text field"), size: 26) { back(item) }
          IconButton(symbol: "xmark", words: L("ไม่ส่งแล้ว", "Remove"), size: 26) { nav.store.unqueue(item, in: c.id) }
        }.padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 32).background(i % 2 == 0 ? T.ink(0.03) : .clear)
      }
      if q.count > 4 { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด \(q.count) ข้อความ", "Show all \(q.count)")) { all.toggle() }.buttonStyle(SoftButton(kind: .plain, height: 24)).padding(4) }
    }
    .padding(.bottom, 4).clipShape(.rect(cornerRadius: 14, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.ink(0.28), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
  }
  /// this one, not only the newest: its words go before what is typed already
  private func back(_ q: Queued) {
    nav.store.unqueue(q, in: c.id)
    c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
    c.files = q.files + c.files
    nav.focus.take()
  }
}

struct QuoteStrip: View {
  let quote: Quote, close: () -> Void
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "arrowshape.turn.up.left").font(.system(size: 12)).foregroundStyle(T.text3)
      VStack(alignment: .leading, spacing: 0) { Txt(L("ตอบ \(quote.name)", "Reply to \(quote.name)"), .small.weight(.semibold), T.text).lineLimit(1); Txt(Transcript.oneLine(quote.text), .small, T.text3).lineLimit(1) }
      Spacer(minLength: 0)
      IconButton(symbol: "xmark", words: L("ไม่ตอบข้อความนี้แล้ว  Esc", "Do not reply  Esc"), size: 26, action: close)
    }.padding(.leading, 10).padding(.trailing, 6).padding(.vertical, 4).background(T.ink(0.05), in: .rect(cornerRadius: 10, style: .continuous))
  }
}

/// pictures and files that go with the next message; the ring says it is still uploading
struct FileStrip: View {
  @Bindable var c: Conversation
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) { ForEach(c.files) { f in item(f) } }.padding(.horizontal, 10).padding(.top, 6)
    }.scrollBounceBehavior(.basedOnSize, axes: .horizontal).fixedSize(horizontal: false, vertical: true)
  }
  private func item(_ f: Attachment) -> some View {
    Group {
      if f.isImage, f.local != nil { Picture(f, width: 56, height: 56, radius: 10) }
      else {
        HStack(spacing: 8) { Image(systemName: FileWords.symbol(f)).foregroundStyle(T.accentText); VStack(alignment: .leading, spacing: 0) { Txt(f.name, .small.weight(.medium), T.text).lineLimit(1).truncationMode(.middle); Txt(FileWords.about(f, f.local), .headerSub, T.text3) } }
          .padding(.leading, 12).padding(.trailing, 22).frame(maxWidth: 220, minHeight: 56, maxHeight: 56).fixedSize(horizontal: true, vertical: false).background(T.ink(0.05), in: .rect(cornerRadius: 10, style: .continuous))
      }
    }
    .overlay { if f.path.isEmpty { ZStack { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(T.raised.opacity(0.6)); SpinArc(T.text, width: 2).frame(width: 18, height: 18) }.help(L("กำลังอัปโหลด", "Uploading")) } }
    .overlay(alignment: .topTrailing) {
      Button { c.files.removeAll { $0.id == f.id } } label: { Image(systemName: "xmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(T.onPrimary).frame(width: 16, height: 16).background(T.primary, in: .circle).padding(4).contentShape(Rectangle()) }
        .buttonStyle(.plain).hand().offset(x: 9, y: -9).help(L("เอาออก", "Remove")).accessibilityLabel(L("เอา \(f.name) ออก", "Remove \(f.name)"))
    }
  }
}

struct ProblemLine: View {
  let words: String, close: () -> Void
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 12)).foregroundStyle(T.dangerText)
      Txt(words, .preview, T.dangerText).lineLimit(2).textSelection(.enabled)
      Spacer(minLength: 0)
      IconButton(symbol: "xmark", words: L("ปิด", "Close"), size: 26, action: close)
    }.padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 3).background(T.danger.opacity(0.1), in: .rect(cornerRadius: 12, style: .continuous))
  }
}
struct ComposerOffline: View {
  let store: OracleStore
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "wifi.slash").font(.system(size: 12)).foregroundStyle(T.text2)
      Txt(L("ออฟไลน์ ส่งไว้ก่อนได้ จะไปเองเมื่อต่อติด", "Offline. Send anyway, it goes out once connected"), .preview, T.text2).lineLimit(1)
      Spacer(minLength: 0)
      Button(L("ลองตอนนี้", "Try now")) { store.reconnect() }.buttonStyle(SoftButton(height: 24))
    }.padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 4).background(T.ink(0.05), in: .rect(cornerRadius: 12, style: .continuous))
  }
}

/// "@" in a room: whom to ask
struct MentionList: View {
  let nav: Nav
  var body: some View {
    let all = Array(nav.mentions.prefix(8)), at = min(nav.mentionIndex, all.count - 1)
    VStack(spacing: 0) {
      ForEach(Array(all.enumerated()), id: \.element.id) { i, m in
        Hover { over in
          Button { nav.focus.complete(m.name) } label: {
            HStack(spacing: 8) { FaceView(m.face, size: 22, corner: Face.soft); Txt(m.name, .preview.weight(.medium), T.text).lineLimit(1); Spacer(minLength: 0); if i == at { Txt("↩", .small, T.text3) } }
              .padding(.horizontal, 8).frame(minHeight: 32).background(i == at ? T.selected : over ? T.hover : .clear, in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
          }.buttonStyle(.plain).hand()
        }
      }
    }.padding(4).frame(maxWidth: 280).raisedCard(12).frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// which model answers from the next message on
struct ModelMenu: View {
  let store: OracleStore, chat: Chat
  @State private var over = false
  var body: some View {
    let now = store.model(of: chat.id), name = store.models.first { $0.id == (now ?? "default") }?.name ?? Say.model(now)
    if !store.models.isEmpty {
      Menu { ForEach(store.models) { m in Toggle(isOn: Binding(get: { m.id == (now ?? "default") }, set: { _ in store.setModel(m.id, for: chat.id) })) { Text(m.name); if let a = m.about { Text(a) } } } } label: {
        HStack(spacing: 4) { Txt(name, .small, over ? T.text : T.text3).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(T.text3) }.padding(.horizontal, 10).frame(height: 24).background(over ? T.hover : T.ink(0.05), in: .capsule).contentShape(Capsule())
      }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().onHover { over = $0 }.help(L("โมเดลที่ใช้ตอบ ตั้งแต่ข้อความหน้า", "The model, from the next message on")).accessibilityLabel(L("โมเดล ", "Model ") + name)
    }
  }
}
