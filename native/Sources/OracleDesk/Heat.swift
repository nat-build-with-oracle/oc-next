import OracleCore
import OracleKit
import SwiftUI

// Whom one talks to most, as a rank: the first three of the last day have a badge wherever their face stands, the hotter the more. It counts what the person wrote in one of the
// apps, to all places of an oracle together. A colour of its own: yellow is at work, orange waits, teal has finished, and a blue number is what nobody has read.

struct Heat: Equatable {
  let rank: Int, times: Int
  /// 1 for the first, less for whoever hears less
  let warmth: Double
  @MainActor var place: String { L("ที่ \(rank)", rank == 1 ? "1st" : rank == 2 ? "2nd" : rank == 3 ? "3rd" : "\(rank)th") }
  @MainActor var words: String { L("คุย \(times) ครั้ง", times == 1 ? "1 message" : "\(times) messages") }
  @MainActor var spoken: String { L("คุยบ่อยเป็นอันดับ \(rank) \(times) ครั้งในหนึ่งวัน", "\(place) of those you talk to, \(times) messages in a day") }
  var ink: Color { Color(light: RGB("#C2255C").mixed(.white, 0.42 * (1 - warmth)), dark: RGB("#F0427F").mixed(.black, 0.5 * (1 - warmth))) }
  static let text = Color(light: RGB("#B01E52"), dark: RGB("#FF7BA8"))
}

/// what `heats` was reckoned from
struct HeatKept { let souls: [Soul], talks: [String: [Double]], minute: Int, all: [String: Heat] }

extension Desk {
  /// by an oracle's id: everybody one wrote to three times or more within the last day
  var heats: [String: Heat] {
    let now = Date.now.timeIntervalSince1970 * 1000, talks = files.talks, souls = reach.board.souls, minute = Int(now / 60_000)
    if let k = heatKept, k.minute == minute, k.talks == talks, k.souls == souls { return k.all }
    var times: [String: Int] = [:]
    if !talks.isEmpty {
      for s in souls { for spot in Set(s.bodies.map(\.spot)) { if let t = talks[spot] { times[s.id, default: 0] += Talks.count(t, now: now) } } }
    }
    let line = times.filter { $0.value >= Talks.times }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }, most = Double(line.first?.value ?? 1)
    let all = Dictionary(uniqueKeysWithValues: line.enumerated().map { i, x in (x.key, Heat(rank: i + 1, times: x.value, warmth: Double(x.value) / most)) })
    heatKept = HeatKept(souls: souls, talks: talks, minute: minute, all: all)
    return all
  }
  func heat(_ s: Session) -> Heat? { heats[soul(s)] }
}

/// "1st", on the rim of a face or in the chip of a pin. The first three alone
struct HeatBadge: View {
  let heat: Heat, ground: Color
  var body: some View {
    if heat.rank <= 3 {
      Text(heat.place).font(.system(size: 11.5, weight: .bold)).foregroundStyle(.white).lineLimit(1).fixedSize().padding(.horizontal, 6).frame(height: 19).background(heat.ink, in: .capsule).padding(2).background(ground, in: .capsule).accessibilityHidden(true)
    }
  }
}
