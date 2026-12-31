import Foundation
import Observation
import OracleShare

/// The chat of somebody else's that is open on this device, or whose invitation was just opened. An address of this app may bring one before there is a window, and connecting another Mac draws the window anew:
/// so it stands here, and in no view
@MainActor @Observable public final class Visits {
  public static let shared = Visits()
  public private(set) var now: ShareVisit?
  /// true: these words hold an invitation, and it stands over the page now. Nobody is asked before the person has pressed
  @discardableResult public func opens(_ said: String) -> Bool {
    guard let l = ShareLink(said) else { return false }
    if now?.link.key != l.key { now?.goesBehind(); now = ShareVisit(l) }
    return true
  }
  public func closes() { now?.goesBehind(); now = nil }
}
