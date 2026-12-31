import OracleCore
import OracleKit
import SwiftUI

// What an oracle answers is read aloud (OracleKit/Mouth.swift): one answer out of its menu, or every new one of a chat, from the small loudspeaker over its field. It reads when a turn is over and not
// before, what is new since then, and only in the chat that is open: nobody is called to by one they do not look at.

extension Watch {
  /// chats that are read aloud, on this device
  static var aloud = Set(UserDefaults.standard.stringArray(forKey: "aloud") ?? [])
  /// words are known again by themselves: the same answer may come with another id while it grows
  static func voiced(_ words: String) -> String { "\(words.count) \(words.prefix(48))" }
  /// the last answer, when its turn is over
  func answer(_ s: Session) -> String? {
    guard isRead, !isAtWork, Mood(s) != .works, let m = lines.last, m.author == .oracle else { return nil }
    let t = Self.words(m)
    return t.isEmpty ? nil : t
  }
  func turnsAloud(_ s: Session, keeps: Bool) {
    isAloud.toggle()
    // (what stands there already was read: only what comes from now on)
    heardTo = answer(s).map(Self.voiced)
    if isAloud { Self.aloud.insert(Self.seatName(s)) } else { Self.aloud.remove(Self.seatName(s)); Mouth.shared.stops() }
    if keeps { UserDefaults.standard.set(Array(Self.aloud), forKey: "aloud") }
  }
  func readsAloud(_ s: Session, _ reach: any Reaching) {
    guard isAloud, let t = answer(s) else { return }
    let id = Self.voiced(t)
    defer { heardTo = id }
    // (a chat that was opened just now: what it said before is no news)
    if let was = heardTo, was != id { Mouth.shared.says(t, id: id) { try await reach.speak($0) } }
  }
}

/// over the field, at the left: pressed, new answers are read aloud. While one is read a press ends it
struct AloudButton: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let m = Mouth.shared, going = m.reads != nil, words = going ? L("หยุดอ่าน", "Stop reading") : w.isAloud ? L("เลิกอ่านคำตอบให้ฟัง", "No longer read answers aloud") : L("อ่านคำตอบใหม่ให้ฟัง", "Read new answers aloud")
    Button { if going { m.stops() } else { w.turnsAloud(s, keeps: desk.remembers) } } label: {
      HStack(spacing: 5) {
        Image(systemName: going ? "speaker.wave.3.fill" : w.isAloud ? "speaker.wave.2.fill" : "speaker.wave.2").font(.system(size: 12, weight: .medium))
        if going { Text(L("กำลังอ่าน · หยุด", "Reading · Stop")).font(Role.small.weight(.medium).font).lineLimit(1) }
      }.foregroundStyle(going || w.isAloud ? T.text : T.text3).padding(.horizontal, 8).frame(height: Hand.hasTouch ? 38 : 24).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
      .onChange(of: w.answer(s)) { w.readsAloud(s, desk.reach) }.onAppear { if w.heardTo == nil { w.heardTo = w.answer(s).map(Watch.voiced) } }
      .onChange(of: s.id) { m.stops() }.onDisappear { m.stops() }
  }
}
