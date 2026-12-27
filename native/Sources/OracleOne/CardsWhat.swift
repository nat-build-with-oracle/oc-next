import OracleCore
import OracleKit
import SwiftUI

/// what a tool was given: the command, or the file and what changes in it. Each part says how much of it is still hidden.
struct CardsWhat: View {
  let parts: [AskPart], folder: String?, small: Bool
  /// opened to its end: all parts at once
  @Binding var whole: Bool
  /// some part is cut until it is opened
  static func isLong(_ parts: [AskPart], small: Bool) -> Bool { parts.contains { CardsCode.isLong($0.text, small: small) } }
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      ForEach(parts) { p in
        CardsCode(text: p.kind == .file ? Say.path(p.text, in: folder) : p.text, small: small, ground: ground(p.kind), title: Say.part(p.kind), whole: $whole)
          .help(p.kind == .file ? p.text : "")
      }
    }
  }
  private func ground(_ k: AskPart.Kind) -> Color { switch k { case .before, .removed: T.danger.opacity(0.09); case .after, .content: T.success.opacity(0.10); default: T.ink(0.05) } }
}

/// text one must be able to read letter by letter. A long one is cut, says how much is missing, and opens in place.
struct CardsCode: View {
  let text: String
  var small = false
  var ground = T.ink(0.05)
  var title: String?
  /// a copy button in the corner
  var copies = false
  /// a request keeps this itself, because it may be allowed only when all of it was open
  var whole: Binding<Bool>?
  @State private var mine = false
  private var open: Bool { whole?.wrappedValue ?? mine }
  private var limit: Int { Self.limit(small) }
  private var lines: Int { Self.lines(text, small: small) }
  private static func limit(_ small: Bool) -> Int { small ? 5 : 9 }
  private static func lines(_ text: String, small: Bool) -> Int { text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, Int((Double($1.count) / (small ? 34 : 76)).rounded(.up))) } }
  static func isLong(_ text: String, small: Bool) -> Bool { lines(text, small: small) > limit(small) + 1 }
  var body: some View {
    let role = small ? Role(12, line: 17, thai: 19, mono: true) : Role.code, long = Self.isLong(text, small: small)
    VStack(alignment: .leading, spacing: 6) {
      if title != nil || copies {
        HStack { Txt(title ?? "", .small, T.text2); Spacer(minLength: 0); if copies { CardsCopy(text: text) } }
      }
      Txt(text, role, T.text).lineLimit(long && !open ? limit : nil).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
      if long {
        Button(open ? L("ย่อ", "Show less") : L("ดูทั้งหมด อีก \(lines - limit) บรรทัด", "Show all, \(lines - limit) more lines")) { if let whole { whole.wrappedValue.toggle() } else { mine.toggle() } }
          .buttonStyle(Pill(kind: .quiet, height: 24)).help(open ? L("ย่อกลับ", "Close it again") : L("อ่านให้ครบก่อนตอบ", "Read all of it before you answer"))
      }
    }
    .padding(.horizontal, 12).padding(.vertical, small ? 8 : 10).background(ground, in: .rect(cornerRadius: small ? 8 : 12, style: .continuous))
  }
}

/// copy, and say that it is done
struct CardsCopy: View {
  let text: String
  var words = L("คัดลอก", "Copy")
  @State private var done = false
  var body: some View {
    RoundButton(symbol: done ? "checkmark" : "doc.on.doc", words: done ? L("คัดลอกแล้ว", "Copied") : words, size: 24) {
      Mac.copy(text)
      done = true
      Task { try? await Task.sleep(for: .seconds(1.4)); done = false }
    }
  }
}
