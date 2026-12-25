#if os(iOS)
import OracleCore
import QuickLook
import SwiftUI
import UIKit

extension View {
  /// a pointer's hand and thin scrollers belong to the Mac; shared parts may still ask for them
  public func hand() -> some View { self }
  public func thinScrollers() -> some View { self }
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
    return LineTrouble(words: L("ต่อ \(name) ไม่ติด กำลังลองใหม่ให้เอง", "No connection to \(name). It keeps trying."), button: L("ลองตอนนี้", "Try now"), symbol: "wifi.slash") { store.reconnect() }
  }
  /// the computer, by the name a person knows
  private static var name: String { Boot.shared.server?.name ?? "purrbot" }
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
    v.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: size))
    v.textColor = .label
    return v
  }
  public func updateUIView(_ v: UITextView, context: Context) { if v.text != text { v.text = text } }
}

/// where a tap or a check finds a control, the same name in all three looks (ios/Walk finds them by these)
public enum Mark: String, Sendable {
  case list, chat, composer, send, stop, attach, back, search, newChat, newTopic, details, needs, tasks, settings, connect, address, demo, readAll, allow, allowAlways, deny, denySend, newest, model, close
}
extension View {
  public func mark(_ m: Mark) -> some View { accessibilityIdentifier(m.rawValue) }
  /// a finger needs 44 points, also where the picture is smaller
  public func touchable(_ side: CGFloat = 44) -> some View { frame(minWidth: side, minHeight: side).contentShape(Rectangle()) }
}
#endif
