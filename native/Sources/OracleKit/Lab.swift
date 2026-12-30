import Foundation

/// Oracle Desk Lab: a second Oracle Desk beside the first, in which what is new is tried while the one a person knows stays as it is. The same program with a bundle id of its own
/// (…desk.lab), and so with a window, an address and a socket of its own. Everything else is shared: Oracle One, the pins, the notes
public enum Lab {
  public static let isOn = Bundle.main.bundleIdentifier?.hasSuffix(".lab") == true
  /// "desk", or "desk-lab"
  public static let desk = isOn ? "desk-lab" : "desk"
}
