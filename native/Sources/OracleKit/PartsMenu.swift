import OracleCore
import SwiftUI

// What an app shows in the menu of an oracle (Oracle Desk, MenuApps.swift): the same parts, without a box round them, one under the other. Two things are here alone: words that are offered
// for this oracle, which our own button sends, and a field to write some.

/// how words for this oracle are sent, and what became of the last ones
public struct PartsSaying {
  /// "Send to Solis on attic"
  public var title: String
  /// it asks something itself: nothing can be sent before that is answered, and a press on this leads there
  public var asks: (words: String, go: () -> Void)?
  public var going: String?, gone: String?, problem: String?
  public var send: (String) -> Void
  public init(title: String, asks: (words: String, go: () -> Void)? = nil, going: String? = nil, gone: String? = nil, problem: String? = nil, send: @escaping (String) -> Void) { (self.title, self.asks, self.going, self.gone, self.problem, self.send) = (title, asks, going, gone, problem, send) }
}

public struct PartsMenu: View {
  let parts: Parts, look: PartsLook, now: Date?, line: CGFloat, saying: PartsSaying, agent: (String) -> PartsAgent?, types: (Bool) -> Void, does: (PartsDeed) -> Void
  /// line: how high a line is that a pointer or a finger presses. types: somebody writes in it, or not any more
  public init(_ parts: Parts, look: PartsLook, now: Date? = nil, line: CGFloat = 32, saying: PartsSaying, agent: @escaping (String) -> PartsAgent?, types: @escaping (Bool) -> Void = { _ in }, does: @escaping (PartsDeed) -> Void) {
    (self.parts, self.look, self.now, self.line, self.saying, self.agent, self.types, self.does) = (parts, look, now, line, saying, agent, types, does)
  }
  /// which button's words are being written, and what
  @State private var writes: String?
  @State private var draft = ""
  /// the words of that button: the field says what is wanted in it (a sentence, a name)
  @State private var asked = ""
  @FocusState private var on: Bool
  private var isTouch: Bool { line > 40 }
  public var body: some View {
    if let now { all(now) } else if parts.hasClock { TimelineView(.everyMinute) { all($0.date) } } else { all(.now) }
  }
  private func all(_ now: Date) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(parts.parts.enumerated()), id: \.offset) { i, p in
        switch p {
        case .say(let all): say(all).padding(.top, i == 0 ? 2 : 14)
        case .rows(let all): VStack(spacing: 0) { ForEach(Array(all.enumerated()), id: \.offset) { _, r in row(r, now) } }.padding(.top, i == 0 ? 0 : 6)
        case .buttons(let all): buttons(all).padding(.top, i == 0 ? 0 : 4)
        // (a sentence under lines is a small remark)
        default: PartsView(Parts([p]), look: look, isTile: false, narrow: true, now: now, agent: agent, does: does).one(p, now, false).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.top, i == 0 ? 2 : 10)
        }
      }
    }
  }

  // ── words for this oracle ──
  @ViewBuilder private func say(_ all: [String]) -> some View {
    if let a = saying.asks {
      Button(action: a.go) { HStack(spacing: 8) { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 15)).foregroundStyle(look.needs.mark); Txt(a.words, look.row, look.needs.words); Spacer(minLength: 4); arrow }.padding(.horizontal, 13).frame(minHeight: line + 6).background(look.needs.mark.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle()) }
        .buttonStyle(.plain).hand().padding(.horizontal, 4).padding(.bottom, 8)
    }
    let isOff = saying.asks != nil || saying.going != nil || saying.gone != nil
    if all.count == 1 {
      VStack(alignment: .leading, spacing: 10) {
        Txt(all[0], look.row, look.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        Button { saying.send(all[0]) } label: {
          HStack(spacing: 7) { sign(all[0]); Text(saying.gone == all[0] ? L("ส่งแล้ว", "Sent") : saying.title).lineLimit(1) }.font(.system(size: look.row.size, weight: .semibold)).foregroundStyle(look.onText)
            .frame(maxWidth: .infinity).frame(height: line + 4).background(look.text, in: .capsule).opacity(saying.asks == nil ? 1 : 0.4).contentShape(Capsule())
        }.buttonStyle(.plain).hand().disabled(isOff)
      }.padding(12).background(look.text.opacity(0.06), in: .rect(cornerRadius: 14, style: .continuous)).padding(.horizontal, 4)
    } else {
      Txt(saying.title, look.small, look.second).lineLimit(1).padding(.horizontal, 10).padding(.top, 2).padding(.bottom, 6)
      VStack(spacing: 6) {
        ForEach(Array(all.enumerated()), id: \.offset) { _, words in
          Hover { over in
            Button { saying.send(words) } label: {
              HStack(spacing: 10) {
                Txt(words, look.row, look.text).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                sign(words).font(.system(size: isTouch ? 15 : 12.5, weight: .bold)).foregroundStyle(over && !isOff || saying.gone == words ? Color.white : look.text).frame(width: line - 6, height: line - 6).background(saying.gone == words ? look.done.mark : over && !isOff ? look.accent.mark : look.text.opacity(0.12), in: .circle)
              }.padding(.leading, 13).padding(.trailing, 7).padding(.vertical, 7).frame(minHeight: line + 8).background(look.text.opacity(over && !isOff ? 0.13 : 0.06), in: .rect(cornerRadius: 12, style: .continuous)).opacity(saying.asks == nil ? 1 : 0.5).contentShape(Rectangle())
            }.buttonStyle(.plain).hand().disabled(isOff).accessibilityLabel(saying.gone == words ? L("ส่งแล้ว: \(words)", "Sent: \(words)") : "\(saying.title): \(words)")
          }
        }
      }.padding(.horizontal, 4)
    }
    if let p = saying.problem { Txt(p, look.small, look.danger.words).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10).padding(.top, 8) }
  }
  /// on its way: a ring that turns; there: a tick
  @ViewBuilder private func sign(_ words: String) -> some View { if saying.going == words { SpinArc(look.works.mark, width: 2, part: 0.7).frame(width: 13, height: 13) } else { Image(systemName: saying.gone == words ? "checkmark" : "arrow.up") } }
  private var arrow: some View { Image(systemName: "chevron.right").font(.system(size: isTouch ? 12 : 10, weight: .semibold)).foregroundStyle(look.second) }

  // ── lines and words that are pressed ──
  /// one whose button has no words is pressed as a whole, like a line of the menu
  @ViewBuilder private func row(_ r: Parts.Row, _ now: Date) -> some View {
    if let b = r.button, b.words.isEmpty {
      Hover { over in
        Button { press(b) } label: { words(r, now).background(look.text.opacity(over ? 0.12 : 0), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel([r.title, r.sub, r.value.map { Say.value($0, now) }].compactMap { $0 }.joined(separator: ", "))
      }
    } else if r.agent != nil { PartsView(Parts([.rows([r])]), look: look, isTile: false, narrow: true, now: now, agent: agent, does: does).row(r, now).padding(.horizontal, -6) }
    else { HStack(spacing: 8) { words(r, now); if let b = r.button { PartsButton(b: b, look: look, about: r.title, high: line - 4, does: does).padding(.trailing, 8) } } }
  }
  private func words(_ r: Parts.Row, _ now: Date) -> some View {
    HStack(spacing: isTouch ? 13 : 11) {
      if let i = r.icon { PartsIcon(i).font(.system(size: isTouch ? 17 : 14.5, weight: .medium)).foregroundStyle(look.ink(r.ink).mark).frame(width: isTouch ? 28 : 22).accessibilityHidden(true) }
      VStack(alignment: .leading, spacing: 0) { if let t = r.title { Txt(t, look.row, r.icon == nil ? look.ink(r.ink).words : look.text).lineLimit(1) }; if let s = r.sub { Txt(s, look.small, look.second).lineLimit(1) } }
      Spacer(minLength: 8)
      if let v = r.value { Txt(Say.value(v, now), look.small, look.second).monospacedDigit().lineLimit(1).fixedSize() }
    }.padding(.horizontal, 10).padding(.vertical, r.sub == nil ? 0 : 5).frame(minHeight: line)
  }
  private func press(_ b: Parts.Button) {
    switch b.deed {
    case .press(let p, let v): does(.press(p, value: v))
    case .open(let a): does(.open(a))
    case .words(let p): (writes, draft, asked) = (p, "", b.words); types(true); on = true
    case .time: break
    }
  }
  /// They stand in one line, as words: the first is what one does here, the others come after it. The main one is a pill
  @ViewBuilder private func buttons(_ all: [Parts.Button]) -> some View {
    if let w = writes {
      HStack(spacing: 6) {
        TextField(asked, text: $draft, axis: .vertical).textFieldStyle(.plain).font(look.row.font).foregroundStyle(look.text).lineLimit(1...4).focused($on).accessibilityLabel(asked).onSubmit { finish(w) }
          .onKeyPress(.escape) { stop(); return .handled }
          // (on a device a Return is a new line in such a field; one that was typed is meant as a Return)
          .onChange(of: draft) { if draft.last?.isNewline == true { draft.removeLast(); finish(w) } }.padding(.vertical, 7)
        Button { finish(w) } label: { Image(systemName: "checkmark").font(.system(size: isTouch ? 15 : 12, weight: .bold)).foregroundStyle(look.onText).frame(width: line - 6, height: line - 6).background(look.text, in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("เสร็จ", "Done"))
      }.padding(.leading, 13).padding(.trailing, 7).frame(minHeight: line + 8).background(look.text.opacity(0.06), in: .rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(look.text.opacity(0.28), lineWidth: 1.5)).padding(.horizontal, 4)
    } else {
      HStack(spacing: 4) {
        ForEach(Array(all.enumerated()), id: \.offset) { i, b in
          if i == all.count - 1, i > 0 { Spacer(minLength: 0) }
          let isWords = if case .words = b.deed { true } else { false }, isTime = if case .time = b.deed { true } else { false }
          if b.isPrimary || isTime { PartsButton(b: b, look: look, high: line, does: does).padding(.horizontal, 8) } else {
            Hover { over in
              Button { press(b) } label: {
                HStack(spacing: 9) { if isWords { Image(systemName: "plus").font(.system(size: isTouch ? 16 : 13, weight: .semibold)).foregroundStyle(look.text) }; Txt(b.words, look.small.weight(.semibold), i == 0 ? look.text : look.second).lineLimit(1) }
                  .padding(.horizontal, 10).frame(height: line).background(look.text.opacity(over ? 0.1 : 0), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
              }.buttonStyle(.plain).hand()
            }
          }
        }
        if all.count == 1 { Spacer(minLength: 0) }
      }
    }
  }
  private func finish(_ press: String) { let w = draft.trimmingCharacters(in: .whitespacesAndNewlines); stop(); if !w.isEmpty { does(.press(press, value: w)) } }
  private func stop() { (writes, on) = (nil, false); types(false) }
}

/// The word at the right of an app's line: its own, or what its tile shows as a round one. nil: it has none now
extension Parts {
  @MainActor public func short(_ now: Date) -> (words: String, ink: Ink?)? {
    if let h = head { return (Say.value(h.value, now), h.ink) }
    guard let i = PartsRoom.round(self) else { return nil }
    switch parts[i] {
    case .big(let b): let f = Say.figure(b.value, now); return ([f.number, b.unit ?? f.unit].compactMap { $0 }.joined(separator: " "), b.ink)
    case .ring(let r): return (r[0].show ?? "\(Int((r[0].share(now) * 100).rounded())) %", r[0].ink)
    default: return nil
    }
  }
}
