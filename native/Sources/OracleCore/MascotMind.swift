import Foundation

/// How the one on the screen gets from one pose to the next: it is told what to be, and says which steps lead there. It has no window, no clock and no chance in it, so the same words give the
/// same steps (docs/plan-mascot.md). Places run from 0, the left end of its way, to 1
public struct MascotMind: Equatable, Sendable {
  public typealias Pose = Parts.Mascot.Pose
  public enum Step: Equatable, Sendable { case walk(to: Double), show(Pose) }
  /// where it stands when it has nothing to say: where the person put it
  public var home: Double
  public private(set) var at: Double, pose: Pose?
  /// where it goes to call
  public static let middle = 0.5
  /// It comes in from the right end
  public init(home: Double = 0.9) { (self.home, at) = (home, 1) }

  /// The same pose again is no reason to move
  public mutating func wants(_ new: Pose) -> [Step] {
    guard new != pose else { return [] }
    pose = new
    return goes(to: new == .calls ? Self.middle : home) + [.show(new)]
  }
  /// Stretches its legs: there, and it stays until the next time. Who calls or sleeps stays where it is
  public mutating func strolls() -> [Step] {
    guard let pose, pose != .calls, pose != .sleeps else { return [] }
    return goes(to: at == home ? (home > 0.5 ? 0.15 : 0.85) : home) + [.show(pose)]
  }
  /// the person took it in the hand and put it down here
  public mutating func put(_ x: Double) { home = min(1, max(0, x)); at = home }
  /// it was stopped on its way
  public mutating func stands(_ x: Double) { at = min(1, max(0, x)) }
  private mutating func goes(to x: Double) -> [Step] { guard abs(x - at) > 0.005 else { return [] }; at = x; return [.walk(to: x)] }
}
