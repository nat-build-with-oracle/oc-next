import OracleCore
import OracleKit
import SwiftUI

/// the terminal of the open chat in the place of the messages; over it where that terminal is
struct ScreenView: View {
  let b: OracleCore.Body, foot: CGFloat
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Txt("\(b.user)@\(b.host)", .body.weight(.semibold), T.text).fixedSize()
        Txt([b.hsession, b.pane, (b.cwd as NSString).lastPathComponent, b.size > 0 ? ByteCountFormatter.string(fromByteCount: Int64(b.size), countStyle: .file) : ""].filter { !$0.isEmpty }.joined(separator: " · "), .body, T.text2).lineLimit(1).truncationMode(.middle)
      }.textSelection(.enabled).padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8).help(b.cwd)
      TerminalText(b: b, least: 10, most: 13).background(T.side, in: .rect(cornerRadius: 14, style: .continuous)).clipShape(.rect(cornerRadius: 14, style: .continuous)).padding(.horizontal, 16)
      Color.clear.frame(height: foot + 6)
    }
  }
}

/// What a pane shows right now, asked for every two seconds. As large as reads well, and smaller for a wide terminal; one far too wide
/// scrolls to the side
struct TerminalText: View {
  let b: OracleCore.Body, least: CGFloat, most: CGFloat
  @State private var words: String?
  @State private var why: String?
  var body: some View {
    GeometryReader { g in
      let text = why ?? words ?? "", edge: CGFloat = most > 12 ? 16 : 10, size = fit(text, g.size.width - 2 * edge)
      ScrollView([.horizontal, .vertical]) {
        Text(text).font(.system(size: size, design: .monospaced)).foregroundStyle(why == nil ? T.text : T.danger).lineSpacing(size * 0.2).textSelection(.enabled).fixedSize()
          .padding(edge).frame(minWidth: g.size.width, minHeight: g.size.height, alignment: .bottomLeading)
      }.defaultScrollAnchor(.bottomLeading)
    }
    .task(id: b.id) {
      (words, why) = (nil, nil)
      while !Task.isCancelled {
        do { let s = try await Here.reach.screen(b.id); (words, why) = (s.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .newlines), nil) } catch { why = error.localizedDescription }
        try? await Task.sleep(for: .seconds(2))
      }
    }
  }
  private func fit(_ s: String, _ width: CGFloat) -> CGFloat {
    let longest = s.split(separator: "\n").map { $0.reversed().drop { " ─━".contains($0) }.count }.max() ?? 0
    return longest == 0 ? most : min(most, max(least, width / (CGFloat(longest) * 0.602)))
  }
}
