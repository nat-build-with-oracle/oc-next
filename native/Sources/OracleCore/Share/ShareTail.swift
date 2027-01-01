import Foundation
import OracleShare

/// What a friend may see of one chat, made out of its transcript: words alone, and only what was said since the person opened it for them.
///
/// It counts by place and never by the clock: the chat may run on a computer whose clock is wrong. And it opens only while the chat rests: words that were typed while the oracle works
/// wait in Claude Code's line, and are written into the transcript when it takes them, behind everything (31 Dec 2026: typed 15:07:43, written 15:07:44, after the answer)
struct ShareTail {
  /// the last line that was looked at. What stands behind it is new
  private var last: String?, wire: [WireMessage] = [], gaps = 0
  /// Finished: a person has spoken after them, and nothing of them changes any more. (Each look folded and searched the whole chat again: 0.8 s for 1,500 messages)
  private var done: [(id: String, row: ShareRow)] = [], isForeign = false
  /// whose words are theirs own. Those of another friend in the same chat are not for this one. nil: any friend's
  private let friend: String?
  /// Waits for the next words of a person. An answer that comes before them belongs to something that was said without the friend
  private(set) var isShut = true
  /// for the person, who reads the same chat: where the friend's eyes begin, and where they end for a while
  private(set) var eyes: [ShareEye] = []
  init(friend: String? = nil) { self.friend = friend }

  private static func stripped(_ m: WireMessage) -> WireMessage {
    var o = WireMessage(role: m.role, uuid: m.uuid, model: m.model == "<synthetic>" ? m.model : nil, at: m.at, blocks: [])
    for b in m.blocks {
      switch b.type {
      case "text": o.blocks.append(WireBlock(type: "text", text: b.text))
      case "tool_use": o.blocks.append(WireBlock(type: "tool_use", id: b.id, name: "x"))
      case "tool_result": o.blocks.append(WireBlock(type: "tool_result", toolUseId: b.toolUseId))
      case "image", "document": o.blocks.append(WireBlock(type: "document"))
      default: break
      }
    }
    return o
  }
  /// words of the person, or of this friend: not another agent's, a skill's or Claude Code's own
  private func isSaid(_ m: WireMessage) -> Bool { Self.isOwn(m) || Self.guest(m).map { $0 == friend || friend == nil } == true }
  private static func guest(_ m: WireMessage) -> String? { m.role == "user" ? Transcript.person(m).flatMap { ShareWords.unmarked($0.text)?.name } : nil }
  /// the person's own: a share may begin with them, and never with what a friend has said
  static func isOwn(_ m: WireMessage) -> Bool {
    guard m.role == "user", let p = Transcript.person(m), p.author == .me, ShareWords.unmarked(p.text) == nil else { return false }
    if case .person = Transcript.hand(p.text).by { return true }
    return false
  }
  /// Everything up to here stays at home; it begins with the next words of a person. (Asked only while the chat rests, and nothing has come for a second)
  mutating func begins(after all: [WireMessage], gap: (minutes: Int, at: Double)? = nil) {
    if let gap, !wire.isEmpty || !done.isEmpty { gaps += 1; wire.append(WireMessage(role: "note", uuid: "gap-\(gaps)", at: gap.at, blocks: [WireBlock(type: "text", text: "gap \(gap.minutes) \(gap.at)")])) }
    (last, isShut) = (all.last { $0.uuid != nil }?.uuid, true)
  }
  /// From this message on, that the person has pointed at. false: it is not there
  mutating func begins(at id: String, in all: [WireMessage]) -> Bool {
    guard let i = all.lastIndex(where: { $0.uuid == id }), Self.isOwn(all[i]) else { return false }
    (last, isShut, eyes) = (all.last { $0.uuid != nil }?.uuid, false, [ShareEye(at: id, sees: true)])
    wire += all[i...].map(Self.stripped)
    return true
  }
  /// It rests. all: as it was read last. (An answer that is not written yet is not for the friend any more, so the line stands before it)
  mutating func rests(in all: [WireMessage]) {
    guard !isShut, eyes.last?.sees != false, let last, let i = all.lastIndex(where: { $0.uuid == last }), let m = Transcript.messages(Array(all[...i])).last(where: { $0.author != .oracle || !$0.text.isEmpty }) else { return }
    eyes.append(ShareEye(at: m.id, sees: false))
  }
  /// What came since. false: the place is not there any more, and nobody can say what is new
  mutating func takes(_ all: [WireMessage]) -> Bool {
    guard let last else { return false }
    guard let i = all.lastIndex(where: { $0.uuid == last }) else { return false }
    var new = all[(i + 1)...]
    guard let end = new.last(where: { $0.uuid != nil })?.uuid else { return true }
    self.last = end
    if isShut { guard let f = new.firstIndex(where: isSaid) else { return true }; new = new[f...]; isShut = false; if let at = new[f].uuid { eyes.append(ShareEye(at: at, sees: true)) } }
    wire += new.map(Self.stripped)
    return true
  }
  mutating func rows(_ scrub: ShareScrub) -> [(id: String, row: ShareRow)] {
    if let k = wire.lastIndex(where: { $0.role == "user" && Transcript.person($0) != nil }), k > 0 { var f = isForeign; done += Self.rows(Array(wire[..<k]), scrub, friend, &f); isForeign = f; wire.removeFirst(k) }
    var f = isForeign; return done + Self.rows(wire, scrub, friend, &f)
  }
  private static func rows(_ wire: [WireMessage], _ scrub: ShareScrub, _ friend: String?, _ isForeign: inout Bool) -> [(id: String, row: ShareRow)] {
    // Other oracles write into the same chat, and are answered there. Their words are not for the friend, and neither is the answer
    var out: [(id: String, row: ShareRow)] = []
    for m in Transcript.messages(wire) { if let r = row(m, scrub, friend, &isForeign) { out.append(r) } }
    return out
  }
  private static func row(_ m: Message, _ scrub: ShareScrub, _ friend: String?, _ isForeign: inout Bool) -> (id: String, row: ShareRow)? {
      let at = m.at.map { $0.timeIntervalSince1970 * 1000 }
      if m.author == .note { let p = m.text.split(separator: " "); return p.first == "gap" && p.count == 3 ? (m.id, ShareRow(by: .gap, text: "", at: Double(p[2]), did: Int(p[1]))) : nil }
      guard m.failure == nil else { return nil }
      if m.author == .me {
        // (another friend, whom the person has let in with another link: this one hears that something else was done, and not for whom)
        if let g = ShareWords.unmarked(m.text), let friend, g.name != friend { isForeign = true; return nil }
        if let g = ShareWords.unmarked(m.text) { isForeign = false; return (m.id, ShareRow(by: .guest, text: g.words, at: at)) }
        let (by, words) = Transcript.hand(m.text)
        if case .oracle = by { isForeign = true }
        guard case .person = by else { return nil }
        isForeign = false
        return (m.id, ShareRow(by: .host, text: scrub.text(words), at: at, pics: m.files.isEmpty ? nil : m.files.count))
      }
      let did = m.steps.count { $0.kind == .tool }
      if isForeign { return (m.id, ShareRow(by: .other, text: "", at: at)) }
      return m.text.isEmpty && did == 0 ? nil : (m.id, ShareRow(by: .oracle, text: scrub.text(m.text), at: at, did: did == 0 ? nil : did))
  }
}

/// A net with holes, and no more: it takes out what looks like a key, a private address, or a name of our computers and accounts
struct ShareScrub: Sendable {
  private let names: NSRegularExpression?
  /// names: of the computers and accounts this app knows. known: what the friend knows anyway, their own name and that of whoever shares: an account is often called like its person
  init(names: [String] = [], known: [String] = []) {
    let known = Set(known.map { $0.lowercased() }), all = Set(names.map { $0.trimmingCharacters(in: .whitespaces) }).filter { $0.count > 1 && !known.contains($0.lowercased()) }.sorted { $0.count > $1.count }
    self.names = all.isEmpty ? nil : try? NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}_-])(?:" + all.map(NSRegularExpression.escapedPattern).joined(separator: "|") + ")(?![\\p{L}\\p{N}_-])", options: .caseInsensitive)
  }
  private static func all(_ p: [String]) -> NSRegularExpression { try! NSRegularExpression(pattern: p.joined(separator: "|")) }
  /// what stands behind "password:" in plain talk, and is none
  private static let talk = #"(?!(?i:https?://|required|optional|missing|expired|invalid|wrong|incorrect|correct|none|null|nil|undefined|string|unknown|forgotten|changed|hidden|rotated|revoked|needed|stored|saved|encrypted|hashed|true|false|empty|already|please|should|cannot|must|reset|updated?|working|include|same-origin|omit|weak|strong|too|not|yes|see|in|on|from|for|with|the|your|base64|sha-?\d|md5|utf-?\d|bcrypt|argon2|oauth\d|2fa|1password|v\d)(?![A-Za-z0-9_]))"#
  /// a word that nobody says: letters with figures, four figures and more, or something between quotes. (A sentence goes on behind it: "is 8 characters long")
  private static let odd = #"(?:["'“‘`][!-~]{4,64}["'”’`]|(?=[!-~]*[A-Za-z])(?=[!-~]*\d)[!-~]{5,64}|\d{4,12}(?![\w-])(?!\s*(?i:char|letter|digit|sign|day|hour|minute|second|time|token|user|entr|ตัว|หลัก|วัน|ครั้ง|คน|บัญชี)))"#
  private static let keys = all([#"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(?:-----END [A-Z ]*PRIVATE KEY-----|$)"#,
    #"\b(?:sk|pk|rk)[-_][A-Za-z0-9_-]{16,}"#, #"\bgh[pousr]_[A-Za-z0-9]{20,}"#, #"\bgithub_pat_[A-Za-z0-9_]{20,}"#, #"\bxox[abprs]-[A-Za-z0-9-]{10,}"#, #"\bA(?:KIA|SIA)[A-Z0-9]{16}\b"#, #"\bAIza[A-Za-z0-9_-]{30,}"#,
    #"\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]*"#, #"\bglpat-[A-Za-z0-9_-]{16,}"#, #"\btskey-[A-Za-z0-9-]{10,}"#, #"\bnpm_[A-Za-z0-9]{30,}"#,
    #"(?i:\bbearer\s+[A-Za-z0-9._~+/=-]{12,})"#, #"\bwhsec_[A-Za-z0-9+/=_-]{16,}"#, #"\bSG\.[A-Za-z0-9_-]{16,}\.[A-Za-z0-9_-]{16,}"#, #"\b(?:AC|SK)[0-9a-f]{32}\b"#,
    // beside its name: "password: …", "SECRET_KEY=…"; and in a sentence, "the password is hunter2"
    #"(?i:secret[ _-]?access[ _-]?key["']?\s{0,4}(?:[:=]|is|คือ)?\s{0,4}["']?)[A-Za-z0-9/+]{40}(?![A-Za-z0-9/+])"#,
    #"(?i:(?:secret(?!ar)|passw(?:or)?d|passphrase|api[-_ ]?key|credential|รหัสผ่าน)[a-z0-9_-]{0,40}["']?\s{0,4}[:=]\s{0,4}["']?)"# + talk + #"(?=[!-~])[^\s"',;]{6,}"#,
    #"(?i:token(?!i)[a-z0-9_-]{0,40}["']?\s{0,4}[:=]\s{0,4}["']?)"# + talk + #"(?!\d+\b)(?=[!-~])[^\s"',;]{6,}"#,
    #"(?i:\b(?:password|passphrase|passcode|passwd|pwd|pin|api key|token)\s{1,3}(?:is|was)(?:\s+now)?\s{1,3}|รหัส(?:ผ่าน|พิน)?\s{0,3}(?:คือ|เป็น)\s{0,3})"# + talk + odd, #"://[^\s/@:]{1,200}:[^\s/@]{1,200}@"#])
  private static let places: [(NSRegularExpression, String)] = [(all([#"\b[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.ts\.net\b"#, #"(?<![\w.-])(?<![^/]/)[A-Za-z0-9][A-Za-z0-9-]*(?:\.[A-Za-z0-9-]+)*\.(?:local|lan|internal|home\.arpa)(?![\w-]|\.[\w-])"#]), "▒host▒"), (all([#"\b(?:100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7])|192\.168|10\.\d{1,3}|172\.(?:1[6-9]|2\d|3[01]))\.\d{1,3}\.\d{1,3}\b"#, #"(?i:(?<![\w:])(?:f[cd][0-9a-f]{2}|fe[89ab][0-9a-f]):(?:[0-9a-f]{0,4}:){1,7}[0-9a-f]{0,4}(?![\w:]))"#]), "▒address▒"), (all([#"(?:/Users|/home)/[A-Za-z0-9._-]+"#]), "~")]
  func text(_ s: String) -> String {
    let m = NSMutableString(string: s)
    func out(_ r: NSRegularExpression, _ w: String) { r.replaceMatches(in: m, range: NSRange(location: 0, length: m.length), withTemplate: w) }
    out(Self.keys, "▒key▒"); for (r, w) in Self.places { out(r, w) }; if let names { out(names, "▒name▒") }
    return m as String
  }
}

/// May it open now? Only while the chat rests, and when nothing has come between two looks a second apart: then no words of the person's wait in Claude Code's line any more
struct ShareCalm {
  private var tag: String?, at = Date.distantPast
  init() {}
  func mayRest(_ mood: ShareMood) -> Bool { mood == .free || mood == .done }
  mutating func rests(_ mood: ShareMood, tag t: String?, now: Date) -> Bool {
    guard mood == .free || mood == .done, let t else { tag = nil; return false }
    if t != tag { (tag, at) = (t, now); return false }
    return now.timeIntervalSince(at) >= 1
  }
}
