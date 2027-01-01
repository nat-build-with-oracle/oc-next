import Foundation
import Observation
import OracleShare
#if os(macOS)
import AppKit
#endif

/// The chat of somebody else's that is open on this device, or whose invitation was just opened. An address of this app may bring one before there is a window, and connecting another Mac draws the window anew:
/// so it stands here, and in no view
@MainActor @Observable public final class Visits {
  public static let shared = Visits()
  /// What came of words that should have been an invitation. cut: a part of the link is missing. newer: a later version of this app made it. nothing: there is none in what was copied
  public enum Odd: Equatable, Sendable { case cut, newer, nothing }
  public enum Read: Equatable, Sendable { case good(ShareLink), odd(Odd) }

  public private(set) var now: ShareVisit?
  public private(set) var odd: Odd?
  /// Another invitation, opened by somebody who is in a chat already. Any web page can open an address of this app: so nobody is taken out of a chat by one, they are asked
  public private(set) var next: ShareLink?
  /// what is being written there. It goes with the visit, and is kept nowhere else
  public var draft = ""
  /// the person looks at their own computers meanwhile: the chat stays, and the other side hears that nobody looks
  public var isAside = false { didSet { if isAside != oldValue { looks() } } }
  /// this window is on the screen (a Mac)
  public var isSeen = true { didSet { if isSeen != oldValue { looks() } } }
  /// there is something to show, and it lies over the whole window
  public var isShown: Bool { odd != nil || next != nil || now != nil && !isAside }
  /// a chat that one would lose
  public var isInside: Bool { now?.stand == .inside }

  // ── what an invitation is ──
  /// nil: these words are about something else, for example the address of a Mac. Asked before anything else reads them: an invitation looks like an address, too
  public nonisolated static func reads(_ said: String) -> Read? {
    // (the names in it may be cut off on the way. Then the key alone is whole, and nobody can say what else is missing)
    if let l = ShareLink(said) { return l.card == nil && said.contains(/(?:^|[#\s])v1\.[A-Za-z0-9_\-]{43}\.[A-Za-z0-9_\-]/) ? .odd(.cut) : .good(l) }
    // only what says of itself that it is one, by the page of the link or by this app's own address. (A Mac may be called v2.example.ts.net)
    guard let m = said.firstMatch(of: /(?:oracle-desk(?:-lab)?:\/\/join|https?:\/\/[^\s\/#?]+\/join)\/?(?:\?[^\s#]*)?(?:#(\S*))?(?=\s|$)/) else { return nil }
    guard let v = m.1?.prefixMatch(of: /v(\d{1,4})\./)?.1 else { return .odd(.cut) }
    return .odd(Int(v) ?? 1 > 1 ? .newer : .cut)
  }
  /// true: these words want to be an invitation, and what came of it stands over the page now. Nobody is asked before the person has pressed
  @discardableResult public func opens(_ said: String) -> Bool {
    guard let r = Self.reads(said) else { return false }
    shows(r)
    return true
  }
  public func shows(_ r: Read) {
    isAside = false
    guard case .good(let l) = r else { if case .odd(let o) = r { odd = o }; return }
    odd = nil
    switch now?.stand {
    case .inside, .door: next = isNow(l) ? nil : l
    case .invited where isNow(l): break
    default: begins(l)
    }
  }
  /// (the same key at another server is another way in: whoever has changed the address in a link keeps nobody from opening the right one)
  private func isNow(_ l: ShareLink) -> Bool { now?.link.key == l.key && now?.link.site == l.site }
  private func begins(_ l: ShareLink) { now?.goesBehind(); (now, next, odd, draft, isAside) = (ShareVisit(l), nil, nil, "", false) }

  // ── what the person has copied ──
  #if os(macOS)
  /// (what lies there is the person's: a run for a check says itself what was copied)
  @ObservationIgnored public var pretends: String?
  /// asked for only when the person has pressed: the clipboard is nobody's business else
  public func opensCopied() { if !opens((Boot.shared?.isStage == true ? pretends : NSPasteboard.general.string(forType: .string)) ?? "") { (odd, isAside) = (.nothing, false) } }
  #endif

  // ── the end of it ──
  /// away with whatever stands on top: a link that is none, another invitation, or the visit
  public func closes() { if odd != nil { odd = nil } else if next != nil { next = nil } else { ends() } }
  private func ends() { let v = now; (now, next, odd, draft, isAside) = (nil, nil, nil, "", false); if v?.stand == .inside { v?.leaves() } else { v?.goesBehind() } }
  /// The person goes for good: the other side hears that it was meant so. The link is used up
  public func leaves() { ends() }
  /// to the other chat. The one that was open is over with that
  public func turns() { if let l = next { ends(); begins(l) } }

  /// The person wants something of their own (a line of the menu, an address): a chat waits at the side, and what has not begun goes
  public func stepsAside() { guard isShown else { return }; (odd, next) = (nil, nil); switch now?.stand { case .inside, .door: isAside = true; case nil: break; default: ends() } }

  // ── the app behind others ──
  /// iOS stops an app that lies behind others in a moment, and a line that only falls silent tells the other side nothing: so the lines are let go. At the door the place is kept, with the same figures
  public func goesBehind() { now?.goesBehind() }
  /// and in again at once, without a question
  public func comesBack() { now?.comesBack(); looks() }
  private func looks() { if let f = now?.friend, f.isFront != (isSeen && !isAside) { f.isFront = isSeen && !isAside } }
}
