import OracleCore
import OracleKit
import SwiftUI

/// To whom the next message goes: this chat, or several at once. The keys are those of the terminal (herdr-ask and herdr-wtcast). ⌘J opens it,
/// ⌘J again takes the oracle on every computer, once more its whole herdr session, once more this chat alone. ⌘L takes the side jobs along, ⌘L
/// again the other computers, too
@MainActor @Observable final class SendTo {
  /// all: the open oracle in every place it is, on the page of all of them (Everywhere.swift)
  enum Scope { case chat, everywhere, session, family, familyAll, all }
  private(set) var scope: Scope?
  /// taken out with a click
  private(set) var out: Set<ChatID> = []
  /// a command for several chats was asked for once; the next Return runs it
  private(set) var isAsked = false
  /// (on the page of all places the bar and its button stay, also with one of them left)
  var isWide: Bool { scope.map { $0 != .chat } ?? false }

  func press(_ family: Bool) {
    set(family ? (scope == .family ? .familyAll : .family) : scope == nil || scope == .family || scope == .familyAll || scope == .session ? .chat : scope == .chat ? .everywhere : .session)
  }
  func set(_ s: Scope?) { scope = s; out = []; isAsked = false }
  func close() { set(nil) }
  func toggle(_ id: ChatID) { isAsked = false; if out.remove(id) == nil { out.insert(id) } }
  /// what was written has changed: a command has to be asked for anew
  func changed() { isAsked = false }

  /// everybody a scope reaches, the open chat first; one conversation in two panes only once
  static func all(_ s: Scope, _ nav: Nav) -> [ChatRow] {
    guard let me = Here.board.body(nav.chat), let soul = Here.board.soul(of: nav.chat) else { return [] }
    let main = soul.bodies.filter { $0.worktree == nil && !$0.pane.isEmpty }, family = soul.bodies.filter { $0.place == me.place }
    let bodies: [OracleCore.Body] = switch s {
    case .chat: [me]
    case .everywhere: [me] + main
    case .session: [me] + Here.reach.session(of: me)
    case .family: [me] + family
    case .familyAll: [me] + family + main
    case .all: soul.bodies
    }
    var seen: Set<String> = []
    let rows = bodies.filter { !$0.pane.isEmpty && seen.insert($0.session).inserted }.compactMap { b in Here.board.soul(of: b.chat).map { ChatRow($0, b, nav) } }
    return Array(rows.prefix(1)) + rows.dropFirst().sorted { ($0.soul.name.lowercased(), $0.body.host, $0.id) < ($1.soul.name.lowercased(), $1.body.host, $1.id) }
  }
  func targets(_ nav: Nav) -> [ChatRow] { scope.map { Self.all($0, nav).filter { !out.contains($0.id) } } ?? [] }

  static func words(_ s: Scope, _ nav: Nav) -> String {
    let name = Here.board.soul(of: nav.chat)?.name ?? "", session = Here.board.body(nav.chat)?.hsession ?? ""
    return switch s {
    case .chat: L("แชทนี้", "This chat")
    case .everywhere: L("\(name) ทุกเครื่อง", "\(name) everywhere")
    case .session: L("ทั้ง session \(session)", "Whole session \(session)")
    case .family: L("ตัวหลัก + งานแยก", "With side jobs")
    case .familyAll: L("ตัวหลัก + งานแยก + เครื่องอื่น", "With side jobs, everywhere")
    case .all: L("\(name) ทุกที่", "All of \(name)")
    }
  }

  func send(_ nav: Nav) {
    guard isWide else { close(); return nav.send() }
    guard let c = nav.conversation, let me = Here.board.body(c.id), let soul = Here.board.soul(of: c.id), let scope else { return }
    let to = targets(nav), text = c.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard c.canSend, !c.isUploading, !to.isEmpty else { return }
    let files = c.files
    // a command has to arrive bare to be one. In many chats at once it is asked for twice: "/clear" cannot be taken back
    let command = text.hasPrefix("/") && text.dropFirst().first?.isLetter == true
    if command, files.isEmpty, !isAsked { isAsked = true; return }
    let from = "\(me.host) \(me.hsession) \(me.pane)", repo = (soul.id as NSString).lastPathComponent
    let tag = switch scope { case .family, .familyAll: "[⌘L from \(from) → all \(repo)] "; case .session: "[⌘J from \(from) → session] "; case .all: to.count > 1 ? "[⌘J from Oracle One → all \(soul.name)] " : ""; default: "[⌘J from \(from) → remote] " }
    let quote = c.quote.map { q in q.text.split(separator: "\n", omittingEmptySubsequences: false).prefix(6).map { "> \($0)" }.joined(separator: "\n") + "\n\n" } ?? ""
    c.draft = ""
    c.files = []
    c.quote = nil
    // (on its own page the next one goes to the same places; and it is a talk with that one oracle)
    if scope == .all { isAsked = false; Talked.touch(me); for r in to { nav.store.files.wrote(to: r.body) } } else { close() }
    Casts.shared.send(command && files.isEmpty ? text : tag + quote + text, files: files.map(\.path), shown: text.isEmpty ? files.map(\.name).joined(separator: ", ") : text, to: to.map(\.id))
  }
}

/// one message that went to several chats, and what became of it
struct Cast: Identifiable {
  let id = UUID()
  let text: String, at: Date, to: [ChatID]
  /// where it was not taken, and why
  var failed: [ChatID: String] = [:]
  /// how many panes have answered whether they took it
  var told = 0
  var isOut: Bool { told == to.count }
}

@MainActor @Observable final class Casts {
  static let shared = Casts()
  static let page = "cast"
  fileprivate(set) var last: Cast?
  /// its line over the text field was closed
  var isShut = false

  func send(_ words: String, files: [String] = [], shown: String, to: [ChatID]) {
    let cast = Cast(text: shown, at: .now, to: to), reach = Here.reach
    (last, isShut) = (cast, false)
    // four at a time on each computer: ssh lets only so many share one connection
    let lines = Dictionary(grouping: to.compactMap { id in Here.board.body(id).map { (chat: id, body: $0.id, at: $0.account) } }, by: \.at).values
    for line in lines {
      Task {
        await withTaskGroup(of: (ChatID, String?).self) { g in
          var rest = line.makeIterator()
          func next() { if let x = rest.next() { g.addTask { do { try await reach.type(words, files: files, into: x.body); return (x.chat, nil) } catch { return (x.chat, error.localizedDescription) } } } }
          for _ in 0..<4 { next() }
          for await (chat, why) in g { next(); tell(cast, chat, why) }
        }
      }
    }
  }
}

extension Casts {
  private func tell(_ c: Cast, _ chat: ChatID, _ why: String?) { guard last?.id == c.id else { return }; last?.told += 1; if let why { last?.failed[chat] = why } }
}
