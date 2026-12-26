import XCTest

extension XCUIApplication {
  /// Types, and waits until iOS's own keyboard stands still. On a simulator that was once sent a key of a hardware keyboard, typing lets it
  /// slide away and come back; a tap right after that hits the key that has just come up where the button was.
  @MainActor func write(_ words: String) {
    typeText(words)
    let keys = keyboards.firstMatch
    var was = CGRect.null, still = 0
    for _ in 0..<20 where still < 4 {
      RunLoop.current.run(until: .now + 0.2)
      let now = keys.exists ? keys.frame : .zero
      still = now == was ? still + 1 : 0
      was = now
    }
  }
}
