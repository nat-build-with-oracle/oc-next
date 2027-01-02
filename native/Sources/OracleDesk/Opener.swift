import OracleCore
import OracleKit
import SwiftUI

/// one new session, from the choice of a computer to the first words in it
@MainActor @Observable final class Opener {
  enum Step: Equatable {
    case choosing, opening, saying
    /// its program asks whether it may trust the folder
    case trust(NewPane)
    /// something else stands on its screen, or nobody could look: that is seen to at the terminal
    case asks(NewPane, String)
    /// it is there, but the first words did not go out, and why
    case half(Session, String)
    case failed(String)
  }
  @ObservationIgnored private let desk: Desk
  private(set) var step = Step.choosing
  private(set) var machine: String?
  private(set) var crew: String?
  var search = ""
  var folder: Folder?
  var words = ""
  private(set) var folders: [Account: [Folder]] = [:]
  /// with what one can begin on each account, and what was picked
  private(set) var has: [Account: [String]] = [:]
  private var picked = AgentKind.way(nil).id
  private(set) var troubles: [Account: String] = [:]

  init(_ desk: Desk, _ machine: String?, _ crew: String?) {
    self.desk = desk
    // the one with the fewest sessions, until somebody picks another
    if let m = machine ?? choices.first?.id { pick(machine: m) }
    if let crew { pick(crew: crew) }
  }

  // ── what one can choose ──
  /// those that answer and have a herdr session, the emptiest first
  var choices: [Machine] { desk.machines.filter { !$0.isLost && !$0.crews.isEmpty }.sorted { ($0.sessions.count, $0.id) < ($1.sessions.count, $1.id) } }
  var at: Machine? { desk.machines.first { $0.id == machine } }
  var to: Crew? { at?.crews.first { $0.id == crew } }
  var isBusy: Bool { step == .opening || step == .saying }
  var canOpen: Bool { to != nil && folder != nil && (step == .choosing || isFailed) }
  private var isFailed: Bool { if case .failed = step { true } else { false } }
  /// the folders there are still on their way
  var isLooking: Bool { to.map { folders[$0.account] == nil && troubles[$0.account] == nil } ?? false }
  func pick(machine id: String) {
    machine = id
    let c = at?.crews ?? []
    // the largest herdr session of one's own account
    crew = (c.first { $0.user == desk.me } ?? c.first)?.id
    changed()
  }
  func pick(crew id: String) { crew = id; changed() }
  /// another account has other folders. The same oracle stays chosen when it is there, too
  private func changed() {
    if case .failed = step { step = .choosing }
    guard let a = to?.account else { folder = nil; return }
    if has[a] == nil { Task { has[a] = try? await desk.reach.ways(of: a) } }
    let was = folder?.soul
    if let all = folders[a] { folder = was.flatMap { w in all.first { $0.soul == w } }; return }
    folder = nil
    Task {
      do { folders[a] = try await desk.reach.folders(of: a); troubles[a] = nil } catch { troubles[a] = Say.problem(error.localizedDescription) }
      if to?.account == a, folder == nil, let was { folder = folders[a]?.first { $0.soul == was } }
    }
  }
  /// oracles first when nobody searches; every word has to fit somewhere
  var found: [Folder] {
    guard let a = to?.account, let all = folders[a] else { return [] }
    let w = search.lowercased().split(separator: " ")
    if w.isEmpty { return all.filter { $0.used > 0 && $0.isOracle } + all.filter { $0.used == 0 && $0.isOracle } }
    let hits = all.filter { f in let s = "\(f.soul) \(f.name)".lowercased(); return w.allSatisfy { s.contains($0) } }
    return hits.filter(\.isOracle) + hits.filter { !$0.isOracle }
  }
  /// it has so many sessions on this computer already
  func already(_ f: Folder) -> Int { at?.sessions.count { $0.soul == f.soul } ?? 0 }

  var ways: [AgentKind.Way] { let a = to.flatMap { has[$0.account] } ?? []; return AgentKind.ways.filter { a.contains($0.id) } }
  /// it has been asked there
  var knowsWays: Bool { to.map { has[$0.account] != nil } ?? false }
  /// (what is not on that computer is not picked there)
  var way: AgentKind.Way { ways.first { $0.id == picked } ?? AgentKind.way(nil) }
  func pick(way id: String) { picked = id; if isFailed { step = .choosing } }

  // ── doing it ──
  func open() {
    guard canOpen, let c = to, let f = folder else { return }
    step = .opening
    run { try await self.go(on: self.desk.reach.open(f, in: c.session, of: c.account, with: self.way.id)) }
  }
  /// one of the choices of what it asks before it takes words
  func take(_ r: NewPane, _ words: String) { step = .opening; run { try await self.desk.reach.take(r, words); try await self.go(on: r) } }
  func trust(_ r: NewPane) { step = .opening; run { try await self.desk.reach.trust(r); try await self.go(on: r) } }
  func again(_ r: NewPane) { step = .opening; run { try await self.go(on: r) } }
  /// the terminal that was made for it goes again, and one is back at the choices
  func drop(_ r: NewPane) { step = .opening; run { try await self.desk.reach.discard(r); self.step = .choosing } }
  private func run(_ it: @escaping () async throws -> Void) { Task { do { try await it() } catch { step = .failed(Say.problem(error.localizedDescription)) } } }
  private func go(on r: NewPane) async throws {
    let now: Opened
    do { now = try await desk.reach.settle(r) } catch { step = .asks(r, Say.problem(error.localizedDescription)); return }
    switch now {
    case .trust: step = .trust(r)
    case .asks(let s): step = .asks(r, s)
    case .signedOut(let b): step = .half(b, L("ยังไม่มีใคร login Claude บนเครื่องนั้น พิมพ์ /login ในเทอร์มินัลของมันก่อน", "Nobody is signed in to Claude on that computer. Type /login in its terminal first."))
    case .ready(let b):
      let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
      if !w.isEmpty {
        step = .saying
        do { try await desk.reach.type(w, into: b.id) } catch { step = .half(b, Say.problem(error.localizedDescription)); return }
        Boot.shared.store.files.wrote(to: b)
      }
      desk.arrived(b)
    }
  }
  /// back to everything there is
  func leave() {
    switch step {
    case .half(let b, _): desk.arrived(b)
    // Esc while a folder is asked about is a no: the terminal that waits there is closed again
    case .trust(let r): desk.leave(); Task { [reach = desk.reach] in try? await reach.discard(r) }
    default: desk.leave()
    }
  }
}
