import OracleCore
import OracleKit
import SwiftUI

/// under the list: no connection, "hidden, undo", and the way to tasks and settings
struct ListFoot: View {
  let nav: Nav, compact: Bool
  /// stays while it tries again, so the line does not blink
  @State private var lost = false
  private var offline: Bool { if case .offline = nav.store.connection { return true }; return false }
  var body: some View {
    VStack(spacing: 4) {
      if let h = ListUndo.shared.hidden, !compact { undo(h) }
      if lost || offline { strip }
      if compact { VStack(spacing: 2) { tasks; settings } } else { HStack(spacing: 4) { tasks; settings } }
    }
    .padding(8)
    .onChange(of: nav.store.connection, initial: true) { _, now in if now.isOnline { lost = false } else if now != .connecting { lost = true } }
  }
  private var tasks: some View {
    let n = nav.store.jobs.filter { $0.state == .doing }.count, words = L("งาน", "Tasks")
    return Hover("tasks-row") { over in
      Button { nav.page = nav.page == .tasks ? .chat : .tasks } label: {
        HStack(spacing: 9) {
          Image(systemName: "checklist").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 20)
          if !compact { Txt(words, .name, T.text); Spacer(minLength: 4); if n > 0 { Txt(L("กำลังทำ \(n)", "\(n) running"), .small, T.text2) } }
        }.padding(.horizontal, compact ? 8 : 12).frame(maxWidth: compact ? nil : .infinity, minHeight: 36, alignment: .leading)
      }.buttonStyle(RowStyle(on: nav.page == .tasks, over: over)).help(words + " ⇧⌘K").accessibilityLabel(words)
    }
  }
  private var settings: some View {
    let words = L("ตั้งค่า", "Settings")
    return Hover("settings-button") { over in
      SettingsLink { Image(systemName: "gearshape").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 36, height: 36) }
        .buttonStyle(RowStyle(on: false, over: over)).help(words + " ⌘,").accessibilityLabel(words)
    }
  }
  @ViewBuilder private var strip: some View {
    let words = L("ต่อ purrbot ไม่ได้", "No connection"), again = L("ลองเลย", "Try now")
    if compact { RoundButton(symbol: "wifi.slash", words: "\(words) · \(again)") { nav.store.reconnect() } }
    else {
      HStack(spacing: 8) {
        Image(systemName: "wifi.slash").font(.system(size: 12, weight: .medium)).foregroundStyle(T.needs).accessibilityHidden(true)
        Txt(offline ? words : L("กำลังต่อใหม่…", "Reconnecting…"), .small, T.text).lineLimit(1)
        Spacer(minLength: 4)
        if offline { Button(again) { nav.store.reconnect() }.buttonStyle(Pill(kind: .quiet, height: 24)).help(L("กำลังลองใหม่เองอยู่แล้ว กดเพื่อลองทันที", "It retries by itself; this tries at once")) }
      }.padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 36).background(T.needs.opacity(0.13), in: .rect(cornerRadius: 12, style: .continuous))
    }
  }
  private func undo(_ h: ListUndo.Hidden) -> some View {
    HStack(spacing: 8) {
      Txt(L("ซ่อน \(h.name) แล้ว", "\(h.name) is hidden"), .small, T.text).lineLimit(1)
      Spacer(minLength: 4)
      Button(L("เลิกซ่อน", "Undo")) { nav.store.unhide(h.id); ListUndo.shared.hidden = nil; nav.go(h.id) }.buttonStyle(Pill(kind: .quiet, height: 24))
    }.padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 36).background(T.ink(0.05), in: .rect(cornerRadius: 12, style: .continuous))
  }
}

/// hiding a topic or a group is one click, so taking it back is one click too, for a few seconds
@MainActor @Observable final class ListUndo {
  struct Hidden: Equatable { var id: ChatID, name: String }
  static let shared = ListUndo()
  var hidden: Hidden?
  func hide(_ c: Chat, _ nav: Nav) {
    if nav.chat == c.id { nav.go(c.parent ?? nav.store.recent.first { $0.id != c.id }?.id) }
    nav.store.hide(c.id)
    let h = Hidden(id: c.id, name: Say.name(c))
    hidden = h
    Task { try? await Task.sleep(for: .seconds(8)); if self.hidden == h { self.hidden = nil } }
  }
}
