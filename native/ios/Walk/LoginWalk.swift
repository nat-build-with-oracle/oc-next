import XCTest

/// Oracle Desk is paired, and an oracle's own app is in without a code: by its address, as the card opens it. The Mac has to have a made-up Oracle One: OracleDesk --demo --scene desk --door 4799
final class LoginWalk: XCTestCase {
  @MainActor func testOwnAppIsInByItself() throws {
    continueAfterFailure = false
    let desk = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.desk"), solo = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.solo.demo-co-solis-oracle"), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    // (first alone: nobody is paired on this device, and it has to ask)
    solo.launch(); let asks = { solo.buttons["Try it with made-up data"].exists || solo.buttons["ลองด้วยข้อมูลตัวอย่าง"].exists }
    sleep(4); keep("alone"); XCTAssert(asks(), "begin with a fresh device: " + solo.debugDescription); solo.terminate()
    desk.launchEnvironment = ["OC_NEXT_PAIR": "http://127.0.0.1:4799/?pair=stage"]; desk.launch(); sleep(6); keep("desk"); desk.terminate()
    XCUIDevice.shared.system.open(URL(string: "oracle-solo-demo-co-solis-oracle://in")!)
    for b in ["Open", "Allow"] where home.buttons[b].waitForExistence(timeout: 3) { home.buttons[b].tap() }
    XCTAssert(solo.wait(for: .runningForeground, timeout: 20)); sleep(8); keep("solo")
    XCTAssertFalse(asks(), "it asks for a code: " + solo.debugDescription)
    XCTAssert(solo.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Solis'")).firstMatch.exists, solo.debugDescription)
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
