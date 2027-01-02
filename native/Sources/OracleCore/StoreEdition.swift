import Foundation

/// The same app as the App Store has it: "Laris Desk", co.laris.desk. Apple takes no "Oracle" in the name of an app that is not theirs, and what does not work yet for a stranger is not in it
public enum StoreEdition {
  public static let isOn = Bundle.main.bundleIdentifier == "co.laris.desk"
  public static let desk = isOn ? "Laris Desk" : "Oracle Desk"
}
