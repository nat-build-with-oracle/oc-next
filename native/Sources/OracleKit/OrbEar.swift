import Accelerate
import AVFoundation
import OracleCore
import os
import QuartzCore
import SwiftUI

/// The ear of the orb: how loud it is, and how that spreads from low to high. Two numbers' worth of what the microphone hears, and no more: the sound itself is not kept, not
/// written down, not understood and not sent. It is open only between a press and the next one, and closes by itself when nobody has spoken for a minute
@MainActor @Observable public final class OrbEar {
  public enum State: Equatable, Sendable { case off, asking, listens, refused, failed
    /// it closed by itself: nobody spoke for so long
    case hushed
  }
  public private(set) var state = State.off
  public nonisolated static let bands = 32
  /// one moment of sound, every number from 0 to 1
  struct Heard: Sendable { var level: Float = 0, bands = [Float](repeating: 0, count: OrbEar.bands) }
  /// from here on it counts as a voice, about -44 dB: a quiet room lies below
  nonisolated static let voice: Float = 0.2
  /// after so many seconds without one the orb is drawn slowly, and after so many the microphone closes (a check does not wait a minute)
  static let slowsAfter = 6.0
  @ObservationIgnored private lazy var endsAfter = isMadeUp ? ProcessInfo.processInfo.environment["OC_NEXT_ORB_QUIET"].flatMap(Double.init) ?? 60 : 60
  /// when somebody was heard last, or it began to listen
  @ObservationIgnored private let spoke = OSAllocatedUnfairLock(initialState: 0.0)
  @ObservationIgnored private var clock: Task<Void, Never>?
  /// for checks: the made-up voice says nothing
  @ObservationIgnored public var isSilent = false

  /// a made-up voice, for pictures and checks and the demo: those never touch the microphone
  @ObservationIgnored private let isMadeUp: Bool
  @ObservationIgnored private let heard = OSAllocatedUnfairLock(initialState: Heard())
  @ObservationIgnored private var engine: AVAudioEngine?
  @ObservationIgnored private var watch: [NSObjectProtocol] = []
  /// the one that has the microphone now. A recording for a chat takes it away (Recorder.swift)
  @ObservationIgnored private(set) static weak var open: OrbEar?
  public init(isMadeUp: Bool) { self.isMadeUp = isMadeUp }

  public func turn() { if state == .listens || state == .asking { ends() } else { Task { await begins() } } }
  public func begins() async {
    guard state != .listens, state != .asking else { return }
    // (there is one ear and one mouth: whoever begins to listen ends the others)
    Mouth.shared.stops(); Ear.open?.gives()
    if isMadeUp { listens(); return }
    // (without the sentence that says what it is for, the system ends the app that asks: a program outside of its bundle has none)
    guard Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil else { state = .failed; return }
    state = .asking
    let may = await AVAudioApplication.requestRecordPermission()
    // (the person may have left the page while the system asked)
    guard state == .asking else { return }
    guard may else { state = .refused; return }
    opens(isNew: true)
  }
  public func ends() { ends(as: .off) }
  private func ends(as s: State) { clock?.cancel(); clock = nil; closes(); state = s }
  /// (a clock of its own: a picture that rests, or a window that is covered, must not keep the microphone open)
  private func listens() {
    spoke.withLock { $0 = CACurrentMediaTime() }
    state = .listens
    clock?.cancel()
    clock = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(300))
        guard !Task.isCancelled, let self, self.state == .listens else { return }
        if self.quiet(CACurrentMediaTime()) >= self.endsAfter { self.ends(as: .hushed); return }
      }
    }
  }
  /// so many seconds nobody has spoken
  func quiet(_ time: Double) -> Double {
    if isMadeUp, !isSilent { spoke.withLock { $0 = time } }
    return time - spoke.withLock { $0 }
  }
  private func opens(isNew: Bool) {
    do {
      #if os(iOS)
      try AVAudioSession.sharedInstance().setCategory(.record, mode: .measurement); try AVAudioSession.sharedInstance().setActive(true)
      #endif
      let e = AVAudioEngine(), format = e.inputNode.outputFormat(forBus: 0)
      guard format.sampleRate > 0, format.channelCount > 0, let ears = Spectrum(rate: format.sampleRate) else { throw CocoaError(.featureUnsupported) }
      Self.taps(e.inputNode, format, ears, heard, spoke)
      engine = e; Self.open = self
      try e.start()
      let middle = NotificationCenter.default
      // (another microphone was plugged in: it goes on with that one)
      watch.append(middle.addObserver(forName: .AVAudioEngineConfigurationChange, object: e, queue: .main) { [weak self] _ in MainActor.assumeIsolated { guard let self, self.state == .listens else { return }; self.closes(); self.opens(isNew: false) } })
      #if os(iOS)
      // (a call takes the microphone. It does not come back by itself: listening begins with a press)
      watch.append(middle.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { if self?.state == .listens { self?.ends() } } })
      #endif
      // (with another microphone the minute goes on)
      if isNew { listens() }
    } catch { ends(as: .failed) }
  }
  private func closes() {
    watch.forEach(NotificationCenter.default.removeObserver); watch = []
    if let e = engine {
      e.inputNode.removeTap(onBus: 0); e.stop(); engine = nil
      #if os(iOS)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      #endif
    }
    heard.withLock { $0 = Heard() }
  }
  /// (outside of the main actor: the sound comes on a thread of its own)
  nonisolated private static func taps(_ node: AVAudioInputNode, _ format: AVAudioFormat, _ ears: Spectrum, _ to: OSAllocatedUnfairLock<Heard>, _ spoke: OSAllocatedUnfairLock<Double>) {
    node.installTap(onBus: 0, bufferSize: AVAudioFrameCount(Spectrum.size), format: format) { sound, _ in
      guard let first = sound.floatChannelData?[0] else { return }
      let now = ears.hears(UnsafeBufferPointer(start: first, count: Int(sound.frameLength)))
      to.withLock { $0 = now }
      if now.level >= voice { let t = CACurrentMediaTime(); spoke.withLock { $0 = t } }
    }
  }
  /// what there is to draw at this moment
  func now(_ time: Double) -> Heard {
    guard state == .listens else { return Heard() }
    return isMadeUp ? isSilent ? Heard() : Self.madeUp(time) : heard.withLock { $0 }
  }
  /// syllables, and a breath between the sentences
  nonisolated static func madeUp(_ t: Double) -> Heard {
    let says = max(0, sin(t * 0.9) + 0.75) / 1.75, beat = 0.55 + 0.45 * sin(t * 11) * sin(t * 3.7), loud = min(1, says * beat * 1.15)
    var h = Heard(level: Float(loud))
    for i in 0..<bands {
      let x = Double(i) / Double(bands - 1), first = exp(-pow((x - 0.22 - 0.06 * sin(t * 2.3)) / 0.12, 2)), second = 0.7 * exp(-pow((x - 0.58 - 0.1 * sin(t * 1.7)) / 0.14, 2))
      h.bands[i] = Float(min(1, loud * (first + second + 0.12 + 0.12 * sin(t * 17 + Double(i) * 1.9))))
    }
    return h
  }
}

/// from 1024 samples to one loudness and 32 bands, as wide as an ear hears them: each a little wider than the one below. Used on the thread of the sound alone
final class Spectrum: @unchecked Sendable {
  static let size = 1024
  private static let low = 90.0, high = 8000.0
  private let fft: vDSP.FFT<DSPSplitComplex>, window: [Float], edges: [Int]
  private var held = [Float](repeating: 0, count: size), real = [Float](repeating: 0, count: size / 2), imag = [Float](repeating: 0, count: size / 2)
  init?(rate: Double) {
    guard let f = vDSP.FFT(log2n: vDSP_Length(log2(Double(Self.size))), radix: .radix2, ofType: DSPSplitComplex.self) else { return nil }
    let top = min(Self.high, rate / 2), n = OrbEar.bands
    (fft, window) = (f, vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: Self.size, isHalfWindow: false))
    edges = (0...n).map { Int((Self.low * pow(top / Self.low, Double($0) / Double(n)) / rate * Double(Self.size)).rounded()) }
  }
  func hears(_ s: UnsafeBufferPointer<Float>) -> OrbEar.Heard {
    guard !s.isEmpty else { return OrbEar.Heard() }
    // (the last 1024 of them, also where a device hands over fewer at a time)
    let new = min(s.count, Self.size)
    held.removeFirst(new); held.append(contentsOf: s.suffix(new))
    var out = OrbEar.Heard(level: Self.part(vDSP.rootMeanSquare(held), from: -52, to: -14))
    let shaped = vDSP.multiply(held, window), half = Self.size / 2
    real.withUnsafeMutableBufferPointer { re in imag.withUnsafeMutableBufferPointer { im in
      var split = DSPSplitComplex(realp: re.baseAddress!, imagp: im.baseAddress!)
      shaped.withUnsafeBytes { vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half)) }
      fft.forward(input: split, output: &split)
      for b in 0..<OrbEar.bands {
        let from = min(half - 1, max(1, edges[b])), to = min(half, max(from + 1, edges[b + 1]))
        var most: Float = 0
        for k in from..<to { most = max(most, hypot(re[k], im[k])) }
        // (a full tone gives half the size of the window. High sounds are softer in every voice: they are lifted)
        out.bands[b] = Self.part(most / Float(half), from: -66 - 10 * Float(b) / Float(OrbEar.bands), to: -20 - 14 * Float(b) / Float(OrbEar.bands))
      }
    } }
    return out
  }
  /// where a loudness lies between two others, in decibels
  private static func part(_ v: Float, from: Float, to: Float) -> Float { min(1, max(0, (20 * log10(max(v, 1e-7)) - from) / (to - from))) }
}
