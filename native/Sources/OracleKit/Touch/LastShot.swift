#if os(iOS)
import OracleCore
import Photos
import UIKit

/// The picture of the screen that was taken last. iPadOS asks the person once whether this app may see their photos, and only when they want one of these; nothing is read before
public enum LastShot {
  public static var isAllowed: Bool { [.authorized, .limited].contains(PHPhotoLibrary.authorizationStatus(for: .readWrite)) }
  /// asks, the first time
  public static func allow() async -> Bool { [.authorized, .limited].contains(await PHPhotoLibrary.requestAuthorization(for: .readWrite)) }
  private static func last() -> PHAsset? {
    let o = PHFetchOptions()
    o.predicate = NSPredicate(format: "(mediaSubtypes & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue)
    o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    o.fetchLimit = 1
    return PHAsset.fetchAssets(with: .image, options: o).firstObject
  }
  /// small, for a button
  @concurrent public static func look() async -> UIImage? {
    guard isAllowed, let a = last() else { return nil }
    let o = PHImageRequestOptions()
    (o.deliveryMode, o.resizeMode, o.isNetworkAccessAllowed) = (.highQualityFormat, .fast, false)
    return await withCheckedContinuation { c in PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: 180, height: 180), contentMode: .aspectFill, options: o) { i, _ in c.resume(returning: i) } }
  }
  /// a copy of it as it is: letters in a JPEG get ragged
  @concurrent public static func file() async -> URL? {
    guard isAllowed, let a = last() else { return nil }
    let o = PHImageRequestOptions()
    (o.deliveryMode, o.isNetworkAccessAllowed) = (.highQualityFormat, true)
    let d: Data? = await withCheckedContinuation { c in PHImageManager.default().requestImageDataAndOrientation(for: a, options: o) { d, _, _, _ in c.resume(returning: d) } }
    guard let d, let i = UIImage(data: d) else { return nil }
    let isPNG = d.starts(with: [0x89, 0x50, 0x4E, 0x47]), name = Attacher.name("screen", isPNG ? "png" : "jpg")
    guard isPNG, d.count < 8_000_000 else { return await Attacher.photo(i, name) }
    let to = FileManager.default.temporaryDirectory.appending(path: "shot-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
    let f = to.appending(path: name)
    return (try? d.write(to: f)) == nil ? nil : f
  }
}
#endif
