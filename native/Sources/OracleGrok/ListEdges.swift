import OracleCore
import OracleKit
import SwiftUI

/// a symbol that opens a menu, drawn like IconButton
struct IconMenu<C: View>: View {
  let symbol: String, words: String
  var size: CGFloat = 32
  @ViewBuilder let content: () -> C
  @State private var over = false
  var body: some View {
    Menu { content() } label: {
      Image(systemName: symbol).font(.system(size: size >= 32 ? 16 : 13)).foregroundStyle(over ? T.text : T.text2).frame(width: size, height: size)
        .background(RoundedRectangle(cornerRadius: size >= 32 ? 10 : 7, style: .continuous).fill(over ? T.hover : .clear)).contentShape(Rectangle())
    }
    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().onHover { over = $0 }.help(words).accessibilityLabel(words)
  }
}

/// the top strip (the window's three buttons sit on it) and the search field
struct ListHeader: View {
  @Bindable var nav: Nav
  /// a click anywhere in the box puts the cursor into the field: a new field takes it by itself
  @State private var clicks = 0
  private var waiting: Int { nav.store.needsYou.count }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 2) {
        Color.clear.frame(width: 72, height: 1)
        // what waits is never out of sight, also when the list is scrolled down
        if ListModel.shared.past, nav.words.isEmpty, waiting > 0 {
          Button(L("\(waiting) รอคุณ", "\(waiting) waiting")) { ListModel.shared.top += 1 }.buttonStyle(Capsuled(kind: .needs, height: 24)).help(L("เลื่อนขึ้นไปดู", "Scroll up to them"))
        }
        Spacer(minLength: 0)
        IconButton(symbol: "sidebar.left", words: L("ซ่อนรายชื่อ ⌃⌘S", "Hide the list ⌃⌘S")) { nav.listHidden = true }
        IconMenu(symbol: "plus", words: L("เริ่มใหม่", "New")) {
          Button { nav.page = .new } label: { Label(L("แชทใหม่", "New chat"), systemImage: "square.and.pencil") }
          Button { nav.newTopic() } label: { Label(L("เรื่องใหม่กับ oracle นี้", "New topic with this oracle"), systemImage: "plus.bubble") }
          Button { nav.sheet = .newGroup } label: { Label(L("กลุ่มใหม่", "New group"), systemImage: "person.2") }
          Button { nav.sheet = .newJob(nav.chat) } label: { Label(L("มอบงานใหม่", "New task"), systemImage: "checklist") }
        }
      }.padding(.leading, 14).padding(.trailing, 12).frame(height: 52).background { Color.clear.dragsWindow() }
      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(T.text2).accessibilityHidden(true)
        KeyField(L("ค้นหา oracle หรือแชท", "Search oracles and chats"), text: $nav.words, size: 14, color: T.text, hint: T.text2, takesFocus: clicks > 0) { ListModel.shared.key($0, nav) }.id(clicks)
        if nav.words.isEmpty {
          Button { nav.palette = true } label: { Text("⌘K").font(.system(size: 11, weight: .medium)).foregroundStyle(T.text2).frame(minWidth: 30, minHeight: 24).background(T.ink(0.06), in: .rect(cornerRadius: 6)).contentShape(Rectangle()) }
            .buttonStyle(.plain).hand().help(L("ค้นหาทุกอย่างและสั่งงาน ⌘K", "Search everything and run commands ⌘K")).accessibilityLabel(L("ค้นหาและสั่งงาน", "Search and commands"))
        } else { IconButton(symbol: "xmark.circle.fill", words: L("ล้างการค้นหา", "Clear"), size: 24) { nav.words = "" } }
      }
      .padding(.leading, 12).padding(.trailing, 7).frame(height: 38).background(T.ink(0.06), in: .rect(cornerRadius: 10, style: .continuous))
      .contentShape(Rectangle()).onTapGesture { clicks += 1 }.pointerStyle(.horizontalText)
      .padding(.horizontal, 13).padding(.bottom, 10)
    }
  }
}

/// tasks, the connection, settings
struct ListFooter: View {
  let nav: Nav
  @State private var over = false
  var body: some View {
    let open = nav.store.jobs.filter { $0.state == .todo || $0.state == .doing }.count, here = nav.page == .tasks
    VStack(spacing: 0) {
      Rectangle().fill(T.line).frame(height: 1)
      Button { nav.page = here ? .chat : .tasks } label: {
        HStack(spacing: 10) {
          Image(systemName: "checklist").font(.system(size: 15)).foregroundStyle(here ? T.text : T.text2).frame(width: 20)
          Txt(L("งาน", "Tasks"), .preview.weight(.medium), T.text)
          Spacer()
          if open > 0 { Txt(L("\(open) ยังไม่เสร็จ", "\(open) open"), .small, T.text2).monospacedDigit() }
        }.padding(.leading, 16).padding(.trailing, 12).frame(minHeight: 40).background(here ? T.selected : over ? T.hover : .clear, in: .rect(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(L("งานที่มอบไว้ ⇧⌘K", "Tasks you gave ⇧⌘K")).padding(.horizontal, 10).padding(.top, 6)
      HStack(spacing: 8) {
        ConnectionWords(store: nav.store)
        Spacer(minLength: 4)
        SettingsLink { Image(systemName: "gearshape").font(.system(size: 15)).foregroundStyle(T.text2).frame(width: 28, height: 28).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().help(L("ตั้งค่า ⌘,", "Settings ⌘,")).accessibilityLabel(L("ตั้งค่า", "Settings"))
      }.padding(.leading, 26).padding(.trailing, 14).frame(minHeight: 36).padding(.bottom, 4)
    }
  }
}

struct ConnectionWords: View {
  let store: OracleStore
  var body: some View {
    let (dot, words): (Color, String) = switch store.connection {
    case .online: (T.success, L("เชื่อมต่อแล้ว", "Connected"))
    case .connecting: (T.text3, L("กำลังเชื่อมต่อ", "Connecting"))
    case .offline: (T.danger, L("ออฟไลน์", "Offline"))
    }
    HStack(spacing: 8) {
      Circle().fill(dot).frame(width: 7, height: 7)
      Txt(words, .small, T.text2).lineLimit(1)
      if case .offline = store.connection { Button(L("ลองเลย", "Try now")) { store.reconnect() }.buttonStyle(Capsuled(kind: .bordered, height: 24)).help(L("ต่อกับเซิร์ฟเวอร์อีกครั้ง", "Connect again")) }
    }
  }
}

/// no rows: nothing found, or no oracle yet
struct ListEmpty: View {
  let nav: Nav
  var body: some View {
    VStack(spacing: 12) {
      if !nav.words.isEmpty {
        Txt(L("ไม่พบ “\(nav.words)”", "No match for “\(nav.words)”"), .preview, T.text2).multilineTextAlignment(.center)
        Button(L("ล้างการค้นหา", "Clear")) { nav.words = "" }.buttonStyle(Capsuled())
      } else if !nav.store.isListed, !nav.store.connection.isOff {
        SpinArc(T.text2).frame(width: 16, height: 16)
        Txt(L("กำลังเชื่อมต่อ", "Connecting"), .preview, T.text2)
      } else {
        Txt(L("ยังไม่มี oracle", "No oracles yet"), .preview, T.text2)
      }
    }.padding(20)
  }
}
