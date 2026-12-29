import OracleCore
import OracleKit
import SwiftUI

/// what a message needs to know of its chat. Small, so a busy list does not redraw every bubble.
struct BubbleChat: Equatable {
  var id: ChatID, face: Face, isGroup: Bool, members: [Member]
  @MainActor init(_ c: Chat) { id = c.id; face = Here.face(c); isGroup = c.kind == .group; members = c.members }
}

/// one message with everything that belongs to it: its time, its files, what was done for it, what one can do with it
struct BubbleRow: View, @MainActor Equatable {
  let nav: Nav, row: LaneRow, chat: BubbleChat, column: CGFloat, find: String, isHit: Bool
  static func == (a: Self, b: Self) -> Bool { a.row == b.row && a.chat == b.chat && a.column == b.column && a.find == b.find && a.isHit == b.isHit }
  private var m: Message { row.message }
  var body: some View {
    VStack(spacing: 0) {
      if let s = row.stamp { Txt(Say.day(s), .time, T.text3).padding(.top, 18).padding(.bottom, 2) }
      if row.isNew { NewLine().padding(.top, 14) }
      Group {
        switch m.author {
        case .note where m.text == "cut" || m.text == "gap": CutLine(nav: nav, words: Say.note(m))
        case .note: Txt(Say.note(m), .small, T.text2).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.vertical, 4).background(T.ink(0.04), in: .capsule).frame(maxWidth: .infinity)
        case .me:
          // agents write to each other through the same line: only what the person typed stands on the person's side
          let (by, words) = Transcript.hand(m.text)
          if by == .person { Hover(m.id) { mine($0, words, to: Transcript.scope(m.text)) } } else { OtherLine(nav: nav, id: m.id, by: by, words: words, at: m.at, find: find, isHit: isHit) }
        case .oracle: Hover(m.id) { theirs($0) }
        }
      }.padding(.top, row.first ? 12 : 4)
    }
  }
  private var words: MarkdownView { MarkdownView(m.text, style: T.markdown, find: find) }
  private var side: CGFloat { BubbleWidth.side(column) }

  private func mine(_ over: Bool, _ words: String, to scope: String?) -> some View {
    let (quote, rest) = BubbleQuote.split(words)
    return VStack(alignment: .trailing, spacing: 6) {
      if !m.files.isEmpty { BubbleFiles(files: m.files, mine: true) }
      if !words.isEmpty {
        HStack(alignment: .bottom, spacing: 6) {
          Spacer(minLength: 0)
          if m.delivery == .sending { Image(systemName: "clock").font(.system(size: 11)).foregroundStyle(T.text3).padding(.bottom, 8).help(L("กำลังส่ง", "Sending")).accessibilityLabel(L("กำลังส่ง", "Sending")) }
          else { BubbleActions(nav: nav, m: m, at: column > 640 ? m.at : nil).opacity(over ? 1 : 0).allowsHitTesting(over) }
          Bubble(mine: true, top: row.first, bottom: row.last, face: chat.face, neutral: chat.isGroup, lit: lit, ring: isHit) {
            VStack(alignment: .leading, spacing: 8) {
              if let quote { BubbleQuote(nav: nav, text: quote) }
              if !rest.isEmpty { MarkdownView(rest, style: T.markdown, find: find).equatable() }
            }
          }.frame(maxWidth: min(560, column * 0.8, side), alignment: .trailing).contextMenu { BubbleMenu(nav: nav, m: m) }
        }
      }
      if let scope { Txt(Self.wide(scope), .tiny, T.text3).padding(.trailing, 6) }
      if m.delivery == .notSent { BubbleNotSent(nav: nav, chat: chat.id, m: m) }
    }.frame(maxWidth: .infinity, alignment: .trailing)
  }

  /// how herdr-ask and herdr-wtcast say to whom a line went
  private static func wide(_ scope: String) -> String {
    switch scope {
    case "session": L("ส่งถึงทั้ง session", "Sent to the whole session")
    case "remote": L("ส่งถึงทุกเครื่อง", "Sent to every computer")
    case let s where s.hasPrefix("all "): L("ส่งถึงทุกที่ของตัวนี้", "Sent to all its places")
    default: L("ส่งถึงหลายแชท", "Sent to several chats")
    }
  }
  @ViewBuilder private func theirs(_ over: Bool) -> some View {
    if chat.isGroup {
      let who = chat.members.first { $0.name == m.name }
      HStack(alignment: .top, spacing: 10) {
        if row.first { FaceView(who?.face ?? chat.face, size: 32).padding(.top, 2) } else { Color.clear.frame(width: 32, height: 1) }
        VStack(alignment: .leading, spacing: 2) {
          if row.first { Txt(m.name ?? "", .speaker, Tint.of(who?.face ?? chat.face).name) }
          extras
          if !m.text.isEmpty {
            HStack(alignment: .bottom, spacing: 6) {
              // no bubble here: who speaks is said by the face and the colour of the name
              words.equatable().padding(.horizontal, isHit || lit ? 8 : 0).padding(.vertical, isHit || lit ? 4 : 0).background(T.accent.opacity(lit ? 0.12 : 0), in: .rect(cornerRadius: 10)).overlay { if isHit { RoundedRectangle(cornerRadius: 10).strokeBorder(T.accent, lineWidth: 1.5) } }
                .frame(maxWidth: min(720, side - 42), alignment: .leading).fixedSize(horizontal: false, vertical: true).contextMenu { BubbleMenu(nav: nav, m: m) }
              BubbleActions(nav: nav, m: m, at: column > 640 ? m.at : nil).opacity(over ? 1 : 0).allowsHitTesting(over)
              Spacer(minLength: 0)
            }
          }
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
    } else {
      VStack(alignment: .leading, spacing: 8) {
        extras
        if !m.text.isEmpty {
          HStack(alignment: .bottom, spacing: 6) {
            Bubble(mine: false, top: row.first && m.steps.isEmpty, bottom: row.last, face: chat.face, lit: lit, ring: isHit) { words.equatable() }
              .frame(maxWidth: BubbleWidth.of(m.text, column), alignment: .leading).contextMenu { BubbleMenu(nav: nav, m: m) }
            BubbleActions(nav: nav, m: m, at: column > 640 ? m.at : nil).opacity(over ? 1 : 0).allowsHitTesting(over)
            Spacer(minLength: 0)
          }
        }
        if m.failure != nil, !row.last || m.id != nav.conversation?.messages.last?.id { failedBefore }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }
  @ViewBuilder private var extras: some View {
    if !m.steps.isEmpty { StepsFold(nav: nav, id: m.id, steps: m.steps, words: Say.folded(m), failed: Say.failedSteps(m)) }
    if !m.plan.isEmpty { PlanCard(plan: m.plan, live: false) }
    if !m.files.isEmpty { BubbleFiles(files: m.files, mine: false) }
  }
  private var failedBefore: some View {
    let f = m.failure.map { Say.failure($0, "") }
    return HStack(spacing: 6) { Image(systemName: f?.symbol ?? "exclamationmark.triangle").font(.system(size: 11)).foregroundStyle(T.danger); Txt(f?.title ?? "", .small, T.text2) }
  }
  private var lit: Bool { nav.scroller.flash == m.id }
}

/// the soft shape around words. Inside a run the corners on the sender's side get tight, so a run reads as one.
struct Bubble<Content: View>: View {
  let mine: Bool, top: Bool, bottom: Bool, face: Face
  var neutral = false, lit = false, ring = false
  @ViewBuilder var content: Content
  var body: some View {
    let shape = UnevenRoundedRectangle(topLeadingRadius: mine || top ? 18 : 6, bottomLeadingRadius: mine || bottom ? 18 : 6, bottomTrailingRadius: !mine || bottom ? 18 : 6, topTrailingRadius: !mine || top ? 18 : 6, style: .continuous)
    content.padding(.horizontal, 14).padding(.vertical, 9).frame(minWidth: 36)
      .background(mine ? (neutral ? T.ink(0.09) : Tint.of(face).bubble) : T.card, in: shape)
      .overlay { shape.fill(T.accent.opacity(lit ? 0.14 : 0)).allowsHitTesting(false) }
      .overlay { if ring { shape.strokeBorder(T.accent, lineWidth: 1.5).allowsHitTesting(false) } }
      .contentShape(shape)
  }
}

/// how wide an answer may get: 560 for words, as wide as it needs (up to 720) for a table or code
@MainActor enum BubbleWidth {
  private static var known: [Int: CGFloat] = [:]
  /// what stays free beside a bubble for its buttons (and its time, where there is room for one)
  static func side(_ column: CGFloat) -> CGFloat { column - (column > 640 ? 100 : 64) }
  static func of(_ text: String, _ column: CGFloat) -> CGFloat {
    let most = min(side(column), 720), words = min(most, 560)
    guard text.contains("|") || text.contains("```") else { return words }
    let key = text.hashValue
    if let k = known[key] { return min(most, max(words, k)) }
    var need: CGFloat = 0, code = false
    for l in text.split(separator: "\n", omittingEmptySubsequences: false) {
      if l.hasPrefix("```") { code.toggle(); continue }
      if code { need = max(need, CGFloat(l.count) * 7.9 + 56) }
      else if l.hasPrefix("|") { need = max(need, CGFloat(l.count) * 8 + CGFloat(l.count { $0 == "|" }) * 18) }
    }
    if known.count > 400 { known = [:] }
    known[key] = need
    return min(most, max(words, need))
  }
}

private struct NewLine: View {
  var body: some View {
    HStack(spacing: 10) { line; Txt(L("ข้อความใหม่", "New messages"), .time, T.accentText).fixedSize(); line }.accessibilityElement(children: .combine)
  }
  private var line: some View { Capsule().fill(T.accent.opacity(0.4)).frame(height: 1) }
}
