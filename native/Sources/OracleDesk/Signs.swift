import OracleKit
import SwiftUI

/// The icons one can choose from: the kitten who calls (icons/art), and the older mark in six colours (scripts/icon.swift, scripts/icons.sh signs). On an iPhone and an iPad the system keeps the choice and shows the icon
/// everywhere, darker or tinted as the home screen is. On a Mac the app puts it into the Dock itself, and only while it runs: its own file stays as it was signed
enum Sign: String, CaseIterable, Identifiable {
  case kitten, gold, night, teal, violet, paper, grey
  var id: Self { self }
  @MainActor var words: String {
    switch self { case .kitten: L("แมว", "Kitten"); case .gold: L("ทอง", "Gold"); case .night: L("กลางคืน", "Night"); case .teal: L("เขียวน้ำ", "Teal"); case .violet: L("ม่วง", "Violet"); case .paper: L("กระดาษ", "Paper"); case .grey: L("เทา", "Grey") }
  }
}

@MainActor @Observable final class Signs {
  static let shared = Signs()
  /// the one this app has by itself
  let own: Sign
  private(set) var now: Sign
  /// why it did not change
  private(set) var trouble: String?

  #if os(iOS)
  /// what the icon is called in the app (ios/Icons); kitten and night are the own ones of Oracle Desk and of the Lab
  private static func name(_ s: Sign) -> String { switch s { case .kitten: "AppIcon"; case .night: "AppIconLab"; default: "AppIcon" + s.rawValue.capitalized } }
  private init() {
    let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any], first = (icons?["CFBundlePrimaryIcon"] as? [String: Any])?["CFBundleIconName"] as? String
    let own = Sign.allCases.first { Self.name($0) == first } ?? .kitten
    self.own = own
    now = UIApplication.shared.alternateIconName.flatMap { n in Sign.allCases.first { Self.name($0) == n } } ?? own
  }
  var canChange: Bool { UIApplication.shared.supportsAlternateIcons }
  func picture(_ s: Sign) -> Image? { Image("sign-" + s.rawValue) }
  func wear(_ s: Sign) {
    guard s != now else { return }
    let was = now
    (now, trouble) = (s, nil)
    // (iOS says itself that the icon is another one now)
    Task { do { try await UIApplication.shared.setAlternateIconName(s == own ? nil : Self.name(s)) } catch { (now, trouble) = (was, error.localizedDescription) } }
  }
  #else
  private init() {
    own = .kitten
    now = UserDefaults.standard.string(forKey: "sign").flatMap(Sign.init) ?? own
  }
  private static func file(_ s: Sign) -> NSImage? { Bundle.main.url(forResource: s.rawValue, withExtension: "png", subdirectory: "signs").flatMap { NSImage(contentsOf: $0) } }
  /// (a bare program, as the checks run it, has no pictures with it)
  var canChange: Bool { Self.file(own) != nil }
  func picture(_ s: Sign) -> Image? { Self.file(s).map(Image.init(nsImage:)) }
  func wear(_ s: Sign) {
    now = s
    // (nothing that a run for a picture presses stays)
    if !Boot.shared.isStage { UserDefaults.standard.set(s == own ? nil : s.rawValue, forKey: "sign") }
    show()
  }
  /// once at the start, and after a choice
  func show() { NSApp.applicationIconImage = now == own ? nil : Self.file(now) }
  #endif
}

/// seven small icons in a row, as they stand on the home screen or in the Dock
struct SignPicker: View {
  private let signs = Signs.shared
  #if os(iOS)
  private static let size: CGFloat = 60, least: CGFloat = 76
  #else
  private static let size: CGFloat = 52, least: CGFloat = 58
  #endif
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.least), spacing: 8)], spacing: 12) { ForEach(Sign.allCases) { one($0) } }
      if let t = signs.trouble { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true) }
    }
  }
  private func one(_ s: Sign) -> some View {
    let on = signs.now == s
    return Button { signs.wear(s) } label: {
      VStack(spacing: 6) {
        face(s).frame(width: Self.size, height: Self.size)
        Txt(s.words, .small.weight(on ? .semibold : .regular), on ? T.text : T.text2).lineLimit(1).fixedSize()
          .padding(.horizontal, 8).padding(.vertical, 2).background(T.ink(on ? 0.1 : 0), in: .capsule)
      }.frame(maxWidth: .infinity).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().accessibilityLabel(L("ไอคอน \(s.words)", "Icon: \(s.words)")).accessibilityAddTraits(on ? .isSelected : [])
  }
  @ViewBuilder private func face(_ s: Sign) -> some View {
    let on = signs.now == s
    #if os(iOS)
    // (the corner of an icon is a little more than a fifth of it)
    let shape = RoundedRectangle(cornerRadius: Self.size * 0.225, style: .continuous)
    signs.picture(s)?.resizable().clipShape(shape).overlay(shape.strokeBorder(T.ink(0.12), lineWidth: 0.5))
      .overlay { if on { RoundedRectangle(cornerRadius: Self.size * 0.225 + 5, style: .continuous).strokeBorder(T.accent, lineWidth: 2.5).padding(-5) } }
    #else
    // (the picture has its own shadow and edge round it, as in the Dock)
    signs.picture(s)?.resizable().overlay { if on { RoundedRectangle(cornerRadius: Self.size * 0.2, style: .continuous).strokeBorder(T.accent, lineWidth: 2).padding(1) } }
    #endif
  }
}
