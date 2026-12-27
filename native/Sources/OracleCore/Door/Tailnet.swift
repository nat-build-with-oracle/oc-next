#if os(macOS)
import Foundation

/// Tailscale on this Mac: under which name the person's other devices know it, and https for one port, for that network alone (never `funnel`)
public enum Tailnet {
  private static var tool: URL? { ["/usr/local/bin/tailscale", "/opt/homebrew/bin/tailscale", "/Applications/Tailscale.app/Contents/MacOS/Tailscale"].first { FileManager.default.isExecutableFile(atPath: $0) }.map { URL(fileURLWithPath: $0) } }
  public static var isThere: Bool { tool != nil }
  private static func run(_ words: [String], wait: Double = 15) async throws -> Data {
    guard let tool else { throw PurrError(status: 0, message: "Tailscale is not installed") }
    return try await withCheckedThrowingContinuation { k in
      DispatchQueue.global().async {
        let p = Process(), out = Pipe(), err = Pipe()
        (p.executableURL, p.arguments, p.standardInput, p.standardOutput, p.standardError) = (tool, words, FileHandle.nullDevice, out, err)
        do { try p.run() } catch { return k.resume(throwing: error) }
        // it waits for somebody to click a link when https is not allowed yet in this network
        let late = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + wait, execute: late)
        let d = (try? out.fileHandleForReading.readToEnd()) ?? Data(), e = (try? err.fileHandleForReading.readToEnd()) ?? Data()
        p.waitUntilExit()
        late.cancel()
        guard p.terminationStatus == 0 else {
          let said = String(decoding: e + d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
          return k.resume(throwing: PurrError(status: Int(p.terminationStatus), message: said.isEmpty ? "tailscale: \(p.terminationStatus)" : String(said.prefix(300))))
        }
        k.resume(returning: d)
      }
    }
  }
  private struct Status: Decodable { var BackendState: String?; var `Self`: Me?; struct Me: Decodable { var DNSName: String? } }
  /// "mac.tail1234.ts.net"
  public static func name() async throws -> String {
    let s = try JSONDecoder().decode(Status.self, from: await run(["status", "--json", "--peers=false"]))
    guard s.BackendState == "Running", let n = s.`Self`?.DNSName, n.contains(".") else { throw PurrError(status: 0, message: "Tailscale is off") }
    return n.hasSuffix(".") ? String(n.dropLast()) : n
  }
  /// the same once more changes nothing
  public static func serve(_ port: UInt16, to local: UInt16) async throws { _ = try await run(["serve", "--bg", "--https=\(port)", "http://127.0.0.1:\(local)"], wait: 25) }
  public static func stop(_ port: UInt16) async { _ = try? await run(["serve", "--https=\(port)", "off"]) }
}
#endif
