import CoreImage.CIFilterBuiltins
import OracleCore
import OracleKit
import SwiftUI

/// Oracle One on an iPad or an iPhone: one switch, and a code to scan. The device asks this app, so nothing else has to run on any computer
struct DoorSettings: View {
  private var door: Door { Boot.shared.door! }
  @State private var name: String?
  @State private var why: String?
  @State private var busy = false
  @State private var copied = false
  @State private var asks = false
  private var link: String? { name.map { "https://\($0):\(door.outside)/?pair=\(door.key)" } }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      DetailsRows([0], ground: T.card) { _, _ in
        Toggle(isOn: Binding(get: { door.isOn }, set: { $0 ? open() : close() })) {
          VStack(alignment: .leading, spacing: 1) {
            Txt(L("ให้ iPad และ iPhone ต่อเข้ามา", "Let an iPad or iPhone connect"), .body, T.text)
            Txt(state, .small, why == nil ? T.text2 : T.danger).fixedSize(horizontal: false, vertical: true)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.toggleStyle(.switch).tint(T.accent).hand().disabled(busy).padding(.horizontal, 14).padding(.vertical, 10)
      }
      if door.isOn, let link {
        HStack(alignment: .top, spacing: 18) {
          Code(link).frame(width: 168, height: 168).padding(10).background(.white, in: .rect(cornerRadius: 14, style: .continuous)).accessibilityLabel(L("QR สำหรับต่อ iPad", "The code to connect an iPad"))
          VStack(alignment: .leading, spacing: 8) {
            step(1, L("ลง Oracle One บน iPad", "Put Oracle One on the iPad"))
            step(2, L("เปิด Tailscale บน iPad บัญชีเดียวกับ Mac นี้", "Turn Tailscale on there, with the account of this Mac"))
            step(3, L("เปิดแอป แล้วสแกน QR นี้", "Open the app and scan this code"))
            HStack(spacing: 8) {
              Button(copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอกลิงก์", "Copy the link")) { Mac.copy(link); copied = true; Task { try? await Task.sleep(for: .seconds(1.4)); copied = false } }.buttonStyle(Pill(height: 28))
              Button(L("ยกเลิกทุกเครื่อง…", "Forget all devices…")) { asks = true }.buttonStyle(Pill(kind: .danger, height: 28))
                .confirmationDialog(L("ยกเลิกทุกเครื่องที่ต่อไว้?", "Forget every connected device?"), isPresented: $asks) { Button(L("ยกเลิกทุกเครื่อง", "Forget them"), role: .destructive) { door.forgetAll(); Plugins.host.dropHands() } } message: { Text(L("แต่ละเครื่องต้องสแกน QR ใหม่", "Each of them has to scan the new code.")) }
            }.padding(.top, 4)
          }.padding(.top, 4)
        }
        Txt(L("ใครมี QR หรือลิงก์นี้ และอยู่ใน Tailscale ของคุณ อ่านและพิมพ์ในทุกแชทได้ อย่าส่งต่อ", "Whoever has this code or link, and is in your Tailscale network, can read and write in every chat. Do not pass it on."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      }
      Hands()
    }.task { if door.isOn { await find() } }
  }
  private var state: String {
    if let why { return why }
    switch door.state {
    case .closed: return L("ปิดอยู่ ไม่มีใครต่อเข้ามาได้", "Off. Nobody can connect.")
    case .opening: return L("กำลังเปิด…", "Opening…")
    case .open: return door.guests == 0 ? L("เปิดอยู่ ยังไม่มีเครื่องไหนต่อ", "On. No device is connected.") : L("ต่ออยู่ \(door.guests) เครื่อง", door.guests == 1 ? "1 device is connected" : "\(door.guests) devices are connected")
    case .failed(let w): return L("เปิดไม่ได้: \(w)", "It does not open: \(w)")
    }
  }
  private func find() async { do { name = try await Tailnet.name(); why = nil } catch { why = Tailnet.isThere ? L("Tailscale ยังไม่ได้เปิดบน Mac นี้", "Tailscale is off on this Mac") : L("ต้องมี Tailscale บน Mac นี้ก่อน", "This needs Tailscale on this Mac") } }
  private func open() {
    busy = true
    Task {
      await find()
      if name != nil { do { door.open(); try await Tailnet.serve(door.outside, to: door.port) } catch { why = error.localizedDescription } }
      busy = false
    }
  }
  private func close() { door.close(); Task { await Tailnet.stop(door.outside) } }
  private func step(_ n: Int, _ s: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) { Txt("\(n)", .body.weight(.semibold), T.accentText); Txt(s, .body, T.text).fixedSize(horizontal: false, vertical: true) }
  }
  private struct Code: View {
    let words: String
    init(_ words: String) { self.words = words }
    var body: some View {
      if let i = image { Image(nsImage: i).resizable().interpolation(.high).scaledToFit() }
    }
    private var image: NSImage? {
      let f = CIFilter.qrCodeGenerator()
      f.message = Data(words.utf8)
      f.correctionLevel = "M"
      // each square of it many points large: enlarged on the screen its edges would be soft
      guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 16, y: 16)), let c = CIContext().createCGImage(out, from: out.extent) else { return nil }
      return NSImage(cgImage: c, size: out.extent.size)
    }
  }
}
