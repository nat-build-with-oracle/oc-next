import AppKit
import OracleCore
import OracleKit
import SwiftUI
import UserNotifications

/// The chats that this Mac has open to friends, also those that were opened from an iPad: Oracle One does it for a device, and stays in the menu bar when no window is there. So here one hears of whoever stands at the
/// door, sees who reads along, and ends it without Oracle Desk
@MainActor enum Shares {
  static func begin() {
    watches()
    // Quitting it ends them all. The friend hears so and is not left waiting: what was said last needs a moment on its way to the server
    NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { if let k = Boot.shared.sharing, k.isOn { k.stopsAll(); Thread.sleep(forTimeInterval: 0.5) } } }
    if Boot.shared.isStage { let others = Boot.shared.ownStep; Boot.shared.ownStep = { n, v in if await step(n, v) { true } else { await others?(n, v) ?? false } } }
  }

  // ── what the person has to hear of while no window of ours is seen ──
  private struct Notice { var mark: String, title: String, body: String, chat: ChatID }
  /// by what they are about: one for whoever knocks, one for what the friend would like to say. Of each there is never more than one, and it goes when it is over
  private static var told: [String: String] = [:]
  private static func watches() {
    let all = withObservationTracking { Boot.shared.sharing?.shares ?? [] } onChange: { Task { @MainActor in watches() } }
    var now: [String: Notice] = [:]
    for s in all where s.stand != .over {
      let who = Here.board.soul(of: "s:" + s.chat)?.name ?? ""
      if s.stand == .knocks { now["knock:" + s.id] = Notice(mark: "\(s.came ?? 1)", title: s.said, body: L("ถามเลข 6 ตัวจาก\(s.gap)\(s.friend) แล้วพิมพ์ในแชท \(who)", "Ask \(s.friend) for the six figures, and type them in the chat with \(who)"), chat: "s:" + s.chat) }
      if s.free == nil, let w = s.words.last(where: { $0.isGoing != true }) { now["suggests:" + s.id] = Notice(mark: w.id, title: L("\(s.friend)\(s.gap)เสนอข้อความให้ \(who)", "\(s.friend) suggests a message to \(who)"), body: Transcript.oneLine(w.text, 140), chat: "s:" + s.chat) }
    }
    let gone = told.keys.filter { now[$0] == nil }
    for k in gone { told[k] = nil }
    if !gone.isEmpty { takesBack(gone) }
    for (k, n) in now where told[k] != n.mark { told[k] = n.mark; if !isSeen { tells(k, n) } }
  }
  /// (in a check nobody looks at a window, wherever macOS says that it stands, until the check says so)
  private static var pretends = false
  private static var isSeen: Bool { Boot.shared.isStage ? pretends : NSApp.windows.contains { $0.isVisible && $0.canBecomeMain && $0.occlusionState.contains(.visible) } }
  /// Without a sound: a friend can wait. Pressed it brings the chat (Notifier), where the figures and the words have their place
  private static func tells(_ id: String, _ n: Notice) {
    if Boot.shared.isStage { print("NOTICE \(id.prefix { $0 != ":" }) | \(n.title) | \(n.body)") }
    guard canTell else { return }
    let c = UNMutableNotificationContent()
    (c.title, c.body, c.threadIdentifier, c.categoryIdentifier, c.userInfo) = (n.title, n.body, n.chat, String(id.prefix { $0 != ":" }), ["chat": n.chat, "ask": ""])
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }
  private static func takesBack(_ ids: [String]) {
    if Boot.shared.isStage { print("NOTICE GONE \(ids.map { String($0.prefix { $0 != ":" }) }.sorted().joined(separator: " "))") }
    if canTell { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids) }
  }
  /// (a bare program, as a check runs it, may not talk to the notification centre: it would crash)
  private static var canTell: Bool { !Boot.shared.isStage && Bundle.main.bundleIdentifier != nil && Bundle.main.bundlePath.hasSuffix(".app") }

  static func ends(_ all: [ShareNow]) { for s in all { Task { try? await Here.sharing?.does(ShareDeed(.stops, s.id)) } } }

  /// For a check, on this Mac or as a device beside it (`--far`):
  ///   shares (prints them)  begins=CHAT NAME (from the person's last words on; prints the link)  does=WHAT SAID (at the first that is not over; the words of a friend when nothing is said)
  ///   stands=STAND, says=WORDS (waits until it is so, and prints when)  seen=on|off (somebody looks at a window)  forgets (every device, as in the settings)  closes (as ⌘Q does)
  private static func step(_ name: String, _ v: String) async -> Bool {
    let k = Here.sharing, p = v.split(separator: " ", maxSplits: 1).map(String.init)
    var one: ShareNow? { k?.shares.first { $0.stand != .over } ?? k?.shares.first }
    func until(_ what: String, _ isSo: () -> Bool) async {
      for _ in 0..<500 where !isSo() { try? await Task.sleep(for: .milliseconds(50)) }
      print("\(isSo() ? "SEEN" : "NEVER") \(what) at \(Int(Date.now.timeIntervalSince1970 * 1000))")
    }
    switch name {
    case "shares":
      print("SHARES \(k?.canShare == true ? "can" : "cannot") \(k?.shares.count ?? 0)")
      for s in k?.shares ?? [] { print("SHARE \(s.friend) \(s.stand) chat \(s.chat.suffix(4)) link \(s.link.isEmpty ? "-" : "yes") seen \(s.seen ?? 0) free \(s.free != nil) why \(s.why ?? "-") words \(s.words.map { "\($0.text)\($0.trouble.map { " (\($0))" } ?? "")" })") }
    case "begins":
      do {
        guard let k, k.canShare else { print("NOBODY SHARES"); break }
        let from = try await k.start(of: p[0]), n = try await k.share(ShareAsk(chat: p[0], title: "", letters: "", colour: "", host: "", friend: p.last ?? "", suggests: true, at: from.at))
        print("BEGINS at \(from.at ?? "-") more \(from.more) host \(from.host ?? "-") | \(from.text)\nLINK \(n.link)")
      } catch { print("NO SHARE \((error as? PurrError)?.status ?? -1) \(error.localizedDescription)") }
    case "does":
      guard let k, let s = one, let w = p.first.flatMap(ShareDeed.What.init) else { print("NOTHING TO DO IT WITH"); break }
      let t0 = Date.now
      do { try await k.does(ShareDeed(w, s.id, p.count > 1 ? p[1] : [.sends, .drops].contains(w) ? s.words.first?.id : nil)); print("DID \(w) in \(Int(-t0.timeIntervalSinceNow * 1000)) ms, \(one?.stand.rawValue ?? "gone")") } catch { print("DID NOT \(w) \((error as? PurrError)?.status ?? -1) \(error.localizedDescription)") }
    case "stands": await until(v) { k?.shares.contains { $0.stand.rawValue == v } == true }
    case "says": await until(v) { k?.shares.contains { $0.words.contains { $0.text == v } } == true }
    case "seen": pretends = v == "on"
    case "forgets": Boot.shared.door?.forgetAll()
    case "closes": NSApp.terminate(nil)
    default: return false
    }
    return true
  }
}

/// In the menu bar: a line for each chat that is open to a friend, and its end one press away
struct MenuBarShares: View {
  let show: (ChatID) -> Void
  var body: some View {
    let all = (Here.sharing?.shares ?? []).filter { $0.stand != .over }
    if !all.isEmpty {
      VStack(alignment: .leading, spacing: 2) {
        DetailsLabel(L("เปิดให้เพื่อนอยู่", "Open to a friend")) { if all.count > 1 { DetailsMore(L("หยุดแชร์ทั้งหมด", "Stop all sharing")) { Shares.ends(all) } } }
        DetailsRows(all) { _, s in
          HStack(spacing: 10) {
            Button { show("s:" + s.chat) } label: {
              HStack(spacing: 10) {
                if let o = Here.board.soul(of: "s:" + s.chat) { FaceView(Here.face(o), size: 28) }
                VStack(alignment: .leading, spacing: 0) {
                  Txt(Here.board.soul(of: "s:" + s.chat)?.name ?? s.friend, .name, T.text).lineLimit(1)
                  Txt(s.words.contains { $0.isGoing != true } && s.free == nil && s.stand != .knocks ? L("\(s.friend)\(s.gap)เสนอข้อความ", "\(s.friend) suggests something") : s.said, .preview, s.isWaiting ? T.needs : T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
              }.contentShape(Rectangle())
            }.buttonStyle(.plain).hand().help(L("เปิดแชทนี้", "Open this chat"))
            DetailsMore(L("หยุดแชร์กับ\(s.gap)\(s.friend)", "Stop with \(s.friend)")) { Shares.ends([s]) }
          }.padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 7).frame(minHeight: 50)
        }
      }
    }
  }
}
