import OracleCore
import OracleKit
import SwiftUI

// From an oracle's card to the app of its own (Solo.swift, scripts/solo.sh). Where there is none yet the person is asked once, and then the oracle is told how to make it: it is one command, and the
// oracle runs it and says what came out.

@MainActor enum OwnApp {
  /// as solo.sh makes it out of "demo-co/solis-oracle"
  static func slug(_ soul: String) -> String { String(soul.lowercased().map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }) }
  /// only one whose repository is known can have one, and in such an app there is no way to others
  static func canHave(_ soul: String) -> Bool { !Solo.isOn && !StoreEdition.isOn && soul.range(of: #"^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil }
  /// false: it is not on this device
  static func opens(_ soul: String) async -> Bool {
    #if os(macOS)
    let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.buildwithoracle.ocnext.solo." + slug(soul))
    if Boot.shared.isStage { print("OWNAPP \(slug(soul))"); return false }
    guard let app else { return false }
    return (try? await NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())) != nil
    #else
    if Boot.shared.isStage { print("OWNAPP \(slug(soul))"); return false }
    guard let u = URL(string: "oracle-solo-\(slug(soul))://in") else { return false }
    return await UIApplication.shared.open(u)
    #endif
  }
  /// the Mac that makes it: this one, or the one this device asks
  private static var mac: String {
    #if os(macOS)
    ProcessInfo.processInfo.hostName.split(separator: ".").first.map(String.init) ?? "Mac"
    #else
    Boot.shared.server?.name ?? "Mac"
    #endif
  }
  static func words(_ soul: String) -> String {
    let run = "D=~/.cache/oc-next/solo; git -C $D pull -q --ff-only || git clone -q https://github.com/nat-build-with-oracle/oc-next $D; $D/native/scripts/solo.sh \(soul) --install --ipad"
    return L("[แอป] ช่วยสร้างแอปของตัวเองแล้วติดตั้งให้เลย บนเครื่อง \(mac) (Mac ที่เปิด Oracle One) รันคำสั่งเดียว:\n\n\(run)\n\nใช้เวลาหลายนาที ให้รันเบื้องหลัง ไม่ต้องแก้โค้ด ถ้าคุณอยู่คนละเครื่องหรือเครื่องนั้นไม่มี Xcode ให้ฝาก Oc Next รันแทน เสร็จแล้วบอกตามจริงว่าลงบน Mac กับ iPad สำเร็จไหม ถ้าไม่สำเร็จบอก error",
      "[app] Please make your own app and install it, on \(mac) (the Mac where Oracle One is open). It is one command:\n\n\(run)\n\nIt takes some minutes: run it in the background. Do not change any code. If you live on another computer, or there is no Xcode, ask Oc Next to run it. Then say plainly whether it is on the Mac and on the iPad, or what the error was.")
  }
}

/// in the head of the card, beside the way to Oracle One
struct OpensOwnApp: View {
  let desk: Desk, w: Watch, s: Session
  @State private var over = false
  var body: some View {
    let words = L("เปิดแอปของมันเอง", "Open its own app")
    Button { w.goesToApp(desk.soul(s)) } label: {
      HStack(spacing: 4) { Text(L("แอป", "App")).font(Role.small.weight(.medium).font); Image(systemName: "arrow.up.forward.app").font(.system(size: 11.5, weight: .semibold)) }
        .foregroundStyle(over ? T.text : T.text2).fixedSize().padding(.trailing, 4).contentShape(Rectangle().inset(by: -10))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help(words).accessibilityLabel(words)
  }
}

extension Watch {
  func goesToApp(_ soul: String) { Task { if await !OwnApp.opens(soul) { offersApp = true } } }
}
extension View {
  /// there is no such app yet: shall it make one?
  func offersOwnApp(_ desk: Desk, _ w: Watch, _ s: Session, _ name: String) -> some View {
    confirmationDialog(L("\(name) ยังไม่มีแอปของตัวเองบนเครื่องนี้", "\(name) has no app of its own here yet"), isPresented: Bindable(w).offersApp, titleVisibility: .visible) {
      if !s.isAsleep, w.asks == nil { Button(L("ให้ \(name) สร้างแล้วติดตั้ง", "Let \(name) make and install it")) { w.toChat(); w.says(OwnApp.words(desk.soul(s)), desk.reach) } }
      Button(L("ไว้ก่อน", "Not now"), role: .cancel) {}
    } message: { Text(s.isAsleep ? L("มันหลับอยู่ ปลุกก่อนแล้วกดอีกครั้ง", "It is asleep: wake it first, and press again") : w.asks != nil ? L("มันรอคำตอบอยู่ ตอบก่อนแล้วกดอีกครั้ง", "It waits for an answer: give that first, and press again") : L("จะส่งข้อความบอกวิธีทำไปในแชทนี้ ใช้เวลาหลายนาที", "A message in this chat tells it how. It takes some minutes")) }
  }
}
