import OracleCore
import OracleKit
import SwiftUI

/// everyone one talks to: what waits first, then the pinned faces, then the teams
struct ListView: View {
  @Bindable var nav: Nav
  /// the teams stand in the rail beside it, not on top; the search over it, not in a tab
  var hasRail = false
  /// the window's own buttons lie over its upper left corner
  var hasButtons = false
  /// a new chat is made at the foot of the window, not up here
  var hasFoot = false
  var body: some View {
    if hasRail {
      HStack(spacing: 0) { Rail(nav: nav); list.searchable(text: $nav.words, placement: .sidebar, prompt: L("หาแชท", "Find a chat")) }.background(T.page)
    } else { list }
  }
  private var hasBar: Bool { !hasFoot || hasButtons }
  private var list: some View {
    let s = nav.store
    return List {
      Group {
        if let t = LineTrouble.now(s) { TroubleCard(trouble: t) }
        if !hasRail, !s.chats.isEmpty, !s.teams.isEmpty || !s.fleet.isEmpty { TeamStrip(nav: nav).padding(.horizontal, -8).padding(.bottom, 4) }
        if s.chats.isEmpty { if s.connection.isOnline, s.isListed { NobodyYet() } else if LineTrouble.now(s) == nil { ListLoading() } }
        else if !nav.words.isEmpty {
          let found = ListModel.found(nav)
          if found.rows.isEmpty { Nothing(symbol: "magnifyingglass", title: L("ไม่พบ “\(nav.words)”", "Nothing for “\(nav.words)”"), words: L("ลองชื่อ oracle ชื่อเรื่อง หรือคำที่คุยกันล่าสุด", "Try an oracle's name, a topic, or the last words said")) } else { SectionRows(nav: nav, section: found) }
        }
        else { ForEach(ListModel.sections(nav)) { SectionRows(nav: nav, section: $0) } }
      }.listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)).listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
    .listStyle(.plain).environment(\.defaultMinListRowHeight, 1).scrollContentBackground(.hidden).background(T.page)
    .contentMargins(.bottom, 12, for: .scrollContent)
    // here and not at the end: what lies over the list has names of its own
    .mark(.list)
    .refreshable { await askAgain(s) }
    .overlay(alignment: .bottom) { HiddenNote(nav: nav).padding(.bottom, 8) }
    .newHere(nav, s.chats.isEmpty ? nil : .chat, hasFoot: hasFoot)
    // on a phone the teams are the first thing, not a word that the tab says already. Where they would lie under the window's own
    // buttons the bar stays, which keeps clear of them
    .navigationTitle(L("แชท", "Chats")).navigationBarTitleDisplayMode(.inline).toolbarVisibility(hasBar ? .automatic : .hidden, for: .navigationBar)
    .safeAreaBar(edge: .top, spacing: 0) { if !hasBar { Color.clear.frame(height: 1) } }
  }
}

/// ask purrbot for everything once more, and wait for its answer: the ring turns as long as it takes
@MainActor func askAgain(_ s: OracleStore) async {
  s.reconnect()
  for _ in 0..<60 where !s.connection.isOnline { try? await Task.sleep(for: .seconds(0.1)) }
}

/// a section's name and what is in it
struct SectionRows: View {
  let nav: Nav, section: ListSection
  var body: some View {
    SectionHead(nav: nav, s: section)
    if !section.pins.isEmpty { Pins(nav: nav, pins: section.pins) }
    ForEach(section.rows) { r in RowView(nav: nav, row: r).rowDeeds(r.chat, nav) }
  }
}

private struct SectionHead: View {
  let nav: Nav, s: ListSection
  var body: some View {
    switch s.kind {
    case .pins: EmptyView()
    case .needs, .found, .plain:
      if !s.title.isEmpty {
        HStack(spacing: 8) { Txt(s.title, .section, T.text); if s.kind == .needs, s.total > 0 { CountChip(count: s.total, needs: true) } }
          .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 4).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      }
    case .folder:
      Button { withAnimation(Motion.isLess ? nil : .snappy(duration: 0.25)) { nav.fold(s.id, count: s.weight) } } label: {
        HStack(spacing: 8) {
          if !s.faces.isEmpty { FaceGrid(faces: s.faces, size: 28).background(T.raised, in: .rect(cornerRadius: 28 * Face.soft, style: .continuous)) }
          Txt(s.title, .section, T.text).lines(1).multilineTextAlignment(.leading)
          Txt("\(s.total)", .section.weight(.regular), T.text3).monospacedDigit()
          Spacer(minLength: 4)
          // closed, it still tells what goes on inside
          if !s.open, s.needs { Icon("hand.raised.fill", 13, T.needsText) }
          if !s.open, s.working { PulseDots(T.text3, size: 5, gap: 3, rise: 2, seconds: 0.9).frame(height: 7) }
          if s.unread > 0 { CountChip(count: s.unread) }
          Chevron(open: s.open)
        }.padding(.horizontal, 12).frame(minHeight: 44)
      }
      .buttonStyle(PressStyle(radius: R.box)).padding(.top, 10)
      .accessibilityElement(children: .ignore).accessibilityLabel([s.title, "\(s.total)", s.unread > 0 ? L("\(s.unread) ยังไม่ได้อ่าน", "\(s.unread) unread") : ""].filter { !$0.isEmpty }.joined(separator: ", "))
      .accessibilityAddTraits([.isHeader, .isButton]).accessibilityValue(s.open ? L("เปิดอยู่", "open") : L("พับอยู่", "closed"))
    }
  }
}

/// the pinned faces, three or four in a row by the room there is, in the middle when they are few
private struct Pins: View {
  let nav: Nav, pins: [Chat]
  @State private var width: CGFloat = 380
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let most = reader.isAccessibilitySize ? 2 : width < 360 && pins.count != 4 ? 3 : pins.count == 3 ? 3 : 4, rows = stride(from: 0, to: pins.count, by: most).map { Array(pins[$0..<min($0 + most, pins.count)]) }
    let one = width / CGFloat(max(2, min(most, pins.count)))
    VStack(spacing: 4) {
      ForEach(rows, id: \.first?.id) { row in HStack(alignment: .top, spacing: 0) { ForEach(row) { PinTile(nav: nav, chat: $0, size: min(72, one - 28)).frame(width: min(one, 150)) } }.frame(maxWidth: .infinity) }
    }.padding(.vertical, 6).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
  }
}

/// purrbot cannot be reached, or does not know this device: said before anything is written, with the one button that helps
struct TroubleCard: View {
  let trouble: LineTrouble
  var body: some View {
    HStack(spacing: 12) {
      Sign(symbol: trouble.symbol, tint: T.needs, ink: T.needsText)
      VStack(alignment: .leading, spacing: 0) {
        Txt(trouble.words, .preview, T.text).fixedSize(horizontal: false, vertical: true)
        Button(trouble.button, action: trouble.run).buttonStyle(SoftButton(height: 36))
      }
      Spacer(minLength: 0)
    }.padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 6).card(line: T.needs.opacity(0.45)).padding(.vertical, 6)
  }
}

/// the first moment: where the rows will be
private struct ListLoading: View {
  var body: some View {
    VStack(spacing: 0) {
      ForEach(0..<6, id: \.self) { i in
        HStack(spacing: 12) {
          RoundedRectangle(cornerRadius: 56 * Face.soft, style: .continuous).fill(T.ink(0.07)).frame(width: 56, height: 56)
          VStack(alignment: .leading, spacing: 9) { bar(110 + CGFloat(i % 3) * 24); bar(170 + CGFloat(i % 2) * 40) }
          Spacer(minLength: 0)
        }.padding(.horizontal, 12).padding(.vertical, 10)
      }
    }.padding(.top, 12).accessibilityElement().accessibilityLabel(L("กำลังโหลดรายชื่อ", "Loading the list"))
  }
  private func bar(_ w: CGFloat) -> some View { Capsule().fill(T.ink(0.07)).frame(width: w, height: 11) }
}

/// connected, and nobody works on that computer yet
private struct NobodyYet: View {
  var body: some View {
    VStack(spacing: 8) {
      FaceGrid(faces: ["🔮", "☀️", "🎨", "🐾"].enumerated().map { Face(emoji: $1, color: Looks.colours[$0 * 2]) }, size: 104).opacity(0.85).padding(.bottom, 6).accessibilityHidden(true)
      Txt(L("ยังไม่มี oracle", "No oracles yet"), .empty, T.text)
      Txt(L("โฟลเดอร์ที่คุณใช้ Claude Code บนคอมจะขึ้นที่นี่เอง ขณะที่ purrbot เปิดอยู่", "The folders you use Claude Code in on your computer show up here by themselves while purrbot runs"), .preview, T.text3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }.padding(.horizontal, 28).padding(.top, 72).frame(maxWidth: .infinity)
  }
}
