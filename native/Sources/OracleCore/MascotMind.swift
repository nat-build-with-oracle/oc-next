import Foundation

/// A place on the screen: x from 0, the left end, to 1; y from 0, the lower edge, to 1
public struct MascotSpot: Equatable, Sendable {
  public var x: Double, y: Double
  public init(_ x: Double, _ y: Double = 0) { (self.x, self.y) = (min(1, max(0, x)), min(1, max(0, y))) }
}

/// How one on the screen gets from one pose to the next: it is told what to be, and says which steps lead there. It has no window, no clock and no chance in it, so the same words give the
/// same steps (docs/plan-mascot.md)
public struct MascotMind: Equatable, Sendable {
  public typealias Pose = Parts.Mascot.Pose
  public enum Step: Equatable, Sendable { case walk(to: MascotSpot), show(Pose), gone }
  /// where it stands when it has nothing to say: where the person put it
  public var home: MascotSpot
  public private(set) var at: MascotSpot, pose: Pose?
  /// where it goes to call
  public var front = 0.5
  /// where it sits while the chat of its oracle stands open
  public private(set) var perch: MascotSpot?
  /// It comes in from one end
  public init(home: MascotSpot, from: MascotSpot) { (self.home, at) = (home, from) }

  /// The same pose again is no reason to move
  public mutating func wants(_ new: Pose) -> [Step] {
    guard new != pose else { return [] }
    pose = new
    return goes(to: perch ?? (new == .calls ? MascotSpot(front, home.y) : home)) + [.show(new)]
  }
  /// Who works walks to and fro, as high as it has its place: at the lower edge, until the person puts it higher
  public mutating func wanders(to x: Double) -> [Step] { pose == .works && perch == nil ? goes(to: MascotSpot(x, home.y)) + [.show(.works)] : [] }
  /// the chat is opened, and it climbs up there; nil: it is closed, and it walks home
  public mutating func sits(_ p: MascotSpot?) -> [Step] {
    perch = p
    guard let pose else { return [] }
    return goes(to: p ?? (pose == .calls ? MascotSpot(front, home.y) : home)) + [.show(pose)]
  }
  /// its work is done: out at the nearer end
  public mutating func leaves() -> [Step] { (pose, perch) = (nil, nil); return goes(to: MascotSpot(at.x < 0.5 ? 0 : 1, at.y)) + [.gone] }
  /// the person took it in the hand and put it down here
  public mutating func put(_ s: MascotSpot) { home = s; at = s; perch = nil }
  /// it was stopped on its way
  public mutating func stands(_ s: MascotSpot) { at = s }
  private mutating func goes(to s: MascotSpot) -> [Step] { guard max(abs(s.x - at.x), abs(s.y - at.y)) > 0.005 else { return [] }; at = s; return [.walk(to: s)] }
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
  public mutating func home() -> MascotSpot { MascotSpot(0.1 + 0.8 * roll()) }
  /// how far to a side it goes next, and the other way where there is no room
  public mutating func next(from x: Double) -> Double { let by = (roll() < 0.5 ? -1 : 1) * (0.12 + 0.33 * roll()); return x + by < 0.02 || x + by > 0.98 ? x - by : x + by }
  /// seconds. Most of the time it stands: what moves keeps the screen at work
  public mutating func rest() -> Double { 4 + 6 * roll() }
}
