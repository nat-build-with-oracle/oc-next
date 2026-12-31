import AppKit
import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// A device asks to say yes for the person (PluginHands.swift). A small window of this app in front of everything: the figures of the device, Allow and Not. No key presses either of them,
/// and it takes no press in its first moment: it may come up under a finger that meant something else
@MainActor enum HandCard {
  private static var panel: NSPanel?
  fileprivate static var hears = Date.distantPast
  static func show() {
    close()
    guard let b = Plugins.host.binding else { return }
    let v = NSHostingView(rootView: HandCardView(b: b)), p = NSPanel(contentRect: NSRect(origin: .zero, size: v.fittingSize), styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
    (p.title, p.titleVisibility, p.titlebarAppearsTransparent, p.isMovableByWindowBackground, p.hidesOnDeactivate, p.isReleasedWhenClosed, p.level) = ("Oracle One", .hidden, true, true, false, false, .floating)
    for k in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { p.standardWindowButton(k)?.isHidden = true }
    p.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    p.contentView = v
    hears = .now + 0.8
    panel = p
    if Boot.shared.isStage { p.setFrameOrigin(NSPoint(x: (NSScreen.screens.map(\.frame.maxX).max() ?? 0) - 1, y: 0)); p.level = .normal; p.orderBack(nil) } else { p.center(); p.orderFrontRegardless() }
    Task { try? await Task.sleep(for: .seconds(max(0, b.until.timeIntervalSinceNow))); if panel === p { close() } }
  }
  /// for a check: a picture of it
  static func shoot(_ to: String) { if let v = panel?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) { v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: to)) } }
  static func close() { panel?.orderOut(nil); panel = nil }
  fileprivate static func said(_ b: PluginHost.Binding, _ yes: Bool) { guard .now > hears else { return }; Plugins.host.bind(b.word, yes); close() }
}
private struct HandCardView: View {
  let b: PluginHost.Binding
  var body: some View {
    VStack(spacing: 0) {
      Image(systemName: "touchid").font(.system(size: 34)).foregroundStyle(T.text).padding(.bottom, 12)
      Txt(L("ให้ \(b.hand.name) เปิดใช้แอปแทนคุณได้ไหม", "Let \(b.hand.name) activate apps for you?"), .title, T.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      Txt(L("ทุกครั้งต้องสแกนนิ้วหรือใบหน้าที่เครื่องนั้น แอปที่เปิดใช้จะทำงานบน Mac นี้", "Each time it takes a finger or a face there. What is activated runs on this Mac"), .body, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
      Text(b.code).font(.system(size: 38, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(T.text).padding(.vertical, 16)
      Txt(L("อนุญาตเฉพาะเมื่อเลขนี้ตรงกับบนเครื่องของคุณ", "Allow it only if your device shows the same figures"), .small, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 8) {
        Button(L("ไม่อนุญาต", "Do not allow")) { HandCard.said(b, false) }.buttonStyle(Pill(height: 44))
        Button(L("อนุญาต", "Allow")) { HandCard.said(b, true) }.buttonStyle(Pill(kind: .primary, height: 44))
      }.padding(.top, 18)
    }.padding(28).frame(width: 400).background(T.card)
  }
}
/// in the settings, under the code: which devices may, and the way to take it back
struct Hands: View {
  var body: some View {
    let all = Plugins.host.hands
    if !all.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        Txt(L("เปิดใช้แอปแทนคุณได้ ด้วยนิ้วหรือใบหน้า", "May activate apps, with a finger or a face"), .small.weight(.semibold), T.text2)
        DetailsRows(all, ground: T.card) { _, h in
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) { Txt(h.name, .body, T.text).lineLimit(1); Txt(h.last.map { L("ใช้ล่าสุด \(Plugins.ago($0))", "last used \(Plugins.ago($0))") } ?? L("ยังไม่เคยใช้", "not used yet"), .small, T.text2) }
            Spacer(minLength: 8)
            Button(L("เอาออก", "Remove")) { Plugins.host.drop(hand: h.id) }.buttonStyle(Pill(kind: .danger, height: 28)).accessibilityLabel(L("เอา \(h.name) ออก", "Remove \(h.name)"))
          }.padding(.horizontal, 14).padding(.vertical, 9)
        }
      }
    }
  }
}
