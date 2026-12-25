import XCTest

/// sets how far an iPhone Duo is open (scripts/ios.sh fold DEVICE DEGREES). Only a UI test may do that, and only from
/// iOS 27.3 on.
final class Fold: XCTestCase {
  @MainActor func testFold() async throws {
    guard #available(iOS 27.1, *) else { throw XCTSkip("needs iOS 27.1") }
    let degrees = Double(ProcessInfo.processInfo.environment["DEGREES"] ?? "") ?? 180
    guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("this device does not fold") }
    hinge.angle = degrees * .pi / 180
    // it moves like a hand would move it, not at once
    for _ in 0..<40 where abs(hinge.angle * 180 / .pi - degrees) > 3 { try await Task.sleep(for: .seconds(0.25)) }
    XCTAssertEqual(hinge.angle * 180 / .pi, degrees, accuracy: 3)
  }
}
