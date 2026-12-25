import OracleCore
import SwiftUI

/// "give an oracle a task": what the form holds, and doing it
@MainActor @Observable public final class NewJobForm {
  public var worker: ChatID?
  public var title = ""
  public var detail = ""
  /// start right away instead of leaving it on the list
  public var run = true
  public private(set) var busy = false
  public private(set) var problem: String?
  @ObservationIgnored private let store: OracleStore
  /// for: the chat the person came from
  public init(_ store: OracleStore, for chat: ChatID?) {
    self.store = store
    let home = chat.flatMap { store.chat($0) }.flatMap { $0.kind == .topic ? $0.parent : $0.id }
    worker = store.workers.first { $0.id == home }?.id ?? store.workers.first?.id
  }
  /// who can take a task: the oracles that are in a team
  public var workers: [Chat] { store.workers }
  public var canMake: Bool { worker != nil && !busy && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  public func make(_ done: @escaping () -> Void) {
    guard canMake, let w = worker.flatMap({ store.chat($0) }) else { return }
    busy = true
    problem = nil
    Task {
      do { try await store.newJob(for: w.id, title: title.trimmingCharacters(in: .whitespacesAndNewlines), detail: detail, run: run); done() } catch { problem = Say.problem(error.localizedDescription) }
      busy = false
    }
  }
}

/// "a room with several oracles": purrbot keeps rooms inside a team, so the team comes first
@MainActor @Observable public final class NewGroupForm {
  public var team: String? { didSet { if team != oldValue { picked = [] } } }
  /// in the order they were picked
  public private(set) var picked: [ChatID] = []
  public var name = ""
  public private(set) var busy = false
  public private(set) var problem: String?
  @ObservationIgnored private let store: OracleStore
  public init(_ store: OracleStore, for chat: ChatID?) {
    self.store = store
    let c = chat.flatMap { store.chat($0) }.flatMap { $0.kind == .topic ? $0.parent.flatMap { store.chat($0) } : $0 }
    team = c?.team ?? store.teams.first?.id
    if let c, c.bot != nil { picked = [c.id] }
  }
  public var teams: [Team] { store.teams }
  public var people: [Chat] { team.map { store.bots(of: $0) } ?? [] }
  public func has(_ id: ChatID) -> Bool { picked.contains(id) }
  public func toggle(_ id: ChatID) { if let i = picked.firstIndex(of: id) { picked.remove(at: i) } else { picked.append(id) } }
  public var canMake: Bool { team != nil && picked.count >= 2 && !busy }
  /// what the room is called when nobody names it
  public var suggestion: String { picked.compactMap { store.chat($0)?.name }.prefix(3).joined(separator: ", ") }
  public func make(_ done: @escaping (ChatID) -> Void) {
    guard canMake, let team else { return }
    busy = true
    problem = nil
    let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let bots = picked.compactMap { store.chat($0).map { $0.bot ?? $0.id } }
    Task {
      do { done(try await store.newGroup(team: team, members: bots, name: title.isEmpty ? suggestion : title)) } catch { problem = Say.problem(error.localizedDescription) }
      busy = false
    }
  }
}

/// what one may pick for an oracle's own look
public enum Looks {
  public static let colours = ["#C9A227", "#C2571A", "#B5432F", "#B03A6E", "#7A4FBF", "#3F5BD9", "#2E7FB8", "#1F8A7A", "#4C8C3B", "#6B6F76"]
  public static let emoji = ["🔮", "☀️", "🌙", "🌱", "🐾", "🏠", "🎨", "🔥", "📚", "🧭", "🪶", "🛠️", "📈", "🍺", "🍵", "🎧", "🛰️", "🧪", "🦊", "🐙"]
}
