import Foundation

/// How much goes over the line: every question to the Mac on a device, every script that goes to a computer on the Mac itself. Two numbers for the display of the speed (OracleKit/Speed.swift), and nothing of
/// what was asked
public final class Traffic: @unchecked Sendable {
  public static let shared = Traffic()
  private let lock = NSLock()
  private var asked = 0, bytes = 0
  func counts(_ n: Int, _ b: Int) { lock.withLock { asked += n; bytes += b } }
  public var now: (asked: Int, bytes: Int) { lock.withLock { (asked, bytes) } }
}
