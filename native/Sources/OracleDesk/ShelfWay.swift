import AppKit
import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// How this Mac's Oracle Desk asks: Oracle One runs the plugins and listens on a socket. In a made-up run without a socket they run in this app
@MainActor enum ShelfWay {
  static func now() -> @Sendable (PluginAsk) async -> Data? {
    let boot = Boot.shared!
    guard boot.isStage || boot.store.isDemo, ProcessInfo.processInfo.environment["OC_NEXT_ONE_SOCK"] == nil else { return { q in let q = await full(q); return await Task.detached(priority: .userInitiated) { OneLine.ask(q) }.value } }
    guard boot.store.isDemo, let d = boot.madeUp("plugins") else { return { _ in nil } }
    let store = boot.store, board = boot.reach!.board, eyes = PluginEyes(store, board), folder = store.files.folder.appending(path: "plugins")
    let host = PluginHost(folder: folder, seal: PluginHome.own(keychain: false).seal(in: folder), ours: boot.madeUp("ours").map { URL(fileURLWithPath: $0) }, outside: PluginHost.Outside(sight: { eyes.look() }, lang: { Prefs.shared.lang.rawValue }, maker: { board.maker($0) },
      note: { w, by in let n = Note(w, by: by, reads: false); store.files.note([n]); return n }, notes: { by in store.files.notes.values.count { $0.by == by } }, hasIcon: { Symbols.has($0) }, discard: { try? FileManager.default.removeItem(at: $0) }))
    Task { await host.start(); await host.seed(from: URL(fileURLWithPath: d), all: true); if let g = boot.madeUp("guests") { await host.seedGuests(from: URL(fileURLWithPath: g)) } }
    return { q in await host.answer((try? JSONEncoder().encode(q)) ?? Data()) }
  }
  /// What Oracle One has to know for a card: where it grows from and in which light. Whoever named no place (a menu, an icon) means the one under the pointer
  @MainActor private static func full(_ q: PluginAsk) -> PluginAsk {
    guard q.do == "card" else { return q }
    var q = q
    q.look = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? "dark" : "light"
    let p = NSEvent.mouseLocation
    if q.at == nil, let high = NSScreen.screens.first?.frame.height, NSApp.windows.contains(where: { $0.isVisible && $0.styleMask.contains(.titled) && $0.frame.contains(p) }) { q.at = [p.x - 36, high - p.y - 18, 72, 36].map(Double.init) }
    return q
  }
  /// a place in our window, as Oracle One knows it: from the top left corner of the main screen
  static func onScreen(_ r: CGRect) -> [Double]? {
    guard let w = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil && $0.styleMask.contains(.titled) }), let high = NSScreen.screens.first?.frame.height, let v = w.contentView else { return nil }
    let o = w.convertPoint(toScreen: NSPoint(x: r.minX, y: v.bounds.height - r.minY))
    return [o.x, high - o.y, r.width, r.height].map(Double.init)
  }
}

/// one question to Oracle One of this Mac. It waits, so never on the main thread of an app. nil: it is not open
enum OneLine {
  static func ask(_ q: PluginAsk) -> Data? {
    let e = JSONEncoder()
    e.outputFormatting = .withoutEscapingSlashes
    return Control.ask(PluginAsk.socket(), (try? e.encode(q)) ?? Data())
  }
}

// ── an app that comes as a file ──
extension View {
  /// "bills-2.desk", dropped on the window: it goes to Oracle One as from an oracle, and is off there until the person says yes
  func takesPacks(_ desk: Desk) -> some View { modifier(PackDrop(desk: desk)) }
}
@MainActor enum PackTake {
  /// what lies in the file, or why it is none
  enum Read { case one(PackFile, Plugin), no(String) }
  static func read(_ f: URL) -> Read {
    do { let r = try PackFile.read(f.path); return .one(r.file, r.plugin) } catch { return .no("\(error)") }
  }
  static func take(_ f: URL, _ desk: Desk) async {
    func say(_ who: String, _ what: String) { desk.told = Desk.Told(face: Desk.face(ofPlugin: (f.deletingPathExtension().lastPathComponent)), who: who, what: what, undo: nil) }
    guard case .one(let file, let p) = read(f) else { say(f.lastPathComponent, L("ไม่ใช่แอปของ Oracle Desk", "is no app for Oracle Desk")); return }
    let name = p.about.name.said(Prefs.shared.lang.rawValue), d = await Task.detached { OneLine.ask(PluginAsk(adding: file, p)) }.value
    guard let d, !PluginAsks.isNo(d) else { say(name, d.flatMap { try? JSON.read($0)["error"]?.string } ?? L("ใส่ไม่ได้ Oracle One ยังไม่เปิด", "cannot be put in: Oracle One is not open")); return }
    await desk.shelf.look()
    desk.show(.apps)
  }
}
private struct PackDrop: ViewModifier {
  let desk: Desk
  @State private var over: PackTake.Read?
  func body(content: Content) -> some View {
    content.overlay { if let over { Sign(what: over).transition(.opacity) } }.moves(.easeOut(duration: 0.15), over == nil).onDrop(of: [.fileURL], delegate: Taker(desk: desk, over: $over))
  }
  private struct Taker: DropDelegate {
    let desk: Desk
    @Binding var over: PackTake.Read?
    /// (the names of what is carried are there before it is let go)
    private var file: URL? { let all = NSPasteboard(name: .drag).readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []; return all.count == 1 && all[0].pathExtension == PackFile.ending ? all[0] : nil }
    func validateDrop(info: DropInfo) -> Bool { file != nil }
    func dropEntered(info: DropInfo) { over = file.map(PackTake.read) }
    func dropExited(info: DropInfo) { over = nil }
    func dropUpdated(info: DropInfo) -> DropProposal? { if case .one? = over { DropProposal(operation: .copy) } else { DropProposal(operation: .forbidden) } }
    func performDrop(info: DropInfo) -> Bool { over = nil; guard let file else { return false }; Task { await PackTake.take(file, desk) }; return true }
  }
  /// what will happen, in the middle of the page, before one lets go
  private struct Sign: View {
    let what: PackTake.Read
    var body: some View {
      let (a, b): (String, String) = switch what {
      case .one(_, let p): (L("วาง\(p.about.name.th)ขึ้นชั้น", "Put \(p.about.name.en) on your shelf"), L("ยังไม่ได้ใช้จนกว่าคุณจะเปิดใช้", "It stays off until you say yes"))
      case .no(let why): (L("ไฟล์นี้ไม่ใช่แอปของ Oracle Desk", "This is no app for Oracle Desk"), why)
      }
      ZStack {
        T.page.opacity(0.88)
        VStack(spacing: 10) {
          if case .one(_, let p) = what { PackIcon(p.about.icon, p.about.colour(of: p.id), size: 84, ground: T.page).padding(.bottom, 8) }
          Txt(a, OracleKit.Role(24, .semibold, line: 30, thai: 36), T.text); Txt(b, .row, T.text2)
        }.multilineTextAlignment(.center).padding(40)
      }.overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.accent, lineWidth: 2).padding(6)).ignoresSafeArea().allowsHitTesting(false).accessibilityElement(children: .combine)
    }
  }
}
