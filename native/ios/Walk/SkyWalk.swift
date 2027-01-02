import XCTest

/// The sky of an oracle's notes on an iPad: a question, the kitten at its answer, the next one, and reading it
final class SkyWalk: XCTestCase {
  @MainActor func testTheKittenFinds() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.solo.demo-co-solis-oracle"); app.terminate()
    app.launchArguments = ["--demo", "--lang", "en"]; app.launch()
    let map = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Map'")).firstMatch
    XCTAssert(map.waitForExistence(timeout: 20), app.debugDescription); map.tap()
    let sky = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'A map of'")).firstMatch
    XCTAssert(sky.waitForExistence(timeout: 12), app.debugDescription); keep("rests")
    let ask = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS 'memory'")).firstMatch
    XCTAssert(ask.exists, app.debugDescription); ask.tap(); ask.typeText("why is my robot deaf\n")
    XCTAssert(app.staticTexts["quiet bot"].waitForExistence(timeout: 8), app.debugDescription); sleep(2); keep("found")
    sky.pinch(withScale: 2, velocity: 2); sleep(1); keep("near")
    app.buttons["Read"].tap()
    XCTAssert(app.buttons["Back"].waitForExistence(timeout: 6), app.debugDescription)
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
