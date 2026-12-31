import Foundation

/// What stands in an issue, and what was said under it. It is asked for when a person opens the card, and kept nowhere on a disk: there may be anything in it. The Mac asks with its `gh`; an iPad asks
/// that Mac, and only for issues that its board shows (Door.swift)
public struct IssueText: Codable, Equatable, Sendable {
  public struct Said: Codable, Equatable, Sendable { public var who: String, at: Double, text: String }
  public var body: String, said: [Said]
  /// comments before these that are not here
  public var before: Int
  /// longer than one reads on a card
  public var isCut: Bool
  static let most = 24_000, some = 20

  static func read(_ d: Data) throws -> IssueText {
    struct Who: Decodable { var login: String? }
    struct Comment: Decodable { var author: Who?, body: String?, createdAt: String? }
    struct Raw: Decodable { var body: String?, comments: [Comment]? }
    let r = try JSONDecoder().decode(Raw.self, from: d), all = r.comments ?? [], time = ISO8601DateFormatter()
    var cut = false
    // (what GitHub does not show is for machines)
    func clean(_ s: String?) -> String {
      let t = (s ?? "").replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: #"(?s)<!--.*?-->"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
      if t.count > most { cut = true }
      return String(t.prefix(most))
    }
    let body = clean(r.body), said = all.suffix(some).map { c in Said(who: c.author?.login ?? "", at: (c.createdAt.flatMap(time.date(from:))?.timeIntervalSince1970 ?? 0) * 1000, text: clean(c.body)) }.filter { !$0.text.isEmpty }
    return IssueText(body: body, said: said, before: max(0, all.count - some), isCut: cut)
  }
}

extension Reach {
  public func issueText(_ id: String) async throws -> IssueText {
    if shell is DemoShell, gh == nil {
      return IssueText(body: "The meter was away from 22 to 24 December. **Three days** are missing.\n\n- [x] ask the meter again\n- [ ] fill in what it still has\n- [ ] say which hours stay empty\n\nThe numbers go into the weekly report.", said: [.init(who: "kim", at: Date.now.timeIntervalSince1970 * 1000 - 5_400_000, text: "The meter keeps ten days. Please do it before Friday.")], before: 0, isCut: false)
    }
    // (there is no such command on an iPad: it asks its Mac)
    #if os(macOS)
    guard let (repo, n) = Clerk.parts(id), let gh else { throw PurrError(status: 400, message: "no such issue") }
    return try IssueText.read(try await gh(["issue", "view", n, "--repo", repo, "--json", "body,comments"]))
    #else
    throw PurrError(status: 501, message: "not here")
    #endif
  }
}
