import OracleCore
import OracleKit
import SwiftUI

struct Root: View {
  @Bindable var nav: Nav
  var body: some View {
    Shell(nav: nav) { ListView(nav: nav) } main: { ChatView(nav: nav, id: $0) } empty: { Color.clear } beside: { panel($0) }
      .layers(nav) { layer in
        NavigationStack {
          Group {
            switch layer {
            case .panel(let p): panel(p)
            default: Text(String(describing: layer))
            }
          }.toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark") { nav.closeLayers() } } }
        }
      }
      .tint(T.accent)
  }
  @ViewBuilder private func panel(_ p: Nav.Panel) -> some View {
    List {
      if p == .needs { ForEach(nav.store.needsYou) { c in Button { nav.go(c.id) } label: { VStack(alignment: .leading) { Txt(Say.name(c), .name, T.text); Txt(Say.line(c).text, .preview, T.needs) } } } }
      else if let c = nav.current { LabeledContent(L("ชื่อ", "Name"), value: Say.name(c)); LabeledContent(L("โฟลเดอร์", "Folder"), value: c.place?.folder ?? "-"); LabeledContent(L("สถานะ", "State"), value: Say.state(c)) }
    }.navigationTitle(p == .needs ? L("รอคุณตอบ", "Waiting for you") : L("รายละเอียด", "Details"))
  }
}

struct ListView: View {
  @Bindable var nav: Nav
  var body: some View {
    let s = nav.store
    ScrollView {
      LazyVStack(spacing: 2) {
        ForEach(nav.words.isEmpty ? s.needsYou + s.recent.filter { !$0.needsYou } : s.find(nav.words)) { c in
          Button { nav.go(c.id) } label: {
            HStack(spacing: 12) {
              FaceView(c.face, size: 52)
              VStack(alignment: .leading, spacing: 2) {
                HStack { Txt(Say.name(c), .name, T.text).lineLimit(1); Spacer(); Txt(Say.time(c.at), .small, T.text2) }
                HStack { Txt(Say.line(c).text, .preview, c.needsYou ? T.needs : T.text2).lineLimit(1); Spacer(); if c.unread { Circle().fill(T.accent).frame(width: 10) } }
              }
            }.padding(.horizontal, 12).padding(.vertical, 10).background(nav.isSplit && nav.chat == c.id ? T.raised : .clear, in: .rect(cornerRadius: 16)).contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
      }.padding(.horizontal, 8)
    }
    .background(T.side).navigationTitle("Oracle Grok").mark(.list)
    .searchable(text: $nav.words, prompt: L("ค้นหา", "Search"))
    .toolbar { ToolbarItem(placement: .primaryAction) { Button(L("รอคุณตอบ", "Waiting for you"), systemImage: "bell") { nav.toggle(.needs) }.mark(.needs) } }
  }
}

struct ChatView: View {
  let nav: Nav, id: ChatID
  var body: some View {
    let c = nav.store.conversation(id), chat = nav.store.chat(id)
    ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(id) }) {
      ForEach(c.rows) { r in MessageRow(row: r, nav: nav).id(r.id) }
      if let t = c.turn { VStack(alignment: .leading, spacing: 6) { HStack { PulseDots(T.accent); Txt(Say.doing(t.doing), .small, T.text2) }; if !t.text.isEmpty { MarkdownView(t.text, style: T.markdown) } }.frame(maxWidth: .infinity, alignment: .leading).padding(16) }
      if let chat { ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav) } }
    }
    .background(T.page).mark(.chat)
    .safeAreaInset(edge: .bottom, spacing: 0) { Composer(nav: nav, id: id) }
    .navigationTitle(chat.map(Say.name) ?? "").navigationBarTitleDisplayMode(.inline)
    .toolbar { ToolbarItem(placement: .primaryAction) { Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.toggle(.details) }.mark(.details) } }
  }
}

struct MessageRow: View {
  let row: LaneRow, nav: Nav
  var body: some View {
    let m = row.message, mine = m.author == .me
    HStack {
      if mine { Spacer(minLength: 48) }
      VStack(alignment: .leading, spacing: 8) {
        if !m.steps.isEmpty { Txt(Say.folded(m), .small, T.text2) }
        ForEach(m.files) { if $0.isImage { Picture($0, width: 240, height: 180) } else { Label($0.name, systemImage: "doc").font(.subheadline) } }
        if !m.text.isEmpty { MarkdownView(m.text, style: T.markdown) }
      }
      .padding(.horizontal, mine ? 14 : 0).padding(.vertical, mine ? 9 : 0).background(mine ? T.card : .clear, in: .rect(cornerRadius: 20, style: .continuous))
      if !mine { Spacer(minLength: 0) }
    }.padding(.horizontal, 16).padding(.top, row.first ? 16 : 4).readingWidth()
  }
}

struct AskCard: View {
  let ask: Ask, chat: Chat, nav: Nav
  @State private var reads = false
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      switch ask.kind {
      case .approval(let tool, _, _, _):
        let may = AskGate.shared.mayAllow(ask)
        Txt(Say.askTitle(tool, Say.name(chat)), .name, T.text)
        ForEach(ask.parts) { p in
          let n = Asked.hidden(p)
          Txt(Asked.text(p, in: chat.place?.cwd), .code, T.text).lineLimit(n > 0 ? Asked.limit : nil).frame(maxWidth: .infinity, alignment: .leading).padding(12).background(T.inset, in: .rect(cornerRadius: 12))
          if n > 0 { Txt(L("อีก \(n) บรรทัด", "\(n) more lines"), .small, T.text2) }
        }
        HStack {
          Button(L("ไม่อนุญาต", "Deny")) { nav.store.answer(ask, in: chat.id, .deny(reason: nil)) }.buttonStyle(.bordered).mark(.deny)
          Spacer()
          if may { Button(L("อนุญาต", "Allow")) { nav.store.answer(ask, in: chat.id, .allow) }.buttonStyle(.borderedProminent).mark(.allow) }
          else { Button(L("อ่านทั้งหมดก่อน", "Read it all first")) { reads = true }.buttonStyle(.borderedProminent).mark(.readAll) }
        }.controlSize(.large)
      case .menu(let q, let options):
        Txt(q, .name, T.text)
        ForEach(options) { o in Button(o.label) { nav.store.answer(ask, in: chat.id, .choose(o.id, text: nil)) }.buttonStyle(.bordered) }
      }
    }
    .padding(16).background(T.sheet, in: .rect(cornerRadius: 20)).overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(T.needs.opacity(0.4)) }.padding(16)
    .sheet(isPresented: $reads) { AskReader(ask, chat: chat, store: nav.store, style: AskStyle(ground: T.page, text: T.text, second: T.text2, code: T.inset, tint: T.accent, danger: T.danger)) { reads = false } }
  }
}

struct Composer: View {
  let nav: Nav, id: ChatID
  var body: some View {
    let c = nav.store.conversation(id), chat = nav.store.chat(id)
    VStack(spacing: 6) {
      if let p = c.problem { Txt(Say.problem(p), .small, T.danger) }
      ForEach(c.queue) { q in Txt(q.text, .small, T.text2).lineLimit(1) }
      if !c.files.isEmpty { HStack { ForEach(c.files) { f in Txt(f.name, .small, T.text2) } } }
      HStack(alignment: .bottom, spacing: 8) {
        AttachMenu(nav) { Image(systemName: "plus").font(.title3).frame(width: 44, height: 44) }
        ComposerField(text: Binding(get: { c.draft }, set: { c.draft = $0 }), focus: nav.focus, placeholder: chat.map { Say.placeholder($0, busy: c.isBusy) } ?? "", color: T.text, hint: T.text2, keys: nav.keys) { nav.store.attach($0, to: id) }.padding(.vertical, 8)
        if c.canStop && c.draft.isEmpty { Button(L("หยุด", "Stop"), systemImage: "stop.fill") { nav.store.stopTurn(id) }.labelStyle(.iconOnly).frame(width: 44, height: 44).mark(.stop) }
        else { Button(L("ส่ง", "Send"), systemImage: "arrow.up.circle.fill") { nav.send() }.labelStyle(.iconOnly).font(.title).frame(width: 44, height: 44).disabled(!c.canSend).mark(.send) }
      }.padding(4).background(T.sheet, in: .rect(cornerRadius: 26)).overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(T.line) }
    }.padding(.horizontal, 12).padding(.vertical, 8).readingWidth()
  }
}
