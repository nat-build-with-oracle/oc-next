import OracleCore
import OracleKit
import SwiftUI

/// Who there is and how they are: what waits for the person on top, the pinned faces, then everybody else. Search and a new
/// chat are at the bottom, where the thumb is.
struct ListView: View {
  @Bindable var nav: Nav
  var body: some View {
    let s = nav.store, needs = s.needsYou.count, busy = s.jobs.filter { $0.state == .doing }.count
    List {
      // on a phone that lies on its side a row would run from one end to the other
      Group { if nav.isSearching { SearchResults(nav: nav) } else { ListContent(nav: nav) } }.readingWidth(640)
        .listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
    .listStyle(.plain).environment(\.defaultMinListRowHeight, 0).scrollContentBackground(.hidden).background(T.side).mark(.list)
    .refreshable { await s.refresh() }
    .scrollDismissesKeyboard(.immediately).scrollEdgeEffectStyle(.soft, for: .all)
    .safeAreaInset(edge: .bottom) { UndoLine(nav: nav) }
    // beside a chat the bar is narrow, and the title would say nothing that the list does not say
    .navigationTitle(nav.isSplit ? "" : L("แชท", "Chats")).toolbarTitleDisplayMode(.inlineLarge)
    .searchable(text: $nav.words, prompt: L("ชื่อ หรือคำที่คุยกัน", "Names and words"))
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        BarButton(L("รอคุณตอบ", "Waiting for you"), needs > 0 ? "hand.raised.fill" : "hand.raised", count: needs, ink: needs > 0 ? T.needs : T.text) { nav.toggle(.needs) }.mark(.needs)
        BarButton(L("งาน", "Tasks"), "checklist", count: busy, ink: T.text) { nav.page = .tasks }.mark(.tasks)
        Button(L("ตั้งค่า", "Settings"), systemImage: "gearshape") { nav.page = .settings }.tint(T.text).mark(.settings)
      }
      // where the search has gone to the top (an iPad) the button still stands at the right, not lost in the middle
      ToolbarSpacer(.flexible, placement: .bottomBar)
      DefaultToolbarItem(kind: .search, placement: .bottomBar)
      ToolbarSpacer(.fixed, placement: .bottomBar)
      ToolbarItem(placement: .bottomBar) { Button(L("แชทใหม่", "New chat"), systemImage: "square.and.pencil") { nav.page = .new }.tint(T.text).mark(.newChat) }
    }
  }
}

/// a button of the bar, and beside its sign how many there are. Not a badge on it: the system's own is always red, which means
/// "went wrong" here, and in a bar of glass the sign shines through the number.
struct BarButton: View {
  let words: String, symbol: String, count: Int, ink: Color, run: () -> Void
  init(_ words: String, _ symbol: String, count: Int, ink: Color, run: @escaping () -> Void) { self.words = words; self.symbol = symbol; self.count = count; self.ink = ink; self.run = run }
  var body: some View {
    Button(action: run) {
      HStack(spacing: 3) {
        Image(systemName: symbol)
        if count > 0 { Text("\(count)").font(.system(size: 16, weight: .bold)).monospacedDigit().contentTransition(.numericText()) }
      }.frame(minWidth: 32, minHeight: 32)
    }.tint(ink).accessibilityLabel(count > 0 ? "\(words), \(count)" : words)
  }
}

/// the list itself, while nobody searches
private struct ListContent: View {
  let nav: Nav
  var body: some View {
    let m = ListModel(nav), s = nav.store
    if !nav.saysTrouble, let t = LineTrouble.now(s) { TroubleCard(trouble: t).padding(.horizontal, 16).padding(.vertical, 8) }
    FirstNeed(nav: nav)
    if !m.pinned.isEmpty {
      PinGrid(nav: nav, chats: m.pinned)
      topics(m, under: ListModel.pins, face: true)
    }
    ForEach(m.sections) { part in
      ListHeading(nav: nav, section: part)
      if !part.folded {
        ForEach(part.rows) { c in
          RowView(nav: nav, chat: c)
          topics(m, under: c.id, face: false)
        }
      }
    }
    if m.isEmpty { if s.isListed || !s.connection.isOnline { NobodyYet(nav: nav) } else { ListWaits() } }
    Color.clear.frame(height: 12).accessibilityHidden(true)
  }
  @ViewBuilder private func topics(_ m: ListModel, under id: ChatID, face: Bool) -> some View {
    let (rows, more) = m.shown(under: id)
    ForEach(rows) { TopicRow(nav: nav, chat: $0, face: face) }
    if m.hasMany(id) {
      Button { withAnimation { nav.fold("topics:" + id, count: 9) } } label: {
        HStack(spacing: 6) { Txt(more > 0 ? L("อีก \(more) เรื่อง", "\(more) more topics") : L("แสดงน้อยลง", "Show fewer"), .small.weight(.medium), T.text2); Chevron(open: more == 0) }
          .padding(.leading, face ? 76 : 80).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      }.buttonStyle(.row(T.small)).padding(.horizontal, 8)
    }
  }
}

/// a section's name. A tap closes or opens it; closed it is one line that still shows who is inside and whether one waits.
private struct ListHeading: View {
  let nav: Nav, section: ListSection
  var body: some View {
    let waits = section.rows.filter(\.needsYou).count, words = L("\(section.title), \(section.rows.count) แชท", "\(section.title), \(section.rows.count) chats")
    Button { withAnimation(.snappy(duration: 0.28)) { nav.fold(section.id, count: section.weight) } } label: {
      HStack(spacing: 8) {
        Txt(section.title, .label, T.text2).lineLimit(2).multilineTextAlignment(.leading)
        Chevron(open: !section.folded)
        Spacer(minLength: 8)
        if section.folded {
          if waits > 0 { Txt(L("รอคุณ \(waits)", "\(waits) waiting"), .small.weight(.semibold), T.needs).fixedSize() }
          FaceRow(faces: section.rows.map(\.face))
          Text("\(section.rows.count)").role(.small).monospacedDigit().foregroundStyle(T.text2).frame(minWidth: 18, alignment: .trailing)
        }
      }.padding(.leading, 14).padding(.trailing, 12).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
    }
    .buttonStyle(.row(T.small)).padding(.horizontal, 8).padding(.top, 6)
    .accessibilityElement(children: .ignore).accessibilityAddTraits([.isHeader, .isButton]).accessibilityLabel(words + (waits > 0 ? L(", รอคุณ \(waits)", ", \(waits) waiting for you") : "")).accessibilityValue(section.folded ? L("ปิดอยู่", "closed") : L("เปิดอยู่", "open"))
    .contextMenu { if section.kind == .groups { Button(L("กลุ่มใหม่…", "New group…"), systemImage: "person.2") { nav.sheet = .newGroup }.tint(T.text) } }
  }
}

/// the one that has waited longest, to answer right here; and how many more there are
private struct FirstNeed: View {
  let nav: Nav
  var body: some View {
    // beside its own open chat, and beside the column with all that waits, the same card would stand there twice
    let all = nav.panel == .needs && !nav.panelIsLayer, waits = all ? [] : nav.store.needsYou.filter { !nav.isOpen($0.id) }, first = waits.first { !$0.asks.isEmpty }
    VStack(spacing: 4) {
      if let c = first, let a = c.asks.first { AskCard(ask: a, chat: c, nav: nav, place: .list).transition(.opacity.combined(with: .scale(scale: 0.97))) }
      let rest = waits.filter { $0.id != first?.id }
      if !rest.isEmpty {
        Button { nav.panel = .needs } label: {
          HStack(spacing: 8) {
            FaceRow(faces: rest.map(\.face))
            Txt(first == nil ? L("มี \(rest.count) แชทรอคุณตอบ", rest.count == 1 ? "1 is waiting for you" : "\(rest.count) are waiting for you") : L("อีก \(rest.count) แชทรอคุณตอบ", rest.count == 1 ? "1 more is waiting" : "\(rest.count) more are waiting"), .label, T.needs)
            Spacer(minLength: 0)
            Chevron(open: false)
          }.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        }.buttonStyle(.row(T.small))
      }
    }.padding(.horizontal, 16).padding(.vertical, waits.isEmpty ? 0 : 8).animation(.snappy(duration: 0.3), value: waits.map(\.id))
  }
}

/// by name and by what was said, then what one can do
private struct SearchResults: View {
  let nav: Nav
  @Environment(\.dismissSearch) private var endSearch
  var body: some View {
    let found = nav.store.find(nav.words).prefix(40), acts = nav.paletteSections(nav.words).flatMap(\.items).filter { $0.symbol != nil }
    ForEach(found) { RowView(nav: nav, chat: $0, found: true) }
    if !acts.isEmpty {
      Txt(L("สั่งงาน", "Commands"), .label, T.text2).padding(.horizontal, 22).frame(minHeight: 44).padding(.top, 6).accessibilityAddTraits(.isHeader)
      ForEach(acts) { a in
        Button { endSearch(); a.run() } label: {
          HStack(spacing: 14) {
            Image(systemName: a.symbol ?? "").sign(18).foregroundStyle(T.text).frame(width: 52, height: 44)
            VStack(alignment: .leading, spacing: 0) { Txt(a.title, .body, T.text).whole(); if !a.hint.isEmpty { Txt(a.hint, .small, T.text2).whole() } }.multilineTextAlignment(.leading)
          }.padding(.horizontal, 14).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        }.buttonStyle(.row()).padding(.horizontal, 8)
      }
    }
    if found.isEmpty, acts.isEmpty { Nothing("magnifyingglass", L("ไม่พบ “\(nav.words)”", "Nothing for “\(nav.words)”"), L("ลองชื่อ oracle โฟลเดอร์ หรือคำที่เพิ่งคุยกัน", "Try an oracle’s name, a folder, or a word of the last messages")).padding(.top, 60) }
  }
}
