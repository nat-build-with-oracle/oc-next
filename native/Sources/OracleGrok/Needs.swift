import OracleCore
import OracleKit
import SwiftUI

/// the side panel with everything that waits for the person: answer it here, or open its chat
struct NeedsPanel: View {
  let nav: Nav
  var body: some View {
    let waits = nav.store.needsYou
    VStack(spacing: 0) {
      SurfaceHead(title: L("รอคุณตอบ", "Waiting for you"), count: waits.count) { IconButton(symbol: "xmark", words: L("ปิด  ⇧⌘I", "Close  ⇧⌘I"), size: 28) { nav.panel = nil } }
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          if waits.isEmpty { NeedsNothing() } else { NeedsCards(nav: nav, waits: waits, place: .panel) }
          NeedsRest(nav: nav) { nav.go($0) }
        }.padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 24).surfaceScrollers()
      }
    }.background(T.panel)
  }
}

/// the requests, the longest wait first
struct NeedsCards: View {
  let nav: Nav, waits: [Chat], place: AskCard.Place
  var body: some View {
    VStack(spacing: 10) {
      ForEach(waits) { c in
        ForEach(c.asks) { AskCard(ask: $0, chat: c, nav: nav, place: place) }
        // it waits in its pane, but the pane did not say for what
        if c.asks.isEmpty { SurfaceBox { SurfaceRow(c, sub: Say.state(c), tone: T.needs) { nav.go(c.id); if place == .menuBar { Boot.showMain() } } } }
      }
    }
  }
}

struct NeedsNothing: View {
  var body: some View {
    VStack(spacing: 4) {
      Image(systemName: "checkmark.circle").font(.system(size: 26, weight: .light)).foregroundStyle(T.text3).padding(.bottom, 6).accessibilityHidden(true)
      Txt(L("ไม่มีอะไรรอคุณ", "Nothing waits for you"), .cardTitle, T.text)
      Txt(L("เมื่อ oracle ขออนุญาตหรือให้เลือก ตอบได้จากตรงนี้", "When an oracle asks for permission or a choice, answer it here"), .row, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }.padding(.horizontal, 20).padding(.vertical, 24).frame(maxWidth: .infinity)
  }
}

/// after the requests: what failed, who works now, and answers nobody read yet
struct NeedsRest: View {
  let nav: Nav
  /// how many rows a part shows before "show all"
  var few = 6
  var failures = true
  let go: (ChatID) -> Void
  @State private var open: Set<String> = []
  var body: some View {
    let failed = failures ? nav.store.chats.values.filter { $0.state == .failed }.sorted { ($0.at ?? .distantPast) > ($1.at ?? .distantPast) } : []
    let working = nav.store.working.filter { !$0.needsYou }.sorted { since($0) < since($1) }
    let unread = nav.store.unread.filter { !$0.needsYou && $0.state != .failed }
    part("failed", L("ตอบไม่ได้", "Could not answer"), failed) { c in SurfaceRow(chat: c, sub: Say.line(c).text, tone: T.danger) { go(c.id) } right: { time(c) } }
    part("work", L("กำลังทำงาน", "Working now"), working) { c in
      SurfaceRow(chat: c, sub: Say.line(c).text) { go(c.id) } right: { if case .working(_, let s) = c.state { SurfaceClock(since: s) } }
    }
    part("unread", L("คำตอบใหม่", "New answers"), unread) { c in SurfaceRow(chat: c, sub: Say.line(c).text) { go(c.id) } right: { VStack(alignment: .trailing, spacing: 3) { time(c); Badge(count: c.news) } } }
  }
  private func since(_ c: Chat) -> Date { if case .working(_, let s) = c.state { return s }; return .now }
  private func time(_ c: Chat) -> some View { Txt(Say.time(c.at), .small, T.text2).monospacedDigit().fixedSize() }
  @ViewBuilder private func part<R: View>(_ id: String, _ title: String, _ all: [Chat], @ViewBuilder _ row: @escaping (Chat) -> R) -> some View {
    if !all.isEmpty {
      let long = all.count > few + 1, shown = long && !open.contains(id) ? all.prefix(few) : all[...]
      VStack(alignment: .leading, spacing: 4) {
        SurfaceTitle(title, count: all.count)
        SurfaceBox {
          ForEach(shown) { row($0) }
          if long { SurfaceLine(words: open.contains(id) ? L("ย่อ", "Show less") : L("ดูทั้งหมด \(all.count)", "Show all \(all.count)")) { if open.remove(id) == nil { open.insert(id) } } }
        }
      }
    }
  }
}
