import OracleCore
import OracleKit
import SwiftUI

// What one who sleeps has said about something, without waking it (Nat, 31 Dec 2026: "ask without wake"). The question is written into the field as ever; beside the button that wakes stands another one,
// which looks for it in what was talked about there (OracleCore/Reach/Recalling.swift). What it finds stands in the place of the chat until it is put away. The words stay in the field: whoever wants more
// than that sends them, and it wakes.

extension Watch {
  func recalls(_ reach: any Reaching) {
    let q = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let id = session?.id, !isRecalling, !q.isEmpty else { return }
    (isRecalling, recallTrouble) = (true, nil)
    Task {
      do { let r = try await reach.recall(id, q); if session?.id == id { recall = r } } catch { if session?.id == id { recallTrouble = Say.problem((error as? PurrError)?.message ?? error.localizedDescription) } }
      isRecalling = false
    }
  }
}

/// beside the button that wakes: the same question, but nobody is woken by it
struct RecallButton: View {
  let desk: Desk, w: Watch
  var body: some View {
    Button { w.recalls(desk.reach) } label: {
      HStack(spacing: 8) { if w.isRecalling { SpinArc(T.text, width: 2, part: 0.7).frame(width: 14, height: 14) } else { Image(systemName: "magnifyingglass").font(.system(size: 14, weight: .semibold)) }; Text(L("ค้นโดยไม่ปลุก", "Search, let it sleep")).lineLimit(1) }.frame(maxWidth: .infinity)
    }.buttonStyle(Pill(height: 40)).disabled(w.isRecalling).help(L("หาในที่เคยคุยไว้ ไม่ปลุก และไม่ใช้โทเคน", "Looks in what was talked about there. Nobody wakes, and it takes no tokens"))
  }
}

struct RecallView: View {
  let w: Watch, name: String, r: Recall
  @State private var open: Set<String> = []
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Txt(r.found.isEmpty ? L("ไม่เจอในที่เคยคุยไว้", "Nothing was said about that") : L("เจอ \(r.found.count) ข้อความ", r.found.count == 1 ? "1 message about it" : "\(r.found.count) messages about it"), .row.weight(.semibold), T.text)
          Txt(L("จาก \(r.talks) บทสนทนา · ไม่ได้ปลุก ไม่ใช้โทเคน", "Out of \(r.talks == 1 ? "1 conversation" : "\(r.talks) conversations") · nobody woke, no tokens"), .small, T.text2)
        }
        Spacer(minLength: 0)
        Button { w.recall = nil } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).frame(width: Hand.level, height: Hand.level).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("กลับไปที่แชท", "Back to the chat"))
      }.padding(.horizontal, 20).padding(.vertical, 12)
      Rectangle().fill(T.line).frame(height: 1)
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          if r.found.isEmpty { Txt(L("ลองคำอื่น หรือส่งข้อความเพื่อปลุก \(name) แล้วถามเอง", "Try other words, or send them, and \(name) wakes and answers"), .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 18) }
          ForEach(r.found) { row($0) }
        }.padding(.horizontal, 20).padding(.bottom, 18).thinScrollers()
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(T.float).accessibilityElement(children: .contain).accessibilityLabel(L("ที่ \(name) เคยคุยไว้", "What was said with \(name)"))
  }
  private func row(_ p: Passage) -> some View {
    let isOpen = open.contains(p.id), part = Recalling.part(p.text, r.words)
    return VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) { Txt(p.isPerson ? L("คุณ", "You") : name, .small.weight(.semibold), T.text); Txt(Date(timeIntervalSince1970: p.at / 1000).formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(Locale(identifier: Prefs.shared.lang == .th ? "th_TH" : "en_GB"))), .small, T.text2); if !p.isHere { Txt(L("จากบทสนทนาก่อนหน้า", "from an earlier conversation"), .small, T.text2) } }
      if isOpen { MarkdownView(p.text, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) } else { Text(lit(part.text)).font(Role.body.font).foregroundStyle(T.text).lineSpacing(3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
      if part.isCut { Button(isOpen ? L("ย่อ", "Less") : L("อ่านทั้งข้อความ", "Read all of it")) { if isOpen { open.remove(p.id) } else { open.insert(p.id) } }.buttonStyle(.plain).font(Role.small.weight(.medium).font).foregroundStyle(T.text2).hand() }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
  }
  /// the words that were looked for stand out
  private func lit(_ s: String) -> AttributedString {
    var a = AttributedString(s)
    for w in r.words {
      var from = a.startIndex
      while let x = a[from...].range(of: w, options: [.caseInsensitive, .diacriticInsensitive]) { a[x].backgroundColor = T.needs.opacity(0.28); from = x.upperBound }
    }
    return a
  }
}
