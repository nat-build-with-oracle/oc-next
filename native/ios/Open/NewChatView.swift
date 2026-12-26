import OracleCore
import OracleKit
import SwiftUI

/// whom to write to: something new on top, then everybody. A tap opens the chat; "New topic" starts a separate one
struct NewChatView: View {
  let nav: Nav, close: () -> Void
  @State private var words = ""
  var body: some View {
    let s = nav.store, all = words.trimmingCharacters(in: .whitespaces).isEmpty, found = all ? [] : s.find(words)
    let sections: [(String, [Chat])] = [
      ("Oracle", all ? s.oracles : found.filter { $0.kind == .oracle }), (L("กลุ่ม", "Groups"), all ? s.groups : found.filter { $0.kind == .group }),
      (L("ในทีมของคุณ", "In your teams"), all ? s.workers.filter { $0.kind == .bot } : found.filter { $0.kind == .bot }), (Say.runningHere, all ? s.fleet : found.filter { $0.kind == .session }),
    ].filter { !$0.1.isEmpty }
    NavigationStack {
      List {
        Group {
          if all {
            HStack(spacing: 8) {
              if nav.canGroup { start(L("กลุ่มใหม่", "New group"), L("หลาย oracle ในห้องเดียว", "Several in one room"), "person.2.fill") { nav.sheet = .newGroup } }
              if nav.canGiveJob { start(L("มอบงานใหม่", "New task"), L("ไปทำเอง แล้วบอกผล", "Done, then reported"), "checklist") { nav.sheet = .newJob(nav.chat) } }
            }.padding(.horizontal, 4).padding(.vertical, 8)
          }
          ForEach(sections, id: \.0) { title, chats in
            Head(title: title, count: chats.count) {}.padding(.horizontal, 8).padding(.top, 8)
            ForEach(chats) { PersonRow(nav: nav, chat: $0) }
          }
        }.listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)).listRowSeparator(.hidden).listRowBackground(Color.clear)
      }
      .listStyle(.plain).environment(\.defaultMinListRowHeight, 1).scrollContentBackground(.hidden).background(T.page)
      .overlay {
        if sections.isEmpty {
          if all { Nothing(symbol: "person.2", title: L("ยังไม่มี oracle", "No oracles yet"), words: L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นเอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in show up while purrbot runs")) }
          else { Nothing(symbol: "magnifyingglass", title: L("ไม่พบ “\(words)”", "Nothing for “\(words)”"), words: L("ลองพิมพ์แค่ต้นชื่อ", "Try just the start of the name")) }
        }
      }
      .searchable(text: $words, placement: .navigationBarDrawer(displayMode: .always), prompt: L("ชื่อ หรือเรื่องที่ถนัด", "A name, or what it is good at"))
      .navigationTitle(L("แชทใหม่", "New chat")).navigationBarTitleDisplayMode(.inline).closes(close)
    }
  }
  private func start(_ title: String, _ more: String, _ symbol: String, _ run: @escaping () -> Void) -> some View {
    Button(action: run) {
      VStack(alignment: .leading, spacing: 0) {
        Icon(symbol, 19, T.accentText).frame(height: 26).padding(.bottom, 4)
        Txt(title, .preview.weight(.semibold), T.text)
        Txt(more, .small, T.text3)
      }.multilineTextAlignment(.leading).padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).card()
    }.buttonStyle(PressStyle(radius: R.card))
  }
}

private struct PersonRow: View {
  let nav: Nav, chat: Chat
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let about = chat.kind == .bot ? [Who.team(chat, nav.store) ?? "", chat.about ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") : RowWords.about(chat, nav.store), big = reader.isAccessibilitySize
    HStack(spacing: 4) {
      Button { nav.go(chat.id) } label: {
        HStack(spacing: 12) {
          BadgedFace(chat: chat, size: 44)
          VStack(alignment: .leading, spacing: 0) { Txt(Say.name(chat), .name, T.text).lines(1); if !about.isEmpty { Txt(about, .about, T.text3).lines(1) } }
          Spacer(minLength: 0)
        }.padding(.horizontal, 8).padding(.vertical, 8).frame(minHeight: 60)
      }.buttonStyle(PressStyle()).accessibilityLabel(RowWords.spoken(chat, nav.store))
      if chat.kind == .oracle {
        Button { nav.newTopic(with: chat.id) } label: { if big { Image(systemName: "plus.bubble") } else { Text(L("เรื่องใหม่", "New topic")) } }.buttonStyle(SoftButton(height: 36)).fixedSize().padding(.trailing, 4)
          .accessibilityLabel(L("เรื่องใหม่กับ \(chat.name)", "New topic with \(chat.name)"))
      }
    }
  }
}
