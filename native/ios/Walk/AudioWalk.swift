import XCTest

/// A recording is shared out of Files to Oracle Desk, as Voice Memos hands it on: an .m4a. (A simulator has no Voice Memos.) "Morning walk.m4a" has to lie in On My iPad: group.com.apple.FileProvider.LocalStorage of the simulator, in File Provider Storage
final class AudioWalk: XCTestCase {
  @MainActor func testRecordingGoesToOracleDesk() throws {
    continueAfterFailure = false
    let desk = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.desk"), files = XCUIApplication(bundleIdentifier: "com.apple.DocumentsApp")
    desk.terminate(); files.launch()
    for b in ["Continue", "Not Now", "OK"] where files.buttons[b].waitForExistence(timeout: 1) { files.buttons[b].tap() }
    let mine = files.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Morning walk'")).firstMatch
    if !mine.waitForExistence(timeout: 4) { for w in ["On My iPad", "Browse"] { let b = files.descendants(matching: .any).matching(NSPredicate(format: "label == %@", w)).firstMatch; if b.exists { b.tap(); if mine.waitForExistence(timeout: 4) { break } } } }
    XCTAssert(mine.exists, files.debugDescription); keep("files"); mine.press(forDuration: 1.2)
    let share = files.buttons["Share"].firstMatch
    XCTAssert(share.waitForExistence(timeout: 8), files.debugDescription); share.tap()
    let ours = files.cells["Oracle Desk"].firstMatch
    XCTAssert(ours.waitForExistence(timeout: 12), files.debugDescription); keep("sheet"); ours.tap()
    XCTAssert(desk.wait(for: .runningForeground, timeout: 20), files.debugDescription); sleep(2); keep("after")
    desk.launchArguments = ["--demo", "--lang", "en"]; desk.launch(); sleep(3); keep("asks")
    // (on made-up computers it says for whom: the question stands in the empty field)
    XCTAssert(desk.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS 'Morning walk.m4a'")).firstMatch.waitForExistence(timeout: 10), desk.debugDescription)
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
