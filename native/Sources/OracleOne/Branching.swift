import OracleCore
import OracleKit
import SwiftUI

// A worktree of an oracle, for one piece of work: a new one, from the choice of a computer to the first words in it, and the end of one. The iPad app
// (ios/One) has this file, too.

@MainActor @Observable final class Branching {
  enum Step: Equatable {
    case choosing, making, saying
    /// Claude Code asks whether it may trust the folder
    case trust(NewPane)
    /// something else stands on its screen, or nobody could look
    case asks(NewPane, String)
    /// it is there, but the first words did not go out, and why
    case half(ChatID, String)
    case failed(String)
  }
  let soul: Soul
  /// a chat of it on each computer: a worktree is made beside the folder of that one, in the same herdr session
  let homes: [ChatRow]
  var at: ChatID?
  var name = ""
  var words = ""
  private(set) var step = Step.choosing
  @ObservationIgnored private let nav: Nav

  init(_ soul: Soul, from chat: ChatID?, _ nav: Nav) {
    (self.soul, self.nav) = (soul, nav)
    let spots = Spot.all(soul, nav), here = spots.first { $0.rows.contains { $0.id == chat ?? nav.chat } }
    func home(_ p: Spot) -> ChatRow? { p.rows.first { !$0.body.pane.isEmpty } }
    homes = spots.compactMap(home)
    at = here.flatMap(home)?.id ?? homes.first?.id
  }
  var isBusy: Bool { step == .making || step == .saying }
  var canMake: Bool { at != nil && !isFixed }
  /// what was chosen stands still while it is done, and while something asks for an answer
  var isFixed: Bool { switch step { case .choosing, .failed: false; default: true } }
  /// by its name, or else by its first words. Empty: a name is made up for it
  var called: String { Worktree.slug(name.isEmpty ? words.split(whereSeparator: \.isWhitespace).prefix(3).joined(separator: " ") : name) }
  /// "wt/fix-gate-solis-29dec-tue2026"
  var folder: String? { called.isEmpty ? nil : homes.first { $0.id == at }.map { "wt/" + Worktree.folder(called, of: $0.body.cwd) } }

  func make() {
    guard canMake, let b = homes.first(where: { $0.id == at })?.body else { return }
    step = .making
    run { try await self.go(on: Here.reach.branch(off: b.id, called: self.called)) }
  }
  func trust(_ r: NewPane) { step = .making; run { try await Here.reach.trust(r); try await self.go(on: r) } }
  func again(_ r: NewPane) { step = .making; run { try await self.go(on: r) } }
  /// what was made for it goes again, and one is back at the choices
  func drop(_ r: NewPane) { step = .making; run { try await Here.reach.discard(r); self.step = .choosing } }
  private func run(_ it: @escaping () async throws -> Void) { Task { do { try await it() } catch { step = .failed(Say.problem(error.localizedDescription)) } } }
  private func go(on r: NewPane) async throws {
    let now: Opened
    do { now = try await Here.reach.settle(r) } catch { step = .asks(r, Say.problem(error.localizedDescription)); return }
    switch now {
    case .trust: step = .trust(r)
    case .asks(let s): step = .asks(r, s)
    case .signedOut(let b): step = .half(b.chat, L("ยังไม่มีใคร login Claude บนเครื่องนั้น พิมพ์ /login ในเทอร์มินัลของมันก่อน", "Nobody is signed in to Claude on that computer. Type /login in its terminal first."))
    case .ready(let b):
      let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
      if !w.isEmpty {
        step = .saying
        do { try await Here.reach.type(w, into: b.id) } catch { step = .half(b.chat, Say.problem(error.localizedDescription)); return }
        nav.store.files.wrote(to: b)
      }
      await arrive(b.chat)
    }
  }
  /// The way into it. (The list hears of a new chat a moment later.) Whoever closed the dialog in the meantime stays where they are
  func arrive(_ id: ChatID) async {
    for _ in 0..<50 where nav.store.chat(id) == nil || Here.board.body(id) == nil { try? await Task.sleep(for: .milliseconds(100)) }
    guard case .branch(soul.id, _) = nav.sheet else { return }
    if let p = Spot.all(soul: id, nav), !nav.isFolded(p.key) { nav.fold(p.key) }
    nav.sheet = nil
    nav.go(id)
  }
  /// a no is a no: what waits for a yes is closed again
  func leave() {
    if case .trust(let r) = step { Task { try? await Here.reach.discard(r) } }
    nav.sheet = nil
  }
}

/// what there is to know before a worktree is closed, and the two ways to do it
@MainActor @Observable final class Closing {
  let row: ChatRow
  private(set) var unsaved: Unsaved?
  private(set) var problem: String?
  private(set) var isBusy = false
  /// servers it leaves behind, and those that shall end with it
  private(set) var serves: Resting.Serves?
  /// it can end by itself: that skill is there
  private var hasFinisher = false
  /// (it clears its folder away. So not before everything that would go with it is named here)
  var canFinish: Bool { hasFinisher && unsaved?.ignored?.isNamed == true }
  @ObservationIgnored private let nav: Nav
  /// A skill that ends a worktree from the inside: it sees to what is not saved, writes its report, and clears up after itself
  static let finisher = "herdr-done"

  init(_ row: ChatRow, _ nav: Nav) { (self.row, self.nav) = (row, nav) }
  func look() async {
    let b = row.body
    Task { if let all = try? await Here.reach.skills(of: b.account) { hasFinisher = all.contains { $0.name == Self.finisher } } }
    Task { serves = Resting.Serves((try? await Here.reach.servers([b.id]))?[b.id] ?? []) }
    do { unsaved = try await Here.reach.unsaved(in: b.id) } catch { problem = Say.problem(error.localizedDescription) }
  }
  func tick(_ s: LeftServer) { serves?.ends.formSymmetricDifference([s.id]) }
  func finish() {
    act {
      try await Here.reach.type("/" + Self.finisher, into: self.row.body.id)
      self.nav.store.files.wrote(to: self.row.body)
      // (what is ticked ends, whichever way is taken)
      let left = await Resting.shared.ends(self.row.body.id, self.serves, Here.reach)
      self.nav.sheet = nil
      self.nav.go(self.row.id)
      if let left { self.nav.store.conversation(self.row.id).problem = left }
    }
  }
  /// its terminal only: the folder, the branch and what was said stay
  func close() {
    act {
      let next = self.nav.chat == self.row.id ? Spot.all(self.row.soul, self.nav).first { $0.rows.contains { $0.id == self.row.id } }?.main?.id : nil
      // (the press was faster than the look at its servers: if there are any it stays, with them)
      let isEarly = self.serves == nil
      for _ in 0..<200 where self.serves == nil { try? await Task.sleep(for: .milliseconds(100)) }
      if isEarly, self.serves?.all.isEmpty == false { return }
      try await Here.reach.close(self.row.body.id)
      let left = await Resting.shared.ends(self.row.body.id, self.serves, Here.reach)
      self.nav.sheet = nil
      if self.nav.chat == self.row.id { self.nav.go(next ?? Here.board.souls.first { $0.id == self.row.soul.id }?.bodies.first { $0.chat != self.row.id }?.chat) }
      // (its own chat is gone: it is said in the one that stands there now)
      if let left, let c = self.nav.chat { self.nav.store.conversation(c).problem = left }
    }
  }
  private func act(_ it: @escaping () async throws -> Void) {
    guard !isBusy else { return }
    (isBusy, problem) = (true, nil)
    Task { do { try await it() } catch { problem = Say.problem(error.localizedDescription) }; isBusy = false }
  }
  /// one line for each thing that is there only, and whether it is one to think about
  var facts: [(symbol: String, words: String, isOpen: Bool)] {
    var out: [(String, String, Bool)] = []
    if case .working(let d, _) = row.chat?.state { out.append(("circle.lefthalf.filled", L("กำลังทำงานอยู่: \(Say.doing(d))", "At work: \(Say.doing(d))"), true)) }
    guard let u = unsaved else { return out }
    if u.files > 0 { out.append(("pencil", L("มี \(u.files) ไฟล์ที่ยังไม่ commit", u.files == 1 ? "1 file is not committed" : "\(u.files) files are not committed"), true)) }
    if u.commits > 0 { out.append(("arrow.up.circle", L("มี \(u.commits) commit ที่อยู่บนเครื่องนี้ที่เดียว", u.commits == 1 ? "1 commit is only on this computer" : "\(u.commits) commits are only on this computer"), true)) }
    if let i = u.ignored, !i.isNone {
      out.append(("eye.slash", L("มี \(i.files) ไฟล์ที่ git ไม่เก็บ และอยู่ในโฟลเดอร์นี้ที่เดียว \(Say.size(i.bytes))", i.files == 1 ? "1 file that git ignores is only in this folder, \(Say.size(i.bytes))" : "\(i.files) files that git ignores are only in this folder, \(Say.size(i.bytes))"), true))
      for t in i.things { out.append(("doc", Say.thing(t), true)) }
      if !i.isNamed { out.append(("ellipsis", L("และอีก \(i.count - i.things.count) รายการ มากเกินกว่าจะบอกที่นี่", "And \(i.count - i.things.count) more, too many to name here"), true)) }
    } else if u.ignored == nil { out.append(("eye.slash", L("ดูไม่ได้ว่ามีไฟล์ที่ git ไม่เก็บอยู่ในนั้นไหม", "What git ignores in it could not be looked at"), true)) }
    if u.isClean { out.append(("checkmark.circle", L("ไม่มีอะไรค้าง ทุกอย่างอยู่ที่อื่นแล้วด้วย", "Nothing is left over: all of it is somewhere else, too"), false)) }
    if u.beside > 0 { out.append(("terminal", L("เทอร์มินัลอื่นข้าง ๆ อีก \(u.beside) จะยังอยู่", u.beside == 1 ? "1 other terminal beside it stays" : "\(u.beside) other terminals beside it stay"), false)) }
    return out
  }
}
