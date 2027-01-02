import Foundation

/// A place on the screen: x from 0, the left end, to 1; y from 0, the lower edge, to 1
public struct MascotSpot: Equatable, Sendable {
  public var x: Double, y: Double
  public init(_ x: Double, _ y: Double = 0) { (self.x, self.y) = (min(1, max(0, x)), min(1, max(0, y))) }
}

/// It walks nowhere by itself, but to the corner of its open chat and home again (Nat, 2 Jan 2027: "ไม่ต้องเดินย้ายที่ … เดี๋ยวลากไปไว้เอง").
/// How one on the screen gets from one pose to the next: it is told what to be, and says which steps lead there. It has no window, no clock and no chance in it, so the same words give the
/// same steps (docs/plan-mascot.md)
public struct MascotMind: Equatable, Sendable {
  public typealias Pose = Parts.Mascot.Pose
  public enum Step: Equatable, Sendable { case walk(to: MascotSpot), show(Pose) }
  /// where it stands when it has nothing to say: where the person put it
  public var home: MascotSpot
  public private(set) var at: MascotSpot, pose: Pose?
  /// where it sits while the chat of its oracle stands open
  public private(set) var perch: MascotSpot?
  public init(home: MascotSpot) { (self.home, at) = (home, home) }

  /// The same pose again is no reason to move
  public mutating func wants(_ new: Pose) -> [Step] {
    guard new != pose else { return [] }
    pose = new
    return goes(to: perch ?? home) + [.show(new)]
  }
  /// the chat is opened, and it climbs up there; nil: it is closed, and it walks home
  public mutating func sits(_ p: MascotSpot?) -> [Step] {
    perch = p
    guard let pose else { return [] }
    return goes(to: p ?? home) + [.show(pose)]
  }
  /// the person took it in the hand and put it down here
  public mutating func put(_ s: MascotSpot) { home = s; at = s; perch = nil }
  /// it was stopped on its way
  public mutating func stands(_ s: MascotSpot) { at = s }
  private mutating func goes(to s: MascotSpot) -> [Step] { guard max(abs(s.x - at.x), abs(s.y - at.y)) > 0.005 else { return [] }; at = s; return [.walk(to: s)] }
}
