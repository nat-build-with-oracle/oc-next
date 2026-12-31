import SwiftUI
#if os(macOS)
import AppKit
public typealias PlatformImage = NSImage
typealias PlatformColor = NSColor
#else
import UIKit
public typealias PlatformImage = UIImage
typealias PlatformColor = UIColor
#endif

extension Image {
  public init(platform i: PlatformImage) {
    #if os(macOS)
    self.init(nsImage: i)
    #else
    self.init(uiImage: i)
    #endif
  }
}

@MainActor public enum Clip {
  public static func copy(_ s: String) {
    #if os(macOS)
    // (what is on it is the person's: a run for a check only says what it would copy)
    if Boot.shared?.isStage == true { print("COPIED \(s)"); return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(s, forType: .string)
    #else
    UIPasteboard.general.string = s
    #endif
  }
}

@MainActor public enum Motion {
  #if os(macOS)
  /// a check wants to see what moves, whatever this Mac is set to
  private static let isAsked = ProcessInfo.processInfo.environment["OC_NEXT_MOTION"] != nil
  /// what a check says that this Mac is set to: the setting itself belongs to the person
  static var pretended: Bool? { didSet { NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: NSWorkspace.shared) } }
  #endif
  /// the person asked for less motion
  public static var isLess: Bool {
    #if os(macOS)
    pretended ?? (!isAsked && NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    #else
    UIAccessibility.isReduceMotionEnabled
    #endif
  }
}
