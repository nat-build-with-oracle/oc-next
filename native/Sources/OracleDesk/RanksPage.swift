import OracleCore
import OracleKit
import SwiftUI

// Who works most: every oracle in a row of its own, by the turns it had on a day or by how long they took, with what it said last (Nat, 31 Dec 2026: "leader board working turn full page"). An app of
// ours as Rooms is. It is about them, and Heat.swift is about the person: whom one writes to most. What is counted comes from the transcripts themselves (Turns.swift), on every computer

/// what stands on the page of ranks: which day, by what, and what was read of each day
@MainActor @Observable final class Ranks {
  enum By: String, CaseIterable {
    case turns, time
    @MainActor var words: String { self == .turns ? L("จำนวนเทิร์น", "Turns") : L("เวลาทำงาน", "Working time") }
  }
  var by = By(rawValue: UserDefaults.standard.string(forKey: "ranksBy") ?? "") ?? .turns
  /// so many days ago; 0: today
  var back = 0
  /// by the beginning of a day
  private(set) var days: [Date: TurnDay] = [:]
  private(set) var trouble: String?
  /// when today was read last: whoever is at work goes on from there
  private(set) var read = Date.now
  static let most = 7

  static func day(_ back: Int) -> Date { let c = Calendar.current, now = c.startOfDay(for: .now); return c.date(byAdding: .day, value: -back, to: now) ?? now }
  static func words(_ back: Int) -> String { back == 0 ? L("วันนี้", "Today") : back == 1 ? L("เมื่อวาน", "Yesterday") : day(back).formatted(.dateTime.weekday(.abbreviated).day().locale(Locale(identifier: Prefs.shared.lang == .th ? "th_TH" : "en_GB"))) }
  var shown: TurnDay? { days[Self.day(back)] }

  func look(_ desk: Desk) async {
    let from = Self.day(back), to = Calendar.current.date(byAdding: .day, value: 1, to: from) ?? from.addingTimeInterval(86_400), all = desk.reach.board.souls.flatMap(\.bodies).map(\.id)
    guard !all.isEmpty else { return }
    do {
      let d = try await desk.reach.turns(all, from: from.timeIntervalSince1970, to: to.timeIntervalSince1970)
      guard !Task.isCancelled else { return }
      (days[from], read, trouble) = (d, .now, nil)
    } catch is CancellationError {} catch { if !Task.isCancelled { trouble = Say.problem(error.localizedDescription) } }
  }
}

/// one oracle on one day, all its places together
struct Ranked: Identifiable {
  let id: String, soul: Soul, turns: Int, ms: Double
  /// one of its places is at work now
  let isLive: Bool
  let say: String, at: Double
  /// where it said that: a press goes there
  let place: Session
  let hosts: String
  var rank = 0
}

extension Desk {
  /// The day that is looked at, the first in front. A turn that goes on now counts already, with the time it has taken so far
  var ranked: [Ranked] {
    guard let day = ranks.shown else { return [] }
    let by = ranks.by, isToday = ranks.back == 0, now = ranks.read.timeIntervalSince1970 * 1000, dawn = Ranks.day(0).timeIntervalSince1970 * 1000
    var all: [Ranked] = []
    for soul in reach.board.souls {
      let some = soul.bodies.compactMap { b in day.of[b.id].map { (b, $0) } }
      guard !some.isEmpty else { continue }
      var turns = 0, ms = 0.0, isLive = false
      for (b, t) in some {
        (turns, ms) = (turns + t.turns, ms + t.ms)
        // (without herdr's word one cannot tell it from a turn that broke off)
        if isToday, let open = t.open, !b.isAsleep, [.works, .needs].contains(Mood(b)) { (turns, ms, isLive) = (turns + 1, ms + max(0, now - max(open, dawn)), true) }
      }
      guard turns > 0 || ms > 0 else { continue }
      let last = some.max { ($0.1.at ?? 0, $1.0.id) < ($1.1.at ?? 0, $0.0.id) }!
      var seen: Set<String> = []
      let hosts = some.map(\.0.host).filter { seen.insert($0).inserted }.joined(separator: ", ")
      all.append(Ranked(id: soul.id, soul: soul, turns: turns, ms: ms, isLive: isLive, say: Transcript.oneLine(Transcript.plain(last.1.say ?? ""), 280), at: last.1.at ?? 0, place: last.0, hosts: hosts))
    }
    all.sort { a, b in by == .turns ? (b.turns, b.ms, a.id) < (a.turns, a.ms, b.id) : (b.ms, b.turns, a.id) < (a.ms, a.turns, b.id) }
    for i in all.indices { all[i].rank = i + 1 }
    return all
  }
}

struct RanksPage: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  private var ranks: Ranks { desk.ranks }
  var body: some View {
    let all = desk.ranked, side = PluginTiles.side(narrow), most = all.map(value).max() ?? 1, top = narrow ? 0 : min(3, all.count)
    VStack(alignment: .leading, spacing: 0) {
      controls.padding(.top, 16)
      if let day = ranks.shown {
        if !all.isEmpty { sum(all).padding(.top, 18) }
        if !day.silent.isEmpty { Txt(L("ไม่ตอบ จึงไม่ได้นับ: ", "Did not answer, and is not counted: ") + day.silent.joined(separator: ", "), .small, T.needsText).padding(.top, 6) }
        if all.isEmpty { empty } else {
          if top > 0 { HStack(spacing: 14) { ForEach(all.prefix(top)) { RankCard(desk: desk, r: $0, by: ranks.by) } }.fixedSize(horizontal: false, vertical: true).padding(.top, 18) }
          LazyVStack(spacing: 0) { ForEach(all.dropFirst(top)) { RankRow(desk: desk, r: $0, by: ranks.by, part: value($0) / max(1, most)) } }.padding(.top, 12)
        }
        let rest = desk.reach.board.souls.count - all.count
        if rest > 0, !all.isEmpty { Txt(L("อีก \(rest) ตัวไม่มีเทิร์นในวันนี้ที่เลือก", rest == 1 ? "1 more had no turn that day" : "\(rest) more had no turn that day"), .small, T.text2).padding(.top, 16).padding(.horizontal, 10) }
      } else if ranks.trouble == nil {
        HStack(spacing: 10) { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 16, height: 16); Txt(L("กำลังนับจากทุกเครื่อง…", "Counting on every computer …"), .body, T.text2) }.padding(.vertical, 50).frame(maxWidth: .infinity)
      }
      if let t = ranks.trouble {
        VStack(alignment: .leading, spacing: 8) { Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true); Button(L("ลองใหม่", "Try again")) { Task { await ranks.look(desk) } }.buttonStyle(Pill(height: 32)) }.padding(.top, 16)
      }
    }.padding(.horizontal, side).padding(.bottom, 30).frame(maxWidth: .infinity, alignment: .leading).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
      .accessibilityElement(children: .contain).accessibilityLabel(Level.ranks.words)
      // (once for a day that is over, unless a computer was silent; today once a minute, and only while somebody sees it. It begins anew when everybody has answered)
      .task(id: "\(ranks.back) \(desk.reach.board.isAsking) \(desk.isSeen)") {
        guard desk.isSeen else { return }
        repeat {
          await ranks.look(desk)
          if ranks.back > 0, ranks.trouble == nil, ranks.shown?.silent.isEmpty == true { return }
          try? await Task.sleep(for: .seconds(60))
        } while !Task.isCancelled
      }
  }
  private func value(_ r: Ranked) -> Double { ranks.by == .turns ? Double(r.turns) : r.ms }
  private var controls: some View {
    let days = ScrollView(.horizontal) { OneOf(all: Array(0..<Ranks.most), on: ranks.back, words: Ranks.words) { ranks.back = $0 } }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    let by = OneOf(all: Ranks.By.allCases, on: ranks.by, words: \.words) { ranks.by = $0; if desk.remembers { UserDefaults.standard.set($0.rawValue, forKey: "ranksBy") } }
    return Group { if narrow { VStack(alignment: .leading, spacing: 8) { days; by } } else { HStack(spacing: 16) { days; Spacer(minLength: 0); by } } }
  }
  private func sum(_ all: [Ranked]) -> some View {
    let turns = all.reduce(0) { $0 + $1.turns }, ms = all.reduce(0) { $0 + $1.ms }
    return Txt(L("\(all.count) ตัว · \(turns) เทิร์น · \(Say.took(ms / 1000))", "\(all.count) oracles · \(turns) turns · \(Say.took(ms / 1000)) of work"), .crew, T.text).monospacedDigit().accessibilityAddTraits(.isHeader)
  }
  private var empty: some View {
    VStack(spacing: 6) {
      Image(systemName: Level.ranks.symbol).font(.system(size: 34, weight: .medium)).foregroundStyle(T.text3).padding(.bottom, 6)
      Txt(L("ยังไม่มีเทิร์นในวันนั้น", "No turn on that day"), .crew, T.text)
      Txt(L("พอ oracle ทำงานจบหนึ่งเทิร์น อันดับจะขึ้นที่นี่", "As soon as an oracle has finished a turn it stands here"), .body, T.text2).multilineTextAlignment(.center)
    }.frame(maxWidth: .infinity).padding(.vertical, 70)
  }
}

private extension Ranked {
  @MainActor var turnWords: String { L("\(turns) เทิร์น", turns == 1 ? "1 turn" : "\(turns) turns") }
  @MainActor var timeWords: String { Say.took(ms / 1000) }
  @MainActor func large(_ by: Ranks.By) -> String { by == .turns ? turnWords : timeWords }
  @MainActor func small(_ by: Ranks.By) -> String { by == .turns ? timeWords : turnWords }
  @MainActor var words: String { say.isEmpty ? L("ไม่ได้พูดอะไรในวันนั้น", "said nothing that day") : say }
  @MainActor var spoken: String { [L("อันดับ \(rank)", "Rank \(rank)"), soul.name, turnWords, timeWords, isLive ? L("กำลังทำงาน", "working now") : "", hosts, words].filter { !$0.isEmpty }.joined(separator: ", ") }
}
/// its face, with the ring of somebody at work
private struct RankFace: View {
  let desk: Desk, r: Ranked, size: CGFloat
  var body: some View { FaceView(r.soul.face(desk.reach.board), size: size).padding(3.5).overlay { if r.isLive { Circle().strokeBorder(Mood(r.place) == .needs ? T.needs : T.works, lineWidth: 2) } } }
}

/// one of the first three
private struct RankCard: View {
  let desk: Desk, r: Ranked, by: Ranks.By
  @State private var over = false
  var body: some View {
    Button { desk.look(r.place) } label: {
      VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 11) {
          RankFace(desk: desk, r: r, size: 48)
          VStack(alignment: .leading, spacing: 0) { Txt(r.soul.name, .crew, T.text).lineLimit(1); Txt(r.hosts, .small, T.text2).lineLimit(1) }
          Spacer(minLength: 4)
          Text("\(r.rank)").figures(.count).foregroundStyle(r.rank == 1 ? T.text : T.text3)
        }
        VStack(alignment: .leading, spacing: 0) {
          Txt(r.large(by), .beside, T.text).monospacedDigit().lineLimit(1).fixedSize()
          Txt(r.small(by) + (r.isLive ? L(" · กำลังทำงาน", " · working now") : ""), .small, r.isLive ? T.worksText : T.text2).monospacedDigit().lineLimit(1)
        }
        Txt(r.words, .body, r.say.isEmpty ? T.text3 : T.text).lineLimit(4).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .topLeading)
      }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(T.card, in: .rect(cornerRadius: 26, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(T.ink(over ? 0.04 : 0)).strokeBorder(T.ink(0.08), lineWidth: 1))
        .contentShape(.rect(cornerRadius: 26, style: .continuous))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.accessibilityLabel(r.spoken)
  }
}

/// everybody else; on a phone the first three, too
private struct RankRow: View {
  let desk: Desk, r: Ranked, by: Ranks.By, part: Double
  @State private var over = false
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    Button { desk.look(r.place) } label: {
      HStack(alignment: .top, spacing: narrow ? 10 : 14) {
        Text("\(r.rank)").figures(.crewCount).foregroundStyle(r.rank <= 3 ? T.text : T.text2).frame(width: narrow ? 26 : 34, height: 43, alignment: .trailing)
        RankFace(desk: desk, r: r, size: 36)
        if narrow { VStack(alignment: .leading, spacing: 4) { HStack(alignment: .firstTextBaseline) { who; Spacer(minLength: 6); number(.trailing) }; bar; said } } else {
          who.frame(width: 170, alignment: .leading)
          said.frame(maxWidth: .infinity, alignment: .leading)
          VStack(alignment: .trailing, spacing: 5) { number(.trailing); bar }.frame(width: 132)
        }
      }.padding(.vertical, 11).padding(.horizontal, narrow ? 4 : 10).background(T.ink(over ? 0.05 : 0), in: .rect(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.accessibilityLabel(r.spoken).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1).padding(.leading, narrow ? 40 : 58) }
  }
  private var who: some View { VStack(alignment: .leading, spacing: 0) { Txt(r.soul.name, .row.weight(.semibold), T.text).lineLimit(1); Txt(r.hosts, .small, T.text2).lineLimit(1) } }
  private var said: some View { Txt(r.words, .body, r.say.isEmpty ? T.text3 : T.text).lineLimit(2).multilineTextAlignment(.leading) }
  private func number(_ a: HorizontalAlignment) -> some View { VStack(alignment: a, spacing: 0) { Txt(r.large(by), .row.weight(.semibold), T.text).lineLimit(1); Txt(r.small(by), .small, r.isLive ? T.worksText : T.text2).lineLimit(1) }.monospacedDigit().fixedSize() }
  private var bar: some View { Capsule().fill(T.ink(0.08)).frame(height: 5).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(r.isLive ? T.works : T.text2).frame(width: max(5, g.size.width * min(1, part))) } } }
}
