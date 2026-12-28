import AppKit
import OracleCore

/// Oracle One, where one talks to a session. It can be asked for a chat since it has an address of its own (`oracle-one://chat/…`); an older one, or
/// none, and the button for it is not there
@MainActor @Observable final class OneApp {
  static let shared = OneApp()
  static let id = "com.buildwithoracle.ocnext.one", scheme = "oracle-one"
  private(set) var canOpen = false
  @ObservationIgnored private var app: URL?
  @ObservationIgnored private var watches: [NSObjectProtocol] = []
  private init() {
    look()
    // it is started, or a newer one takes its place, while this app runs
    for n in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
      watches.append(NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { _ in MainActor.assumeIsolated { OneApp.shared.look() } })
    }
  }
  /// the one that runs, before any other copy on this Mac: two of them would get in each other's way
  private func look() {
    let url = NSRunningApplication.runningApplications(withBundleIdentifier: Self.id).first?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.id)
    let types = url.flatMap { NSDictionary(contentsOf: $0.appending(path: "Contents/Info.plist")) }?["CFBundleURLTypes"] as? [[String: Any]] ?? []
    app = url
    let can = types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains(Self.scheme) == true }
    if canOpen != can { canOpen = can }
  }
  func open(_ chat: ChatID) {
    guard canOpen, let app, let id = chat.addingPercentEncoding(withAllowedCharacters: .alphanumerics), let url = URL(string: "\(Self.scheme)://chat/\(id)?from=oracle-desk") else { return }
    NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
  }
}
