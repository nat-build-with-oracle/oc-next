import XCTest

/// The widget of an oracle's own app is put on the Home Screen of a simulator, as a person does it. OracleSolo has to be installed: xcodebuild … -scheme Walk -only-testing:Walk/WidgetWalk test
final class WidgetWalk: XCTestCase {
  @MainActor func testWidgetStandsOnTheHomeScreen() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.solo.demo-co-solis-oracle"), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    app.launchArguments = ["--demo", "--lang", "en", "--tells-widget"]; app.launch(); sleep(8)
    XCUIDevice.shared.press(.home); sleep(1); XCUIDevice.shared.press(.home); sleep(1)
    home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 2.2)
    let edit = home.buttons["Edit"].firstMatch
    XCTAssert(edit.waitForExistence(timeout: 8), home.debugDescription); edit.tap()
    let add = home.buttons["Add Widget"].firstMatch
    XCTAssert(add.waitForExistence(timeout: 8), home.debugDescription); add.tap()
    let find = home.searchFields.firstMatch
    XCTAssert(find.waitForExistence(timeout: 10), home.debugDescription); find.tap(); find.typeText("Solis"); sleep(2)
    keep("found")
    // (the app's own icon behind the gallery has the same name)
    let all = home.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Solis'")).allElementsBoundByIndex.filter { $0.elementType != .icon && $0.isHittable }
    if let row = all.last { row.tap(); sleep(2) }
    keep("gallery")
    let take = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
    XCTAssert(take.waitForExistence(timeout: 8), home.debugDescription); take.tap(); sleep(2)
    XCUIDevice.shared.press(.home); sleep(4); keep("home")
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
