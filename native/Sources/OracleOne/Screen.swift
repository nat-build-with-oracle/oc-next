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

struct TerminalText: View {
  let b: OracleCore.Body, least: CGFloat, most: CGFloat
  var body: some View { TerminalWords(of: b.id, least: least, most: most, edge: most > 12 ? 16 : 10, ink: T.text, danger: T.danger) { try await Here.reach.screen($0) } }
}
