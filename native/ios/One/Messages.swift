import OracleCore
import OracleKit
import SwiftUI

/// A message. Agents write to each other through the same line as the person: only what the person typed stands on the person's side, the rest
/// is one quiet line that opens
struct OneMessage: View, @MainActor Equatable {
  let nav: Nav, row: LaneRow, chat: LaneChat, width: CGFloat, find: String, isHit: Bool, select: (Message) -> Void
  static func == (a: Self, b: Self) -> Bool { a.row == b.row && a.chat == b.chat && a.width == b.width && a.find == b.find && a.isHit == b.isHit }
  var body: some View {
    let m = row.message
    if m.author == .note, m.text == "cut" || m.text == "gap" { CutLine(nav: nav, words: Say.note(m)).padding(.top, 16) }
    else if m.author == .me {
      let (by, words) = Transcript.hand(m.text)
      if by == .person { mine(m, words) } else {
        VStack(spacing: 0) {
          if let s = row.stamp { Txt(Say.day(s), .small, T.text2).padding(.top, 20).padding(.bottom, 4).accessibilityAddTraits(.isHeader) }
          OtherLine(nav: nav, id: m.id, by: by, words: words, at: m.at, find: find, isHit: isHit).padding(.top, row.first ? 12 : 6)
        }
      }
    } else { MessageRow(nav: nav, row: row, chat: chat, width: width, find: find, isHit: isHit, select: select).equatable() }
  }
  private func mine(_ m: Message, _ words: String) -> some View {
    var r = row
    r.message.text = words
    return VStack(alignment: .trailing, spacing: 4) {
      MessageRow(nav: nav, row: r, chat: chat, width: width, find: find, isHit: isHit, select: select).equatable()
      if let s = Transcript.scope(m.text) { Txt(wide(s), .small, T.text2).padding(.trailing, 8) }
    }
  }
  /// how herdr-ask and herdr-wtcast say to whom a line went
  private func wide(_ scope: String) -> String {
    switch scope {
    case "session": L("ส่งถึงทั้ง session", "Sent to the whole session")
    case "remote": L("ส่งถึงทุกเครื่อง", "Sent to every computer")
    case let s where s.hasPrefix("all "): L("ส่งถึงทุกที่ของตัวนี้", "Sent to all its places")
    default: L("ส่งถึงหลายแชท", "Sent to several chats")
    }
  }
}

/// what another oracle wrote here, a report of a command, the text of a skill
private struct OtherLine: View {
  let nav: Nav, id: String, by: Hand, words: String, at: Date?, find: String, isHit: Bool
  var body: some View {
    let open = isHit || nav.openSteps.contains(id) != isFriend, (symbol, name, place) = head, shape = RoundedRectangle(cornerRadius: T.small, style: .continuous)
    VStack(alignment: .leading, spacing: 0) {
      Button { nav.scroller.stay(); nav.openSteps.formSymmetricDifference([id]) } label: {
        HStack(spacing: 8) {
          Image(systemName: symbol).sign(12, .semibold).foregroundStyle(T.text2).frame(width: 18).accessibilityHidden(true)
          Txt(name, .label.weight(.semibold), T.text).lineLimit(1).layoutPriority(1)
          if !place.isEmpty { Txt(place, .preview, T.text2).lineLimit(1) }
          if !open { Txt(Transcript.oneLine(Transcript.plain(words), 200), .preview, T.text2).lineLimit(1) }
          Spacer(minLength: 4)
          if let at { Txt(Say.time(at), .small, T.text2).fixedSize() }
          Chevron(open: open)
        }.padding(.horizontal, 12).frame(minHeight: 44)
      }.buttonStyle(Press(shape: shape, fades: false)).accessibilityLabel([L("\(name) เขียนมา", "\(name) wrote"), place, Transcript.oneLine(Transcript.plain(words), 200)].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityValue(open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed"))
      if open { MarkdownView(words, style: small, find: find).equatable().padding(.leading, 38).padding(.trailing, 16).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading) }
    }
    .overlay { shape.strokeBorder(isHit ? T.accentText : T.ink(0.12), lineWidth: isHit ? 2 : 1).allowsHitTesting(false) }
    .contextMenu { Button(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") { Clip.copy(words) }.tint(T.text) }
  }
  /// a friend in this chat is a person: their words are read, and not folded away like a report
  private var isFriend: Bool { if case .guest = by { true } else { false } }
  private var head: (String, String, String) {
    switch by {
    case .oracle(let name, let at): ("arrow.turn.down.right", name, at)
    case .pane(let name, let code): (code == 0 ? "checkmark" : "exclamationmark", name.isEmpty ? L("เทอร์มินัล", "Terminal") : name, code == 0 ? "" : "rc=\(code)")
    case .skill(let name): ("sparkles", "/" + name, "")
    case .guest(let name): ("person.fill", name, L("เพื่อน", "a friend"))
    case .person: ("person", "", "")
    }
  }
  private var small: MarkdownStyle { var m = T.markdown; m.size = 15; m.line = 21; m.thaiLine = 25; return m }
}

/// the edge of what was loaded: a transcript may be a gigabyte, so its end is read first
struct CutLine: View {
  let nav: Nav, words: String
  /// nil: the open one
  var chat: ChatID?
  @State private var busy = false
  var body: some View {
    HStack(spacing: 8) {
      Txt(words, .small, T.text2).whole()
      Button(busy ? L("กำลังโหลด…", "Loading…") : L("โหลดเพิ่ม", "Load more")) {
        guard let id = chat ?? nav.conversation?.id, let b = Here.board.body(id), Here.reach.readsMore(b.id) else { return }
        busy = true
        nav.scroller.waitsAbove(true)
        Task { await nav.store.sync(id); try? await Task.sleep(for: .seconds(0.3)); nav.scroller.waitsAbove(false); busy = false }
      }.buttonStyle(Pill()).disabled(busy)
    }.padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 4).background(T.ink(0.04), in: .rect(cornerRadius: 26, style: .continuous)).frame(maxWidth: .infinity)
  }
}
