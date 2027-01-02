import OracleCore
import OracleGlance
import OracleKit
import SwiftUI
import WidgetKit

// What the app of one oracle writes down for its widget (Sources/OracleGlance): who waits, who works, what is open. As soon as one of its places is in another state, and else every ten minutes.

extension Desk {
  /// the letters nobody has read, as the page Home counts them
  private func unread(_ h: OracleHome) -> Int? { guard h.hasFolder else { return nil }; let r = Desk.homeRead(ownPlaces.first.map(soul) ?? Solo.id ?? ""); return h.inbox.count { $0.at > r.from && !r.read.contains($0.path) } }
  func glance(_ h: OracleHome?) -> GlanceNote {
    let board = reach.board, all = ownPlaces
    return GlanceNote(name: Solo.name ?? "", at: .now, isThai: Prefs.shared.lang == .th, places: all.map { s in
      let awake: GlanceNote.Mood = switch Mood(s) { case .needs: .needs; case .works: .works; case .done: .done; case .free: .free }
      return GlanceNote.Place(title: [s.title, s.name ?? "", Solo.name ?? ""].first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? "", mood: s.isAsleep ? .asleep : awake, computer: board.accounts.first { $0.account == s.account }?.host ?? s.host)
    }, pulls: h.flatMap { $0.trouble == nil && $0.repo != nil ? $0.work.count(where: \.isPull) : nil }, issues: h.flatMap { $0.trouble == nil && $0.repo != nil ? $0.work.count { !$0.isPull } : nil }, inbox: h.flatMap(unread))
  }
  /// changes when there is something new to tell
  var glanceKey: String { ownPlaces.map { "\($0.id) \($0.isAsleep ? "z" : $0.status) \($0.title)" }.joined(separator: "\n") }
}

struct TellsWidget: ViewModifier {
  let desk: Desk
  @State private var home: (at: Date, it: OracleHome)?
  @State private var told: GlanceNote?
  func body(content: Content) -> some View {
    content.task(id: desk.glanceKey) {
      guard Solo.isOn, let id = Solo.id, let folder = place(id) else { return }
      // (who changes twice in a moment is told of once; and a computer that has not answered yet is no news)
      try? await Task.sleep(for: .seconds(1.5))
      while !Task.isCancelled {
        if !(desk.reach.board.isAsking && desk.ownPlaces.isEmpty) {
          if home.map({ $0.at.timeIntervalSinceNow < -590 }) ?? true, let s = desk.ownPlaces.first(where: { !$0.isAsleep }) ?? desk.ownPlaces.first, let h = try? await desk.reach.home(s.id) { home = (.now, h) }
          if Task.isCancelled { return }
          let g = desk.glance(home?.it), isNew = told.map { !$0.says(g) } ?? true
          if isNew { face(folder) }
          if (try? g.write(folder)) != nil, isNew || told.map({ $0.at.timeIntervalSinceNow < -590 }) ?? true { told = g; if !Boot.shared.isStage, !Boot.shared.store.isDemo || CommandLine.arguments.contains("--tells-widget") { WidgetCenter.shared.reloadAllTimelines() } }
        }
        try? await Task.sleep(for: .seconds(600))
      }
    }
  }
  /// (a check has a folder of its own)
  private func place(_ id: String) -> URL? {
    if let d = ProcessInfo.processInfo.environment["OC_NEXT_DATA"] { return URL(fileURLWithPath: d).appending(path: "glance") }
    // (ios/Walk/WidgetWalk.swift puts the widget of a made-up oracle on a Home Screen)
    if CommandLine.arguments.contains("--tells-widget") { return GlanceNote.folder(id) }
    return Boot.shared.isStage || Boot.shared.store.isDemo ? nil : GlanceNote.folder(id)
  }
  /// its face, small: the widget gets little memory
  private func face(_ folder: URL) {
    guard let soul = desk.reach.board.souls.first(where: { Solo.isMine($0.id) }), let u = soul.face(desk.reach.board).image, let s = CGImageSourceCreateWithURL(u as CFURL, nil),
          let small = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 96] as CFDictionary) else { return }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    guard let d = CGImageDestinationCreateWithURL(GlanceNote.face(folder) as CFURL, "public.png" as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(d, small, nil); CGImageDestinationFinalize(d)
  }
}
