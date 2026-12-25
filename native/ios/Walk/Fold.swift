import XCTest

/// sets how far an iPhone Duo is open, and which way it is held (scripts/ios.sh does it for `fold`, `--fold` and `--side`).
/// Only a UI test may do that, and only from iOS 27.3 on.
final class Fold: XCTestCase {
  @MainActor func testFold() async throws {
    guard #available(iOS 27.1, *) else { throw XCTSkip("needs iOS 27.1") }
    let env = ProcessInfo.processInfo.environment
    guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("this device does not fold") }
    let sides: [String: UIDeviceOrientation] = ["portrait": .portrait, "landscapeLeft": .landscapeLeft, "landscapeRight": .landscapeRight, "portraitUpsideDown": .portraitUpsideDown]
    if let side = env["SIDE"].flatMap({ sides[$0] }) { XCUIDevice.shared.orientation = side }
    guard let degrees = env["DEGREES"].flatMap(Double.init) else { return }
    hinge.angle = degrees * .pi / 180
    // it moves like a hand would move it, not at once
    for _ in 0..<40 where abs(hinge.angle * 180 / .pi - degrees) > 3 { try await Task.sleep(for: .seconds(0.25)) }
    XCTAssertEqual(hinge.angle * 180 / .pi, degrees, accuracy: 3)
  }
}
