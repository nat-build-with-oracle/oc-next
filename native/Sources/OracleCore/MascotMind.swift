import Foundation

/// How one on the screen gets from one pose to the next: it is told what to be, and says which steps lead there. It has no window, no clock and no chance in it, so the same words give the
/// same steps (docs/plan-mascot.md). Places run from 0, the left end of its way, to 1
public struct MascotMind: Equatable, Sendable {
  public typealias Pose = Parts.Mascot.Pose
  public enum Step: Equatable, Sendable { case walk(to: Double), show(Pose), gone }
  /// where it stands when it has nothing to say: where the person put it
  public var home: Double
  public private(set) var at: Double, pose: Pose?
  /// where it goes to call
  public var front = 0.5
  /// It comes in from one end
  public init(home: Double = 0.9, from: Double = 1) { (self.home, at) = (home, from) }

  /// The same pose again is no reason to move
  public mutating func wants(_ new: Pose) -> [Step] {
    guard new != pose else { return [] }
    pose = new
    return goes(to: new == .calls ? front : home) + [.show(new)]
  }
  /// Who works walks to and fro: so far to the right, or to the left when it is less than nothing, and the other way where there is no room
  public mutating func wanders(_ by: Double) -> [Step] {
    guard pose == .works else { return [] }
    let x = at + by
    return goes(to: min(0.97, max(0.03, x < 0.03 || x > 0.97 ? at - by : x))) + [.show(.works)]
  }
  /// its work is done: out at the nearer end
  public mutating func leaves() -> [Step] { pose = nil; return goes(to: at < 0.5 ? 0 : 1) + [.gone] }
  /// the person took it in the hand and put it down here
  public mutating func put(_ x: Double) { home = min(1, max(0, x)); at = home }
  /// it was stopped on its way
  public mutating func stands(_ x: Double) { at = min(1, max(0, x)) }
  private mutating func goes(to x: Double) -> [Step] { guard abs(x - at) > 0.005 else { return [] }; at = x; return [.walk(to: x)] }
}

/// Where each has its place, how far it goes and how long it rests: other numbers for each oracle, and the same ones again for the same
public struct MascotDice: Sendable {
  private var n: UInt64
  public init(_ id: String) { n = id.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 } }
  /// 0 up to 1
  public mutating func roll() -> Double {
    n &+= 0x9e37_79b9_7f4a_7c15
    var z = n
    z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
    z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
    return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
  }
  public mutating func home() -> Double { 0.1 + 0.8 * roll() }
  public mutating func leg() -> Double { (roll() < 0.5 ? -1 : 1) * (0.15 + 0.3 * roll()) }
  /// seconds. Most of the time it stands: what moves keeps the screen at work
  public mutating func rest() -> Double { 4 + 6 * roll() }
}
