#if os(iOS)
import AVFoundation
import OracleCore
import SwiftUI

// A voice recording, out of the "+" beside the field. (The recordings of Apple's own app are not among the files: it shows them to nobody.) It goes along as a file, small enough for a
// phone's line: about a quarter of a megabyte a minute. What is said in it is for the oracle to read.

@MainActor @Observable final class Recorder: NSObject, AVAudioRecorderDelegate {
  enum State: Equatable { case asking, refused, records, rests, failed }
  private(set) var state = State.asking
  private(set) var seconds: Double = 0
  /// how loud it was, the last one at the right, 0 to 1
  private(set) var levels: [Double] = []
  static let bars = 44, most: Double = 60 * 60
  @ObservationIgnored private var tape: AVAudioRecorder?
  @ObservationIgnored private var clock: Task<Void, Never>?
  let file = FileManager.default.temporaryDirectory.appending(path: "voice-\(UUID().uuidString)").appending(path: Attacher.name("voice", "m4a"))

  func begin() async {
    guard await AVAudioApplication.requestRecordPermission() else { state = .refused; return }
    Mouth.shared.stops(); OrbEar.open?.ends(); Ear.open?.gives()
    do {
      try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      let s = AVAudioSession.sharedInstance()
      try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP]); try s.setActive(true)
      let t = try AVAudioRecorder(url: file, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 24_000, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32_000])
      t.isMeteringEnabled = true; t.delegate = self
      guard t.record() else { state = .failed; return }
      (tape, state) = (t, .records)
      clock = Task { [weak self] in
        while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)); guard let self, let t = self.tape else { return }; if t.isRecording { self.hears(t) } else if self.state == .records { self.state = .rests } }
      }
    } catch { state = .failed }
  }
  private func hears(_ t: AVAudioRecorder) {
    t.updateMeters(); seconds = t.currentTime
    // (from a quiet room, -50 dB, to a voice nearby)
    levels.append(min(1, max(0.04, (Double(t.averagePower(forChannel: 0)) + 50) / 45))); if levels.count > Self.bars { levels.removeFirst(levels.count - Self.bars) }
    if seconds >= Self.most { turn() }
  }
  /// a call, or another app that took the microphone, makes it rest, too: nothing said so far is lost
  func turn() { guard let t = tape else { return }; if t.isRecording { t.pause(); state = .rests } else if t.record() { state = .records } }
  /// nil: there is nothing in it
  func ends() -> URL? {
    clock?.cancel(); let had = seconds; tape?.stop(); tape = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    return had > 0.4 ? file : nil
  }
}

struct RecorderSheet: View {
  /// the file, or nil when it was put away
  let done: (URL?) -> Void
  @State private var r = Recorder()
  @State private var isOver = false
  var body: some View {
    VStack(spacing: 18) {
      switch r.state {
      case .refused:
        Text(L("ยังใช้ไมค์ไม่ได้", "The microphone is not allowed yet")).font(.title3.weight(.semibold))
        Text(L("เปิดได้ในตั้งค่าของ iPad หรือ iPhone", "You can allow it in the Settings of this device")).foregroundStyle(.secondary).multilineTextAlignment(.center)
        Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: { Text(L("เปิดตั้งค่า", "Open Settings")).font(.body.weight(.semibold)).foregroundStyle(Color(uiColor: .systemBackground)).padding(.horizontal, 24).frame(height: 48).background(Color.primary, in: .capsule) }.buttonStyle(.plain)
      case .failed: Text(L("อัดเสียงไม่ได้ตอนนี้ อาจมีแอปอื่นใช้ไมค์อยู่", "It cannot record now. Another app may be using the microphone")).multilineTextAlignment(.center)
      default:
        Text(Self.clock(r.seconds)).font(.system(size: 46, weight: .semibold)).monospacedDigit().contentTransition(.numericText()).accessibilityLabel(L("อัดไปแล้ว \(Self.clock(r.seconds))", "\(Self.clock(r.seconds)) recorded"))
        HStack(alignment: .center, spacing: 3) {
          ForEach(0..<Recorder.bars, id: \.self) { i in
            let k = i - (Recorder.bars - r.levels.count)
            Capsule().fill(k < 0 ? Color.primary.opacity(0.14) : r.state == .records ? Color.red : Color.secondary).frame(width: 3, height: k < 0 ? 3 : 3 + 45 * r.levels[k])
          }
        }.frame(height: 50).accessibilityHidden(true)
        HStack(spacing: 14) {
          Button { finish(false) } label: { Image(systemName: "trash").font(.system(size: 18, weight: .medium)).frame(width: 54, height: 54).background(Color.primary.opacity(0.08), in: .circle) }.accessibilityLabel(L("ทิ้ง", "Discard"))
          Button { r.turn() } label: { Image(systemName: r.state == .records ? "pause.fill" : "mic.fill").font(.system(size: 24, weight: .semibold)).foregroundStyle(.white).frame(width: 74, height: 74).background(.red, in: .circle) }.accessibilityLabel(r.state == .records ? L("พัก", "Pause") : L("อัดต่อ", "Go on recording")).disabled(r.state == .asking)
          Button { finish(true) } label: { Image(systemName: "checkmark").font(.system(size: 20, weight: .bold)).foregroundStyle(Color(uiColor: .systemBackground)).frame(width: 54, height: 54).background(Color.primary, in: .circle) }.accessibilityLabel(L("แนบ", "Attach")).disabled(r.seconds < 0.5)
        }.buttonStyle(.plain)
        Text(L("กดถูกแล้วไฟล์เสียงจะไปอยู่ในช่องพิมพ์ ยังไม่ส่ง", "The tick puts it beside your words. Nothing is sent yet")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
      }
    }.padding(24).frame(maxWidth: .infinity).presentationDetents([.height(330)]).presentationDragIndicator(.visible).interactiveDismissDisabled(r.seconds > 2)
      .task { await r.begin() }.onDisappear { if !isOver { isOver = true; _ = r.ends(); done(nil) } }
  }
  private func finish(_ keeps: Bool) { guard !isOver else { return }; isOver = true; let f = r.ends(); done(keeps ? f : nil) }
  private static func clock(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }
}
#endif
