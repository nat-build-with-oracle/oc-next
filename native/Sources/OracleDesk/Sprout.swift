import OracleCore
import OracleKit
import SwiftUI

// A worktree out of the satellites: one piece of work of its own for this oracle, in a folder and a branch beside what it has, and a new chat in it. One field asks what it is
// about; the name comes out of the first words. The chat one held is not touched. (Core: Worktrees.swift. What Claude Code may ask meanwhile is as with every new session, Opener.swift)

@MainActor @Observable final class Sprout: Identifiable {
  let s: Session
  var words = ""
  private(set) var step = Opener.Step.choosing
  let focus = ComposerFocus()
  @ObservationIgnored private let desk: Desk
  init(_ s: Session, _ desk: Desk) { (self.s, self.desk) = (s, desk) }
  var isBusy: Bool { step == .opening || step == .saying }
  var isChoosing: Bool { switch step { case .choosing, .failed: true; default: false } }
  var called: String { Worktree.slug(words.split(whereSeparator: \.isWhitespace).prefix(4).joined(separator: " ")) }
  /// "wt/fix-gate-solis-30dec-wed2026". Words without a Latin letter get a name that is made up for them
  var folder: String? { called.isEmpty ? nil : "wt/" + Worktree.folder(called, of: s.cwd) }
  func make() {
    guard isChoosing, !words.allSatisfy(\.isWhitespace) else { return }
    step = .opening
    run { try await self.go(on: self.desk.reach.branch(off: self.s.id, called: self.called)) }
  }
  func trust(_ r: NewPane) { step = .opening; run { try await self.desk.reach.trust(r); try await self.go(on: r) } }
  func again(_ r: NewPane) { step = .opening; run { try await self.go(on: r) } }
  func drop(_ r: NewPane) { step = .opening; run { try await self.desk.reach.discard(r); self.step = .choosing } }
  private func run(_ it: @escaping () async throws -> Void) { Task { do { try await it() } catch { step = .failed(Say.problem(error.localizedDescription)) } } }
  private func go(on r: NewPane) async throws {
    let now: Opened
    do { now = try await desk.reach.settle(r) } catch { step = .asks(r, Say.problem(error.localizedDescription)); return }
    switch now {
    case .trust: step = .trust(r)
    case .asks(let t): step = .asks(r, t)
    case .signedOut(let b): step = .half(b, L("ยังไม่มีใคร login Claude บนเครื่องนั้น พิมพ์ /login ในเทอร์มินัลของมันก่อน", "Nobody is signed in to Claude on that computer. Type /login in its terminal first."))
    case .ready(let b):
      step = .saying
      do { try await desk.reach.type(words.trimmingCharacters(in: .whitespacesAndNewlines), into: b.id) } catch { step = .half(b, Say.problem(error.localizedDescription)); return }
      Boot.shared.store.files.wrote(to: b)
      close(to: b)
    }
  }
  /// (whoever put the card away meanwhile stays where they are: the new one stands in the list)
  func close(to b: Session? = nil) {
    guard desk.sprout === self else { return }
    // a no is a no: what waits for a yes is closed again
    if case .trust(let r) = step, b == nil { Task { [reach = desk.reach] in try? await reach.discard(r) } }
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { desk.sprout = nil }
    // (one gave it words: so one wants to see what it makes of them)
    if let b { desk.arrived(b); desk.read(b) }
  }
}
extension Desk {
  func canSprout(_ s: Session) -> Bool { !s.isAsleep && s.agent == "claude" && !s.pane.isEmpty && s.cwd.contains("github.com/") }
  func sprouts(_ s: Session) { horn = nil; sprout = Sprout(s, self) }
}

/// over the page, as the question before somebody sleeps
struct SproutCard: View {
  let desk: Desk
  var body: some View {
    ZStack {
      if let p = desk.sprout { Veil { if !p.isBusy { p.close() } }; card(p).padding(20).transition(.scale(scale: 0.95).combined(with: .opacity)).onAppear { p.focus.take() } }
    }.moves(.easeOut(duration: 0.18), desk.sprout?.s.id)
  }
  private func card(_ p: Sprout) -> some View {
    @Bindable var p = p
    let name = desk.names[p.s.id] ?? p.s.soul, size = Role.chat.size, line = ComposerField.line(size), isEmpty = p.words.allSatisfy(\.isWhitespace)
    var keys: ComposerKeys { var k = ComposerKeys { p.make() }; k.escape = { p.close(); return true }; return k }
    return VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 13) {
        FaceView(desk.face(p.s), size: 46).overlay(alignment: .bottomTrailing) { Image(systemName: "arrow.triangle.branch").font(.system(size: 10, weight: .bold)).foregroundStyle(T.onText).frame(width: 21, height: 21).background(T.text, in: .circle).overlay(Circle().strokeBorder(T.float, lineWidth: 2)).offset(x: 4, y: 3) }
        VStack(alignment: .leading, spacing: 0) { Txt(L("worktree ใหม่ของ \(name)", "New worktree of \(name)"), .crew, T.text).lineLimit(1).minimumScaleFactor(0.8); Txt(L("ที่ \(desk.at(p.s)) โฟลเดอร์กับ branch แยก แชทเดิมไม่แตะ", "On \(desk.at(p.s)). A folder and a branch of its own; the chat it has goes on"), .small, T.text2).fixedSize(horizontal: false, vertical: true) }
      }
      ComposerField(text: $p.words, focus: p.focus, placeholder: L("ให้ทำอะไรในนั้น", "What shall it do there?"), size: size, color: T.text, hint: T.text3, maxHeight: line * 6, keys: keys, onFiles: { _ in }).padding(.horizontal, 15).padding(.vertical, 12)
        .background(T.ink(0.06), in: .rect(cornerRadius: 18, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.ink(0.14), lineWidth: 1)).disabled(!p.isChoosing).opacity(p.isChoosing ? 1 : 0.6).padding(.top, 18)
      if p.isChoosing, !isEmpty { Txt(p.folder ?? L("ตั้งชื่อให้เอง", "It gets a name of its own"), .small, T.text2).lineLimit(1).truncationMode(.middle).padding(.top, 8).padding(.leading, 4) }
      state(p).padding(.top, 14)
      HStack(spacing: 10) {
        Spacer(minLength: 0)
        switch p.step {
        case .trust(let r): Button(L("ไม่", "No")) { p.close() }.buttonStyle(Pill(height: 44)); Button(L("เชื่อถือ", "Trust them")) { p.trust(r) }.buttonStyle(Pill(kind: .primary, height: 44))
        case .asks(let r, _): Button(L("ยกเลิกมัน", "Close it again")) { p.drop(r) }.buttonStyle(Pill(height: 44)); Button(L("ดูอีกครั้ง", "Look again")) { p.again(r) }.buttonStyle(Pill(kind: .primary, height: 44))
        case .half(let b, _): Button(L("เปิดดู", "Open it")) { p.close(to: b) }.buttonStyle(Pill(kind: .primary, height: 44))
        default:
          Button(L("ยกเลิก", "Cancel")) { p.close() }.buttonStyle(Pill(height: 44)).keyboardShortcut(.cancelAction).disabled(p.isBusy)
          Button(L("เริ่มเลย", "Start")) { p.make() }.buttonStyle(Pill(kind: .primary, height: 44)).disabled(isEmpty || p.isBusy)
        }
      }.padding(.top, 4)
    }.padding(22).frame(maxWidth: 480).background(T.float, in: .rect(cornerRadius: 28, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1)).shadow(color: .black.opacity(0.3), radius: 26, y: 10)
      .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityLabel(L("worktree ใหม่ของ \(name)", "New worktree of \(name)"))
  }
  @ViewBuilder private func state(_ p: Sprout) -> some View {
    switch p.step {
    case .opening: wait(L("กำลังสร้างโฟลเดอร์กับ branch แล้วเปิด Claude Code", "Making the folder and the branch, and opening Claude Code"))
    case .saying: wait(L("กำลังส่งงานให้", "Giving it the work"))
    case .trust: Txt(L("Claude Code ถามว่าเชื่อถือไฟล์ในโฟลเดอร์ใหม่นี้ไหม", "Claude Code asks whether it may trust the files in the new folder"), .body.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true)
    case .asks(_, let t), .half(_, let t): Txt(t, .body, T.needsText).fixedSize(horizontal: false, vertical: true)
    case .failed(let t): Txt(t, .body, T.danger).fixedSize(horizontal: false, vertical: true)
    case .choosing: EmptyView()
    }
  }
  private func wait(_ words: String) -> some View { HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(words, .body, T.worksText).fixedSize(horizontal: false, vertical: true) } }
}
