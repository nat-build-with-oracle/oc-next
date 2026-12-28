#if os(iOS)
import OracleCore
import QuickLook
import SwiftUI
import UIKit
import UserNotifications

extension View {
  /// a pointer's hand and thin scrollers belong to the Mac; shared parts may still ask for them
  public func hand() -> some View { self }
  public func thinScrollers() -> some View { self }
  public func dragsWindow() -> some View { self }
}

/// how much room a view has. Asked of the view itself, never of the device: an iPad in Split View, a folded iPhone Duo and a
/// small phone are all simply narrow.
public enum Room: Sendable { case narrow, wide
  public static func of(_ width: CGFloat) -> Room { width < 620 ? .narrow : .wide }
}

extension View {
  /// lines an eye can follow: on a wide screen the words and the text field keep to the middle
  public func readingWidth(_ most: CGFloat = 720) -> some View { frame(maxWidth: most).frame(maxWidth: .infinity) }
}

/// the line to purrbot is broken: what to say in one line, and the one button that helps. nil while all is well.
/// Shown on top of the list, so that it is seen before anything is written.
@MainActor public struct LineTrouble {
  public let words: String, button: String, symbol: String, run: () -> Void
  public static func now(_ store: OracleStore) -> LineTrouble? {
    guard case .offline(let why) = store.connection else { return nil }
    if why == PurrError.unpaired {
      return LineTrouble(words: L("\(name) ไม่รู้จักเครื่องนี้แล้ว", "\(name) does not know this device any more"), button: L("จับคู่ใหม่", "Pair again"), symbol: "qrcode.viewfinder") { Boot.shared.pairAgain() }
    }
    let (words, symbol) = switch why {
    case PurrError.shut: (L("Oracle One ปิดอยู่บน \(name) เปิดไว้แล้วจะต่อเอง", "Oracle One is not open on \(name). Open it there, and this connects by itself."), "macwindow")
    case PurrError.noTailnet: (L("Tailscale ปิดอยู่บน \(UIDevice.current.model) นี้ เปิดแล้วจะต่อเอง", "Tailscale is off on this \(UIDevice.current.model). Turn it on, and this connects by itself."), "network.slash")
    default: (L("ต่อ \(name) ไม่ติด กำลังลองใหม่ให้เอง", "No connection to \(name). It keeps trying."), "wifi.slash")
    }
    return LineTrouble(words: words, button: L("ลองตอนนี้", "Try now"), symbol: symbol) { store.reconnect() }
  }
  /// the computer, by the name a person knows
  private static var name: String { Boot.shared.server?.name ?? "purrbot" }
}

/// Whether iOS lets the app speak up. `trouble` is for the settings: nil while notifications may come, else why not, and the
/// one button that helps. Look again whenever the settings are seen: `.task(id: scenePhase) { await Notices.shared.look() }`
@MainActor @Observable public final class Notices {
  public static let shared = Notices()
  private var leave: UNAuthorizationStatus?
  public var trouble: LineTrouble? {
    switch leave {
    case .notDetermined: LineTrouble(words: L("แอปนี้ยังไม่ได้ขออนุญาตแจ้งเตือน", "This app has not asked yet whether it may notify you"), button: L("เปิดการแจ้งเตือน", "Turn on"), symbol: "bell.badge") { self.ask() }
    case .denied: LineTrouble(words: L("iOS ยังไม่ให้แอปนี้แจ้งเตือน", "iOS does not let this app notify you"), button: L("เปิดการตั้งค่าของ iOS", "Open the iOS settings"), symbol: "bell.slash") {
        if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) }
      }
    default: nil
    }
  }
  public func look() async { leave = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
  /// iOS shows its question once in the life of an app
  private func ask() { Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: Notifier.kinds); await look() } }
  func askWithFirstMessage() {
    guard !Boot.shared.isStage, !Boot.shared.isDemo else { return }
    Task {
      await look()
      guard leave == .notDetermined else { return }
      // the message is seen going out first
      try? await Task.sleep(for: .seconds(1.2))
      ask()
    }
  }
}

/// text of a message to pick words from: a bubble's own text can only be copied whole on a phone
public struct SelectText: UIViewRepresentable {
  let text: String, size: CGFloat
  public init(_ text: String, size: CGFloat = 17) { self.text = text; self.size = size }
  public func makeUIView(context: Context) -> UITextView {
    let v = UITextView()
    v.isEditable = false
    v.backgroundColor = .clear
    v.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 24, right: 16)
    v.adjustsFontForContentSizeCategory = true
    fill(v)
    return v
  }
  public func updateUIView(_ v: UITextView, context: Context) { if v.attributedText.string != text { fill(v) } }
  private func fill(_ v: UITextView) {
    // Thai has marks above and below its letters: the font's own line height is too tight for them
    let p = NSMutableParagraphStyle()
    p.lineSpacing = size * 0.3
    v.attributedText = NSAttributedString(string: text, attributes: [.font: UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: size)), .foregroundColor: UIColor.label, .paragraphStyle: p])
  }
}

/// where a tap or a check finds a control, the same name in all three looks (ios/Walk finds them by these)
public enum Mark: String, Sendable {
  case list, chat, composer, send, stop, attach, back, search, newChat, newTopic, details, needs, tasks, settings, connect, address, demo, readAll, allow, allowAlways, deny, denySend, newest, model, close
}
extension View {
  @ViewBuilder public func mark(_ m: Mark) -> some View {
    // Escape on an iPad's keyboard closes what is on top
    if m == .close { accessibilityIdentifier(m.rawValue).keyboardShortcut(.cancelAction) } else { accessibilityIdentifier(m.rawValue) }
  }
  /// a finger needs 44 points, also where the picture is smaller
  public func touchable(_ side: CGFloat = 44) -> some View { frame(minWidth: side, minHeight: side).contentShape(Rectangle()) }
}
#endif
