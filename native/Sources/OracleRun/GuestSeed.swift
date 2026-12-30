import Foundation
import OracleCore

extension PluginHost {
  /// for a made-up run: every plugin of this folder that draws by itself is on, with all it wants
  public func seedGuests(from folder: URL) async {
    for d in ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).sorted(by: { $0.path < $1.path }) {
      guard let p = try? Plugin.read(d), p.guest != nil, (try? await add(p, by: "demo-co/kettle-oracle")) != nil else { continue }
      _ = switchOn(p.id, hash: p.hash, granted: Set(p.about.wants.keys))
    }
  }
}
