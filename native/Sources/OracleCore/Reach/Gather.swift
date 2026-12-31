import Foundation

// A room that is made here: some who sit in spaces of their own come together in one of herdr's, side by side, and go home again when the person wants that. Nothing is started anew and nothing ends:
// herdr moves the pane, and what runs in it runs on. But herdr forgets a space with its last pane, and the name of an agent with every move. So before anybody is moved it is written down where
// they came from, and afterwards everybody is called as before.

/// where one lived before it came into a room: what its space was called, and the checkout that space stood for (herdr puts those under their repository)
public struct Home: Codable, Equatable, Sendable {
  public var space: String, label: String
  public var tree: String?, repo: String?
  /// the room it went to, by its name: with another one it has gone on without us, and this note is of no use any more
  public var room: String?
  public init(space: String, label: String, tree: String? = nil, repo: String? = nil, room: String? = nil) { (self.space, self.label, self.tree, self.repo, self.room) = (space, label, tree, repo, room) }
}

extension Scripts {
  private static func h(_ hsession: String) -> String {
    path + #"""
    h() { herdr --session \#(hsession) "$@" </dev/null; }
    # (the answer names the pane first, under its new number, and then where it was)
    id() { printf '%s' "$1" | sed 's/"previous_pane_id".*//' | grep -oE '"pane_id":"[^"]+"' | tail -n 1 | cut -d'"' -f4; }
    tab() { h pane get "$1" | grep -oE '"tab_id":"[^"]+"' | head -n 1 | cut -d'"' -f4; }

    """#
  }
  private static func text(_ s: String) -> String { "\"$(printf %s '\(Data(s.utf8).base64EncodedString())' | base64 --decode)\"" }
  /// "@@HOME n {…}": the space in which the nth of them sits now. Changes nothing. One that is not in its pane any more ends it: then nobody is moved
  static func homes(_ hsession: String, _ all: [(pane: String, session: String)]) -> String {
    h(hsession) + "at() { A=$(h agent get \"$2\"); case $A in *'\"'\"$3\"'\"'*) ;; *) echo 'it is not in that pane any more' >&2; exit 9;; esac; printf '@@HOME %s ' \"$1\"; h workspace get \"$(printf %s \"$2\" | cut -d: -f1)\"; echo; }\n"
      + all.enumerated().map { "at \($0.offset) \($0.element.pane) \($0.element.session)\n" }.joined()
  }
  /// The first of them opens the space, and the others sit down beside it, one after the other. names: how herdr called them, "" when it did not
  static func gathers(_ hsession: String, _ c: Den.Cut, _ panes: [String: String], names: [String: String], label: String) -> String {
    let all = c.all, at = Dictionary(all.enumerated().map { ($1, $0) }) { a, _ in a }
    let steps = c.moves.map { "go \(at[$0.who]!) \(at[$0.beside]!) \($0.down ? "down" : "right") \(String(format: "%.3f", min(0.95, max(0.05, $0.share))))\n" }.joined()
    return h(hsession) + #"""
    L=\#(text(label))
    P=(\#(all.map { panes[$0] ?? "none" }.joined(separator: " ")))
    N=(\#(all.map { "'\(names[$0].flatMap { isWord($0) ? $0 : nil } ?? "")'" }.joined(separator: " ")))
    n=$(id "$(h pane move "${P[0]}" --new-workspace --label "$L" --tab-label "$L" --no-focus)"); [ -n "$n" ] || exit 5
    P[0]=$n; T=$(tab "$n")
    go() { n=$(id "$(h pane move "${P[$1]}" --tab "$T" --target-pane "${P[$2]}" --split "$3" --ratio "$4" --no-focus 2>/dev/null)"); [ -n "$n" ] && P[$1]=$n; }
    \#(steps)for i in "${!P[@]}"; do [ -z "${N[$i]}" ] || h agent rename "${P[$i]}" "${N[$i]}" >/dev/null 2>&1; done
    echo "@@SITS ${P[*]}"
    """# + "\n"
  }
  /// Home again, each to a space that is called as its own was: to that very one, where somebody else has kept it open. What was a checkout of a repository is one for herdr again, when all have gone
  static func parts(_ hsession: String, _ all: [(pane: String, name: String, home: Home)]) -> String {
    h(hsession) + #"""
    away() {
      if h workspace get "$2" 2>/dev/null | grep -qF "\"label\":\"$3\""; then n=$(id "$(h pane move "$1" --new-tab --workspace "$2" --no-focus)"); else n=$(id "$(h pane move "$1" --new-workspace --label "$3" --no-focus)"); fi
      [ -n "$n" ] || return; [ -z "$4" ] || h agent rename "$n" "$4" >/dev/null 2>&1; echo "@@AWAY $1 $n"
    }

    """# + all.map { "away \($0.pane) \(isWord($0.home.space) ? $0.home.space : "none") \(text($0.home.label)) '\(isWord($0.name) ? $0.name : "")'\n" }.joined()
      + all.compactMap { a in a.home.tree.flatMap { t in a.home.repo.map { "h worktree open --cwd \(text($0)) --path \(text(t)) --label \(text(a.home.label)) --no-focus >/dev/null 2>&1\n" } } }.joined() + "exit 0\n"
  }
}
extension Reading {
  /// by the number that was asked for
  static func homes(_ d: Data) -> [Int: Home] {
    struct Told: Decodable { var result: R; struct R: Decodable { var workspace: W }; struct W: Decodable { var workspace_id: String; var label: String?; var worktree: T? }; struct T: Decodable { var checkout_path: String?; var repo_root: String? } }
    var out: [Int: Home] = [:]
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") where l.hasPrefix("@@HOME ") {
      let p = l.dropFirst(7).split(separator: " ", maxSplits: 1)
      guard p.count == 2, let n = Int(p[0]), let w = (try? JSONDecoder().decode(Told.self, from: Data(p[1].utf8)))?.result.workspace else { continue }
      out[n] = Home(space: w.workspace_id, label: w.label ?? "", tree: w.worktree?.checkout_path, repo: w.worktree?.repo_root)
    }
    return out
  }
}

extension Reach {
  public static let roomMost = 12
  /// They come together in a space of this name, side by side. All of them have to be awake, on one computer and in one session of herdr: no pane can leave its session
  public func gather(_ ids: [String], called name: String) async throws {
    var seen: Set<String> = []
    let all = try ids.map { try pane($0) }.filter { seen.insert($0.session).inserted }, label = String(name.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces).prefix(40))
    guard let f = all.first, all.count > 1, all.count <= Self.roomMost, !label.isEmpty else { throw PurrError(status: 400, message: "two or more, and a name") }
    guard all.allSatisfy({ $0.account == f.account && $0.hsession == f.hsession }) else { throw PurrError(status: 409, message: PurrError.apart) }
    let now = Reading.homes(try await shell.run(Scripts.homes(f.hsession, all.map { ($0.pane, $0.session) }), in: f.account, wait: 20))
    guard now.count == all.count else { throw PurrError(status: 5, message: PurrError.unmoved) }
    // (who comes out of a room that was made here keeps the home it had before that one)
    homes.change { h in for (i, b) in all.enumerated() { var n = now[i]!; if let was = h[b.session], was.room == n.label { (n.space, n.label, n.tree, n.repo) = (was.space, was.label, was.tree, was.repo) }; n.room = label; h[b.session] = n } }
    guard let c = Den.columns(all.map(\.session)) else { return }
    let d = try await shell.run(Scripts.gathers(f.hsession, c, Dictionary(all.map { ($0.session, $0.pane) }) { a, _ in a }, names: Dictionary(all.compactMap { b in b.name.map { (b.session, $0) } }) { a, _ in a }, label: label), in: f.account, wait: 40)
    await look(f.account)
    let sits = String(decoding: d, as: UTF8.self).split(separator: "\n").last { $0.hasPrefix("@@SITS ") }.map { $0.dropFirst(7).split(separator: " ") } ?? []
    // (somebody whose pane could not be moved is where it was, and the room is there without it)
    guard Set(sits.compactMap { $0.split(separator: ":").first }).count == 1 else { throw PurrError(status: 5, message: PurrError.notAll) }
  }
  /// Everybody of a room goes to a space of their own again, where it was made here: to one that is called as before
  public func part(_ ids: [String]) async throws {
    var seen: Set<String> = []
    let all = ids.compactMap { try? pane($0) }.filter { seen.insert($0.session).inserted }
    let known = homes.all
    // (who sleeps has the room in its note: woken, it goes home as well)
    book.change { n in for s in ids where n[s]?.den != nil { n[s]!.den = nil; if let h = known[s] { (n[s]!.label, n[s]!.isTree) = (h.label, h.tree == nil ? nil : true) } } }
    guard let f = all.first else { return }
    guard all.allSatisfy({ $0.account == f.account && $0.hsession == f.hsession }) else { throw PurrError(status: 409, message: PurrError.apart) }
    _ = try await shell.run(Scripts.parts(f.hsession, all.map { b in (b.pane, b.name ?? "", known[b.session] ?? Home(space: "none", label: b.name ?? Self.folder(b.cwd))) }), in: f.account, wait: 60)
    homes.change { h in for b in all { h[b.session] = nil } }
    await look(f.account)
  }
  private static func folder(_ cwd: String) -> String { (cwd as NSString).lastPathComponent }
}
extension PurrError {
  public static let apart = "they are not in one session of herdr", unmoved = "nobody was moved", notAll = "not everybody could be moved"
}
