import OracleCore
import SwiftUI

/// The other app beside this one: Oracle One from Oracle Desk, and Oracle Desk from Oracle One. Each can be asked for a chat since it has an address of its own
/// (`oracle-one://chat/…`); an older one, or none, and the button for it is not there
@MainActor @Observable public final class Sister {
  public static let one = Sister("one", from: Lab.desk), desk = Sister("desk", from: "one")
  /// its sign on a button
  public static let deskSymbol = "chart.bar.fill"
  private let scheme: String, id: String, from: String
  public private(set) var canOpen = false
  @ObservationIgnored private var watches: [NSObjectProtocol] = []
  private init(_ name: String, from: String) {
    (scheme, id, self.from) = ("oracle-" + name, "com.buildwithoracle.ocnext." + name, "oracle-" + from)
    look()
    #if os(macOS)
    // it is started, or a newer one takes its place, while this app runs
    for n in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
      watches.append(NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.look() } })
    }
    #else
    // it may have been put on the iPad, or taken away, while this app lay behind
    watches.append(NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.look() } })
    #endif
  }
  /// nil: as it was left
  public func open(_ chat: ChatID? = nil) {
    let way = chat.flatMap { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) }.map { "chat/\($0)?from=\(from)" } ?? ""
    guard canOpen, let url = URL(string: "\(scheme)://\(way)") else { return }
    #if os(macOS)
    // (a run for a check only says what it would open: the other app is the person's)
    if Boot.shared.isStage { print("OPENED \(url)"); return }
    guard let app else { return }
    NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    #else
    UIApplication.shared.open(url)
    #endif
  }
  #if os(macOS)
  @ObservationIgnored private var app: URL?
  /// the one that runs, before any other copy on this Mac: two of them would get in each other's way
  private func look() {
    // (and to a check it is there, whatever is on this Mac)
    if Boot.shared.isStage { if !canOpen { canOpen = true }; return }
    let url = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    let types = url.flatMap { NSDictionary(contentsOf: $0.appending(path: "Contents/Info.plist")) }?["CFBundleURLTypes"] as? [[String: Any]] ?? []
    app = url
    let can = types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains(scheme) == true }
    if canOpen != can { canOpen = can }
  }
  #else
  /// (made-up sessions are in no other app)
  private func look() { let can = !Boot.shared.isDemo && UIApplication.shared.canOpenURL(URL(string: scheme + "://chat")!); if canOpen != can { canOpen = can } }
  #endif
}
