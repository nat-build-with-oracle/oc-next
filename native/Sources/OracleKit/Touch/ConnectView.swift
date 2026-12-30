#if os(iOS)
import OracleCore
import SwiftUI
import VisionKit

/// what a look may decide about the first screen
public struct ConnectStyle {
  public var name: String
  /// one line under the name: what this app is
  public var about: String
  /// the button and the links
  public var tint: Color
  /// words on the tint
  public var onTint: Color
  public var ground: Color
  /// fields and cards
  public var card: Color
  public var text: Color
  public var second: Color
  /// the picture above the name: the look's own mark
  public var mark: AnyView
  /// what to do on the computer first, one after the other
  public var steps: [String]
  @MainActor public init(name: String, about: String, tint: Color, onTint: Color = .white, ground: Color, card: Color, text: Color = .primary, second: Color = .secondary, steps: [String]? = nil, @ViewBuilder mark: () -> some View) {
    self.name = name; self.about = about; self.tint = tint; self.onTint = onTint; self.ground = ground; self.card = card; self.text = text; self.second = second; self.mark = AnyView(mark())
    self.steps = steps ?? [L("เปิด purrbot บนคอมที่ oracle ของคุณทำงานอยู่", "Start purrbot on the computer your oracles work on"), L("เปิด Tailscale ทั้งสองเครื่อง บัญชีเดียวกัน", "Turn Tailscale on, here and there, with one account"), L("สั่ง purrbot pair บนคอม จะได้ QR และลิงก์", "Run purrbot pair on the computer: it shows a code and a link")]
  }
}

/// the first screen: scan the code that `purrbot pair` shows on the computer, or paste its link, or look around with
/// made-up chats
struct ConnectView: View {
  let style: ConnectStyle
  init(_ style: ConnectStyle) { self.style = style }
  @State private var link = Connector(again: Boot.shared.refused)
  @State private var scans = false
  @FocusState private var typing: Bool
  private var canScan: Bool { DataScannerViewController.isSupported }
  var body: some View {
    ScrollView {
      VStack(spacing: 28) {
        VStack(spacing: 10) {
          style.mark.accessibilityHidden(true)
          Txt(style.name, Role(28, .bold, line: 34, thai: 40), style.text).accessibilityAddTraits(.isHeader)
          Txt(style.about, Role(17, line: 23, thai: 27), style.second).multilineTextAlignment(.center)
        }
        VStack(spacing: 12) {
          if canScan {
            big(L("สแกน QR จากคอม", "Scan the code on your computer"), "qrcode.viewfinder") { typing = false; scans = true }
          }
          field
          if let p = link.problem {
            Label { Txt(Connector.words(p), Role(15, line: 21, thai: 24), style.text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
              .frame(maxWidth: .infinity, alignment: .leading).padding(14).background(style.card, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityElement(children: .combine)
          }
          #if targetEnvironment(simulator)
          if !Boot.shared.places { quiet(L("ใช้ purrbot บนเครื่อง Mac นี้", "Use the purrbot on this Mac")) { link.connect("http://127.0.0.1:4747") } }
          #endif
        }
        // (before the steps: whoever has nothing yet can only do this, and on a small phone what stands last is not seen)
        Button { Boot.shared.tryDemo() } label: { Label(L("ลองด้วยข้อมูลตัวอย่าง", "Try it with made-up data"), systemImage: "theatermasks").font(.body.weight(.semibold)).foregroundStyle(style.tint).frame(maxWidth: .infinity, minHeight: 52).background(style.card, in: .capsule) }.buttonStyle(.plain).mark(.demo)
        how
      }
      .frame(maxWidth: 440).padding(.horizontal, 24).padding(.vertical, 32).frame(maxWidth: .infinity)
    }
    .scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).defaultScrollAnchor(.center, for: .alignment)
    .background(style.ground.ignoresSafeArea()).tint(style.tint)
    .sheet(isPresented: $scans) { ScanSheet { scans = false; link.connect($0) } }
  }
  private var field: some View {
    HStack(spacing: 8) {
      TextField("", text: $link.words, prompt: Text(L("วางลิงก์ หรือพิมพ์ชื่อเครื่อง", "Paste the link, or type the address")).foregroundStyle(style.second))
        .font(.body).foregroundStyle(style.text).focused($typing).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL).textContentType(.URL).submitLabel(.go)
        .onSubmit { link.connect() }.mark(.address).accessibilityLabel(L("ที่อยู่ของคอม", "Address of the computer"))
      if link.isBusy { ProgressView().frame(width: 44, height: 44) }
      else if link.words.isEmpty { PasteButton(payloadType: String.self) { s in if let one = s.first { Task { @MainActor in link.connect(one) } } }.labelStyle(.iconOnly).buttonBorderShape(.capsule).tint(style.tint) }
      else {
        Button { typing = false; link.connect() } label: { Image(systemName: "arrow.right").font(.body.weight(.semibold)).foregroundStyle(style.onTint).frame(width: 36, height: 36).background(style.tint, in: .circle).touchable() }
          .buttonStyle(.plain).disabled(!link.canTry).mark(.connect).accessibilityLabel(L("เชื่อมต่อ", "Connect"))
      }
    }
    .padding(.leading, 18).padding(.trailing, 6).frame(minHeight: 56).background(style.card, in: .capsule)
  }
  private var how: some View {
    VStack(alignment: .leading, spacing: 12) {
      ForEach(Array(style.steps.enumerated()), id: \.offset) { i, s in step(i + 1, s) }
    }
    .frame(maxWidth: .infinity, alignment: .leading).padding(18).background(style.card, in: .rect(cornerRadius: 22, style: .continuous))
  }
  private func step(_ n: Int, _ s: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Txt("\(n)", Role(15, .semibold, line: 21, thai: 24), style.tint).monospacedDigit().frame(minWidth: 12)
      Txt(s, Role(15, line: 21, thai: 24), style.text).fixedSize(horizontal: false, vertical: true)
    }.accessibilityElement(children: .combine)
  }
  private func big(_ s: String, _ symbol: String, _ run: @escaping () -> Void) -> some View {
    Button(action: run) { Label(s, systemImage: symbol).font(.body.weight(.semibold)).foregroundStyle(style.onTint).frame(maxWidth: .infinity, minHeight: 56).background(style.tint, in: .capsule) }.buttonStyle(.plain)
  }
  private func quiet(_ s: String, _ run: @escaping () -> Void) -> some View { Button(s, action: run).font(.body.weight(.medium)).foregroundStyle(style.tint).frame(minHeight: 44) }
}

/// the camera, looking for one QR code
private struct ScanSheet: View {
  let found: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    NavigationStack {
      Group {
        if DataScannerViewController.isAvailable { Scanner(found: found).ignoresSafeArea(edges: .bottom) }
        else {
          ContentUnavailableView {
            Label(L("ใช้กล้องไม่ได้", "No camera"), systemImage: "camera.badge.ellipsis")
          } description: { Text(L("อนุญาตกล้องใน การตั้งค่า หรือวางลิงก์แทน", "Allow the camera in Settings, or paste the link instead")) } actions: {
            Button(L("เปิดการตั้งค่า", "Open Settings")) { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.buttonStyle(.borderedProminent)
          }
        }
      }
      .navigationTitle(L("สแกน QR จากคอม", "Scan the code")).navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark") { dismiss() } } }
    }
  }
}
private struct Scanner: UIViewControllerRepresentable {
  let found: (String) -> Void
  func makeCoordinator() -> Eye { Eye(found) }
  func makeUIViewController(context: Context) -> DataScannerViewController {
    let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced, isHighlightingEnabled: true)
    v.delegate = context.coordinator
    return v
  }
  func updateUIViewController(_ v: DataScannerViewController, context: Context) { try? v.startScanning() }
  static func dismantleUIViewController(_ v: DataScannerViewController, coordinator: Eye) { v.stopScanning() }
  @MainActor final class Eye: NSObject, DataScannerViewControllerDelegate {
    private var found: ((String) -> Void)?
    init(_ f: @escaping (String) -> Void) { found = f }
    func dataScanner(_ s: DataScannerViewController, didAdd new: [RecognizedItem], allItems: [RecognizedItem]) {
      // the first code that is an address; any other code in the room is not ours
      for case .barcode(let b) in new { if let w = b.payloadStringValue, Server.read(w) != nil, let f = found { found = nil; s.stopScanning(); f(w); return } }
    }
  }
}
#endif
