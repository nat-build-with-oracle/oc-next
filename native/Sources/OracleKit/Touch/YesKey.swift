#if os(iOS)
import CryptoKit
import Foundation
import LocalAuthentication
import OracleCore
import Observation
import Security

/// This device's half of a yes: a key that was made in its chip, never leaves it, and signs only after a finger or a face. Not after the device's code: whoever knows that one is not the person.
/// Another finger or face added in the settings ends it (biometryCurrentSet), and the Mac has to allow the device anew.
public enum YesKey {
  public enum No: Error, Equatable { case nothingHere, cancelled, locked, gone, other(String) }
  private static var place: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "yes-key", kSecAttrAccount: Bundle.main.bundleIdentifier ?? "desk"] }
  private static func blob() -> Data? {
    var out: CFTypeRef?
    guard SecItemCopyMatching(place.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 } as CFDictionary, &out) == errSecSuccess else { return nil }
    return out as? Data
  }
  public static func forget() { SecItemDelete(place as CFDictionary) }
  /// Touch ID or Face ID, whichever this device has. nil: it has none that is set up
  public static var kind: LABiometryType? { let c = LAContext(); return c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) ? c.biometryType : nil }
  /// the open half, of a key that is made now when there is none
  public static func open() throws -> Data {
    if let b = blob(), let k = try? SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: b) { return k.publicKey.derRepresentation }
    guard kind != nil, SecureEnclave.isAvailable else { throw No.nothingHere }
    var e: Unmanaged<CFError>?
    // (a simulator has no code to unlock it, and refuses a key that asks for a face; the look for the face itself, in `sign`, is there, too)
    #if targetEnvironment(simulator)
    let how: SecAccessControlCreateFlags = .privateKeyUsage
    #else
    let how: SecAccessControlCreateFlags = [.privateKeyUsage, .biometryCurrentSet]
    #endif
    guard let a = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, how, &e) else { throw No.nothingHere }
    let k = try SecureEnclave.P256.Signing.PrivateKey(accessControl: a)
    forget()
    let r = SecItemAdd(place.merging([kSecValueData: k.dataRepresentation, kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]) { $1 } as CFDictionary, nil)
    guard r == errSecSuccess else { throw No.other("Keychain \(r)") }
    return k.publicKey.derRepresentation
  }
  public static var id: String? { (try? open()).map(FarHand.id) }
  /// why: the line under the finger's sign. One look or one touch for one signature
  public static func sign(_ d: Data, why: String) async throws -> Data {
    guard let b = blob() else { throw No.gone }
    let c = LAContext()
    (c.localizedFallbackTitle, c.touchIDAuthenticationAllowableReuseDuration) = ("", 0)
    do { _ = try await c.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: why) } catch let e as LAError {
      switch e.code {
      case .userCancel, .systemCancel, .appCancel, .userFallback, .authenticationFailed: throw No.cancelled
      case .biometryLockout: throw No.locked
      case .biometryNotEnrolled, .biometryNotAvailable, .passcodeNotSet: throw No.nothingHere
      default: throw No.other(e.localizedDescription)
      }
    }
    // (off the main thread: the chip takes its time)
    return try await Task.detached {
      guard let k = try? SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: b, authenticationContext: c), let s = try? k.signature(for: d) else { throw No.gone }
      return s.derRepresentation
    }.value
  }
}
#endif
