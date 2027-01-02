import XCTest

/// An oracle's own app on made-up computers: its menu at the side, upright and lying, and each thing in it one press away
final class SideWalk: XCTestCase {
  @MainActor func testEverythingIsInTheMenu() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.solo.demo-co-solis-oracle"); app.terminate()
    app.launchArguments = ["--demo", "--lang", "en"]; app.launch()
    func row(_ s: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", s)).firstMatch }
    XCTAssert(row("Inbox").waitForExistence(timeout: 20), app.debugDescription); sleep(3); keep("chat")
    for (r, words) in [("Inbox", "the roof gate"), ("Issues", "Three days of the meter"), ("Pull requests", "two models"), ("Labs", "sun from pictures")] {
      row(r).tap()
      XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.waitForExistence(timeout: 6), r + ": " + app.debugDescription)
    }
    // (what is open closes when its part is pressed again)
    row("Inbox").tap(); app.buttons.matching(NSPredicate(format: "label CONTAINS 'the roof gate'")).firstMatch.tap(); XCTAssert(app.buttons["Back"].waitForExistence(timeout: 6)); row("Inbox").tap(); XCTAssert(app.buttons["Back"].waitForNonExistence(timeout: 6)); keep("inbox")
    XCUIDevice.shared.orientation = .landscapeLeft; sleep(2); row("Memory").tap(); sleep(1); keep("lying"); XCUIDevice.shared.orientation = .portrait
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
