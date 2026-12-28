import OracleCore
import OracleKit
import SwiftUI

/// Oracle One on this iPad, where one talks to a session: it opens a chat by its address
@MainActor @Observable final class OneApp {
  static let shared = OneApp()
  private(set) var canOpen = false
  @ObservationIgnored private var watch: NSObjectProtocol?
  private init() {
    look()
    // it may have been put on the iPad, or taken away, while this app lay behind
    watch = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { OneApp.shared.look() } }
  }
  /// (made-up sessions are in no other app)
  private func look() { let can = !Boot.shared.isDemo && UIApplication.shared.canOpenURL(URL(string: "oracle-one://chat")!); if canOpen != can { canOpen = can } }
  func open(_ chat: ChatID) {
    guard canOpen, let id = chat.addingPercentEncoding(withAllowedCharacters: .alphanumerics), let url = URL(string: "oracle-one://chat/\(id)?from=oracle-desk") else { return }
    UIApplication.shared.open(url)
  }
}
