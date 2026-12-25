#if os(iOS)
import OracleCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// pictures and files on their way into a message
@MainActor enum Attacher {
  static func stamp() -> String { Date.now.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)", timeZone: .current, calendar: .current)) }
  private static func room() -> URL { let d = FileManager.default.temporaryDirectory.appending(path: "attach-\(UUID().uuidString)"); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); return d }
  /// a photo as a JPEG no longer than 2048 points: what a model reads, and quick over a phone's line
  static func keep(_ i: UIImage) -> URL? {
    let long = max(i.size.width, i.size.height) * i.scale, k = min(1, 2048 / max(1, long))
    let size = CGSize(width: (i.size.width * i.scale * k).rounded(), height: (i.size.height * i.scale * k).rounded())
    let f = UIGraphicsImageRendererFormat()
    f.scale = 1
    f.opaque = true
    let small = UIGraphicsImageRenderer(size: size, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: size)) }
    let to = room().appending(path: "photo \(stamp()).jpg")
    guard let d = small.jpegData(compressionQuality: 0.85), (try? d.write(to: to)) != nil else { return nil }
    return to
  }
  static func keep(_ picked: [PhotosPickerItem]) async -> [URL] {
    var out: [URL] = []
    for p in picked {
      guard let d = try? await p.loadTransferable(type: Data.self) else { continue }
      // screenshots stay as they are: letters in a JPEG get ragged
      if p.supportedContentTypes.contains(.png), d.count < 8_000_000 { let to = room().appending(path: "picture \(stamp()).png"); if (try? d.write(to: to)) != nil { out.append(to) } }
      else if let i = UIImage(data: d), let u = keep(i) { out.append(u) }
    }
    return out
  }
  /// a file of another app may be read only for a moment: take a copy
  static func keep(_ files: [URL]) -> [URL] {
    files.compactMap { f in
      let open = f.startAccessingSecurityScopedResource()
      defer { if open { f.stopAccessingSecurityScopedResource() } }
      let to = room().appending(path: f.lastPathComponent)
      return (try? FileManager.default.copyItem(at: f, to: to)) == nil ? nil : to
    }
  }
}

/// the "+" beside the text field: camera, photos, files. The label is the look's.
public struct AttachMenu<Mark: View>: View {
  let nav: Nav, mark: Mark
  @State private var photos = false
  @State private var files = false
  @State private var camera = false
  @State private var picked: [PhotosPickerItem] = []
  public init(_ nav: Nav, @ViewBuilder label: () -> Mark) { self.nav = nav; mark = label() }
  private func add(_ u: [URL]) { if let c = nav.chat, !u.isEmpty { nav.store.attach(u, to: c); nav.focus.take() } }
  public var body: some View {
    Menu {
      if UIImagePickerController.isSourceTypeAvailable(.camera) { Button(L("ถ่ายรูป", "Take a photo"), systemImage: "camera") { camera = true } }
      Button(L("รูปในเครื่อง", "Photos"), systemImage: "photo.on.rectangle") { photos = true }
      Button(L("ไฟล์", "Files"), systemImage: "folder") { files = true }
    } label: { mark }
    .mark(OracleKit.Mark.attach).accessibilityLabel(L("แนบรูปหรือไฟล์", "Attach a picture or a file"))
    .photosPicker(isPresented: $photos, selection: $picked, maxSelectionCount: 10, matching: .images, preferredItemEncoding: .compatible)
    .onChange(of: picked) { let p = picked; guard !p.isEmpty else { return }; picked = []; Task { add(await Attacher.keep(p)) } }
    .fileImporter(isPresented: $files, allowedContentTypes: [.item], allowsMultipleSelection: true) { if case .success(let u) = $0 { add(Attacher.keep(u)) } }
    .fullScreenCover(isPresented: $camera) { Camera { camera = false; if let i = $0, let u = Attacher.keep(i) { add([u]) } }.ignoresSafeArea() }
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
