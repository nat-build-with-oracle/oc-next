#if os(iOS)
import OracleCore
import SwiftUI
import UIKit

/// Drives an app from the command line on made-up data, so that its picture can be taken (scripts/ios.sh does both):
///   --scene approval --look dark --lang en --do "wait=1;shot=/tmp/a.png"
/// The steps are those of Scenes.swift. `shot=FILE` says "SHOT FILE" and waits until somebody outside has made the file:
/// an app cannot take a picture of the whole screen. At the end it says "STAGE done" and stays open.
///   column=list|chat (which one a phone shows)  key=on|off (the cursor into the text field, or out)  return
///   drop=FILE,FILE (as if dragged in from another app)  paste=FILE
///   mark=WORD (as a Japanese keyboard holds it before it is chosen)  field (what the text field shows)
@MainActor enum Stage {
  static func run(_ boot: Boot, _ script: String) async {
    print("STAGE begins")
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
      case "return": boot.nav.focus.pressReturn()
      // an address, as another app opens it
      case "url": if let u = URL(string: v) { boot.open(u) }
      case "drop", "paste":
        let all = v.split(separator: ",").compactMap { f in
          let p = NSItemProvider(contentsOf: URL(fileURLWithPath: String(f)))
          p?.suggestedName = (String(f) as NSString).lastPathComponent
          return p
        }
        if name == "paste" { UIPasteboard.general.itemProviders = all; boot.nav.focus.view?.paste(nil) }
        else if let c = boot.nav.chat, !Attacher.take(all, { boot.store.attach($0, to: c) }) { print("STAGE no file in \(v)") }
      case "mark": boot.nav.focus.view?.setMarkedText(v, selectedRange: NSRange(location: (v as NSString).length, length: 0))
      case "field": print("FIELD \"\(boot.nav.focus.view?.text ?? "-")\" draft \"\(boot.nav.conversation?.draft ?? "-")\" files \((boot.nav.conversation?.files ?? []).map { "\($0.name) \($0.mediaType)\($0.path.isEmpty ? " on its way" : "")" }) \(boot.nav.conversation?.problem.map { "problem \"\(Say.problem($0))\"" } ?? "")")
      case "shot":
        try? await Task.sleep(for: .seconds(0.6))
        try? FileManager.default.removeItem(atPath: v)
        print("SHOT \(v)")
        // a busy Mac takes its time: going on earlier would put the next screen into this picture
        for _ in 0..<900 where !FileManager.default.fileExists(atPath: v) { try? await Task.sleep(for: .seconds(0.1)) }
      default: if !(await step(name, v, boot)) { print("STAGE unknown step \(name)") }
      }
      await Task.yield()
      if ["open", "panel", "page", "look", "lang", "sheet", "column"].contains(name) { try? await Task.sleep(for: .seconds(0.35)) }
    }
    print("STAGE done")
  }
}
#endif
