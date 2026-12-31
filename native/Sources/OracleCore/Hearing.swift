import Foundation

// What somebody says becomes words in the field of a chat (Nat, 31 Dec 2026: "voice in"). They are there to be read, and nothing is sent by it. The sound is held in memory for as long as it takes, goes
// to whoever turns it into words, and is gone: no file, no log, no copy on the way.
//   The Mac asks a service that listens on itself, named in voice.json in the folder of the apps: {"url": "http://…/v1/audio/transcriptions", "name": "…", "words": {"ดีพลอย": "deploy"}}. Any that answers
// as OpenAI's does (multipart, a field called file, {"text": …}) will do. Without one the device turns it into words by itself (OracleKit/AppleEar.swift).

/// what was heard. by: who turned it into words, for the person to know
public struct Heard: Codable, Equatable, Sendable {
  public var text: String, by: String
  public init(text: String, by: String) { (self.text, self.by) = (text, by) }
}
/// speaks: who says something aloud, as OpenAI's /v1/audio/speech does it ({"input": …, "voice": …}, and sound comes back). {"url": …} is who listens; either may be missing
struct VoicePlace: Codable, Sendable { var url: String?; var name: String?; var words: [String: String]?; var speaks: Speaker?
  struct Speaker: Codable, Sendable { var url: String; var voice: String?; var name: String? }
}
struct DoorSpeech: Codable, Sendable { var text: String }

/// sound as the app has it: 16 bit, one channel, 16 000 a second
public enum Hearing {
  public static let rate = 16_000, most = 120.0
  static let head = 44
  /// with the 44 letters in front that make it a WAV
  public static func wav(_ pcm: Data) -> Data {
    func n(_ v: Int, _ bytes: Int) -> Data { withUnsafeBytes(of: UInt32(v).littleEndian) { Data($0.prefix(bytes)) } }
    var d = Data("RIFF".utf8) + n(36 + pcm.count, 4) + Data("WAVEfmt ".utf8)
    d += n(16, 4) + n(1, 2) + n(1, 2) + n(rate, 4) + n(rate * 2, 4)
    d += n(2, 2) + n(16, 2) + Data("data".utf8) + n(pcm.count, 4)
    return d + pcm
  }
  /// nil: it is not one of ours
  static func pcm(_ wav: Data) -> Data? {
    guard wav.count > head, wav.prefix(4) == Data("RIFF".utf8), wav.dropFirst(36).prefix(4) == Data("data".utf8) else { return nil }
    return Data(wav.dropFirst(head))
  }
  /// Whoever listens takes half a minute at most and cuts the rest where it happens to be. So it is cut here, in the quietest fifth of a second of the last third of each piece: there no word is cut in two
  static func pieces(_ pcm: Data, seconds: Double = 28) -> [Data] {
    let most = Int(seconds) * rate, all = pcm.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }, step = rate / 5
    var out: [Data] = [], at = 0
    while all.count - at > most {
      var best = (at + most, Int.max), i = at + most * 2 / 3
      while i + step <= at + most { let loud = all[i..<(i + step)].reduce(0) { $0 + abs(Int($1)) }; if loud < best.1 { best = (i + step / 2, loud) }; i += step / 2 }
      out.append(all[at..<best.0].withUnsafeBytes { Data($0) }); at = best.0
    }
    if at < all.count { out.append(all[at...].withUnsafeBytes { Data($0) }) }
    return out
  }
}

/// Words that are English and are said in Thai: who listens writes them as they sound. The list knows how they are usually written then; the person's own stand in voice.json
public enum Spelling {
  static let known: [(String, String)] = [
    ("worktree", "เวิร์กทรีย์|เวิร์คทรีย์|เวิร์กทรี|เวิร์คทรี|เวิกทรี|เวิร์ก ทรี|เวิร์ค ทรี|เวิร์ก three|เวิร์ค three|เวิร์ก tree|เวิร์ค tree|work tree|work three|เวบทรี|เว็บทรี|เวบ ทรี|เว็บ ทรี|เวิร์บทรี"),
    ("herdr", "เฮอร์เดอร์|เฮิร์ดเดอร์|เฮิร์ดเดอ|เฮอเดอร์"), ("oracle", "ออราเคิ้ล|ออราเคิล|โอราเคิล|ออเรเคิล|โอเรเคิล|ออราเกล|ออราเกิล|ออราเกิ้ล|ออราเคล"), ("cache", "แคชช์|แคช(?!เชียร์)"),
    ("plugin", "ปลั๊กอิน|พลั๊กอิน|พลักอิน"), ("deploy", "ดีพลอย|ดีพล็อย|ดิพลอย"), ("merge", "เมิร์จ|เมิร์ช|เมอร์จ"), ("issue", "อิชชู่|อิชชู|อิสชู|อิซชู"), ("canvas", "แคนวาส|แคนวัส|แคนวาซ"),
    ("token", "โทเคน|โทเค่น|โทเคิน"), ("relic", "เรลิค|เรลิก|รีลิค"), ("session", "เซสชั่น|เซสชัน|เซชชั่น|เซ็สชั่น"), ("branch", "บรานช์|แบรนช์"), ("commit", "คอมมิต|คอมมิท"), ("release", "รีลีส|รีลีซ"),
    ("repo", "รีโป้|รีโป|เรโป"), ("GitHub", "กิตฮับ|กิทฮับ|กิ๊ทฮับ"), ("TestFlight", "เทสต์ไฟลท์|เทสไฟลท์|เทสต์ไฟลต์|เทสไฟล์ท"), ("Discord", "ดิสคอร์ด|ดิสคอด"), ("dashboard", "แดชบอร์ด"), ("prompt", "พรอมป์ต|พรอมต์|พร้อมท์"), ("บั๊ก", "บั็ก"),
  ]
  public static func mend(_ text: String, own: [String: String] = [:]) -> String {
    var t = text.precomposedStringWithCanonicalMapping
    // (the person's own first, and the longer ones before the shorter. An English word stands apart from Thai ones)
    for (from, to) in own.sorted(by: { $0.key.count > $1.key.count }) where !from.isEmpty { t = t.replacingOccurrences(of: from, with: to.allSatisfy(\.isASCII) ? " \(to) " : to, options: .caseInsensitive) }
    for (to, how) in known { t = t.replacingOccurrences(of: how, with: to.allSatisfy(\.isASCII) ? " \(to) " : to, options: [.regularExpression, .caseInsensitive]) }
    return t.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression).replacingOccurrences(of: #" +([,.!?])"#, with: "$1", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

extension PurrError {
  /// nobody on that Mac turns sound into words; and: too long, or no sound at all
  public static let noMouth = "nobody speaks there", noEar = "nobody listens there", noSound = "that is no sound of ours"
}

extension Reach {
  /// wav: as `Hearing.wav` makes it
  public func hear(_ wav: Data) async throws -> Heard {
    // (a check, and pictures: made-up computers have nobody who listens)
    if shell is DemoShell, let t = ProcessInfo.processInfo.environment["OC_NEXT_HEARS"] { return Heard(text: Spelling.mend(t), by: "a stand-in") }
    guard let pcm = Hearing.pcm(wav), !pcm.isEmpty, pcm.count.isMultiple(of: 2), Double(pcm.count) <= (Hearing.most + 5) * Double(Hearing.rate * 2) else { throw PurrError(status: 400, message: PurrError.noSound) }
    guard let v = voice, let u = v.url.flatMap(URL.init(string:)), ["http", "https"].contains(u.scheme), u.host != nil else { throw PurrError(status: 501, message: PurrError.noEar) }
    var said: [String] = []
    for p in Hearing.pieces(pcm) { said.append(try await Self.listens(u, Hearing.wav(p))) }
    return Heard(text: Spelling.mend(said.joined(separator: " "), own: v.words ?? [:]), by: v.name ?? u.host ?? "")
  }
  /// Says something with the voice that is named in voice.json: a better one than the device has, and it may be one that costs. The words go to that service, and nowhere else
  public func speak(_ text: String) async throws -> Data {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, text.count <= 1_200 else { throw PurrError(status: 400, message: "not understood") }
    guard let v = voice?.speaks, let u = URL(string: v.url), ["http", "https"].contains(u.scheme), u.host != nil else { throw PurrError(status: 501, message: PurrError.noMouth) }
    struct Ask: Encodable { var model = "tts-1", input: String, voice: String, response_format = "mp3" }
    var q = URLRequest(url: u, timeoutInterval: 40)
    q.httpMethod = "POST"; q.setValue("application/json", forHTTPHeaderField: "Content-Type"); q.httpBody = try JSONEncoder().encode(Ask(input: text, voice: v.voice ?? "alloy"))
    guard let (d, r) = try? await URLSession(configuration: .ephemeral).data(for: q), (r as? HTTPURLResponse)?.statusCode == 200, d.count > 400, d.count < 20_000_000 else { throw PurrError(status: 502, message: PurrError.noMouth) }
    return d
  }
  private static func listens(_ u: URL, _ wav: Data) async throws -> String {
    let line = "oc-next-\(UUID().uuidString)"
    var q = URLRequest(url: u, timeoutInterval: 25)
    q.httpMethod = "POST"; q.setValue("multipart/form-data; boundary=\(line)", forHTTPHeaderField: "Content-Type")
    q.httpBody = Data("--\(line)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"voice.wav\"\r\nContent-Type: audio/wav\r\n\r\n".utf8) + wav + Data("\r\n--\(line)--\r\n".utf8)
    struct Said: Decodable { var text: String? }
    // (nothing of it stays: no cache on this disk)
    guard let (d, r) = try? await URLSession(configuration: .ephemeral).data(for: q), (r as? HTTPURLResponse)?.statusCode == 200, let t = try? JSONDecoder().decode(Said.self, from: d) else { throw PurrError(status: 502, message: PurrError.noEar) }
    return t.text ?? ""
  }
}
