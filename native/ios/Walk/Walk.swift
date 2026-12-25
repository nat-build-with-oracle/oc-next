import XCTest

/// Taps through an app like a person would, on made-up chats, and leaves pictures of what it saw. It finds controls by
/// the names in OracleKit's `Mark`, which all three looks give to the same things.
///   LOOK=maus|grok|open   PICTURES=folder   (scripts/ios.sh walk LOOK DEVICE)
final class Walk: XCTestCase {
  private var app: XCUIApplication!
  private var look: String { ProcessInfo.processInfo.environment["LOOK"] ?? "maus" }
  private var n = 0

  @MainActor override func setUp() {
    continueAfterFailure = false
    app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.\(look)")
    XCUIDevice.shared.orientation = .portrait
  }
  @MainActor private func start(_ more: String...) {
    app.launchArguments = ["--lang", "en"] + more
    app.launch()
    XCTAssert(app.wait(for: .runningForeground, timeout: 20))
  }
  @MainActor private func see(_ name: String) {
    n += 1
    guard let dir = ProcessInfo.processInfo.environment["PICTURES"] else { return }
    // an iPhone Duo has two screens; the dark one is a small black picture
    let lit = XCUIScreen.screens.map { $0.screenshot().pngRepresentation }.max { $0.count < $1.count }
    try? lit?.write(to: URL(fileURLWithPath: "\(dir)/\(look)-\(n)-\(name).png"))
  }
  @MainActor private func it(_ mark: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: mark).firstMatch }
  @MainActor @discardableResult private func tap(_ mark: String, _ why: String = "") -> XCUIElement {
    let e = it(mark)
    XCTAssert(e.waitForExistence(timeout: 6), "no \(mark) \(why)")
    e.tap()
    return e
  }
  @MainActor private func says(_ words: String, _ seconds: Double = 12) { XCTAssert(app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch.waitForExistence(timeout: seconds), "nobody says \(words)") }

  /// the first screen: a wrong address is told, made-up chats open
  @MainActor func testFirstScreen() {
    start("--scene", "connect", "--do", "wait=0")
    let field = it("address")
    XCTAssert(field.waitForExistence(timeout: 8))
    field.tap()
    field.typeText("not an address")
    tap("connect")
    says("not an address", 4)
    see("wrong-address")
    app.swipeUp()
    tap("demo")
    XCTAssert(it("list").waitForExistence(timeout: 8) || it("chat").waitForExistence(timeout: 8))
    see("demo")
  }
  /// write to an oracle and get an answer; the words typed are gone from the field and stand in the chat
  @MainActor func testTalk() {
    start("--demo")
    open("Solis")
    let field = tap("composer")
    field.typeText("How much sun did we get today?")
    see("typed")
    tap("send")
    says("How much sun did we get today?")
    XCTAssert(it("composer").waitForExistence(timeout: 4))
    see("sent")
  }
  /// a request that is too long for its card is read to its end before it can be allowed
  @MainActor func testReadFirst() {
    start("--scene", "longask", "--do", "wait=0")
    XCTAssert(it("readAll").waitForExistence(timeout: 8), "a long request may not be allowed from its card")
    XCTAssertFalse(it("allow").exists)
    see("long-card")
    tap("readAll")
    let allow = it("allow")
    XCTAssert(allow.waitForExistence(timeout: 5))
    XCTAssertFalse(allow.isEnabled, "it must not be allowed before its end was on the screen")
    see("reader")
    for _ in 0..<12 where !allow.isEnabled { app.swipeUp(velocity: .fast) }
    XCTAssert(allow.isEnabled, "read to the end, still not allowed")
    see("read")
    allow.tap()
    XCTAssert(it("composer").waitForExistence(timeout: 6))
  }
  /// back to the list and into another chat; turned on its side and back
  @MainActor func testAround() {
    start("--demo")
    open("Homekeeper")
    see("chat")
    XCUIDevice.shared.orientation = .landscapeLeft
    XCTAssert(it("composer").waitForExistence(timeout: 6))
    see("sideways")
    XCUIDevice.shared.orientation = .portrait
    XCTAssert(it("composer").waitForExistence(timeout: 6))
    open("Solis")
    see("other-chat")
  }

  /// a chat from the list, by the name of its oracle. On a narrow screen the way back comes first
  @MainActor private func open(_ name: String) {
    if !it("list").waitForExistence(timeout: 3) || !it("list").isHittable {
      let back = it("back")
      if back.exists { back.tap() } else if app.navigationBars.buttons.firstMatch.exists { app.navigationBars.buttons.firstMatch.tap() }
    }
    let row = it("list").descendants(matching: .button).matching(NSPredicate(format: "label CONTAINS[c] %@", name)).firstMatch
    XCTAssert(row.waitForExistence(timeout: 6), "no \(name) in the list")
    row.tap()
    XCTAssert(it("composer").waitForExistence(timeout: 6), "\(name) did not open")
  }
}
