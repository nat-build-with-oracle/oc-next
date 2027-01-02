import XCTest

/// Uses an app the way a hand does, from a line of steps:  scripts/ios.sh tap LOOK DEVICE "tap=needs;see=/tmp/a.png" [ARGUMENTS]
///   tap=NAME   hold=NAME   twice=NAME      NAME: a `Mark`, else the words on (or read out for) a control; or @x,y in points
///   edge=NAME                              one point inside its upper edge, in the middle: is it taken where only the finger's room is?
///   stay=x,y,SECONDS                       a finger down there for so long, and up again: is that a tap, or a hold?
///   carry=x,y,NAME                         held, and with the finger still down taken x points to the right and y down, and let go there; carry=@x,y,NAME: to that place
///   type=WORDS                             into the field that has the cursor
///   swipe=up|down|left|right[,NAME]        over the middle of the app, or over one thing
///   pinch=SCALE,NAME                       two fingers over one thing: 2 goes apart, 0.5 together
///   drag=x1,y1,x2,y2                       with a finger; slow, so that a list or a sheet follows
///   back                                   a swipe from the left edge
///   key=return|up|down|tab|delete|cmd+k|cmd+shift+n …   a real keyboard; Escape cannot be sent (a UI test has no way to on iOS)
///   turn=landscapeLeft|landscapeRight|portrait|portraitUpsideDown     fold=DEGREES (iPhone Duo)
///   home   front                           away from the app, and back to it
///   app=LOOK                               the steps after it are for another of our apps, which this one has opened (one, desk, …)
///   ios=WORDS   ioshold=WORDS              what iOS itself shows over the app: its question for a permission, a notification.
///                                          Held on a phone and pulled down on an iPad, a notification shows its buttons
///   has=WORDS   on=NAME                    says whether they can be seen; whether a control is there and works
///   wait=SECONDS   see=FILE.png            a picture
///   tree=FILE                              everything VoiceOver could find, with places
///   small[=44]                             every control on the screen that is smaller than so many points. (Apple's own check lets one of 38 pass)
///   audit[=contrast,clipped,size,words,target,traits]   Apple's own check of the screen as it is now
final class Taps: XCTestCase {
  private var app: XCUIApplication!
  private func say(_ s: String) { print("TAPS \(s)") }

  /// Only the outer one counts where a button has parts. What lies under the edge of the window is not on the screen
  @MainActor private func small(_ least: Double) {
    guard let all = try? app.snapshot() else { return say("SMALL cannot be asked") }
    let room = app.frame
    var n = 0
    func look(_ e: any XCUIElementSnapshot) {
      if [.button, .switch, .popUpButton, .menuButton].contains(e.elementType) {
        let f = e.frame
        // (half a point is the edge of a letter)
        if min(f.width, f.height) < least - 0.5, f.width > 0, f.height > 0, room.insetBy(dx: 1, dy: 1).contains(CGPoint(x: f.midX, y: f.midY)) { n += 1; say("SMALL \(Int(f.width))x\(Int(f.height)) at \(Int(f.minX)),\(Int(f.minY)) \(e.label)") }
        return
      }
      if e.elementType == .keyboard { return }
      for c in e.children { look(c) }
    }
    look(all)
    say("SMALL \(n) found")
  }
  @MainActor private func find(_ name: String) -> XCUIElement? {
    // (counted, not waited for: asking whether the first match exists takes half a minute on a busy computer, counting them half a second)
    let marked = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", name)), end = Date.now + 1.5
    repeat { if marked.count > 0 { return marked.element(boundBy: 0) }; if name.contains(" ") { break }; usleep(200_000) } while Date.now < end
    for q in [app.buttons, app.cells, app.staticTexts, app.descendants(matching: .any)] {
      for how in ["label == %@", "label BEGINSWITH[c] %@", "label CONTAINS[c] %@"] {
        let all = q.matching(NSPredicate(format: how, name))
        if all.count > 0 { return (0..<min(all.count, 6)).map { all.element(boundBy: $0) }.first { $0.isHittable } ?? all.firstMatch }
      }
    }
    return nil
  }
  @MainActor private func at(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
  @MainActor private func touch(_ name: String, _ how: String) {
    if name.hasPrefix("@") {
      let p = name.dropFirst().split(separator: ",").compactMap { Double($0) }
      guard p.count == 2 else { return say("BAD PLACE \(name)") }
      let c = at(p[0], p[1])
      switch how { case "hold": c.press(forDuration: 1.1); case "twice": c.doubleTap(); default: c.tap() }
      return say("\(how) \(name)")
    }
    guard let e = find(name) else { return say("NOT FOUND \(name)") }
    guard e.isHittable else { return say("COVERED \(name) \(e.frame)") }
    // read before the tap: a button that closes its sheet is gone after it, and asking it then ends the test
    let words = e.label.prefix(60), kind = e.elementType.rawValue
    switch how { case "hold": e.press(forDuration: 1.1); case "twice": e.doubleTap(); default: e.tap() }
    say("\(how) \(name) (\(kind)) \"\(words)\"")
  }
  @MainActor private func key(_ v: String) {
    var parts = v.split(separator: "+").map { $0.lowercased() }
    let last = parts.removeLast()
    let with = parts.reduce(into: XCUIElement.KeyModifierFlags()) { r, m in switch m { case "cmd": r.insert(.command); case "shift": r.insert(.shift); case "alt": r.insert(.option); case "ctrl": r.insert(.control); default: break } }
    // iOS hears a line feed as Return, and Delete only as typed text; XCUIKeyboardKey's own two are a Mac's
    if last == "return" { app.typeKey("\n", modifierFlags: with); return say("key \(v)") }
    if last == "delete", with.isEmpty { app.typeText(XCUIKeyboardKey.delete.rawValue); return say("key \(v)") }
    let named: [String: XCUIKeyboardKey] = ["up": .upArrow, "down": .downArrow, "left": .leftArrow, "right": .rightArrow, "tab": .tab, "space": .space]
    if let k = named[last] { app.typeKey(k, modifierFlags: with) } else { app.typeKey(last, modifierFlags: with) }
    say("key \(v)")
  }
  @MainActor private func audit(_ v: String) {
    let kinds: [String: XCUIAccessibilityAuditType] = ["contrast": .contrast, "clipped": .textClipped, "size": .dynamicType, "words": .sufficientElementDescription, "target": .hitRegion, "traits": .trait, "find": .elementDetection]
    let which = v.isEmpty ? XCUIAccessibilityAuditType.all : v.split(separator: ",").reduce(into: XCUIAccessibilityAuditType()) { if let k = kinds[String($1)] { $0.insert(k) } }
    var n = 0
    do {
      try app.performAccessibilityAudit(for: which) { i in
        n += 1
        self.say("AUDIT \(i.compactDescription) | \(i.element.map { "\"\($0.label.prefix(70))\" \($0.identifier) \($0.frame)" } ?? "-")")
        return true
      }
    } catch { say("AUDIT failed: \(error.localizedDescription)") }
    say("AUDIT \(n) found")
  }

  @MainActor func testTaps() async throws {
    let env = ProcessInfo.processInfo.environment
    continueAfterFailure = true
    app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.\(env["LOOK"] ?? "maus")")
    app.launchArguments = (env["ARGUMENTS"] ?? "--demo").split(separator: " ").map(String.init)
    // with a test purrbot (SIMCTL_CHILD_OC_NEXT_ENGINE, as for an app that is not opened by a test)
    if let e = env["ENGINE"], !e.isEmpty { app.launchEnvironment["OC_NEXT_ENGINE"] = e }
    // (made-up oracles who sit together: TEST_RUNNER_ROOM=1)
    if let r = env["ROOM"], !r.isEmpty { app.launchEnvironment["OC_NEXT_ROOM"] = r }
    app.launch()
    XCTAssert(app.wait(for: .runningForeground, timeout: 20))
    if XCUIDevice.shared.orientation != .portrait { XCUIDevice.shared.orientation = .portrait; try await Task.sleep(for: .seconds(1)) }
    say("open, \(Int(app.frame.width)) x \(Int(app.frame.height))")
    for part in (env["STEPS"] ?? "").split(separator: ";", omittingEmptySubsequences: true) {
      let p = part.split(separator: "=", maxSplits: 1).map(String.init)
      let name = p[0].trimmingCharacters(in: .whitespaces), v = p.count > 1 ? p[1] : ""
      switch name {
      case "tap", "hold", "twice": touch(v, name)
      case "edge":
        guard let e = find(v) else { say("NOT FOUND \(v)"); continue }
        let f = e.frame
        at(f.midX, f.minY + 1).tap(); say("edge \(v) \(f)")
      case "type": app.write(v); say("typed")
      case "swipe":
        let q = v.split(separator: ",", maxSplits: 1).map(String.init)
        guard let e = q.count > 1 ? find(q[1]) : app else { say("NOT FOUND \(v)"); continue }
        switch q.first { case "up": e.swipeUp(); case "down": e.swipeDown(); case "left": e.swipeLeft(); case "right": e.swipeRight(); default: say("swipe where?") }
        say("swipe \(v)")
      case "drag":
        let q = v.split(separator: ",").compactMap { Double($0) }
        // (a fifth number: so long the finger lies still first)
        if q.count > 3 { at(q[0], q[1]).press(forDuration: q.count > 4 ? q[4] : 0.05, thenDragTo: at(q[2], q[3]), withVelocity: .slow, thenHoldForDuration: 0.1); say("drag \(v)") }
      case "pinch":
        let q = v.split(separator: ",", maxSplits: 1).map(String.init)
        guard q.count == 2, let k = Double(q[0]), let e = find(q[1]) else { say("NOT FOUND \(v)"); continue }
        e.pinch(withScale: k, velocity: k > 1 ? 1.5 : -1.5)
        say("pinch \(v)")
      case "window":
        // "700x800": on an iPad with windows (iPadOS 26) this one is pulled to about this size by its lower right corner
        let q = v.split(separator: "x").compactMap { Double($0) }, was = app.windows.firstMatch.frame
        guard q.count == 2 else { say("window=WIDTHxHEIGHT"); continue }
        // (counted on the whole screen: the app itself says where it is only sometimes. The middle of the window stays where it is)
        let screen = XCUIApplication(bundleIdentifier: "com.apple.springboard").coordinate(withNormalizedOffset: .zero)
        screen.withOffset(CGVector(dx: was.maxX - 6, dy: was.maxY - 6)).press(forDuration: 0.3, thenDragTo: screen.withOffset(CGVector(dx: was.midX + q[0] / 2 - 6, dy: was.minY + q[1] - 6)), withVelocity: .slow, thenHoldForDuration: 0.3)
        try await Task.sleep(for: .seconds(1.5))
        say("window \(was) is now \(app.windows.firstMatch.frame)")
      case "carry":
        let q = v.split(separator: ",", maxSplits: 2).map(String.init)
        guard q.count == 3, let x = Double(q[0].replacingOccurrences(of: "@", with: "")), let y = Double(q[1]) else { say("carry=x,y,NAME"); continue }
        guard let e = find(q[2]) else { say("NOT FOUND \(q[2])"); continue }
        // (from the middle of its upper half: there the face is)
        let from = e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        from.press(forDuration: 0.9, thenDragTo: v.hasPrefix("@") ? at(x, y) : from.withOffset(CGVector(dx: x, dy: y)), withVelocity: .default, thenHoldForDuration: 0.8)
        say("carry \(v)")
      case "two":
        // two=x1,y1,x2,y2,SECONDS[,LATER[,FAR]]: two fingers down at these places, the second so many seconds later; both go up together at the end, or go apart by FAR points each. (XCTest has no way of its own for two places)
        let q = v.split(separator: ",").compactMap { Double($0) }
        guard q.count > 4 else { say("two=x1,y1,x2,y2,SECONDS"); continue }
        say(Two.fingers(CGPoint(x: q[0], y: q[1]), CGPoint(x: q[2], y: q[3]), seconds: q[4], later: q.count > 5 ? q[5] : 0, far: q.count > 6 ? q[6] : 0) ?? "two \(v)")
      case "stay":
        let q = v.split(separator: ",").compactMap { Double($0) }
        if q.count == 3 { at(q[0], q[1]).press(forDuration: q[2]); say("stay \(v)") }
      case "back": at(2, app.frame.height / 2).press(forDuration: 0.05, thenDragTo: at(app.frame.width * 0.8, app.frame.height / 2)); say("back")
      case "key": key(v)
      case "turn":
        let sides: [String: UIDeviceOrientation] = ["portrait": .portrait, "landscapeLeft": .landscapeLeft, "landscapeRight": .landscapeRight, "portraitUpsideDown": .portraitUpsideDown]
        XCUIDevice.shared.orientation = sides[v] ?? .portrait
        try await Task.sleep(for: .seconds(1))
        say("turned, now \(app.frame.size)")
      case "fold":
        guard #available(iOS 27.1, *), let hinge = XCUIDevice.shared.hinge else { say("does not fold"); continue }
        let to = Double(v) ?? 180
        hinge.angle = to * .pi / 180
        for _ in 0..<40 where abs(hinge.angle * 180 / .pi - to) > 3 { try await Task.sleep(for: .seconds(0.25)) }
        try await Task.sleep(for: .seconds(1))
        say("folded to \(Int((hinge.angle * 180 / .pi).rounded())), now \(app.frame.size)")
      case "home": XCUIDevice.shared.press(.home); say("home")
      case "app":
        app = XCUIApplication(bundleIdentifier: "com.buildwithoracle.ocnext.\(v)")
        say(app.wait(for: .runningForeground, timeout: 10) ? "\(v) is in front" : "\(v) is NOT in front")
      case "ios", "ioshold":
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let exact = system.buttons.matching(NSPredicate(format: "label == %@", v)).firstMatch
        let near = system.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", v)).firstMatch
        // a notification leaves after five seconds: take what is there first, but "Allow" before "Don't Allow"
        var there: XCUIElement?
        let end = Date.now + 12
        while there == nil, Date.now < end {
          if near.exists { there = exact.exists ? exact : near } else { try await Task.sleep(for: .seconds(0.2)) }
        }
        guard let e = there else { say("NOT FOUND in iOS: \(v)"); continue }
        let words = e.label.prefix(120)
        // held while it still slides in, it takes the finger for a push
        if name == "ios" { e.tap() } else {
          try await Task.sleep(for: .seconds(0.7))
          let middle = e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
          if UIDevice.current.userInterfaceIdiom == .pad { middle.press(forDuration: 0.1, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 260))) } else { e.press(forDuration: 1.2) }
        }
        say("\(name) \(v) \"\(words)\"")
      case "front": app.activate(); _ = app.wait(for: .runningForeground, timeout: 10); say("front")
      case "has": say("HAS \(v): \(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", v, v)).firstMatch.waitForExistence(timeout: 2) ? "yes" : "no")")
      case "on": if let e = find(v) { say("ON \(v): \(e.isEnabled ? "works" : "does not work yet") \(e.isHittable ? "" : "covered ")\(e.frame)") } else { say("ON \(v): not there") }
      case "wait": try await Task.sleep(for: .seconds(Double(v) ?? 1))
      case "see":
        try await Task.sleep(for: .seconds(0.5))
        // an iPhone Duo has two displays and `main` is the lit one; asking the dark one for a picture ends the test
        let picture = XCUIScreen.main.screenshot().pngRepresentation
        try? FileManager.default.createDirectory(at: URL(fileURLWithPath: v).deletingLastPathComponent(), withIntermediateDirectories: true)
        try? picture.write(to: URL(fileURLWithPath: v))
        say("SEE \(v)")
      case "tree": try? app.debugDescription.write(toFile: v, atomically: true, encoding: .utf8); say("TREE \(v)")
      case "audit": audit(v)
      case "small": small(Double(v) ?? 44)
      default: say("UNKNOWN STEP \(name)")
      }
    }
    say("done")
  }
}

/// two fingers at two places. The classes are XCTest's own, which has no public word for it: only this test uses them, no app
@MainActor private enum Two {
  /// nil: done
  static func fingers(_ a: CGPoint, _ b: CGPoint, seconds: Double, later: Double, far: Double) -> String? {
    guard let Path = NSClassFromString("XCPointerEventPath") as? NSObject.Type, let Record = NSClassFromString("XCSynthesizedEventRecord") as? NSObject.Type else { return "TWO not possible here" }
    typealias Begin = @convention(c) (NSObject, Selector, CGPoint, Double) -> Unmanaged<NSObject>
    typealias Move = @convention(c) (NSObject, Selector, CGPoint, Double) -> Void
    typealias Lift = @convention(c) (NSObject, Selector, Double) -> Void
    typealias Named = @convention(c) (NSObject, Selector, NSString, Int) -> Unmanaged<NSObject>
    typealias Add = @convention(c) (NSObject, Selector, NSObject) -> Void
    typealias Play = @convention(c) (NSObject, Selector, UnsafeMutablePointer<NSError?>?) -> Bool
    func made(_ c: NSObject.Type) -> NSObject { (c as AnyObject).perform(NSSelectorFromString("alloc"))!.takeUnretainedValue() as! NSObject }
    func f<T>(_ o: NSObject, _ s: String, _ t: T.Type) -> T? { o.responds(to: NSSelectorFromString(s)) ? unsafeBitCast(o.method(for: NSSelectorFromString(s)), to: t) : nil }
    // Every fiftieth of a second a word of BOTH fingers, at the very same times, also of one that lies still: XCTest takes a finger that is missing in a moment for one that is up
    let step = 0.02, first = 0, second = Int((later / step).rounded()), long = Int((seconds / step).rounded())
    func path(_ p: CGPoint, _ from: Int, _ way: Double) -> NSObject? {
      let raw = made(Path), begin = "initForTouchAtPoint:offset:", move = "moveToPoint:atOffset:", lift = "liftUpAtOffset:"
      guard let g = f(raw, begin, Begin.self) else { return nil }
      let o = g(raw, NSSelectorFromString(begin), p, Double(from) * step).takeUnretainedValue()
      guard let m = f(o, move, Move.self), let l = f(o, lift, Lift.self) else { return nil }
      for k in (from + 1)..<(second + long) {
        let gone = way * min(1, max(0, Double(k - second) * step - 0.05) / 0.4)
        m(o, NSSelectorFromString(move), CGPoint(x: p.x + gone + (k % 2 == 0 ? 0.5 : 0), y: p.y), Double(k) * step)
      }
      l(o, NSSelectorFromString(lift), Double(second + long) * step)
      return o
    }
    let raw = made(Record), named = "initWithName:interfaceOrientation:", add = "addPointerEventPath:", play = "synthesizeWithError:"
    guard let one = path(a, first, -far), let two = path(b, second, far), let n = f(raw, named, Named.self) else { return "TWO not possible here" }
    let r = n(raw, NSSelectorFromString(named), "two", 1).takeUnretainedValue()
    guard let ad = f(r, add, Add.self), let go = f(r, play, Play.self) else { return "TWO not possible here" }
    ad(r, NSSelectorFromString(add), one); ad(r, NSSelectorFromString(add), two)
    var e: NSError?
    return go(r, NSSelectorFromString(play), &e) ? nil : "TWO failed \(e?.localizedDescription ?? "")"
  }
}
