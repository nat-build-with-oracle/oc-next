import OracleGlance
import UIKit
import UniformTypeIdentifiers

/// "Share" in any other app, and ours is among those one can choose: pictures, films, files, a link or words out of a page. It copies them into the folder that it has in common with the app, opens the app, and is
/// gone. Whom they are for is asked there, where the oracles are, and the person sends them (OracleDesk/HandedIn.swift). Nothing leaves the device from here.
@objc(ShareIn) final class ShareIn: UIViewController {
  private let words = UILabel(), spin = UIActivityIndicatorView(style: .medium), button = UIButton(configuration: .borderedProminent())
  private let called = Bundle.main.object(forInfoDictionaryKey: "OCApp") as? String ?? "Oracle Desk"
  private var isThai: Bool { Locale.preferredLanguages.first?.hasPrefix("th") == true }
  private func L(_ th: String, _ en: String) -> String { isThai ? th : en }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    (words.numberOfLines, words.textAlignment, words.font, words.adjustsFontForContentSizeCategory) = (0, .center, .preferredFont(forTextStyle: .body), true)
    words.text = L("กำลังเตรียมให้ \(called)", "Getting it ready for \(called)")
    button.isHidden = true
    button.addAction(UIAction { [weak self] _ in self?.extensionContext?.completeRequest(returningItems: nil) }, for: .touchUpInside)
    button.setTitle(L("เสร็จ", "Done"), for: .normal)
    let all = UIStackView(arrangedSubviews: [spin, words, button])
    (all.axis, all.spacing, all.alignment, all.translatesAutoresizingMaskIntoConstraints) = (.vertical, 18, .center, false)
    view.addSubview(all)
    NSLayoutConstraint.activate([all.centerYAnchor.constraint(equalTo: view.centerYAnchor), all.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32), all.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)])
    spin.startAnimating()
  }
  private var hasBegun = false
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !hasBegun else { return }
    hasBegun = true
    Task { await hands() }
  }
  private func hands() async {
    guard let folder = HandedFiles.folder else { says(L("แอปนี้ยังรับไฟล์ไม่ได้ ติดตั้งใหม่อีกครั้ง", "This app cannot take files yet. Install it again")); return }
    let items = (extensionContext?.inputItems as? [NSExtensionItem])?.flatMap { $0.attachments ?? [] } ?? []
    let new = folder.appending(path: UUID().uuidString + ".part")
    var said: [String] = [], count = 0, missed = 0
    do { try FileManager.default.createDirectory(at: new, withIntermediateDirectories: true) } catch { says(error.localizedDescription); return }
    // (one after the other: this little program gets little memory)
    for p in items.prefix(HandedFiles.most) {
      if let t = Self.file(p) { if await Self.copy(p, t, new, count) { count += 1 } else { missed += 1 } }
      else if let w = await Self.text(p) { said.append(w) } else { missed += 1 }
    }
    missed += max(0, items.count - HandedFiles.most)
    guard count > 0 || !said.isEmpty else { try? FileManager.default.removeItem(at: new); says(L("เปิดไฟล์นี้ไม่ได้", "This could not be read")); return }
    do {
      if !said.isEmpty { try said.joined(separator: "\n").write(to: new.appending(path: HandedFiles.words), atomically: true, encoding: .utf8) }
      try FileManager.default.moveItem(at: new, to: new.deletingPathExtension())
    } catch { try? FileManager.default.removeItem(at: new); says(error.localizedDescription); return }
    if missed == 0, await opensApp() { extensionContext?.completeRequest(returningItems: nil); return }
    says((missed > 0 ? L("อีก \(missed) อย่างเอามาไม่ได้\n", "\(missed) more could not be taken along\n") : "") + L("เก็บไว้ให้แล้ว เปิด \(called) เพื่อส่งต่อ", "It is kept. Open \(called) to send it on"))
  }
  private func says(_ t: String) { spin.stopAnimating(); spin.isHidden = true; words.text = t; button.isHidden = false; UIAccessibility.post(notification: .announcement, argument: t) }

  /// the type under which it is a file. nil: a link, or words out of a page
  private static func file(_ p: NSItemProvider) -> String? {
    let all = p.registeredTypeIdentifiers.compactMap { UTType($0) }, onDisk = all.contains { $0.conforms(to: .fileURL) }
    let solid = all.filter { ($0.conforms(to: .data) || $0.conforms(to: .package)) && !$0.conforms(to: .url) }
    if !onDisk, all.contains(where: { $0.conforms(to: .url) }) || p.suggestedName == nil && solid.contains(where: { $0.conforms(to: .text) }) { return nil }
    return solid.first?.identifier
  }
  private static func copy(_ p: NSItemProvider, _ type: String, _ to: URL, _ n: Int) async -> Bool {
    await withCheckedContinuation { done in
      _ = p.loadFileRepresentation(forTypeIdentifier: type) { u, _ in
        // (it is there only until this returns)
        guard let u else { done.resume(returning: false); return }
        var name = u.lastPathComponent
        if name == HandedFiles.words || FileManager.default.fileExists(atPath: to.appending(path: name).path) { name = "\(n + 1) " + name }
        done.resume(returning: (try? FileManager.default.copyItem(at: u, to: to.appending(path: name))) != nil)
      }
    }
  }
  private static func text(_ p: NSItemProvider) async -> String? {
    if p.canLoadObject(ofClass: URL.self), let u: URL = await withCheckedContinuation({ done in _ = p.loadObject(ofClass: URL.self) { u, _ in done.resume(returning: u) } }) { return u.absoluteString }
    if p.canLoadObject(ofClass: String.self), let s: String = await withCheckedContinuation({ done in _ = p.loadObject(ofClass: String.self) { s, _ in done.resume(returning: s) } }), !s.isEmpty { return s }
    return nil
  }
  /// An extension has no word of its own for this; the application stands at the end of the line of those who answer
  private func opensApp() async -> Bool {
    guard let scheme = Bundle.main.object(forInfoDictionaryKey: "OCScheme") as? String, let u = URL(string: scheme + "://handed") else { return false }
    let how = NSSelectorFromString("openURL:options:completionHandler:")
    typealias Open = @convention(c) (NSObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?) -> Void
    var r: UIResponder? = self
    while let x = r {
      if x is UIApplication, x.responds(to: how), let f = x.method(for: how) {
        return await withCheckedContinuation { done in unsafeBitCast(f, to: Open.self)(x, how, u as NSURL, [:]) { done.resume(returning: $0) } }
      }
      r = x.next
    }
    return false
  }
}
