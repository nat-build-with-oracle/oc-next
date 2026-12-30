import SwiftUI

public enum Lang: String, CaseIterable, Sendable { case th, en }
public enum Look: String, CaseIterable, Sendable { case auto, light, dark }
public enum TextSize: Int, CaseIterable, Sendable { case small, normal, large }

/// what a person sets once. Every app has its own (they are different apps), saved in its defaults.
@MainActor @Observable public final class Prefs {
  public static let shared = Prefs()
  /// false while a screenshot is taken: nothing a scene sets may stay
  @ObservationIgnored var saves = true
  public var lang: Lang { didSet { save("lang", lang.rawValue) } }
  public var look: Look { didSet { save("look", look.rawValue); apply() } }
  public var textSize: TextSize { didSet { save("textSize", textSize.rawValue) } }
  /// tell me when something waits for me / when an answer is ready
  public var tellNeeds: Bool { didSet { save("tellNeeds", tellNeeds) } }
  public var tellAnswers: Bool { didSet { save("tellAnswers", tellAnswers) } }
  public var sound: Bool { didSet { save("sound", sound) } }

  init() {
    let d = UserDefaults.standard
    // until somebody picks one, the language of the device
    lang = Lang(rawValue: d.string(forKey: "lang") ?? "") ?? (Locale.preferredLanguages.first?.hasPrefix("th") == true ? .th : .en)
    look = Look(rawValue: d.string(forKey: "look") ?? "") ?? .auto
    textSize = (d.object(forKey: "textSize") as? Int).flatMap(TextSize.init) ?? .normal
    tellNeeds = d.object(forKey: "tellNeeds") as? Bool ?? true
    tellAnswers = d.object(forKey: "tellAnswers") as? Bool ?? true
    sound = d.object(forKey: "sound") as? Bool ?? false
  }
  /// for a program that draws one picture and ends: nothing of it is kept
  public func speak(_ l: Lang) { saves = false; lang = l }
  private func save(_ key: String, _ value: Any) { if saves { UserDefaults.standard.set(value, forKey: key) } }
  func apply() {
    #if os(macOS)
    switch look {
    case .auto: NSApp.appearance = nil
    case .light: NSApp.appearance = NSAppearance(named: .aqua)
    case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
    }
    #else
    // on the windows, not with preferredColorScheme: sheets and menus follow too
    let style: UIUserInterfaceStyle = look == .light ? .light : look == .dark ? .dark : .unspecified
    for s in UIApplication.shared.connectedScenes { (s as? UIWindowScene)?.windows.forEach { $0.overrideUserInterfaceStyle = style } }
    #endif
  }
  /// small, normal, large: what to add to a font size
  public var step: CGFloat { textSize == .small ? -1 : textSize == .large ? 2 : 0 }
}

/// the words in the person's language. A view that calls it is drawn again when the language changes.
@MainActor public func L(_ th: String, _ en: String) -> String { Prefs.shared.lang == .th ? th : en }

extension String {
  /// has Thai letters: its lines need more room for the marks above and below
  public var isThai: Bool { unicodeScalars.contains { (0x0E00...0x0E7F).contains($0.value) } }
}
