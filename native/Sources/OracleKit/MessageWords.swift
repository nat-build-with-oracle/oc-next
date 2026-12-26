import OracleCore
import SwiftUI

extension Message {
  /// what one copies or picks from: an answer as it reads, without the marks of its Markdown but with its code, its tables and
  /// where its links go; one's own words as they were typed. (`Transcript.plain` is for one line of a list: it drops code and tables)
  @MainActor public var words: String { author == .me ? text : Markdown.blocks(text).map(\.words).joined(separator: "\n\n") }
}
extension Block {
  @MainActor fileprivate var words: String {
    switch self {
    case .heading(_, let s), .text(let s): Self.said(s)
    case .code(let s, _): s
    case .list(let items): items.map { i in "\(i.done.map { $0 ? "[x]" : "[ ]" } ?? i.marker) " + i.blocks.map(\.words).joined(separator: "\n").replacingOccurrences(of: "\n", with: "\n  ") }.joined(separator: "\n")
    case .table(let head, _, let rows): ([head] + rows).map { $0.map(Self.said).joined(separator: "\t") }.joined(separator: "\n")
    case .quote(let inner): inner.map(\.words).joined(separator: "\n\n")
    case .rule: "—"
    }
  }
  @MainActor private static func said(_ s: String) -> String {
    let a = Markdown.inline(s)
    return a.runs[\.link].map { link, range in
      let t = String(a[range].characters)
      guard let link, !t.contains(link.host() ?? link.absoluteString) else { return t }
      return "\(t) (\(link.absoluteString))"
    }.joined()
  }
}
