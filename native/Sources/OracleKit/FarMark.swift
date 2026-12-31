import Foundation
import Observation

/// Whether the Mac lets this device say yes (YesKey.swift), as far as is known here: it decides only what a button is called. The Mac asks for the signature each time
@MainActor @Observable public final class FarMark {
  public static let shared = FarMark()
  public var isBound = UserDefaults.standard.bool(forKey: "yes.bound") { didSet { UserDefaults.standard.set(isBound, forKey: "yes.bound") } }
}
