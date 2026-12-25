import OracleCore
import OracleKit
import SwiftUI

/// the row beside the window's own buttons: hide the list, start something new
struct ListTop: View {
  let nav: Nav, compact: Bool, teamMenu: Bool
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 2) {
        if teamMenu, !compact { TeamMenu(nav: nav).padding(.leading, 78) }
        Spacer(minLength: 0)
        if !compact { buttons }
      }.padding(.trailing, 10).frame(height: 52).background(Color.clear.dragsWindow())
      if compact {
        VStack(spacing: 2) { buttons; RoundButton(symbol: "magnifyingglass", words: L("ค้นหาและสั่งงาน ⌘K", "Search and commands ⌘K")) { nav.palette = true } }.padding(.bottom, 4)
      }
    }
  }
  @ViewBuilder private var buttons: some View {
    RoundButton(symbol: "sidebar.left", words: L("ซ่อนรายชื่อ ⌃⌘S", "Hide the list ⌃⌘S"), size: 32) { nav.listHidden = true }
    NewMenu(nav: nav)
  }
}

private struct NewMenu: View {
  let nav: Nav
  @State private var over = false
  var body: some View {
    let words = L("เริ่มใหม่", "New")
    Group {
      Image(systemName: "square.and.pencil").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 32, height: 32)
        .background(Circle().fill(T.ink(over ? 0.07 : 0))).contentShape(Circle())
    }.fixedSize().onHover { over = $0 }.opensMenu(words) {
      Button { nav.page = .new } label: { Label(L("แชทใหม่… ⌘N", "New chat… ⌘N"), systemImage: "bubble.left") }
      if let c = nav.current, let home = c.kind == .topic ? c.parent.flatMap({ nav.store.chat($0) }) : c, home.kind == .oracle {
        Button { nav.newTopic() } label: { Label(L("เรื่องใหม่กับ \(home.name) ⌘T", "New topic with \(home.name) ⌘T"), systemImage: "plus.bubble") }
      }
      Button { nav.sheet = .newGroup } label: { Label(L("กลุ่มใหม่… ⇧⌘N", "New group… ⇧⌘N"), systemImage: "person.2") }
      Button { nav.sheet = .newJob(nav.chat) } label: { Label(L("งานใหม่… ⇧⌘T", "New task… ⇧⌘T"), systemImage: "checklist") }
    }
  }
}

/// type to find a chat right here; ↑ ↓ choose, Return opens. ⌘K at its end is the big search with commands.
struct ListSearch: View {
  @Bindable var nav: Nav
  let found: [Chat]
  @Binding var picked: Int
  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true)
      KeyField(L("ค้นหา", "Search"), text: $nav.words, size: 13, color: T.text, hint: T.text2, takesFocus: false, keys: key).frame(height: 22)
      if nav.words.isEmpty {
        Button { nav.palette = true } label: { Keycap("⌘K").frame(minWidth: 28, minHeight: 24).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("ค้นหาและสั่งงาน", "Search and commands")).accessibilityLabel(L("ค้นหาและสั่งงาน", "Search and commands"))
      } else {
        RoundButton(symbol: "xmark", words: L("ล้างคำค้น", "Clear"), size: 24) { nav.words = "" }
      }
    }
    .padding(.leading, 10).padding(.trailing, 5).frame(height: 34).fieldRim().background(T.inset, in: .rect(cornerRadius: 9, style: .continuous))
    .onChange(of: nav.words) { picked = 0 }
  }
  private func key(_ k: KeyField.Key) -> Bool {
    switch k {
    case .up: picked = max(0, min(picked, found.count - 1) - 1); return true
    case .down: picked = min(max(0, found.count - 1), picked + 1); return true
    case .take:
      guard !found.isEmpty else { return true }
      let to = found[min(picked, found.count - 1)].id
      nav.words = ""
      nav.go(to)
      return true
    case .escape: if nav.words.isEmpty { nav.focus.take() } else { nav.words = "" }; return true
    case .backspaceOnEmpty: return false
    }
  }
}

/// everything that waits for the person, one click away
struct ListNeeds: View {
  let nav: Nav, compact: Bool
  var body: some View {
    let n = nav.store.needsYou.count, words = L("รอคุณตอบ", "Waiting for you")
    Hover("needs-row") { over in
      Button { nav.toggle(.needs) } label: {
        HStack(spacing: 10) {
          Image(systemName: n > 0 ? "hand.raised.fill" : "tray").font(.system(size: 14, weight: .medium)).foregroundStyle(n > 0 ? T.needs : T.text2).frame(width: 36, height: 32)
            .background(T.ink(0.05), in: .capsule)
            .overlay(alignment: .topTrailing) { if compact, n > 0 { CountBadge(n, ground: T.needs).offset(x: 6, y: -4) } }
          if !compact { Txt(words, .name, T.text).lineLimit(1); Spacer(minLength: 4); if n > 0 { CountBadge(n, ground: T.needs) } }
        }
        .padding(.leading, compact ? 0 : 12).padding(.trailing, compact ? 0 : 10).frame(maxWidth: .infinity, minHeight: 42, alignment: compact ? .center : .leading)
      }.buttonStyle(RowStyle(on: nav.panel == .needs, over: over)).help(words + " ⇧⌘I").accessibilityLabel(n > 0 ? "\(words) \(n)" : words)
    }
  }
}

/// a number on a round ground, readable in both appearances
struct CountBadge: View {
  let n: Int, ground: Color, ink: Color
  init(_ n: Int, ground: Color = T.accentText, ink: Color = T.onPrimary) { self.n = n; self.ground = ground; self.ink = ink }
  var body: some View { Text(n > 99 ? "99+" : "\(n)").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(ink).padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).background(ground, in: .capsule).fixedSize() }
}
