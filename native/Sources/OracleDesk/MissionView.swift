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
      + L(" ทุก milestone กับ step ใส่ detail (ทำอะไรไป ตรวจอย่างไร ผลเป็นอย่างไร) กับ proof (commit, PR, โค้ดที่แก้ หรือผลตรวจ) เพื่อให้ผมตรวจได้จริง ห้ามเดา อันไหนยังไม่ได้ตรวจให้บอกตรงๆ, afk เป็น true ถ้าทำเองได้ตอนผมไม่อยู่ false ถ้าต้องมีผม, step มี steps ย่อยได้หนึ่งชั้น, state มี done, now, next, blocked ใส่ flow กับ steps เฉพาะหมุดที่กำลังทำ ใส่ ask เฉพาะตอนมีเรื่องให้ผมตัดสินใจ เขียนสั้นๆ ห้ามใส่ความลับ และแก้ไฟล์นี้ทุกครั้งที่ผ่านขั้นหนึ่ง", " Every milestone and step gets a detail (what was done, how it was checked, what came out) and proof (a commit, a PR, the code or the result of a check), so that I can hold it against something. Never guess: say what was not checked. afk is true for what you can do while I am away, false for what needs me. A step may have steps of its own, one level deep. state is done, now, next or blocked. flow and steps only for the milestone you are at, ask only when I have to decide something. Short words, no secrets, and change the file whenever a step is through.")
      : L("ช่วยอัปเดตไฟล์ภารกิจ \(file) ให้ตรงกับตอนนี้", "Please bring your mission file \(file) up to date."), reach)
  }
  /// one step of it, or a milestone, has nothing that one could hold it against
  func asksForDetail(_ s: Session, _ w: Watch, _ title: String) {
    let file = "~/.config/oc-next/missions/\((soul(s) as NSString).lastPathComponent).json"
    w.toChat()
    w.says(L("[ภารกิจ] ขอรายละเอียดของ “\(title)”: ทำอะไรไป ตรวจอย่างไร ผลเป็นอย่างไร ใส่เป็น detail กับ proof (title กับ link แบบ https หรือ code) ของข้อนั้นใน \(file) อันไหนยังไม่ได้ตรวจให้บอกตรงๆ",
      "[mission] Please tell more of “\(title)”: what was done, how it was checked and what came out. Write it as detail and proof (title with an https link, or code) of that one in \(file), and say plainly what was not checked."), reach)
  }
  private static let missionForm = #"{"title":"…","milestones":[{"title":"…","state":"done"},{"title":"…","state":"now","flow":[{"title":"…","state":"done"}],"steps":[{"title":"…","state":"now","afk":true,"say":"…","detail":"…","proof":[{"title":"commit abc123","link":"https://…"},{"title":"…","code":"…"}],"steps":[{"title":"…","state":"done"}]}]}],"ask":{"words":"…?","choices":["…","…"]}}"#
}

struct MissionView: View {
  let desk: Desk, w: Watch, s: Session, name: String
  /// milestones that somebody opened or closed by hand
  @State private var turned: Set<Int> = []
  /// steps that are open, by where they stand: "2.0", "2.0.1"
  @State private var opened: Set<String> = []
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
    let isAt = x.state == .now || x.state == .blocked, open = isAt != turned.contains(i)
    return HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 4) { MissionMark(state: x.state, size: 24); if !isLast { Rectangle().fill(x.state == .done ? T.done.opacity(0.55) : T.ink(0.16)).frame(width: 2).frame(maxHeight: .infinity) } }
      VStack(alignment: .leading, spacing: 9) {
        let title = HStack(alignment: .top, spacing: 8) { Txt(x.title, isAt ? .row.weight(.semibold) : .row, x.state == .next ? T.text2 : T.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0); marks(x.afk, x.proof, x.state).padding(.top, 3); Chevron(open: open).padding(.top, 5) }.contentShape(Rectangle()), says = "\(x.title), \(MissionMark.words(x.state))"
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { turned.formSymmetricDifference([i]) } } label: { title }.buttonStyle(.plain).hand().accessibilityLabel(says).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
        if open {
          if let t = x.say { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
          if !x.flow.isEmpty { flow(x.flow) }
          if x.detail != nil || x.proof != nil || x.steps.isEmpty { more(x.title, x.state, x.detail, x.proof) }
          VStack(alignment: .leading, spacing: 2) { ForEach(Array(x.steps.enumerated()), id: \.offset) { n, t in step(t, "\(i).\(n)") } }
        }
      }.padding(.bottom, isLast ? 14 : 20)
    }.fixedSize(horizontal: false, vertical: true)
  }
  /// One step: a press tells what was done, and shows what one can hold it against. Its smaller steps stand in it
  private func step(_ t: Mission.Item, _ at: String, isSmall: Bool = false) -> AnyView {
    let open = opened.contains(at), few = t.steps ?? []
    return AnyView(VStack(alignment: .leading, spacing: 8) {
      Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { opened.formSymmetricDifference([at]) } } label: {
        HStack(alignment: .top, spacing: 10) {
          MissionMark(state: t.state, size: isSmall ? 16 : 19).padding(.top, 2)
          VStack(alignment: .leading, spacing: 0) {
            Txt(t.title, isSmall ? .small : .body, t.state == .done ? T.text2 : T.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            if let y = t.say { Txt(y, .small, T.text2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
            if !few.isEmpty, !open { Txt(L("งานย่อย \(few.count { $0.state == .done })/\(few.count)", "\(few.count { $0.state == .done }) of \(few.count) smaller steps"), .small, T.text2) }
          }
          Spacer(minLength: 0)
          marks(t.afk, t.proof, t.state).padding(.top, 1)
          Chevron(open: open).padding(.top, 5)
        }.padding(.vertical, 5).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel([t.title, MissionMark.words(t.state), t.say ?? "", t.afk.map(Self.away) ?? "", t.proof == nil ? "" : L("มีหลักฐาน", "with proof")].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
      if open {
        VStack(alignment: .leading, spacing: 8) {
          more(t.title, t.state, t.detail, t.proof)
          if !few.isEmpty { VStack(alignment: .leading, spacing: 0) { ForEach(Array(few.enumerated()), id: \.offset) { n, x in step(x, "\(at).\(n)", isSmall: true) } } }
        }.padding(.leading, isSmall ? 26 : 29).padding(.bottom, 8)
      }
    })
  }
  /// can it go on while the person is away; and is there something to hold it against
  @ViewBuilder private func marks(_ afk: Bool?, _ proof: [Mission.Proof]?, _ state: Mission.State) -> some View {
    HStack(spacing: 6) {
      if proof != nil { Image(systemName: "checkmark.seal.fill").font(.system(size: 13)).foregroundStyle(T.done) }
      if let afk, state != .done { Text(afk ? "AFK" : L("ต้องมีคุณ", "needs you")).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(afk ? T.text2 : T.needsText).lineLimit(1).fixedSize().padding(.horizontal, 7).frame(height: 20).background(afk ? T.ink(0.09) : T.needs.opacity(0.16), in: .capsule) }
    }
  }
  private static func away(_ afk: Bool) -> String { afk ? L("ทำเองได้ตอนคุณไม่อยู่", "goes on while you are away") : L("ต้องมีคุณ", "needs you") }
  /// what was done, and the proof. Whoever says that something is done and shows nothing is told apart from one who does
  @ViewBuilder private func more(_ title: String, _ state: Mission.State, _ detail: String?, _ proof: [Mission.Proof]?) -> some View {
    if let detail { Txt(detail, .body, T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
    if let proof { VStack(alignment: .leading, spacing: 6) { ForEach(Array(proof.enumerated()), id: \.offset) { ProofRow(p: $1) } } }
    if proof == nil, state == .done || detail == nil {
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Txt(detail == nil ? state == .next ? L("ยังไม่มีรายละเอียด", "No details yet") : L("ยังไม่มีรายละเอียดหรือหลักฐาน", "No details and no proof yet") : L("ยังไม่มีหลักฐาน", "No proof yet"), .small, T.text2)
        Button(L("ขอรายละเอียด", "Ask for it")) { desk.asksForDetail(s, w, title) }.buttonStyle(Pill(height: 30)).disabled(w.asks != nil || s.isAsleep)
      }
    }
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

/// Something a step can be held against: a page, with the address it leads to in sight, or some lines of code
private struct ProofRow: View {
  let p: Mission.Proof
  @Environment(\.openURL) private var open
  @State private var over = false
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let l = p.link, let u = URL(string: l) {
        Button { open(u) } label: {
          HStack(spacing: 9) {
            Image(systemName: "link").font(.system(size: 12, weight: .semibold)).foregroundStyle(T.accentText)
            VStack(alignment: .leading, spacing: 0) { Txt(p.title, .body, T.text).lineLimit(2).multilineTextAlignment(.leading); Txt((u.host() ?? "") + u.path(), .small, T.text2).lineLimit(1).truncationMode(.middle) }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2)
          }.padding(.horizontal, 12).padding(.vertical, 8).background(T.ink(over ? 0.12 : 0.07), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().onHover { over = $0 }.accessibilityLabel(L("เปิด \(p.title) ที่ \(u.host() ?? "")", "Open \(p.title) at \(u.host() ?? "")"))
      } else { HStack(alignment: .firstTextBaseline, spacing: 8) { Image(systemName: p.code == nil ? "checkmark.seal" : "chevron.left.forwardslash.chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2); Txt(p.title, .small.weight(.semibold), T.text2).fixedSize(horizontal: false, vertical: true) } }
      if let c = p.code { Text(c).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(11).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.07), in: .rect(cornerRadius: 12, style: .continuous)) }
    }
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
