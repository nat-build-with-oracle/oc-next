import XCTest

/// Plugins in an oracle's own app on an iPad, run by the Oracle One of a Mac. That Mac has to have a made-up one with our plugins: OracleOne … --door 4799 --plugins plugins (Who waits is not allowed there yet)
final class AppsWalk: XCTestCase {
  @MainActor func testPluginsOfTheMacAreHere() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.solo.demo-co-solis-oracle"); app.terminate()
    app.launchEnvironment = ["OC_NEXT_PAIR": "http://127.0.0.1:4799/?pair=stage"]; app.launch()
    func has(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }
    let way = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'On its way'")).firstMatch
    XCTAssert(way.waitForExistence(timeout: 40), app.debugDescription); way.tap()
    XCTAssert(has("Arrived").waitForExistence(timeout: 10), app.debugDescription); keep("page")
    // (one that nobody has allowed: nothing happens without the card)
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'All apps'")).firstMatch.tap()
    let no = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Activate'")).firstMatch
    XCTAssert(no.waitForExistence(timeout: 6), app.debugDescription); keep("all"); no.tap(); sleep(2); keep("card")
  }
  @MainActor private func keep(_ name: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); (a.name, a.lifetime) = (name, .keepAlways); add(a) }
}
