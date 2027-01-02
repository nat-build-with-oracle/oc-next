import XCTest

/// A picture is shared out of Photos to Oracle Desk, as a person does it (ShareIn). Oracle Desk has to be installed: xcodebuild … -scheme Walk -only-testing:Walk/ShareWalk test
final class ShareWalk: XCTestCase {
  @MainActor func testPhotoGoesToOracleDesk() throws {
    continueAfterFailure = false
    let desk = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.desk"), photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
    desk.terminate(); photos.launch()
    for b in ["Continue", "Not Now", "OK"] where photos.buttons[b].waitForExistence(timeout: 2) { photos.buttons[b].tap() }
    let picture = photos.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'")).firstMatch
    XCTAssert(picture.waitForExistence(timeout: 20), photos.debugDescription); picture.tap()
    let share = photos.buttons["Share"].firstMatch
    XCTAssert(share.waitForExistence(timeout: 10), photos.debugDescription); share.tap()
    let ours = photos.cells["Oracle Desk"].firstMatch
    if !ours.waitForExistence(timeout: 12) { keep("sheet"); let row = photos.cells["More"].firstMatch; if row.exists { row.tap() } }
    XCTAssert(ours.waitForExistence(timeout: 8), photos.debugDescription); keep("sheet"); ours.tap()
    XCTAssert(desk.wait(for: .runningForeground, timeout: 20), "the app did not open: " + photos.debugDescription); keep("after")
    // (on made-up computers it says for whom)
    desk.launchArguments = ["--demo", "--lang", "en"]; desk.launch()
    XCTAssert(desk.textFields.firstMatch.waitForExistence(timeout: 20), desk.debugDescription); keep("asks")
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
