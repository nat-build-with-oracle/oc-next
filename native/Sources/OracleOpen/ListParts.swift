import OracleCore
import OracleKit
import SwiftUI

/// the strip over the list: what it shows, and hiding it
struct ListHeader: View {
  let nav: Nav, compact: Bool, hasRail: Bool
  var body: some View {
    if compact {
      // without a rail the window's three buttons lie here, so the menu goes under them
      VStack(spacing: 0) {
        Color.clear.frame(height: hasRail ? 8 : 38).dragsWindow()
        if hasRail { Color.clear.frame(height: 30).dragsWindow() } else { ScopeMenu(nav: nav).padding(.horizontal, 6).padding(.bottom, 6) }
      }
    } else {
      HStack(spacing: 4) {
        Txt(Scope.title(nav), .header, T.text).lineLimit(1).padding(.leading, 14)
        Spacer(minLength: 0)
        IconButton(symbol: "sidebar.left", words: L("ซ่อนรายชื่อ  ⌃⌘S", "Hide the list  ⌃⌘S")) { nav.listHidden = true }.padding(.trailing, 6)
      }.frame(height: 38).background(Color.clear.dragsWindow())
    }
  }
}

/// a section's name: a click closes or opens it. It stays at the top while its rows scroll by
struct ListSectionHeader: View {
  let nav: Nav, section: ListSection, compact: Bool
  var body: some View {
    let s = section
    Group {
      switch s.kind {
      case .needs:
        HStack(spacing: 6) {
          if compact { Image(systemName: "hand.raised.fill").font(.system(size: 12)).foregroundStyle(T.needsText).help(s.title) } else { Txt(s.title, .section.weight(.semibold), T.text) }
          CountChip(count: s.total, needs: true)
          if !compact {
            Spacer(minLength: 0)
            Button(L("ดูทั้งหมด", "See all")) { nav.toggle(.needs) }.buttonStyle(SoftButton(kind: .plain, height: 24)).help(L("ทุกอย่างที่รอคุณ  ⇧⌘I", "Everything that waits  ⇧⌘I"))
          }
        }
      case .found: HStack { Txt(s.rows.isEmpty ? "" : s.title, .section, T.text3); Spacer(minLength: 0) }
      default:
        Button { withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .timingCurve(0.23, 1, 0.32, 1, duration: 0.2)) { nav.fold(s.id, count: s.weight) } } label: { FolderName(section: s, compact: compact) }
          .buttonStyle(.plain).hand().help(compact ? s.title : "").accessibilityLabel("\(s.title), \(s.total)").accessibilityValue(s.open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed"))
      }
    }
    .padding(.horizontal, compact ? 2 : 8).frame(height: 32).frame(maxWidth: .infinity, alignment: compact ? .center : .leading).background(T.side)
  }
}
private struct FolderName: View {
  let section: ListSection, compact: Bool
  @State private var over = false
  var body: some View {
    let s = section, ink = over ? T.text : T.text3
    HStack(spacing: 6) {
      if !compact { Image(systemName: s.symbol).font(.system(size: 12)).foregroundStyle(ink).frame(width: 16) }
      Txt(s.title, compact ? .headerSub : .section, ink).lineLimit(1)
      if !compact { Text("\(s.total)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text3).fixedSize() }
      Chevron(open: s.open)
      if !compact { Spacer(minLength: 4) }
      if !s.open, s.working { PulseDots(T.text3, size: 4, gap: 2.5, rise: 2, seconds: 0.9).frame(height: 6) }
      if s.needs { Circle().fill(T.needs).frame(width: 8, height: 8) }
      if s.unread > 0 { CountChip(count: s.unread) }
    }.frame(maxHeight: .infinity).contentShape(Rectangle()).onHover { over = $0 }
  }
}

struct MoreTopics: View {
  let open: Bool, count: Int, compact: Bool, action: () -> Void
  var body: some View {
    Button(action: action) {
      Txt(open ? L("แสดงน้อยลง", "Show fewer") : compact ? "+\(count)" : L("อีก \(count) หัวข้อ", "\(count) more topics"), .about, T.text3).padding(.leading, compact ? 0 : 60).frame(maxWidth: .infinity, minHeight: 26, alignment: compact ? .center : .leading).contentShape(Rectangle())
    }.buttonStyle(.plain).hand()
  }
}

/// search and "+", with one line over them when the connection is gone
struct ListFooter: View {
  @Bindable var nav: Nav
  let compact: Bool, keys: (KeyField.Key) -> Bool
  var body: some View {
    VStack(spacing: 8) {
      if case .offline = nav.store.connection { OfflineStrip(store: nav.store, compact: compact) }
      if compact { HStack(spacing: 6) { IconButton(symbol: "magnifyingglass", words: L("ค้นหา  ⌘K", "Search  ⌘K")) { nav.palette = true }; plus(28) } }
      else {
        HStack(spacing: 8) {
          HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(T.text3)
            KeyField(L("หาแชท ใส่ @ หาชื่อ", "Find a chat, @ for a name"), text: $nav.words, size: 13, color: T.text, hint: T.text3, takesFocus: false, keys: keys)
            if !nav.words.isEmpty { IconButton(symbol: "xmark.circle.fill", words: L("ล้างคำค้น", "Clear"), size: 24) { nav.words = "" }.padding(.trailing, -6) }
          }.padding(.horizontal, 10).frame(height: 32).background(T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.strongLine)).help(L("ชื่อ งานที่ทำ หรือคำล่าสุด พิมพ์ @ชื่อ เพื่อเริ่มเรื่องใหม่", "A name, what it does, or its last words. @name starts a new topic"))
          plus(32)
        }
      }
    }.padding(.horizontal, 8).padding(.top, 4).padding(.bottom, 10)
  }
  private func plus(_ size: CGFloat) -> some View {
    Menu {
      Button { nav.newTopic() } label: { Label(L("เรื่องใหม่กับ \(nav.current.map(home) ?? "oracle นี้")", "New topic with \(nav.current.map(home) ?? "this oracle")"), systemImage: "plus.bubble") }
      Button { nav.page = .new } label: { Label(L("แชทใหม่…", "New chat…"), systemImage: "square.and.pencil") }
      Button { nav.sheet = .newGroup } label: { Label(L("กลุ่มใหม่…", "New group…"), systemImage: "person.2") }
      Button { nav.sheet = .newJob(nav.chat) } label: { Label(L("มอบงานใหม่…", "New task…"), systemImage: "checklist") }
    } label: { Image(systemName: "plus").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text).frame(width: size, height: size).background(T.raised, in: .circle).overlay(Circle().strokeBorder(T.strongLine)).contentShape(Circle()) }
      .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).hand().help(L("เริ่มใหม่: เรื่อง แชท กลุ่ม งาน", "New topic, chat, group or task")).accessibilityLabel(L("เริ่มใหม่", "New"))
  }
  private func home(_ c: Chat) -> String { c.kind == .topic ? nav.store.chat(c.parent ?? "")?.name ?? Say.name(c) : Say.name(c) }
}

struct OfflineStrip: View {
  let store: OracleStore, compact: Bool
  var body: some View {
    HStack(spacing: 6) {
      if !compact { Image(systemName: "wifi.slash").font(.system(size: 12)).foregroundStyle(T.dangerText); Txt(L("ออฟไลน์ กำลังต่อใหม่", "Offline, reconnecting"), .small, T.text2).lineLimit(1); Spacer(minLength: 0) }
      Button(compact ? L("ต่อใหม่", "Retry") : L("ลองตอนนี้", "Try now")) { store.reconnect() }.buttonStyle(SoftButton(height: 24)).help(L("ออฟไลน์ ลองต่อตอนนี้", "Offline. Try to connect now"))
    }.padding(.leading, compact ? 0 : 10).padding(.trailing, compact ? 0 : 4).frame(minHeight: 32).background(compact ? .clear : T.ink(0.05), in: .capsule)
  }
}

/// no chats yet because they are still on their way. When there are none at all, the big pane says what to do
struct ListEmpty: View {
  let nav: Nav, compact: Bool
  var body: some View {
    if nav.store.connection == .connecting || nav.store.connection.isOnline && !nav.store.isListed {
      ForEach(0..<6, id: \.self) { i in
        HStack(spacing: 8) {
          RoundedRectangle(cornerRadius: 15, style: .continuous).fill(T.hover).frame(width: 44, height: 44)
          if !compact { VStack(alignment: .leading, spacing: 8) { Capsule().fill(T.hover).frame(width: 90, height: 10); Capsule().fill(T.hover).frame(width: 150 - CGFloat(i % 3) * 20, height: 9) }; Spacer(minLength: 0) }
        }.padding(.horizontal, 8).frame(height: 66)
      }.accessibilityHidden(true)
    }
  }
}
/// nothing fits the words, or a team with nobody to show
struct ListNothing: View {
  let nav: Nav
  var body: some View {
    let w = nav.words.trimmingCharacters(in: .whitespaces)
    VStack(spacing: 8) {
      Txt(w.isEmpty ? L("ที่นี่ยังว่าง", "Nothing here yet") : L("ไม่พบ \"\(w)\"", "Nothing for \"\(w)\""), .preview, T.text2).lineLimit(2).multilineTextAlignment(.center)
      if !w.isEmpty { Button(L("ล้างคำค้น", "Clear search")) { nav.words = "" }.buttonStyle(SoftButton(height: 28)) }
    }.padding(.top, 32).padding(.horizontal, 16).frame(maxWidth: .infinity)
  }
}
