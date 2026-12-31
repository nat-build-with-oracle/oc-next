import OracleCore
import OracleKit
import SwiftUI

/// What another oracle wrote here, a report of a command, the text of a skill: one quiet line. It is not what the person said, and seldom what
/// they came to read; a click opens the whole
struct OtherLine: View {
  let nav: Nav, id: String, by: Hand, words: String, at: Date?, find: String, isHit: Bool
  var body: some View {
    let open = isHit || nav.openSteps.contains(id) != isFriend, (symbol, name, place) = head
    VStack(alignment: .leading, spacing: 0) {
      Button { nav.openSteps.formSymmetricDifference([id]) } label: {
        HStack(spacing: 6) {
          Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text3).frame(width: 14).accessibilityHidden(true)
          Txt(name, .body.weight(.semibold), T.text).lineLimit(1).fixedSize()
          if !place.isEmpty { Txt(place, .body, T.text2).lineLimit(1).fixedSize() }
          if !open { Txt(Transcript.oneLine(Transcript.plain(words), 200), .body, T.text2).lineLimit(1) }
          Spacer(minLength: 6)
          if let at { Txt(Say.time(at), .time, T.text3).fixedSize() }
          Chevron(open: open)
        }.padding(.horizontal, 12).frame(minHeight: 32).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().help(open ? L("ย่อ", "Fold it") : L("อ่านทั้งหมด", "Read it all"))
        .accessibilityLabel([L("\(name) เขียนมา", "\(name) wrote"), place, Transcript.oneLine(Transcript.plain(words), 200)].filter { !$0.isEmpty }.joined(separator: ", "))
      if open { MarkdownView(words, style: small, find: find).equatable().padding(.leading, 32).padding(.trailing, 14).padding(.bottom, 10).frame(maxWidth: .infinity, alignment: .leading) }
    }
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(isHit ? T.accent : T.ink(0.1), lineWidth: isHit ? 1.5 : 1).allowsHitTesting(false))
    .contextMenu { Button { Mac.copy(words) } label: { Label(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") } }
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
  private var small: MarkdownStyle { var m = T.markdown; m.size = 13.5; m.line = 20; m.thaiLine = 22; return m }
}

/// the edge of what was loaded: a transcript may be a gigabyte, so its end is read first
struct CutLine: View {
  let nav: Nav, words: String
  /// nil: the open one
  var chat: ChatID?
  @State private var busy = false
  var body: some View {
    HStack(spacing: 8) {
      Txt(words, .small, T.text2)
      Button(busy ? L("กำลังโหลด…", "Loading…") : L("โหลดเพิ่ม", "Load more")) {
        guard let id = chat ?? nav.conversation?.id, let b = Here.board.body(id), Here.reach.readsMore(b.id) else { return }
        busy = true
        nav.scroller.waitsAbove(true)
        Task { await nav.store.sync(id); try? await Task.sleep(for: .seconds(0.3)); nav.scroller.waitsAbove(false); busy = false }
      }.buttonStyle(Pill(kind: .quiet, height: 24)).disabled(busy)
    }.padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 4).background(T.ink(0.04), in: .capsule).frame(maxWidth: .infinity)
  }
}
