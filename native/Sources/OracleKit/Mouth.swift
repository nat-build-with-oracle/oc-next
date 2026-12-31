import AVFoundation
import Observation
import OracleCore

// An answer is read aloud (Nat, 31 Dec 2026: "ทำปลั๊กอินให้มันพูดออก"). With the voice that the person has named on the Mac, when there is one (voice.json, OracleCore/Hearing.swift): only then the words
// leave it. Else with the voices of the system, and nothing does. Nothing is kept. One is read at a time, and there is one speaker for the whole app: whoever begins to listen ends it.

@MainActor @Observable public final class Mouth: NSObject {
  public static let shared = Mouth()
  /// the message that is being read
  public private(set) var reads: String?
  /// for a check: nothing is heard, and what would be said is written down here
  @ObservationIgnored public var isMute = Boot.shared.isStage
  @ObservationIgnored public private(set) var said: [String] = []
  @ObservationIgnored private var voice: AVSpeechSynthesizer?
  @ObservationIgnored private var player: AVAudioPlayer?
  @ObservationIgnored private var job: Task<Void, Never>?
  @ObservationIgnored private var last: ObjectIdentifier?
  /// one language after the other, as it stands in the sentence
  public struct Part: Equatable, Sendable { public var text: String, isThai: Bool }

  /// better: a voice that is fetched, when there is one
  public func says(_ text: String, id: String, better: (@Sendable (String) async throws -> Data)? = nil) {
    stops()
    let words = Self.spoken(text), parts = Self.parts(words)
    guard !parts.isEmpty else { return }
    OrbEar.open?.ends(); Ear.open?.gives()
    reads = id
    guard let better else { says(parts); return }
    job = Task { [weak self] in
      let sound = try? await better(words)
      guard let self, !Task.isCancelled, self.reads == id else { return }
      if let sound, self.plays(sound) { return }
      self.says(parts)
    }
  }
  /// no: it is no sound that this device can play
  private func plays(_ d: Data) -> Bool {
    guard let p = try? AVAudioPlayer(data: d), p.duration > 0.2 else { return false }
    if isMute { said.append("fetched: \(String(format: "%.1f", p.duration)) s"); return true }
    loud()
    player = p; p.delegate = self
    return p.play()
  }
  /// (music goes on, softer)
  private func loud() {
    #if os(iOS)
    let s = AVAudioSession.sharedInstance(); try? s.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers]); try? s.setActive(true)
    #endif
  }
  private func says(_ parts: [Part]) {
    if isMute { said.append(parts.map { ($0.isThai ? "th:" : "en:") + $0.text }.joined(separator: " | ")); return }
    loud()
    let v = voice ?? AVSpeechSynthesizer(); voice = v; v.delegate = self
    for p in parts {
      let u = AVSpeechUtterance(string: p.text)
      u.voice = Self.best(p.isThai ? "th-TH" : "en-US"); u.rate = AVSpeechUtteranceDefaultSpeechRate * (p.isThai ? 1.06 : 1); u.postUtteranceDelay = 0
      last = ObjectIdentifier(u); v.speak(u)
    }
  }
  public func stops() {
    guard reads != nil else { return }
    (reads, last) = (nil, nil)
    job?.cancel(); job = nil; player?.stop(); player = nil
    voice?.stopSpeaking(at: .immediate); quiet()
  }
  private func quiet() {
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }
  fileprivate func ends(_ u: ObjectIdentifier) { if u == last { (reads, last) = (nil, nil); quiet() } }
  /// the best one that is on this device: the person may have fetched a better one in the settings
  private static func best(_ l: String) -> AVSpeechSynthesisVoice? {
    AVSpeechSynthesisVoice.speechVoices().filter { $0.language == l && !$0.voiceTraits.contains(.isNoveltyVoice) }.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: l)
  }

  /// What can be said of an answer: its words, without code, tables and addresses, and of a long one the beginning. The rest is there to be read
  public static func spoken(_ text: String, most: Int = 520) -> String {
    var t = Transcript.plain(text).replacingOccurrences(of: #"https?://\S+"#, with: "", options: .regularExpression)
    // (of a path its last name)
    t = t.replacingOccurrences(of: #"(?<![\w/])[~.]?(?:/[\w.@+-]+){2,}/?"#, with: " ", options: .regularExpression)
    let all = t.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains { $0.isLetter || $0.isNumber } }
    var out: [String] = [], n = 0
    for l in all { if n > 0, n + l.count > most { break }; out.append(l.count > most ? cut(l, most) : l); n += l.count }
    if out.count < all.count || all.first.map({ $0.count > most }) == true { out.append(L("ที่เหลืออยู่ในแชท", "The rest is in the chat")) }
    return out.joined(separator: "\n")
  }
  /// at the end of a sentence, or at least of a word
  private static func cut(_ s: String, _ most: Int) -> String {
    let head = s.prefix(most), i = head.lastIndex(where: { ".!?".contains($0) }) ?? head.lastIndex(of: " ")
    return String(i.map { head[...$0] } ?? head).trimmingCharacters(in: .whitespaces)
  }
  /// A Thai voice reads English words badly, and an English one no Thai at all. Digits belong to what stands before them
  public static func parts(_ s: String) -> [Part] {
    var out: [Part] = []
    let hasThai = s.unicodeScalars.contains { (0x0E00...0x0E7F).contains($0.value) }
    for line in s.split(separator: "\n") {
      if !hasThai { out.append(Part(text: String(line), isThai: false)); continue }
      var from = line.startIndex
      for m in line.matches(of: /[A-Za-z][A-Za-z0-9'’&+._-]*(?:\s+[A-Za-z][A-Za-z0-9'’&+._-]*)*/) {
        add(line[from..<m.range.lowerBound], true, &out); add(line[m.range], false, &out); from = m.range.upperBound
      }
      add(line[from...], true, &out)
    }
    return out
  }
  private static func add(_ s: Substring, _ isThai: Bool, _ out: inout [Part]) {
    let t = s.trimmingCharacters(in: .whitespaces)
    guard t.contains(where: { $0.isLetter || $0.isNumber }) else { return }
    out.append(Part(text: t, isThai: isThai))
  }
}
extension Mouth: AVAudioPlayerDelegate {
  nonisolated public func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully: Bool) { Task { @MainActor in if self.player != nil { self.stops() } } }
}
extension Mouth: AVSpeechSynthesizerDelegate {
  nonisolated public func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { let id = ObjectIdentifier(u); Task { @MainActor in ends(id) } }
}
