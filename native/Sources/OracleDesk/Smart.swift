import OracleCore
import OracleKit
import SwiftUI

// Who may well sleep? With eighty of them nobody remembers. So the app says it: who has been quiet for hours, who only a while, and whom it would leave awake, each with the
// time of its last words. It only proposes. Who sleeps is what the person ticked, and nobody sleeps before the press.

enum Advice: Int, CaseIterable {
  case now, look, awake
  /// quiet for so long, and one may let it sleep without a second thought, ms
  static let long: Double = 3 * 3_600_000, short: Double = 30 * 60_000
  @MainActor var words: String { switch self { case .now: L("หลับได้เลย", "May well sleep"); case .look: L("ดูก่อน", "Have a look first"); case .awake: L("ให้ตื่นไว้", "Leave awake") } }
  @MainActor var why: String { switch self { case .now: L("เงียบเกิน 3 ชั่วโมง", "quiet for over 3 hours"); case .look: L("เพิ่งเงียบไม่นาน หรือคุณปักไว้", "quiet for a while, or pinned by you"); case .awake: L("ทำงานอยู่ รอคุณ มีบอท หรือเพิ่งคุยกัน", "at work, waiting for you, with a bot, or just talked") } }
}

/// whom one talks to a lot, and whom one pinned: asked for once, and not for each of eighty
@MainActor struct Advisor {
  let desk: Desk, often: Set<String>, pinned: Set<String>, now = Date.now.timeIntervalSince1970 * 1000
  init(_ desk: Desk) { (self.desk, often, pinned) = (desk, Set(desk.oftens.map { desk.soul($0.session) }), Set(desk.files.state.pinned)) }
  func advice(_ s: Session, _ stirs: [Stir] = []) -> Advice {
    guard [.done, .free].contains(Mood(s)), stirs.isEmpty, desk.canSleep(s), !often.contains(desk.soul(s)) else { return .awake }
    let at = desk.heard(s)
    // (nobody knows since when: then it is no advice)
    guard at > 0 else { return .look }
    return now - at < Advice.short ? .awake : now - at < Advice.long || pinned.contains(s.spot) ? .look : .now
  }
}

extension Desk {
  /// when it said something last, ms; where no app has read that, when its transcript grew. 0: nobody knows
  func heard(_ s: Session) -> Double { let at = said(s); return at > 0 ? at : reach.board.sizes[s.id]?.changed ?? 0 }
  /// those of all computers who may well sleep
  var sleepers: [Session] { let a = Advisor(self); return machines.flatMap(\.sessions).filter { a.advice($0) == .now } }
  func askSmart() {
    let all = machines.flatMap(\.sessions)
    ask(many: all, L("ทุกเครื่อง", "All computers"), only: Set(sleepers.map(\.id)))
    many?.isFull = true
  }
  /// "13:05 · 4 h"; of another day "Tue 13:05 · 1 d"
  static func quiet(_ at: Double) -> String { let d = Date(timeIntervalSince1970: at / 1000); return (Calendar.current.isDateInToday(d) ? Say.hour(d) : Say.day(d)) + " · " + Resting.since(at) }
}

/// Under those at work, when it is worth it: how many may well sleep. Put away it stays away for half a day
struct SmartLine: View {
  let desk: Desk
  @Environment(\.isPhone) private var phone
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let n = Date.now.timeIntervalSince1970 - desk.hushed < 43_200 ? 0 : desk.sleepers.count
    if n >= 3 {
      HStack(spacing: 4) {
        Button { desk.askSmart() } label: {
          HStack(spacing: 12) {
            Image(systemName: Resting.moon).font(.system(size: 16, weight: .semibold)).foregroundStyle(T.onText).frame(width: 36, height: 36).background(T.text, in: .circle)
            VStack(alignment: .leading, spacing: 0) {
              Txt(L("\(n) ตัวหลับได้แล้ว", "\(n) may well sleep"), .row, T.text).lineLimit(1)
              Txt(L("เงียบเกิน 3 ชั่วโมง คืนหน่วยความจำ\(Resting.room(n))", "Quiet for over 3 hours. Frees \(Resting.room(n))"), .small, T.text2).lineLimit(narrow ? 2 : 1).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if !phone { Txt(L("ดูว่ามีใครบ้าง", "See who"), .small.weight(.semibold), T.text).fixedSize() }; Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2)
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).hand().accessibilityLabel(L("\(n) ตัวหลับได้แล้ว ดูว่ามีใครบ้าง", "\(n) may well sleep. See who"))
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { desk.hushed = Date.now.timeIntervalSince1970 } } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2).frame(width: phone ? 44 : 36, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ไว้ทีหลัง", "Not now"))
      }.padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 8).background(T.well, in: .rect(cornerRadius: 18, style: .continuous)).padding(.horizontal, narrow ? 12 : 24).padding(.bottom, 16)
    }
  }
}
