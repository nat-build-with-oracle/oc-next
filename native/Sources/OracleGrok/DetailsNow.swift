import OracleCore
import OracleKit
import SwiftUI

/// "Now": what this oracle does at this moment, with its clock and its plan. When it waits, the same card as in the chat.
struct DetailsNow: View {
  let nav: Nav, chat: Chat
  @State private var all = false
  private var turn: LiveTurn? { nav.store.conversation(chat.id).turn }
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      SurfaceTitle(L("ตอนนี้", "Now"))
      if !chat.asks.isEmpty { ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav, place: .panel) } }
      else {
        VStack(alignment: .leading, spacing: 12) {
          state
          if let p = turn?.plan, !p.isEmpty { plan(p) }
        }
        .padding(12).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).background(T.side, in: .rect(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.ink(0.07), lineWidth: 1))
      }
    }
  }

  @ViewBuilder private var state: some View {
    switch chat.state {
    case .working(let d, let since):
      HStack(alignment: .top, spacing: 9) {
        PulseDots(T.working, size: 8, count: 1).frame(width: 8, height: 8).padding(.top, 7)
        Txt(chat.doing(nav) ?? Say.doing(d), .row, T.text).lineLimit(4).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        SurfaceClock(since: since).padding(.top, 3)
      }
      if nav.store.conversation(chat.id).canStop { Button(L("หยุด", "Stop")) { nav.store.stopTurn(chat.id) }.buttonStyle(Capsuled(kind: .bordered, height: 26)).help(L("หยุดคำตอบ  ⌘.", "Stop the answer  ⌘.")) }
    case .failed:
      let t = Say.failure(Transcript.failure(from: chat.last?.text ?? ""), Say.name(chat))
      line(T.danger, t.title)
      Txt(t.why, .small, T.text2).fixedSize(horizontal: false, vertical: true).padding(.leading, 17).padding(.top, -8)
    case .needsYou: line(T.needs, Say.state(chat))
    case .awake: line(T.success, Say.state(chat))
    case .asleep: line(nil, chat.kind == .group ? L("ไม่มีใครกำลังตอบ", "Nobody is answering") : Say.state(chat))
    }
  }
  private func line(_ dot: Color?, _ words: String) -> some View {
    HStack(spacing: 9) {
      Circle().fill(dot ?? .clear).overlay { if dot == nil { Circle().strokeBorder(T.text3, lineWidth: 1.5) } }.frame(width: 8, height: 8)
      Txt(words, .row, T.text).lineLimit(2)
      Spacer(minLength: 4)
      if let at = chat.at, chat.last != nil { Txt(L("ล่าสุด \(Say.time(at))", "Last \(Say.time(at))"), .small, T.text2).monospacedDigit().fixedSize() }
    }
  }

  private func plan(_ p: [Todo]) -> some View {
    let done = p.filter { $0.state == .done }.count, long = p.count > 7
    // the part around the current line is what matters; the rest opens
    let from = all || !long ? 0 : max(0, min((p.firstIndex { $0.state != .done } ?? 0) - 1, p.count - 6)), shown = all || !long ? p[...] : p[from..<min(from + 6, p.count)]
    return VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 8) {
        Txt(L("แผน", "Plan"), .section, T.text3)
        GeometryReader { g in Capsule().fill(T.ink(0.1)).overlay(alignment: .leading) { Capsule().fill(T.text2).frame(width: g.size.width * CGFloat(done) / CGFloat(p.count)) } }.frame(height: 4)
        Txt("\(done)/\(p.count)", .small, T.text2).monospacedDigit().fixedSize()
      }.accessibilityElement(children: .ignore).accessibilityLabel(L("แผน เสร็จ \(done) จาก \(p.count)", "Plan, \(done) of \(p.count) done"))
      ForEach(shown) { t in
        HStack(alignment: .top, spacing: 8) {
          Image(systemName: t.state == .done ? "checkmark.circle.fill" : t.state == .doing ? "circle.dotted" : "circle").font(.system(size: 13)).foregroundStyle(t.state == .done ? T.success : t.state == .doing ? T.text : T.text3).frame(width: 14, height: 20)
          Txt(t.text, t.state == .doing ? .button : .row, t.state == .doing ? T.text : T.text2).fixedSize(horizontal: false, vertical: true)
        }
      }
      if long { ShowAll(words: L("ดูทั้ง \(p.count) ข้อ", "Show all \(p.count)"), open: $all) }
    }
  }
}
