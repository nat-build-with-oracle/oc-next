import Foundation
#if os(iOS)
import UIKit
#endif

/// How the rings of those at work move on an iPad: the person says so in the settings. In Low Power Mode, and with less motion, they stand still whatever it says
public enum Turning: String, CaseIterable, Sendable {
  /// they turn smoothly for as long as somebody works, and that is what a ring says. (For two hours they stopped by themselves and turned at 10 pictures a second: "it is at work, so it should turn", Nat, 31 Dec 2026)
  case smooth
  /// fewer pictures, and they rest when nobody has touched the screen for a while, or the device is warm
  case saver
  /// a colour, and nothing that moves
  case still
}
/// When nothing shall move by itself: the person wants it so, or wants to save and the device is warm or nobody has touched it for a while. As long as one ring turns, the
/// system puts the whole screen together anew for each of its pictures: on an iPad that is by far the most of what the page costs (measured on 31 Dec 2026)
@MainActor public final class Calm {
  public static let shared = Calm()
  static let changed = Notification.Name("oc-next calm")
  /// so many seconds after the last touch
  static let after = 30.0
  private(set) var isStill = false
  public var turning = Turning(rawValue: UserDefaults.standard.string(forKey: "turning") ?? "") ?? .smooth {
    didSet { if turning != oldValue { UserDefaults.standard.set(turning.rawValue, forKey: "turning"); isStill = now; NotificationCenter.default.post(name: Self.changed, object: nil) } }
  }
  private var now: Bool { switch turning { case .smooth: false; case .saver: isWarm || isLeft; case .still: true } }
  private var isWarm = false, isLeft = false, timer: Timer?
  private init() {
    #if os(iOS)
    isStill = turning == .still
    warms()
    NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.warms() } }
    waits()
    #endif
  }
  private func warms() { isWarm = ProcessInfo.processInfo.thermalState != .nominal; tells() }
  private func waits() {
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: Self.after, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.isLeft = true; self?.tells() } }
    timer?.tolerance = 5
  }
  /// a finger came down, anywhere
  public func touched() { if isLeft { isLeft = false; tells() }; waits() }
  private func tells() { let now = now; if now != isStill { isStill = now; NotificationCenter.default.post(name: Self.changed, object: nil) } }
}

#if os(iOS)
/// hears every finger of the window and takes none
public final class TouchEar: UIGestureRecognizer {
  public init() { super.init(target: nil, action: nil); (cancelsTouchesInView, delaysTouchesBegan, delaysTouchesEnded) = (false, false, false) }
  public override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent) { Calm.shared.touched(); state = .failed }
  public override func canPrevent(_ g: UIGestureRecognizer) -> Bool { false }
  public override func canBePrevented(by g: UIGestureRecognizer) -> Bool { false }
}
#endif
