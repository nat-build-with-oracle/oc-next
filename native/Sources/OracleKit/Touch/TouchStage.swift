#if os(iOS)
import OracleCore
import SwiftUI
import UIKit

/// Drives an app from the command line on made-up data, so that its picture can be taken (scripts/ios.sh does both):
///   --scene approval --look dark --lang en --do "wait=1;shot=/tmp/a.png"
/// The steps are those of Scenes.swift. `shot=FILE` says "SHOT FILE" and waits until somebody outside has made the file:
/// an app cannot take a picture of the whole screen. At the end it says "STAGE done" and stays open.
///   column=list|chat (which one a phone shows)  key=on|off (the cursor into the text field, or out)
@MainActor enum Stage {
  static func run(_ boot: Boot, _ script: String) async {
    setvbuf(stdout, nil, _IOLBF, 0)
    // the first frames, and purrbot's lists
    for _ in 0..<60 where !boot.store.isListed && boot.isOpen { try? await Task.sleep(for: .seconds(0.05)) }
    try? await Task.sleep(for: .seconds(0.3))
    Prefs.shared.apply()
    for part in script.split(separator: ";", omittingEmptySubsequences: true) {
      let p = part.split(separator: "=", maxSplits: 1).map(String.init)
      let name = p[0].trimmingCharacters(in: .whitespaces), v = p.count > 1 ? p[1] : ""
      switch name {
      case "column": boot.nav.isInChat = v != "list"
      case "key": if v == "off" { boot.nav.focus.drop() } else { boot.nav.focus.call() }
      case "shot":
        try? await Task.sleep(for: .seconds(0.6))
        try? FileManager.default.removeItem(atPath: v)
        print("SHOT \(v)")
        for _ in 0..<150 where !FileManager.default.fileExists(atPath: v) { try? await Task.sleep(for: .seconds(0.1)) }
      default: if !(await step(name, v, boot)) { print("STAGE unknown step \(name)") }
      }
      await Task.yield()
      if ["open", "panel", "page", "look", "lang", "sheet", "column"].contains(name) { try? await Task.sleep(for: .seconds(0.35)) }
    }
    print("STAGE done")
  }
}
#endif
