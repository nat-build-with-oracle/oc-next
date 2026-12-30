import OracleCore
import OracleGuest
import OracleKit
import ScreenCaptureKit
import SwiftUI

// Apps that draw their page by themselves, on the Mac alone (docs/plan-guests.md). What is drawn, and the walls round it, is OracleGuest's work, and PackPage puts it in the place of the parts.
// Here is what the house of the guests needs of this app, and the steps of a check.

extension PluginShelf {
  /// once, before the first look. The source comes from Oracle One, and whoever made it reads there how it fares
  func houses() {
    let boot = Boot.shared!, id = Bundle.main.bundleIdentifier ?? "", asks = ask, env = ProcessInfo.processInfo.environment
    // A run for a picture or a check shows macOS nothing. One that is to prove just that has a bundle id for it
    GuestHouse.shared.begin(folder: boot.store.files.folder.appending(path: "guests/\(Lab.desk)"), registers: boot.isStage || boot.store.isDemo ? id.hasPrefix("dev.oc.guesttest.") && env["OC_NEXT_GUESTS"] == "register" : id.hasPrefix("com.buildwithoracle.")) { id in
      (await asks(PluginAsk(do: "guest", id: id))).flatMap { try? JSONDecoder().decode(GuestFiles.self, from: $0) }
    } tells: { id, hash, fares in Task { _ = await asks(PluginAsk(do: "fares", id: id, input: .object(["hash": .string(hash), "fares": .string(fares)]))) } }
  }
  /// The list has come: whoever is not on any more is ended, and leaves macOS's list
  func housed() { GuestHouse.shared.keep(Set(all.filter { $0.state == .on && $0.guest != nil }.map(\.id))) }
}
extension Desk {
  /// what a guest says, from a hand of the person's: only what stands in what it was handed
  func does(_ d: GuestDeed, _ k: PluginShelf.Key) { switch d { case .open(let a): does(PartsDeed.open(a), k); case .press(let p, let v): shelf.says(k, p, v, self) } }
}

// ── for a check ──
extension Desk {
  /// guest=ID (its page; without a name: away from it)  guests (prints them)  draws=ID (until it has drawn itself, or not)  pointer=on|off (over it)  motion=on|off  hand=on|off|real (is what it says from the person)  fingers=on|off|real (two of them are on it)  paper (how far the page under it is moved)  see=FILE (a picture with the guest)  pace=AWAY,LONG[,HINT]  tells=PRESS/VALUE  anew=ID (after it was ended)
  func guestStep(_ name: String, _ v: String) async -> Bool {
    let house = GuestHouse.shared, p = v.split(separator: "/").map(String.init), open: String? = if case .pack(let id) = page { id } else { nil }
    switch name {
    case "guest":
      for _ in 0..<100 where !v.isEmpty && !shelf.all.contains(where: { $0.id == v && $0.guest != nil }) { try? await Task.sleep(for: .milliseconds(100)) }
      if v.isEmpty { show(Level.teams) } else { show(.pack(v)) }
    case "draws": for _ in 0..<600 { if case .ended = house.state(v) { break }; if case .no = house.state(v) { break }; if house.process(v) > 1 { try? await Task.sleep(for: .milliseconds(600)); break }; try? await Task.sleep(for: .milliseconds(50)) }
    case "guests": for (id, o) in house.all.sorted(by: { $0.key < $1.key }) { print("GUEST \(id) \(o.state) process \(house.process(id))\(o.hint.map { " hint \($0)" } ?? "") refused \(house.refusals(id))") }; if house.all.isEmpty { print("GUEST none") }; print("MACOS \(house.counts)")
    case "pointer": house.isPointed = v == "real" ? nil : v == "on"
    // whatever this Mac is set to
    case "motion": house.mayMove = { v == "on" }
    case "hand": house.hand = v == "real" ? GuestHouse.touches : v == "on" ? { _ in true } : { _ in false }
    case "fingers": house.fingers = v == "real" ? GuestHouse.walks : v == "on" ? { _ in true } : { _ in false }
    case "paper": print("PAPER \(house.view(open ?? "")?.enclosingScrollView.map { Int($0.contentView.bounds.minY - ($0.documentView?.frame.minY ?? 0) + $0.contentInsets.top) } ?? -1)")
    case "pace": let n = v.split(separator: ",").compactMap { Double($0) }; if n.count > 1 { (house.pace.away, house.pace.long, house.pace.look) = (n[0], n[1], 0.5) }; if n.count > 2 { house.pace.hint = n[2] }
    // as a press in it, that says something to the plugin
    case "tells": if let open { does(GuestDeed.press(p[0], value: String(v.dropFirst(p[0].count + 1))), PluginShelf.Key(id: open, place: .page, size: nil)) }; try? await Task.sleep(for: .milliseconds(300))
    case "anew": house.again(v)
    // until it is made, and macOS knows it
    case "made": for _ in 0..<900 where house.state(v) == .none || house.state(v) == .making { try? await Task.sleep(for: .milliseconds(100)) }; try? await Task.sleep(for: .seconds(2))
    case "link": print("LINK \(house.link?.address ?? "none")")
    case "nolink": house.link = nil
    // a picture with the guest in it. (The window cannot draw what another process draws; the system shows an app its own windows without asking anybody)
    case "see":
      guard let all = try? await SCShareableContent.currentProcess else { print("STAGE no picture"); return true }
      let own = NSApp.windows.filter { $0.isVisible && $0.frame.width > 200 && ($0.styleMask.contains(.titled) || $0.isSheet) }.sorted { !$0.isSheet && $1.isSheet }
      for (i, w) in own.enumerated() {
        guard let mine = all.windows.first(where: { $0.windowID == CGWindowID(w.windowNumber) }) else { continue }
        let f = SCContentFilter(desktopIndependentWindow: mine), c = SCStreamConfiguration(), to = i == 0 ? v : v.replacingOccurrences(of: ".png", with: "-\(i + 1).png")
        (c.width, c.height, c.showsCursor, c.ignoreShadowsSingleWindow) = (Int(mine.frame.width) * 2, Int(mine.frame.height) * 2, false, true)
        guard let p = try? await SCScreenshotManager.captureImage(contentFilter: f, configuration: c) else { print("STAGE no picture"); continue }
        try? NSBitmapImageRep(cgImage: p).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: to)); print("SEEN \(to)")
      }
    case "forge": house.forge(v)
    // as if only these were on: every other one is taken out
    case "keeps": house.keep(Set(v.split(separator: ",").map(String.init))); try? await Task.sleep(for: .seconds(2))
    // what it takes: cost=ID/SECONDS
    case "cost":
      let pid = house.process(p[0]), n = Double(p.last ?? "") ?? 5, a = GuestHouse.usage(pid), b = GuestHouse.usage(getpid())
      try? await Task.sleep(for: .seconds(n))
      if let a, let b, let c = GuestHouse.usage(pid), let d = GuestHouse.usage(getpid()) { print(String(format: "COST %@ %.2f %% of a core, %d MB; this app %.2f %%", p[0], (c.cpu - a.cpu) / n * 100, c.memory >> 20, (d.cpu - b.cpu) / n * 100)) } else { print("COST \(p[0]) none") }
    default: return false
    }
    return true
  }
}
