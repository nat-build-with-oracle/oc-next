import OracleCore
import OracleKit
import SwiftUI

// What an oracle is after: its mission, the milestones on the way, and under the one it is at the steps and a small line from left to right. A question of it stands on top, and a press
// answers in its chat. (Where it comes from: Mission.swift)

extension Desk {
  func mission(of s: Session) -> Mission? { reach.board.missions[soul(s)] }
  /// what was answered to the question that stands there now
  func said(to m: Mission) -> String? { m.ask.flatMap { missionSaid[$0.words] } }
  func answers(_ m: Mission, _ choice: String, _ w: Watch) {
    guard let a = m.ask, said(to: m) == nil, w.asks == nil else { return }
    missionSaid[a.words] = choice
    w.says(L("[ภารกิจ] เรื่อง “\(a.words)” เอา: \(choice)", "[mission] On “\(a.words)” I take: \(choice)"), reach)
  }
  /// it shall write one down, or bring it up to date. The words tell it how: it needs to know nothing before
  func asksForMission(_ s: Session, _ w: Watch, isNew: Bool) {
    let file = "~/.config/oc-next/missions/\((soul(s) as NSString).lastPathComponent).json"
    w.toChat()
    w.says(isNew ? L("ช่วยเขียนภารกิจของคุณเป็นไฟล์ \(file) ผมจะเห็นในแท็บ ภารกิจ ของแอป รูปแบบ JSON: ", "Please write your mission down in the file \(file). I see it in the tab Mission of the app. JSON: ") + Self.missionForm
      + L(" state มี done, now, next, blocked ใส่ flow กับ steps เฉพาะหมุดที่กำลังทำ ใส่ ask เฉพาะตอนมีเรื่องให้ผมตัดสินใจ เขียนสั้นๆ ห้ามใส่ความลับ และแก้ไฟล์นี้ทุกครั้งที่ผ่านขั้นหนึ่ง", " state is done, now, next or blocked. flow and steps only for the milestone you are at, ask only when I have to decide something. Short words, no secrets, and change the file whenever a step is through.")
      : L("ช่วยอัปเดตไฟล์ภารกิจ \(file) ให้ตรงกับตอนนี้", "Please bring your mission file \(file) up to date."), reach)
  }
  private static let missionForm = #"{"title":"…","milestones":[{"title":"…","state":"done"},{"title":"…","state":"now","flow":[{"title":"…","state":"done"}],"steps":[{"title":"…","state":"now","say":"…"}]}],"ask":{"words":"…?","choices":["…","…"]}}"#
}

struct MissionView: View {
  let desk: Desk, w: Watch, s: Session, name: String
  /// milestones that somebody opened or closed by hand
  @State private var turned: Set<Int> = []
  var body: some View {
    if let m = desk.mission(of: s) { there(m) } else { empty }
  }
  private var empty: some View {
    VStack(spacing: 6) {
      Image(systemName: "flag.fill").font(.system(size: 28, weight: .medium)).foregroundStyle(T.text3).padding(.bottom, 6)
      Txt(L("\(name) ยังไม่ได้เขียนภารกิจ", "\(name) has not written down a mission"), .crew, T.text).multilineTextAlignment(.center)
      Txt(L("ขอให้เขียนได้ แล้วจะเห็นหมุดหมาย ขั้นตอน และเรื่องที่รอคุณตัดสินใจที่นี่", "Ask for it, and its milestones, its steps and what waits for your word stand here"), .body, T.text2).multilineTextAlignment(.center)
      Button(L("ขอให้เขียน", "Ask for it")) { desk.asksForMission(s, w, isNew: true) }.buttonStyle(Pill(kind: .primary, height: 40)).disabled(w.asks != nil || s.isAsleep).padding(.top, 12)
    }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 28).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private func there(_ m: Mission) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 15) {
          Circle().stroke(T.ink(0.14), lineWidth: 7).overlay { Circle().trim(from: 0, to: CGFloat(m.done) / CGFloat(m.milestones.count)).stroke(T.done, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90)) }.padding(3.5).frame(width: 70, height: 70)
            .overlay { Text("\(m.done)/\(m.milestones.count)").font(.system(size: 17, weight: .bold)).monospacedDigit().foregroundStyle(T.text) }.accessibilityElement().accessibilityLabel(L("ผ่านแล้ว \(m.done) จาก \(m.milestones.count) หมุด", "\(m.done) of \(m.milestones.count) milestones"))
          VStack(alignment: .leading, spacing: 1) {
            Txt(m.title, .crew, T.text).fixedSize(horizontal: false, vertical: true)
            if let t = m.say { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
            Txt(L("อัปเดต ", "Updated ") + (Date.now.timeIntervalSince1970 * 1000 - m.at < 60_000 ? L("เมื่อกี้", "just now") : L(Resting.since(m.at) + "ก่อน", Resting.since(m.at) + " ago")), .small, T.text2)
          }
        }
        if let a = m.ask { question(a, m).padding(.top, 16) }
        VStack(alignment: .leading, spacing: 0) { ForEach(Array(m.milestones.enumerated()), id: \.offset) { i, x in milestone(x, i, isLast: i == m.milestones.count - 1) } }.padding(.top, 20)
        Button(L("ขออัปเดต", "Ask for an update")) { desk.asksForMission(s, w, isNew: false) }.buttonStyle(Pill(height: 38)).disabled(w.asks != nil || s.isAsleep).padding(.top, 6)
      }.padding(.horizontal, 20).padding(.vertical, 18).frame(maxWidth: .infinity, alignment: .leading).thinScrollers()
    }.scrollIndicators(.hidden).frame(maxHeight: .infinity)
  }
  private func question(_ a: Mission.Ask, _ m: Mission) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      VStack(alignment: .leading, spacing: 2) { Txt(L("รอคุณตัดสินใจ", "Waits for your word"), .small.weight(.semibold), T.needsText); Txt(a.words, .row, T.text).fixedSize(horizontal: false, vertical: true) }
      if let said = desk.said(to: m) { HStack(spacing: 7) { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(T.done); Txt(L("คุณตอบว่า \(said)", "You said: \(said)"), .body, T.text) } }
      else if a.choices.isEmpty { Txt(L("พิมพ์ตอบด้านล่างได้เลย", "Write your answer below"), .small, T.text2) }
      else { FlowRow(spacing: 8) { ForEach(Array(a.choices.enumerated()), id: \.offset) { i, c in Button { desk.answers(m, c, w) } label: { Text(c).lineLimit(1) }.buttonStyle(Pill(kind: i == 0 ? .primary : .quiet, height: 42)).disabled(w.asks != nil) } } }
    }.padding(15).frame(maxWidth: .infinity, alignment: .leading).background(T.needs.opacity(0.13), in: .rect(cornerRadius: 18, style: .continuous))
  }
  private func milestone(_ x: Mission.Milestone, _ i: Int, isLast: Bool) -> some View {
    let has = !x.steps.isEmpty || !x.flow.isEmpty || x.say != nil, isAt = x.state == .now || x.state == .blocked, open = has && isAt != turned.contains(i)
    return HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 4) { MissionMark(state: x.state, size: 24); if !isLast { Rectangle().fill(x.state == .done ? T.done.opacity(0.55) : T.ink(0.16)).frame(width: 2).frame(maxHeight: .infinity) } }
      VStack(alignment: .leading, spacing: 9) {
        let title = HStack(alignment: .top, spacing: 8) { Txt(x.title, isAt ? .row.weight(.semibold) : .row, x.state == .next ? T.text2 : T.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0); if has { Chevron(open: open).padding(.top, 5) } }.contentShape(Rectangle()), says = "\(x.title), \(MissionMark.words(x.state))"
        // (a button that does nothing would only look faint)
        if has { Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { turned.formSymmetricDifference([i]) } } label: { title }.buttonStyle(.plain).hand().accessibilityLabel(says).accessibilityValue(open ? L("กางอยู่", "unfolded") : "") } else { title.accessibilityElement(children: .ignore).accessibilityLabel(says) }
        if open {
          if let t = x.say { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
          if !x.flow.isEmpty { flow(x.flow) }
          ForEach(Array(x.steps.enumerated()), id: \.offset) { _, t in
            HStack(alignment: .top, spacing: 10) { MissionMark(state: t.state, size: 19).padding(.top, 2); VStack(alignment: .leading, spacing: 0) { Txt(t.title, .body, t.state == .done ? T.text2 : T.text).fixedSize(horizontal: false, vertical: true); if let y = t.say { Txt(y, .small, T.text2).fixedSize(horizontal: false, vertical: true) } } }.accessibilityElement(children: .ignore).accessibilityLabel([t.title, MissionMark.words(t.state), t.say ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
          }
        }
      }.padding(.bottom, isLast ? 14 : 20)
    }.fixedSize(horizontal: false, vertical: true)
  }
  /// from left to right, and on in the next line where it has no room
  private func flow(_ all: [Mission.Item]) -> some View {
    FlowRow(spacing: 5) {
      ForEach(Array(all.enumerated()), id: \.offset) { i, x in
        HStack(spacing: 5) {
          if i > 0 { Image(systemName: "arrow.right").font(.system(size: 9.5, weight: .bold)).foregroundStyle(all[i - 1].state == .done ? T.done : T.text3) }
          Text(x.title).font(Role.small.weight(.semibold).font).lineLimit(1).foregroundStyle(x.state == .now ? Color.black.opacity(0.85) : x.state == .done ? T.text : x.state == .blocked ? T.needsText : T.text2)
            .padding(.horizontal, 10).frame(height: 28).background(x.state == .now ? T.works : x.state == .done ? T.done.opacity(0.26) : x.state == .blocked ? T.needs.opacity(0.18) : T.ink(0.08), in: .rect(cornerRadius: 9, style: .continuous))
        }.fixedSize()
      }
    }.accessibilityElement(children: .ignore).accessibilityLabel(all.map { "\($0.title), \(MissionMark.words($0.state))" }.joined(separator: "; "))
  }
}

/// done, at it, still to come, stuck
struct MissionMark: View {
  let state: Mission.State, size: CGFloat
  static func words(_ s: Mission.State) -> String { switch s { case .done: L("เสร็จแล้ว", "done"); case .now: L("กำลังทำ", "at it"); case .next: L("ยังไม่ถึง", "still to come"); case .blocked: L("ติดอยู่", "stuck") } }
  var body: some View {
    Group {
      switch state {
      case .done: Image(systemName: "checkmark").font(.system(size: size * 0.46, weight: .bold)).foregroundStyle(T.done).frame(width: size, height: size).background(T.done.opacity(0.2), in: .circle)
      // (it stands still: a ring that turns says that somebody is at work this moment, and nobody knows that from a file)
      case .now: Circle().strokeBorder(T.works, lineWidth: 3).overlay { Circle().fill(T.works).padding(size * 0.3) }.frame(width: size, height: size)
      case .next: Circle().strokeBorder(T.ink(0.3), lineWidth: 2).frame(width: size, height: size)
      case .blocked: Image(systemName: "exclamationmark").font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(.white).frame(width: size, height: size).background(T.needs, in: .circle)
      }
    }.accessibilityHidden(true)
  }
}
