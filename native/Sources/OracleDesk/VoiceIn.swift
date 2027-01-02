import OracleCore
import OracleKit
import SwiftUI
#if os(iOS)
import UIKit
#endif

// Speaking instead of typing (Nat, 31 Dec 2026: "make plugin voice in"). Where the field of a chat is empty its button is a microphone. Pressed, the field shows that it listens; pressed again, or when nobody has
// spoken for a while, the words stand in the field, to be read and mended. Nothing is sent by it. The sound goes to the person's own Mac, when somebody there turns it into words, and is kept nowhere
// (OracleCore/Hearing.swift); else the device does it by itself.

@MainActor @Observable final class Voice {
  enum Step: Equatable { case rests, listens, reads }
  let ear = Ear()
  private(set) var step = Step.rests
  var trouble: String?
  /// who turned it into words, for a moment: whoever does that work is named
  var by: String?
  /// the words in the field came by voice: there one can go on speaking
  var hasSpoken = false
  @ObservationIgnored private var job: Task<Void, Never>?
  @ObservationIgnored private var number = 0

  func begins(_ reach: any Reaching, _ gives: @escaping (String) -> Void) {
    guard step == .rests else { return }
    number += 1; let mine = number
    (step, trouble, by) = (.listens, nil, nil)
    ear.goesOff = { [weak self] hasSaid in if hasSaid { self?.ends(reach, gives) } else { self?.drops(); self?.trouble = L("ไม่ได้ยินเสียงพูด", "Nobody was heard") } }
    Task {
      await ear.begin()
      guard mine == number, step == .listens else { return ear.drop() }
      if ear.state == .refused { drops(); trouble = L("ยังใช้ไมค์ไม่ได้ เปิดได้ในการตั้งค่าของเครื่อง", "The microphone is not allowed yet. You can allow it in the settings of this device") }
      if ear.state == .failed { drops(); trouble = L("ใช้ไมค์ไม่ได้ตอนนี้ อาจมีแอปอื่นใช้อยู่", "The microphone cannot be used now. Another app may have it") }
    }
  }
  func ends(_ reach: any Reaching, _ gives: @escaping (String) -> Void) {
    guard step == .listens else { return }
    guard let pcm = ear.ends() else { step = .rests; trouble = L("สั้นเกินไป", "That was too short"); return }
    step = .reads
    let mine = number
    job = Task {
      let words = await Self.words(pcm, reach)
      guard mine == number, !Task.isCancelled else { return }
      step = .rests
      if let words, !words.text.isEmpty { hasSpoken = true; by = words.by; gives(words.text) } else { trouble = words == nil ? L("แปลงเสียงเป็นข้อความไม่ได้ตอนนี้", "It could not be turned into words now") : L("ฟังไม่ออก ลองอีกครั้ง", "It was not understood. Try again") }
    }
  }
  /// what is said goes behind what stands there already, and waits to be read
  static func behind(_ draft: String, _ t: String) -> String { let d = draft.trimmingCharacters(in: .whitespaces); return d.isEmpty ? t : d + " " + t }
  func pretends() { drops(); (step, trouble, by) = (.listens, nil, nil); ear.pretends() }
  /// thrown away: what was said is gone
  func drops() { number += 1; job?.cancel(); ear.drop(); step = .rests }

  /// the Mac first; where nobody listens there, or it is out of reach, this device by itself. nil: neither could
  private static func words(_ pcm: Data, _ reach: any Reaching) async -> Heard? {
    if let h = try? await reach.hear(Hearing.wav(pcm)) { return h }
    do { return try await AppleEar.words(pcm, in: tongue) } catch AppleEar.No.empty { return Heard(text: "", by: "") } catch { return nil }
  }
  /// The language that is spoken is not always the one the app is in: whoever has a Thai keyboard speaks Thai
  static var tongue: Locale {
    #if os(iOS)
    let all = UITextInputMode.activeInputModes.compactMap(\.primaryLanguage) + Locale.preferredLanguages
    #else
    let all = Locale.preferredLanguages
    #endif
    return Locale(identifier: all.contains { $0.hasPrefix("th") } ? "th-TH" : all.first { !$0.hasPrefix("emoji") } ?? "en-US")
  }
}

/// in the place of the field while somebody speaks: how loud it is, and how long
struct Listening: View {
  let v: Voice
  var body: some View {
    let isReading = v.step == .reads, l = v.ear.levels, n = Ear.bars
    HStack(spacing: 10) {
      if isReading { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 13, height: 13); Txt(L("กำลังแปลงเป็นข้อความ", "Turning it into words"), .chat, T.text2).lineLimit(1) } else {
        HStack(alignment: .center, spacing: 2.5) {
          ForEach(0..<n, id: \.self) { i in
            let k = i - (n - l.count)
            Capsule().fill(k < 0 ? T.ink(0.16) : T.danger).frame(width: 2.5, height: k < 0 ? 3 : 3 + 21 * l[k])
          }
        }.frame(height: 24).frame(maxWidth: .infinity, alignment: .leading).clipped().accessibilityHidden(true)
        Txt(String(format: "%d:%02d", Int(v.ear.seconds) / 60, Int(v.ear.seconds) % 60), .small.weight(.semibold), T.text).monospacedDigit().fixedSize()
      }
      Spacer(minLength: 0)
    }.frame(height: 44).accessibilityElement(children: .combine).accessibilityLabel(isReading ? L("กำลังแปลงเป็นข้อความ", "Turning it into words") : L("กำลังฟัง", "Listening"))
  }
}
