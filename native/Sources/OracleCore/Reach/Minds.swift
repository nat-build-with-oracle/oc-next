import Foundation
import Observation

// Which model somebody thinks with, and how hard; and another one for it (Nat, 31 Dec 2026: "show current model / effort and change switch"). Claude Code writes both beside everything it says, so nobody
// has to be asked. To change them there is only the list that `/model` brings up in its terminal: `/model NAME` and `/effort LEVEL` would make it the choice for every new session of that account. In
// the list the key s takes it for this session alone. So the list is opened, walked through as a person would, read after every step, and left again when anything is not as expected.

public struct Mind: Codable, Equatable, Sendable {
  /// "Opus 5.6"
  public var name: String
  /// nil: it has none, or nobody knows
  public var effort: String?
  /// since when, ms
  public var at: Double?
  public init(name: String, effort: String?, at: Double? = nil) { (self.name, self.effort, self.at) = (name, effort, at) }
  /// as Claude Code calls them, in its list and beside what it says
  public static let families = ["Opus", "Fable", "Sonnet", "Haiku"], efforts = ["low", "medium", "high", "xhigh", "max"]
  public var family: String { name.split(separator: " ").first.map(String.init) ?? name }
  /// as the last thing it said tells it. nil: it has said nothing yet, or it is no Claude Code
  public init?(_ all: [WireMessage]) {
    guard let m = all.last(where: { $0.role == "assistant" && $0.model?.hasPrefix("claude-") == true }), let id = m.model else { return nil }
    self.init(name: Self.name(id), effort: m.effort, at: m.at)
  }
  /// "claude-opus-5-6[1m]" is "Opus 5.6"; as they were called once: "claude-3-5-sonnet-20241022" is "Sonnet 3.5"
  static func name(_ id: String) -> String {
    if let m = id.firstMatch(of: /^claude-([a-z]+)-(\d+)(?:-(\d{1,2})(?!\d))?/) { return m.1.prefix(1).uppercased() + m.1.dropFirst() + " \(m.2)" + (m.3.map { ".\($0)" } ?? "") }
    if let m = id.firstMatch(of: /^claude-(\d+)(?:-(\d{1,2}))?-([a-z]+)/) { return m.3.prefix(1).uppercased() + m.3.dropFirst() + " \(m.1)" + (m.2.map { ".\($0)" } ?? "") }
    return id
  }
}
/// With which model each of them thinks, by the id of its session: as far as its chat was read here, and what was chosen for it since
@MainActor @Observable public final class Minds {
  public static let shared = Minds()
  public private(set) var of: [String: Mind] = [:]
  /// since when each is so, ms. Apart from the rest: a chat is drawn anew when there is something else to show, and not with everything it says
  @ObservationIgnored private var since: [String: Double] = [:]
  /// what the conversation says. What was chosen since is newer, until it has said something with that
  public func reads(_ id: String, _ all: [WireMessage]) {
    guard let m = Mind(all), (m.at ?? 0) >= (since[id] ?? 0) else { return }
    since[id] = m.at
    if of[id]?.name != m.name || of[id]?.effort != m.effort { of[id] = m }
  }
  public func chose(_ id: String, _ m: Mind) { (of[id], since[id]) = (m, m.at) }
}
struct DoorMind: Codable, Sendable { var id: String, model: String; var effort: String? }

extension Scripts {
  /// "@@MIND effort|what Claude Code said to it"
  static func thinks(_ b: Body, _ family: String, _ effort: String?) -> String {
    path + free(b) + back(b, 30) + #"""
    F='\#(family)'; E='\#(effort ?? "")'; P=\#(b.pane)
    leave() { h pane send-keys $P Escape >/dev/null; sleep 0.2; case "$(h pane read $P --source visible)" in *'esc to cancel'*) h pane send-keys $P Escape >/dev/null;; esac; [ -z "$K" ] || back; echo "$1" >&2; exit 8; }
    # what the list shows: in which row its mark is, in which row the one we want, and how hard it thinks
    rows() { L=$(h pane read $P --source visible); read -r C W2 H <<< "$(printf '%s\n' "$L" | F="$F" perl -CS -ne 'if (/^\s*(\x{276f}\s*)?(\d+)\.\s+(\S+)/) { $c = $2 if $1; $w = $2 if lc $3 eq lc $ENV{F} } $e = lc $1 if /^\s*\S\s+(low|medium|high|xhigh|max)\s+effort\b/i; END { print $c // "-", " ", $w // "-", " ", $e // "-", "\n" }')"; }
    # (from the last look: nothing is changed under one that is at work)
    case $G in *'"agent_status":"working"'*) [ -z "$K" ] || back; echo '\#(PurrError.atWork)' >&2; exit 8;; esac
    h agent prompt $P '/model' >/dev/null || { c=$?; [ -z "$K" ] || back; exit $c; }
    for i in $(seq 40); do rows; case $L in *'use this session only'*) break;; esac; sleep 0.1; done
    case $L in *'use this session only'*) ;; *) leave '\#(PurrError.noList)';; esac
    [ "$W2" = - ] || [ "$C" = - ] && leave '\#(PurrError.noList)'
    D=$((W2 - C)); while [ $D -gt 0 ]; do h pane send-keys $P down >/dev/null; D=$((D - 1)); done; while [ $D -lt 0 ]; do h pane send-keys $P up >/dev/null; D=$((D + 1)); done
    for i in 1 2 3 4 5 6 7 8; do rows; [ "$C" = "$W2" ] && break; sleep 0.1; done; [ "$C" = "$W2" ] || leave '\#(PurrError.noList)'
    at() { case $1 in low) echo 1;; medium) echo 2;; high) echo 3;; xhigh) echo 4;; max) echo 5;; *) echo 0;; esac; }
    # (one that knows no levels is taken as it is)
    if [ -n "$E" ] && [ "$H" != - ]; then
      for i in 1 2 3 4 5 6; do
        [ "$H" = "$E" ] && break; O=$H; if [ $(at "$H") -lt $(at "$E") ]; then h pane send-keys $P Right >/dev/null; else h pane send-keys $P Left >/dev/null; fi
        for j in 1 2 3 4 5 6; do sleep 0.08; rows; [ "$H" != "$O" ] && break; done; [ "$H" = "$O" ] && break
      done
      [ "$H" = "$E" ] || leave '\#(PurrError.noEffort)'
    fi
    [ "$H" = - ] && H=; h pane send-keys $P s >/dev/null; Y=
    for i in $(seq 50); do
      sleep 0.1; L=$(h pane read $P --source visible)
      # (another model has to read the whole conversation anew, and it asks whether that is meant. The person has said so in the app)
      case $L in *'Switch model?'*) [ -n "$Y" ] || { printf '%s\n' "$L" | grep -qE '❯ 1\. Yes' || leave '\#(PurrError.noList)'; Y=1; h pane send-keys $P Enter >/dev/null; }; continue;; esac
      T=$(printf '%s\n' "$L" | grep -E 'Set model to .* for this session|Kept model as' | tail -n 1); [ -n "$T" ] && break
    done
    # (for a moment herdr still sees the list, calls it blocked, and would refuse the person's next words)
    for i in $(seq 40); do case "$(h pane get $P)" in *'"agent_status":"blocked"'*) sleep 0.1;; *) break;; esac; done
    [ -z "$K" ] || back
    [ -n "$T" ] || { echo '\#(PurrError.noList)' >&2; exit 8; }
    echo "@@MIND $H|$T"
    """# + "\n"
  }
}
extension Reading {
  static func mind(_ d: Data) -> Mind? {
    guard let l = String(decoding: d, as: UTF8.self).split(separator: "\n").last(where: { $0.hasPrefix("@@MIND ") }), let m = l.dropFirst(7).firstMatch(of: /^([a-z]*)\|.*?(?:Set model to|Kept model as) (.+?)(?: for this session.*)?$/) else { return nil }
    return Mind(name: String(m.2).trimmingCharacters(in: .whitespaces), effort: m.1.isEmpty ? nil : String(m.1))
  }
}
extension PurrError {
  public static let atWork = "it is at work", noList = "the list of models did not come up as expected", noEffort = "it does not think at that level"
}
extension Reach {
  /// This one alone, from now on. The choice for new sessions stays what it was
  public func think(_ s: String, model: String, effort: String?) async throws -> Mind {
    let b = try pane(s)
    guard b.agent == "claude", Mind.families.contains(model), effort.map(Mind.efforts.contains) ?? true else { throw PurrError(status: 400, message: "not understood") }
    guard var m = Reading.mind(try await shell.run(Scripts.thinks(b, model, effort), in: b.account, wait: 45)) else { throw PurrError(status: 5, message: PurrError.noList) }
    m.at = Date.now.timeIntervalSince1970 * 1000
    return m
  }
}
