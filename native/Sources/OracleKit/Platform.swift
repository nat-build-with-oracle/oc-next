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
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(s, forType: .string)
    #else
    UIPasteboard.general.string = s
    #endif
  }
}

@MainActor public enum Motion {
  /// the person asked for less motion
  public static var isLess: Bool {
    #if os(macOS)
    NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    #else
    UIAccessibility.isReduceMotionEnabled
    #endif
  }
}
