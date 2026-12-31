import AVFoundation
import Observation
import OracleCore

// The microphone, for words that go into a field (OracleCore/Hearing.swift). It is on only after a press, one sees that it is, and it goes off by itself when nobody speaks any more. What it hears is
// held in memory and nowhere else.

@MainActor @Observable public final class Ear {
  public enum State: Equatable, Sendable { case rests, asks, hears, refused, failed }
  private enum No: Error { case microphone }
  public private(set) var state = State.rests
  public private(set) var seconds = 0.0
  /// how loud it was, the last one at the right, 0 to 1
  public private(set) var levels: [Double] = []
  public static let bars = 34
  /// so long it may be quiet after something was said; and so long before anything was
  static let pause = 5.0, first = 10.0
  @ObservationIgnored private var engine: AVAudioEngine?
  /// there is one microphone: whoever begins to listen ends the others
  @ObservationIgnored private(set) static weak var open: Ear?
  @ObservationIgnored private var tape = Tape()
  @ObservationIgnored private var clock: Task<Void, Never>?
  /// it has gone off by itself: hasSaid is no when nobody has spoken
  @ObservationIgnored public var goesOff: ((_ hasSaid: Bool) -> Void)?
  public init() {}

  public func begin() async {
    guard state != .hears, state != .asks else { return }
    // (without the sentence that says what it is for, the system ends the app that asks: a program outside of its bundle has none)
    guard Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil else { state = .failed; return }
    Mouth.shared.stops(); OrbEar.open?.ends(); Ear.open?.gives(); Ear.open = self
    (state, seconds, levels) = (.asks, 0, [])
    guard await AVAudioApplication.requestRecordPermission() else { state = .refused; return }
    // (put away while the question stood there)
    guard state == .asks else { return }
    let t = Tape()
    do {
      #if os(iOS)
      let s = AVAudioSession.sharedInstance()
      try s.setCategory(.record, mode: .default, options: [.allowBluetoothHFP]); try s.setActive(true)
      #endif
      let e = AVAudioEngine(), from = e.inputNode.outputFormat(forBus: 0)
      guard from.sampleRate > 0, from.channelCount > 0, t.takes(from) else { throw No.microphone }
      Self.taps(e.inputNode, from, t)
      e.prepare(); try e.start()
      (engine, tape, state) = (e, t, .hears)
    } catch { state = .failed; quiet(); return }
    clock = Task { [weak self] in
      var said = 0.0, still = 0.0, floor = 1.0
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(100))
        guard let self, self.state == .hears else { return }
        let l = self.tape.level
        self.seconds = self.tape.seconds
        self.levels.append(l); if self.levels.count > Self.bars { self.levels.removeFirst() }
        // (a voice stands out from the room it is in, however loud that is. The room is learnt slowly, and what is quieter at once)
        floor = l < floor ? l : min(1, floor + 0.002)
        if l > floor + 0.16 { said += 0.1; still = 0 } else { still += 0.1 }
        if self.seconds >= Hearing.most || (said >= 0.3 ? still >= Self.pause : self.seconds >= Self.first) { self.goesOff?(said >= 0.3); return }
      }
    }
  }
  /// (outside the main actor: what is given to the engine is called on a thread of its own)
  private nonisolated static func taps(_ n: AVAudioInputNode, _ f: AVAudioFormat, _ t: Tape) { n.installTap(onBus: 0, bufferSize: 2048, format: f) { b, _ in t.hears(b) } }
  /// somebody else needs the microphone: what was said until now becomes words
  func gives() { if state == .hears { goesOff?(true) } else if state == .asks { drop() } }
  /// what was said, as `Hearing` wants it. nil: nothing to speak of
  public func ends() -> Data? {
    let d = state == .hears ? tape.all : nil
    drop()
    return d.flatMap { $0.count > Hearing.rate * 2 * 3 / 10 ? $0 : nil }
  }
  /// for a check and for pictures: it looks as if somebody spoke, and no microphone is touched
  public func pretends() {
    drop(); tape.fills(1.5)
    (state, seconds, levels) = (.hears, 7, (0..<Self.bars).map { i in 0.12 + 0.8 * abs(sin(Double(i) * 0.9) * sin(Double(i) * 0.23 + 0.6)) })
  }
  public func drop() { clock?.cancel(); (clock, state) = (nil, .rests); quiet(); tape = Tape() }
  private func quiet() {
    if let e = engine { e.inputNode.removeTap(onBus: 0); e.stop() }
    engine = nil
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }
}

/// what the microphone gives, brought into the form of `Hearing`. It is filled on a thread of the engine's
private final class Tape: @unchecked Sendable {
  private let lock = NSLock()
  private var pcm = Data(), now = 0.0
  private var turns: AVAudioConverter?
  private static let form = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(Hearing.rate), channels: 1, interleaved: true)!
  func takes(_ f: AVAudioFormat) -> Bool { turns = AVAudioConverter(from: f, to: Self.form); return turns != nil }
  var all: Data { lock.withLock { pcm } }
  var level: Double { lock.withLock { now } }
  var seconds: Double { lock.withLock { Double(pcm.count) / Double(Hearing.rate * 2) } }
  func fills(_ s: Double) { lock.withLock { pcm = Data(count: Int(s * Double(Hearing.rate)) * 2) } }
  func hears(_ b: AVAudioPCMBuffer) {
    guard let turns, let to = AVAudioPCMBuffer(pcmFormat: Self.form, frameCapacity: AVAudioFrameCount(Double(b.frameLength) * Self.form.sampleRate / b.format.sampleRate) + 64) else { return }
    var isGiven = false, trouble: NSError?
    turns.convert(to: to, error: &trouble) { _, how in
      if isGiven { how.pointee = .noDataNow; return nil }
      isGiven = true; how.pointee = .haveData; return b
    }
    guard trouble == nil, to.frameLength > 0, let p = to.int16ChannelData?[0] else { return }
    let n = Int(to.frameLength), sum = (0..<n).reduce(0.0) { $0 + Double(p[$1]) * Double(p[$1]) }, db = 10 * log10(max(1, sum / Double(n)) / (32768 * 32768))
    lock.withLock {
      // (from a quiet room, -58 dB, to a voice nearby)
      now = min(1, max(0.03, (db + 58) / 46))
      if pcm.count < Int(Hearing.most + 2) * Hearing.rate * 2 { pcm.append(Data(bytes: p, count: n * 2)) }
    }
  }
}
