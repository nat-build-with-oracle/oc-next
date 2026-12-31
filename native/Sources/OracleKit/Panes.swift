import OracleCore
import QuickLook
import SwiftUI

/// draws its content anew when the pointer comes or goes. With an id, a stage can point at it too (`hover=ID`).
public struct Hover<Content: View>: View {
  let id: String, content: (Bool) -> Content
  @State private var over = false
  public init(_ id: String = "", @ViewBuilder content: @escaping (Bool) -> Content) { self.id = id; self.content = content }
  public var body: some View { content(over || (!id.isEmpty && Boot.shared.nav.hovered == id)).onHover { over = $0 } }
}

extension View {
  /// files dropped anywhere on this view
  public func takesFiles(over: Binding<Bool>, _ then: @escaping ([URL]) -> Void) -> some View {
    #if os(iOS)
    onDrop(of: [.item], delegate: FileDrop(over: over, then: then))
    #else
    dropDestination(for: URL.self) { urls, _ in let f = urls.filter(\.isFileURL); if !f.isEmpty { then(f) }; return !f.isEmpty } isTargeted: { over.wrappedValue = $0 }
    #endif
  }
}

/// a picture in a chat, cut to fill its box or fitted into it; a click shows it large
public struct Picture: View {
  let file: Attachment, width: CGFloat, height: CGFloat, radius: CGFloat, crop: Bool
  @State private var shown: URL?
  /// a copy of a picture that lies on the computer
  @State private var copy: URL?
  @State private var isGone = false
  /// it takes a while: only then a ring turns. One that is here already came with a flash of it each time it was scrolled back to
  @State private var isSlow = false
  /// it cannot be fetched: whoever shows it may leave it out
  private let gone: (() -> Void)?
  public init(_ file: Attachment, width: CGFloat, height: CGFloat, radius: CGFloat = 12, crop: Bool = true, gone: (() -> Void)? = nil) { self.file = file; self.width = width; self.height = height; self.radius = radius; self.crop = crop; self.gone = gone }
  public var body: some View {
    let had = copy ?? file.local
    if let url = had ?? Boot.shared.store.kept(file), let img = had == nil ? Pictures.ready(url, max: max(width, height)) : Pictures.image(url, max: max(width, height)) {
      let s = img.size, k = min(1, min(width / max(1, s.width), height / max(1, s.height)))
      Button { shown = Pictures.file(url, called: file.name) } label: {
        Image(platform: img).resizable().interpolation(.high).aspectRatio(contentMode: crop ? .fill : .fit)
          .frame(width: crop ? width : s.width * k, height: crop ? height : s.height * k).clipShape(.rect(cornerRadius: radius, style: .continuous))
          // (what is cut off is not to be pressed: it would lie over the picture beside it)
          .contentShape(.rect(cornerRadius: radius, style: .continuous))
      }.buttonStyle(.plain).hand().help(file.name).accessibilityLabel(L("ดูรูป \(file.name)", "Look at \(file.name)")).quickLookPreview($shown)
    } else if Self.fetches || file.path.hasPrefix("shot:") || file.path.hasPrefix("disk:") {
      ZStack {
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.primary.opacity(0.06))
        if isGone { Label(L("เปิดรูป \(file.name) ไม่ได้", "\(file.name) cannot be shown"), systemImage: "photo").font(.footnote).foregroundStyle(.secondary).lineLimit(1).padding(.horizontal, 10) } else if isSlow { ProgressView() }
      }
      .task { try? await Task.sleep(for: .milliseconds(400)); if !Task.isCancelled { isSlow = true } }
      .frame(width: width, height: crop ? height : min(height, width * 0.62))
      .accessibilityElement().accessibilityLabel(isGone ? L("เปิดรูป \(file.name) ไม่ได้", "\(file.name) cannot be shown") : L("กำลังโหลดรูป \(file.name)", "Loading \(file.name)"))
      .task(id: [file.id, file.path]) {
        // picked a moment ago and still on its way to this device: it says so until it is here
        if file.path.isEmpty, file.local == nil { return }
        await fetch()
        isGone = copy == nil
        if isGone { gone?() }
        // the line may have been gone just then: tried again for as long as somebody looks at it
        while copy == nil, file.path.hasPrefix("shot:"), (try? await Task.sleep(for: .seconds(6))) != nil { await fetch() }
      }
    }
  }
  private func fetch() async {
    guard let u = await Boot.shared.store.shown(file) else { return }
    await Pictures.prepare(u, max: max(width, height))
    copy = u
  }
  /// an iPad has to fetch what lies on the computer. On a Mac that is this very disk, but for a picture out of a transcript elsewhere
  #if os(iOS)
  private static let fetches = true
  #else
  private static let fetches = false
  #endif
}

/// The pictures of a step that somebody opened, beside each other. Its height is the same before they are there and after: the chat stays where it is.
/// Nothing of this is asked for or loaded while the step is closed
public struct StepPictures: View {
  let files: [Attachment], width: CGFloat, height: CGFloat
  public init(_ files: [Attachment], width: CGFloat, height: CGFloat) { self.files = files; self.width = width; self.height = height }
  public var body: some View {
    ScrollView(.horizontal) { LazyHStack(spacing: 10) { ForEach(files) { Picture($0, width: width, height: height, crop: false) } } }.scrollIndicators(.hidden).frame(height: height)
  }
}
