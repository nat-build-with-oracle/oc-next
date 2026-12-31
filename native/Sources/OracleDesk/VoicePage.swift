import OracleCore
import OracleKit
import SwiftUI

// Voice, the first step: the orb alone (Nat, 31 Dec 2026: "just orb first no inference"). It moves with what the microphone hears. Nothing is understood, kept or sent, and no oracle hears of it.
// The orb is OracleKit/Orb.swift, what it hears OracleKit/OrbEar.swift

struct VoicePage: View {
  let desk: Desk, width: CGFloat, tall: CGFloat
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let ear = desk.ear, on = ear.state == .listens, side = min(width - (narrow ? 16 : 48), tall, 560)
    VStack(spacing: 0) {
      Button { ear.turn() } label: { Orb(ear: ear).frame(width: side, height: side).contentShape(Circle().inset(by: side * 0.13)) }.buttonStyle(.plain).hand().accessibilityLabel(L("ลูกแก้วเสียง", "Voice orb")).accessibilityValue(says).accessibilityHint(on ? L("กดเพื่อหยุดฟัง", "Press to stop listening") : L("กดเพื่อเริ่มฟัง", "Press to listen"))
      Txt(says, .crew, T.text).multilineTextAlignment(.center).accessibilityHidden(true)
      Txt(about, .body, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 440).padding(.top, 4)
      Button { if ear.state == .refused { settings() } else { ear.turn() } } label: {
        Label(press, systemImage: on ? "stop.fill" : ear.state == .refused ? "gearshape" : "mic.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? T.text : T.onText).padding(.horizontal, 22).frame(height: 48).background(on ? T.ink(0.09) : T.text, in: .capsule).contentShape(Capsule())
      }.buttonStyle(.plain).hand().padding(.top, 18)
    }.padding(.horizontal, narrow ? 8 : 24).padding(.bottom, 30).frame(maxWidth: .infinity)
      .accessibilityElement(children: .contain).accessibilityLabel(Level.voice.words)
      // (a microphone is open only while one sees it)
      .onDisappear { ear.ends() }.onChange(of: desk.isSeen) { _, seen in if !seen, ear.state == .listens || ear.state == .asking { ear.ends() } }
  }
  private var says: String {
    switch desk.ear.state {
    case .off, .hushed: L("พูดกับลูกแก้ว", "Talk to the orb")
    case .asking: L("รออนุญาตใช้ไมค์", "Waiting for the microphone")
    case .listens: L("กำลังฟัง", "Listening")
    case .refused: L("ยังใช้ไมค์ไม่ได้", "The microphone is not allowed yet")
    case .failed: L("เปิดไมค์ไม่ได้", "The microphone did not open")
    }
  }
  private var about: String {
    switch desk.ear.state {
    case .refused: L("เปิดได้ในการตั้งค่าของเครื่อง", "You can allow it in the settings of this device")
    case .failed: L("อาจไม่มีไมค์ หรือแอปอื่นใช้อยู่", "There may be none, or another app is using it")
    case .hushed: L("ปิดไมค์ให้แล้ว เพราะเงียบไปหนึ่งนาที", "Stopped: nobody spoke for a minute")
    default: L("ลูกแก้วขยับตามเสียงของคุณ ไม่อัด ไม่ส่งไปไหน", "It moves with your voice. Nothing is recorded or sent")
    }
  }
  private var press: String {
    switch desk.ear.state { case .listens, .asking: L("หยุด", "Stop"); case .refused: L("เปิดการตั้งค่า", "Open Settings"); case .failed: L("ลองอีกครั้ง", "Try again"); case .off, .hushed: L("ฟัง", "Listen") }
  }
  private func settings() {
    #if os(macOS)
    if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") { NSWorkspace.shared.open(u) }
    // (whoever comes back from there tries once more)
    #else
    if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
    #endif
    desk.ear.ends()
  }
}
