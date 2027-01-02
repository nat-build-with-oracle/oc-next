#if os(iOS)
import AVFoundation
import OracleCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Pictures and files on their way into a message. Reading them never holds up the screen: a photo may first have to come
/// out of iCloud. A file of another app may be read only for a moment, so each becomes a copy of our own.
/// a file as it goes along with a message: an iPhone's HEIC becomes a picture that a model reads
public func readied(_ f: URL) async -> URL? { await Attacher.file(f) }
enum Attacher {
  private static func room() -> URL { let d = FileManager.default.temporaryDirectory.appending(path: "attach-\(UUID().uuidString)"); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); return d }
  /// "photo 2026-12-26 14.05.09.jpg", the next one of the same moment with a 2
  static func name(_ what: String, _ ending: String, _ n: Int = 0) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd HH.mm.ss"
    return "\(what) \(f.string(from: .now))\(n > 0 ? " \(n + 1)" : "").\(ending)"
  }
  /// a photo as a JPEG no longer than 2048 points: what a model reads, and quick over a phone's line
  private static func small(_ i: UIImage, _ name: String) -> URL? {
    let long = max(i.size.width, i.size.height) * i.scale, k = min(1, 2048 / max(1, long))
    let size = CGSize(width: (i.size.width * i.scale * k).rounded(), height: (i.size.height * i.scale * k).rounded())
    let f = UIGraphicsImageRendererFormat()
    f.scale = 1
    f.opaque = true
    let small = UIGraphicsImageRenderer(size: size, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: size)) }
    let to = room().appending(path: (name as NSString).deletingPathExtension + ".jpg")
    guard let d = small.jpegData(compressionQuality: 0.85), (try? d.write(to: to)) != nil else { return nil }
    return to
  }
  /// a copy, and of a picture that no model reads (an iPhone's HEIC) one that it does
  private static func copy(_ f: URL) -> URL? {
    if let t = UTType(filenameExtension: f.pathExtension), t.conforms(to: .image), ![.png, .jpeg, .gif, .webP].contains(where: { t.conforms(to: $0) }), let i = UIImage(contentsOfFile: f.path) { return small(i, f.lastPathComponent) }
    let to = room().appending(path: f.lastPathComponent)
    return (try? FileManager.default.copyItem(at: f, to: to)) == nil ? nil : to
  }

  @concurrent static func photo(_ i: UIImage, _ name: String) async -> URL? { small(i, name) }
  @concurrent static func photo(_ p: PhotosPickerItem, _ name: String) async -> URL? {
    guard let d = try? await p.loadTransferable(type: Data.self) else { return nil }
    guard name.hasSuffix(".png"), d.count < 8_000_000 else { return UIImage(data: d).flatMap { small($0, name) } }
    let to = room().appending(path: name)
    return (try? d.write(to: to)) == nil ? nil : to
  }
  /// A video, or a recording of the screen: as it is when it is light enough to be sent (20 MB), else made smaller, as little as it takes. Where it was taken stays with the person
  @concurrent static func video(_ p: PhotosPickerItem, _ name: String) async -> URL? {
    guard let m = try? await p.loadTransferable(type: Movie.self) else { return nil }
    defer { try? FileManager.default.removeItem(at: m.at) }
    let film = AVURLAsset(url: m.at), most = 19 << 20
    func size(_ u: URL) -> Int { (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? .max }
    var last: URL?
    for way in [AVAssetExportPresetPassthrough, AVAssetExportPreset1920x1080, AVAssetExportPreset1280x720, AVAssetExportPreset960x540, AVAssetExportPresetLowQuality] {
      if way == AVAssetExportPresetPassthrough, size(m.at) > most { continue }
      guard let out = AVAssetExportSession(asset: film, presetName: way) else { continue }
      let to = room().appending(path: name)
      (out.shouldOptimizeForNetworkUse, out.metadataItemFilter) = (true, .forSharing())
      guard (try? await out.export(to: to, as: .mp4)) != nil else { continue }
      if size(to) <= most { return to }
      last = to
    }
    // (longer than what fits: the message says so)
    return last
  }
  private struct Movie: Transferable {
    let at: URL
    static var transferRepresentation: some TransferRepresentation {
      FileRepresentation(importedContentType: .movie) { r in
        let to = Attacher.room().appending(path: r.file.lastPathComponent)
        try FileManager.default.copyItem(at: r.file, to: to)
        return Movie(at: to)
      }
    }
  }
  @concurrent static func file(_ f: URL) async -> URL? {
    let open = f.startAccessingSecurityScopedResource()
    defer { if open { f.stopAccessingSecurityScopedResource() } }
    return copy(f)
  }

  /// the type under which it is a file. nil: words out of a page, or a link; they belong into the text field. A text that is a
  /// file has a name, or an address on the disk
  static func file(_ types: [String], named: Bool) -> String? {
    let all = types.compactMap { UTType($0) }, solid = all.filter { $0.conforms(to: .data) && !$0.conforms(to: .url) }
    let onDisk = all.contains { $0.conforms(to: .fileURL) }, isLink = all.contains { $0.conforms(to: .url) }
    if !onDisk, isLink || !named, solid.contains(where: { $0.conforms(to: .text) }) { return nil }
    return solid.first?.identifier
  }
  static func file(_ p: NSItemProvider) -> String? { file(p.registeredTypeIdentifiers, named: p.suggestedName != nil) }
  /// what was dropped or pasted: each file is handed on as soon as it is here. False: there was none
  @MainActor static func take(_ all: [NSItemProvider], _ then: @escaping @MainActor ([URL]) -> Void) -> Bool {
    var found = false
    for p in all {
      guard let type = file(p) else { continue }
      found = true
      p.loadFileRepresentation(forTypeIdentifier: type) { f, _ in if let f, let mine = copy(f) { Task { @MainActor in then([mine]) } } }
    }
    return found
  }
}

/// files held over a view. Dragged words are not for it: no "drop here" for them
struct FileDrop: DropDelegate {
  @Binding var over: Bool
  let then: @MainActor ([URL]) -> Void
  func validateDrop(info: DropInfo) -> Bool { info.itemProviders(for: [.item]).contains { Attacher.file($0) != nil } }
  func dropEntered(info: DropInfo) { over = true }
  func dropExited(info: DropInfo) { over = false }
  func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .copy) }
  func performDrop(info: DropInfo) -> Bool { over = false; return Attacher.take(info.itemProviders(for: [.item]), then) }
}

/// the "+" beside the text field: camera, photos, files. The label is the look's.
public struct AttachMenu<Mark: View>: View {
  public typealias Fetch = @Sendable () async -> URL?
  let add: (String, @escaping Fetch) -> Void, done: () -> Void, sent: (() -> Void)?, mark: Mark
  @State private var photos = false
  @State private var files = false
  @State private var camera = false
  @State private var records = false
  @State private var picked: [PhotosPickerItem] = []
  /// to the chat it was picked for, whatever is open when it is here
  public init(_ nav: Nav, @ViewBuilder label: () -> Mark) { self.init(add: { name, fetch in if let c = nav.chat { nav.store.attach(name, to: c, from: fetch) } }, done: { nav.focus.take() }, label: label) }
  /// add: a file under this name, which may still have to come here. done: all that was picked is handed on. sent: opens the pictures that were sent before, where there is such a page
  public init(add: @escaping (String, @escaping Fetch) -> Void, done: @escaping () -> Void, sent: (() -> Void)? = nil, @ViewBuilder label: () -> Mark) { self.add = add; self.done = done; self.sent = sent; mark = label() }
  public var body: some View {
    Menu {
      if UIImagePickerController.isSourceTypeAvailable(.camera) { Button(L("ถ่ายรูป", "Take a photo"), systemImage: "camera") { camera = true } }
      Button(L("รูปและวิดีโอ", "Photos and videos"), systemImage: "photo.on.rectangle") { photos = true }
      if let sent { Button(L("รูปและไฟล์ที่ส่งไปแล้ว", "Sent before"), systemImage: "clock.arrow.circlepath", action: sent) }
      Button(L("ไฟล์", "Files"), systemImage: "folder") { files = true }
      Button(L("อัดเสียง", "Record your voice"), systemImage: "mic") { records = true }
    } label: { mark }
    .mark(OracleKit.Mark.attach).accessibilityLabel(L("แนบรูปหรือไฟล์", "Attach a picture or a file"))
    .photosPicker(isPresented: $photos, selection: $picked, maxSelectionCount: 10, matching: .any(of: [.images, .videos]), preferredItemEncoding: .compatible)
    .onChange(of: picked) {
      let all = picked
      guard !all.isEmpty else { return }
      picked = []
      for (n, p) in all.enumerated() {
        if p.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) { let name = Attacher.name("video", "mp4", n); add(name) { await Attacher.video(p, name) }; continue }
        // a screenshot stays as it is: letters in a JPEG get ragged
        let name = p.supportedContentTypes.contains(.png) ? Attacher.name("picture", "png", n) : Attacher.name("photo", "jpg", n)
        add(name) { await Attacher.photo(p, name) }
      }
      done()
    }
    .fileImporter(isPresented: $files, allowedContentTypes: [.item], allowsMultipleSelection: true) {
      guard case .success(let all) = $0 else { return }
      for f in all { add(f.lastPathComponent) { await Attacher.file(f) } }
      done()
    }
    .sheet(isPresented: $records) {
      RecorderSheet { f in
        records = false
        guard let f else { return }
        add(f.lastPathComponent) { f }
        done()
      }
    }
    .fullScreenCover(isPresented: $camera) {
      Camera { i in
        camera = false
        guard let i else { return }
        let name = Attacher.name("photo", "jpg")
        add(name) { await Attacher.photo(i, name) }
        done()
      }.ignoresSafeArea()
    }
  }
}

private struct Camera: UIViewControllerRepresentable {
  let done: (UIImage?) -> Void
  func makeCoordinator() -> Hand { Hand(done) }
  func makeUIViewController(context: Context) -> UIImagePickerController { let v = UIImagePickerController(); v.sourceType = .camera; v.delegate = context.coordinator; return v }
  func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
  final class Hand: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    let done: (UIImage?) -> Void
    init(_ d: @escaping (UIImage?) -> Void) { done = d }
    func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { done(info[.originalImage] as? UIImage) }
    func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
  }
}
#endif
