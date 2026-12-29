import Foundation
import Network

/// Whether this device has to save. On a phone's line the radio stays awake for seconds after every bit that comes, so news in bundles costs far less than the same news one by
/// one; and in Low Power Mode the person has said so themselves
public final class Thrift: @unchecked Sendable {
  public static let shared = Thrift()
  private let monitor = NWPathMonitor(), lock = NSLock()
  private var phone = false
  private init() {
    monitor.pathUpdateHandler = { [weak self] p in guard let self else { return }; lock.withLock { self.phone = p.isExpensive || p.isConstrained } }
    monitor.start(queue: .global(qos: .utility))
  }
  /// a phone's line or its hotspot, or one the person wants to be used little
  private var isOnPhone: Bool { lock.withLock { phone } }
  /// for a check: OC_NEXT_THRIFT=on or off, whatever the device says
  private static let told: Bool? = ProcessInfo.processInfo.environment["OC_NEXT_THRIFT"].map { $0 == "on" }
  public var saves: Bool { Self.told ?? (ProcessInfo.processInfo.isLowPowerModeEnabled || isOnPhone) }
  /// so many seconds between two looks of the Mac for this device. nil: every second, as always
  public var pace: Double? { saves ? 4 : nil }
  /// and what is asked for again and again waits so much longer
  public func wait(_ seconds: Double) -> Double { saves ? seconds * 2 : seconds }
}
