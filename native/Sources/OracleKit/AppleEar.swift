import AVFoundation
import CoreMedia
import OracleCore
import Speech

// Where no Mac listens, the device turns what was said into words by itself, with the dictation of the system. It stays on the device: the language is fetched from Apple once, and what is said goes nowhere.
// (Measured on 31 Dec 2026 with 120 clips in Thai: 9.6 letters wrong of a hundred. SpeechTranscriber knows no Thai, and `shortDictation` gave nothing back for half of them.)

public enum AppleEar {
  public enum No: Error { case language, empty }
  public static func words(_ pcm: Data, in l: Locale) async throws -> Heard {
    guard let l = await DictationTranscriber.supportedLocale(equivalentTo: l) else { throw No.language }
    let t = DictationTranscriber(locale: l, preset: .longDictation)
    if let r = try await AssetInventory.assetInstallationRequest(supporting: [t]) { try await r.downloadAndInstall() }
    guard let to = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [t]), let b = buffer(pcm, to) else { throw No.empty }
    let said = Task { var s = ""; for try await r in t.results where r.isFinal { s += String(r.text.characters) }; return s }
    let a = SpeechAnalyzer(modules: [t])
    let (all, gives) = AsyncStream.makeStream(of: AnalyzerInput.self)
    gives.yield(AnalyzerInput(buffer: b)); gives.finish()
    do { try await a.start(inputSequence: all); try await a.finalizeAndFinishThroughEndOfInput() } catch { said.cancel(); throw error }
    let words = Spelling.mend(try await said.value)
    guard !words.isEmpty else { throw No.empty }
    return Heard(text: words, by: "Apple")
  }
  private static func buffer(_ pcm: Data, _ to: AVAudioFormat) -> AVAudioPCMBuffer? {
    guard let f = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(Hearing.rate), channels: 1, interleaved: true), let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(pcm.count / 2)) else { return nil }
    b.frameLength = b.frameCapacity
    pcm.withUnsafeBytes { p in if let from = p.baseAddress, let at = b.int16ChannelData?[0] { memcpy(at, from, Int(b.frameLength) * 2) } }
    guard f != to else { return b }
    guard let turns = AVAudioConverter(from: f, to: to), let out = AVAudioPCMBuffer(pcmFormat: to, frameCapacity: AVAudioFrameCount(Double(b.frameLength) * to.sampleRate / f.sampleRate) + 256) else { return nil }
    var isGiven = false, trouble: NSError?
    turns.convert(to: out, error: &trouble) { _, how in if isGiven { how.pointee = .endOfStream; return nil }; isGiven = true; how.pointee = .haveData; return b }
    return trouble == nil && out.frameLength > 0 ? out : nil
  }
}
