import OracleCore
import SwiftUI

/// What a pane shows right now, asked for every two seconds while it can be seen, and every five once it stands still. As large as reads well, and smaller for a wide terminal; one far too wide scrolls to
/// the side, or, where there is little room, goes on in the next line
public struct TerminalWords: View {
  let id: String, least: CGFloat, most: CGFloat, edge: CGFloat, wraps: Bool, isSeen: Bool, held: CGFloat?, ink: Color, danger: Color
  let read: (String) async throws -> String
  public init(of id: String, least: CGFloat, most: CGFloat, edge: CGFloat, wraps: Bool = false, isSeen: Bool = true, held: CGFloat? = nil, ink: Color, danger: Color, read: @escaping (String) async throws -> String) {
    (self.id, self.least, self.most, self.edge, self.wraps, self.isSeen, self.held, self.ink, self.danger, self.read) = (id, least, most, edge, wraps, isSeen, held, ink, danger, read)
  }
  @State private var words: String?
  @State private var set = Typeset()
  @State private var why: String?
  @Environment(\.scenePhase) private var phase
  /// (nobody looks at it while the app lies behind another one. On a Mac it may well be seen there)
  private var looks: Bool {
    #if os(iOS)
    isSeen && phase == .active
    #else
    isSeen
    #endif
  }
  /// how wide a letter is, by its size
  private static let wide: CGFloat = 0.602
  public var body: some View {
    GeometryReader { g in
      // (while the place grows or shrinks under somebody's hands the words keep the width they had, and are set anew once, at the end: else a whole screen of them is set in every frame)
      let width = held ?? g.size.width, (text, size) = set.of(why ?? words ?? "", width) { all in
        let room = width - 2 * edge, size = fit(all, room)
        return (why == nil && wraps ? Self.folded(all, Int(room / (size * Self.wide)) - 2) : all, size)
      }
      ScrollView(wraps ? .vertical : [.horizontal, .vertical]) {
        Text(text).font(.system(size: size, design: .monospaced)).foregroundStyle(why == nil ? ink : danger).lineSpacing(size * 0.2).textSelection(.enabled).fixedSize(horizontal: !wraps, vertical: true)
          .padding(edge).frame(minWidth: width, minHeight: g.size.height, alignment: .bottomLeading)
      }.defaultScrollAnchor(.bottomLeading).scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical]).frame(width: width).frame(width: g.size.width, alignment: .leading).clipped()
    }
    .task(id: id) { (words, why) = (nil, nil) }
    .task(id: "\(id) \(looks)") {
      // (nothing tells when a screen changes, so it is asked for; seldomer once it has stood still, and on a phone's line)
      var same = 0
      while looks || words == nil, !Task.isCancelled {
        do {
          let s = try await read(id), new = s.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .newlines)
          // (most of the time nothing has changed there: then nothing is drawn)
          if words != new { words = new; same = 0 } else { same += 1 }; if why != nil { why = nil }
        } catch { same += 1; if !Task.isCancelled { why = error.localizedDescription } }
        try? await Task.sleep(for: .seconds(Thrift.shared.wait(same < 3 ? 2 : 5)))
      }
    }
  }
  /// the words as they were set last, for as long as neither they nor the width change
  @MainActor private final class Typeset {
    private var last: (all: String, width: CGFloat, is: (String, CGFloat))?
    func of(_ all: String, _ width: CGFloat, _ sets: (String) -> (String, CGFloat)) -> (String, CGFloat) {
      if let last, last.width == width, last.all == all { return last.is }
      let new = sets(all); last = (all, width, new); return new
    }
  }
  private func fit(_ s: String, _ width: CGFloat) -> CGFloat {
    let longest = s.split(separator: "\n").map { $0.reversed().drop { " ─━".contains($0) }.count }.max() ?? 0
    return longest == 0 ? most : min(most, max(least, width / (CGFloat(longest) * Self.wide)))
  }
  /// For a narrow place: a rule is as long as the line and no longer, and a gap that only pushes something to the right edge is a short one. Sentences go on in the next
  /// line by themselves
  static func folded(_ s: String, _ columns: Int) -> String {
    guard columns > 8 else { return s }
    return s.split(separator: "\n", omittingEmptySubsequences: false).map { l in
      guard l.count > columns else { return String(l) }
      let short = String(l).replacing(#/(\S) {4,}(?=\S)/#) { "\($0.1)   " }.replacing(#/ +$/#, with: "")
      guard short.count > columns, let r = short.firstRange(of: #/[─━═╌-]{8,}/#) else { return short }
      let rest = short.count - short.distance(from: r.lowerBound, to: r.upperBound)
      return short.replacingCharacters(in: r, with: String(repeating: short[r.lowerBound], count: max(3, columns - rest)))
    }.joined(separator: "\n")
  }
}
