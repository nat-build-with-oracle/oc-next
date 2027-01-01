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
      + L(" ทุก milestone กับ step ใส่ detail (ทำอะไรไป ตรวจอย่างไร ผลเป็นอย่างไร) กับ proof (commit, PR, โค้ดที่แก้ หรือผลตรวจ) เพื่อให้ผมตรวจได้จริง ห้ามเดา อันไหนยังไม่ได้ตรวจให้บอกตรงๆ, afk เป็น true ถ้าทำเองได้ตอนผมไม่อยู่ false ถ้าต้องมีผม, step มี steps ย่อยได้หนึ่งชั้น, ใส่เวลาจริง asked (ผมสั่งเมื่อไร) began กับ ended ในทุกข้อ (due ถ้ามีกำหนดเสร็จ) และ at ใน proof รูปแบบ 2026-12-30T22:41:00+07:00 เอาจาก git หรือ log อย่าเดา ไม่รู้ให้เว้นไว้, state มี done, now, next, blocked ใส่ flow กับ steps เฉพาะหมุดที่กำลังทำ ใส่ ask เฉพาะตอนมีเรื่องให้ผมตัดสินใจ เขียนสั้นๆ ห้ามใส่ความลับ และแก้ไฟล์นี้ทุกครั้งที่ผ่านขั้นหนึ่ง", " Every milestone and step gets a detail (what was done, how it was checked, what came out) and proof (a commit, a PR, the code or the result of a check), so that I can hold it against something. Never guess: say what was not checked. afk is true for what you can do while I am away, false for what needs me. A step may have steps of its own, one level deep. Give each one asked (when I asked for it), began and ended (due when there is a time to be ready), and each proof its at, as 2026-12-30T22:41:00+07:00: out of git or a log, never a guess, and leave out what you do not know. state is done, now, next or blocked. flow and steps only for the milestone you are at, ask only when I have to decide something. Short words, no secrets, and change the file whenever a step is through.")
      : L("ช่วยอัปเดตไฟล์ภารกิจ \(file) ให้ตรงกับตอนนี้ และใส่เวลาจริงทุกข้อ (asked, began, ended แบบ 2026-12-30T22:41:00+07:00) เอาจากแชท git หรือ log อย่าเดา", "Please bring your mission file \(file) up to date, with real times on every one (asked, began, ended as 2026-12-30T22:41:00+07:00): out of the chat, git or a log, never a guess."), reach)
  }
  /// The next one begins at the press. It used to put half a sentence into the field, for the person to end, and was sent like that (1 Jan 2027, #146): the oracle knows best what is open
  func startsMission(_ s: Session, _ w: Watch) {
    let file = "~/.config/oc-next/missions/\((soul(s) as NSString).lastPathComponent).json"
    w.toChat()
    w.says(L("[ภารกิจ] จบชุดนี้แล้ว เริ่มชุดใหม่ใน \(file) ให้เลย: เขียนทับไฟล์เดิมด้วยชื่อใหม่และ milestones ใหม่ทั้งหมด ไม่ต้องเก็บของเก่า แอปเก็บให้แล้ว เรื่องต่อไปเลือกเองจากที่เราคุยกันล่าสุดและงานที่ยังค้าง เรื่องที่ต้องรอผมตัดสินใจใส่เป็น state blocked กับ afk false ใส่เฉพาะเวลาที่รู้จริง แล้วบอกในแชทสั้น ๆ ว่าชุดใหม่มีอะไรบ้าง ถ้าผมอยากได้อย่างอื่น ผมจะบอก",
      "[mission] This one is through. Please start a new one in \(file) now: write a new title and all new milestones over the old ones. No need to keep them, the app has them. Choose what comes next yourself, from what we talked about last and what is still open. What waits for my decision gets state blocked and afk false. Only times that you really know. Then say in the chat in a few words what the new one holds. If I want something else, I tell you."), reach)
  }
  /// one step of it, or a milestone, has nothing that one could hold it against
  func asksForDetail(_ s: Session, _ w: Watch, _ title: String) {
    let file = "~/.config/oc-next/missions/\((soul(s) as NSString).lastPathComponent).json"
    w.toChat()
    w.says(L("[ภารกิจ] ขอรายละเอียดของ “\(title)”: ทำอะไรไป ตรวจอย่างไร ผลเป็นอย่างไร ใส่เป็น detail กับ proof (title กับ link แบบ https หรือ code) ของข้อนั้นใน \(file) อันไหนยังไม่ได้ตรวจให้บอกตรงๆ",
      "[mission] Please tell more of “\(title)”: what was done, how it was checked and what came out. Write it as detail and proof (title with an https link, or code) of that one in \(file), and say plainly what was not checked."), reach)
  }
  private static let missionForm = #"{"title":"…","milestones":[{"title":"…","state":"done"},{"title":"…","state":"now","flow":[{"title":"…","state":"done"}],"steps":[{"title":"…","state":"now","afk":true,"began":"…","say":"…","detail":"…","proof":[{"title":"commit abc123","link":"https://…","at":"…"},{"title":"…","code":"…"}],"steps":[{"title":"…","state":"done"}]}]}],"ask":{"words":"…?","choices":["…","…"]}}"#
}

struct MissionView: View {
  let desk: Desk, w: Watch, s: Session, name: String
  /// milestones that somebody opened or closed by hand
  @State private var turned: Set<Int> = []
  /// steps that are open, by where they stand: "2.0", "2.0.1"
  @State private var opened: Set<String> = []
  /// what is through is folded away, like the steps of an answer; these are drawn out: "m2" the milestones from there on, "1" the steps of the second one, "1.0" the smaller ones in its first
  @State private var past: Set<String> = []
  /// the same mission by the clock: all that began, ended or was proven, the newest first
  @State private var isLine = false
  /// an earlier mission is looked at, by its place among them; nil: this one
  @State private var page: Int?
  var body: some View {
    let old = desk.reach.board.oldMissions[desk.soul(s)] ?? [], i = page.flatMap { old.indices.contains($0) ? $0 : nil }
    if let m = i.map({ old[$0] }) ?? desk.mission(of: s) { there(m, i, old.count).id(i ?? -1) } else { empty }
  }
  /// (where its words need more room than there is, they scroll: else they push the head of the card out of the window, and with it the button that closes it)
  private var empty: some View { ViewThatFits(in: .vertical) { asking.frame(maxHeight: .infinity); ScrollView { asking.padding(.vertical, 20) } } }
  private var asking: some View {
    VStack(spacing: 6) {
      Image(systemName: "flag.fill").font(.system(size: 28, weight: .medium)).foregroundStyle(T.text3).padding(.bottom, 6)
      Txt(L("\(name) ยังไม่ได้เขียนภารกิจ", "\(name) has not written down a mission"), .crew, T.text).multilineTextAlignment(.center)
      Txt(L("ขอให้เขียนได้ แล้วจะเห็นหมุดหมาย ขั้นตอน และเรื่องที่รอคุณตัดสินใจที่นี่", "Ask for it, and its milestones, its steps and what waits for your word stand here"), .body, T.text2).multilineTextAlignment(.center)
      Button(L("ขอให้เขียน", "Ask for it")) { desk.asksForMission(s, w, isNew: true) }.buttonStyle(Pill(kind: .primary, height: 40)).disabled(w.asks != nil || s.isAsleep).padding(.top, 12)
    }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 28).frame(maxWidth: .infinity)
  }
  /// from one to the next; the last is the one that goes on
  private func turner(_ i: Int?, _ many: Int) -> some View {
    let at = i ?? many
    func go(_ to: Int, _ symbol: String, _ words: String) -> some View {
      Button { (turned, opened, isLine) = ([], [], false); page = to == many ? nil : to } label: { Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(T.text).frame(width: 38, height: 34).background(T.ink(0.08), in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand().disabled(to < 0 || to > many).opacity(to < 0 || to > many ? 0.3 : 1).accessibilityLabel(words)
    }
    return HStack(spacing: 10) {
      go(at - 1, "chevron.left", L("ชุดก่อนหน้า", "The one before"))
      Txt(L("ชุดที่ \(at + 1) จาก \(many + 1)", "Mission \(at + 1) of \(many + 1)"), .small.weight(.semibold), T.text2).monospacedDigit()
      go(at + 1, "chevron.right", L("ชุดถัดไป", "The next one"))
      Spacer(minLength: 0)
      if i != nil { HStack(spacing: 5) { Image(systemName: "archivebox.fill").font(.system(size: 11)); Text(L("เก็บไว้แล้ว", "Kept")).font(Role.small.font) }.foregroundStyle(T.text2) }
    }
  }
  /// i: an earlier one, that is only looked at
  private func there(_ m: Mission, _ i: Int?, _ many: Int) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        if many > 0 { turner(i, many).padding(.bottom, 16) }
        HStack(spacing: 15) {
          Circle().stroke(T.ink(0.14), lineWidth: 7).overlay { Circle().trim(from: 0, to: CGFloat(m.done) / CGFloat(m.milestones.count)).stroke(T.done, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90)) }.padding(3.5).frame(width: 70, height: 70)
            .overlay { Text("\(m.done)/\(m.milestones.count)").font(.system(size: 17, weight: .bold)).monospacedDigit().foregroundStyle(T.text) }.accessibilityElement().accessibilityLabel(L("ผ่านแล้ว \(m.done) จาก \(m.milestones.count) หมุด", "\(m.done) of \(m.milestones.count) milestones"))
          VStack(alignment: .leading, spacing: 1) {
            Txt(m.title, .crew, T.text).fixedSize(horizontal: false, vertical: true)
            if let t = m.say { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
            Txt(L("อัปเดต ", "Updated ") + (Date.now.timeIntervalSince1970 * 1000 - m.at < 60_000 ? L("เมื่อกี้", "just now") : L(Resting.since(m.at) + "ก่อน", Resting.since(m.at) + " ago")), .small, T.text2)
          }
        }
        if i == nil, let a = m.ask { question(a, m).padding(.top, 16) }
        let all = Moment.all(m)
        if !all.isEmpty { HStack(spacing: 0) { half(L("แผน", "Plan"), !isLine) { isLine = false }; half(L("ตามเวลา", "By time"), isLine) { isLine = true } }.padding(3).background(T.ink(0.08), in: .capsule).padding(.top, 18) }
        if isLine, !all.isEmpty { timeline(all).padding(.top, 14) } else {
        VStack(alignment: .leading, spacing: 0) { let whole = m.milestones.allSatisfy { $0.state == .done }
          ForEach(Self.runs(m.milestones.map(\.state), whole: whole), id: \.first) { run in
            if let key = run.key.map({ "m\($0)" }) {
              HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 4) { MissionMark(state: .done, size: 24); if past.contains(key) || run.at.last != m.milestones.count - 1 { Rectangle().fill(T.done.opacity(0.55)).frame(width: 2).frame(maxHeight: .infinity) } }
                through(key, L("เสร็จแล้ว \(run.at.count) หมุด", run.at.count == 1 ? "1 milestone done" : "\(run.at.count) milestones done")).padding(.top, -4).padding(.bottom, 16)
                Spacer(minLength: 0)
              }.fixedSize(horizontal: false, vertical: true)
              if past.contains(key) { ForEach(run.at, id: \.self) { i in milestone(m.milestones[i], i, isLast: i == m.milestones.count - 1) } }
            } else { ForEach(run.at, id: \.self) { i in milestone(m.milestones[i], i, isLast: i == m.milestones.count - 1) } }
          } }.padding(.top, 20)
        }
        if i == nil {
          FlowRow(spacing: 8) {
            Button(L("ขออัปเดต", "Ask for an update")) { desk.asksForMission(s, w, isNew: false) }.buttonStyle(Pill(height: 38)).disabled(w.asks != nil || s.isAsleep)
            Button(L("เริ่มชุดใหม่", "Start a new one")) { desk.startsMission(s, w) }.buttonStyle(Pill(height: 38)).disabled(w.asks != nil || s.isAsleep)
          }.padding(.top, 6)
          Txt(L("ชุดนี้จะถูกเก็บไว้ เปิดย้อนดูได้", "This one is kept, and can be looked at again"), .small, T.text2).padding(.top, 8)
        }
      }.padding(.horizontal, 20).padding(.vertical, 18).frame(maxWidth: .infinity, alignment: .leading).thinScrollers()
    }.scrollIndicators(.hidden).frame(maxHeight: .infinity)
  }
  private func half(_ words: String, _ on: Bool, _ then: @escaping () -> Void) -> some View {
    Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { then() } } label: { Text(words).font(.system(size: 14, weight: .semibold)).foregroundStyle(on ? T.onText : T.text2).padding(.horizontal, 14).frame(height: Hand.level).background(on ? T.text : .clear, in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand().accessibilityAddTraits(on ? .isSelected : [])
  }
  /// what belongs together because it was at one time stands together. A press leads to the step
  private func timeline(_ all: [Moment]) -> some View {
    let days = Dictionary(grouping: all) { Calendar.current.startOfDay(for: Date(timeIntervalSince1970: $0.at / 1000)) }.sorted { $0.key > $1.key }
    return VStack(alignment: .leading, spacing: 16) {
      ForEach(days, id: \.key) { day, some in
        VStack(alignment: .leading, spacing: 0) {
          Txt(Moment.day(day), .small.weight(.semibold), T.text2).padding(.bottom, 4)
          ForEach(some) { x in
            Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { isLine = false; opens(x.path) } } label: {
              HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Moment.hour(x.at)).font(.system(size: 14, weight: .semibold)).monospacedDigit().foregroundStyle(T.text).frame(width: 46, alignment: .leading)
                VStack(alignment: .leading, spacing: 0) { Txt(x.title, .body, T.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Txt(x.what + (x.isSeen ? L(" · แอปเห็นเอง", " · the app saw it") : ""), .small, x.kind == .ended ? T.done : x.kind == .began ? T.worksText : T.text2) }
                Spacer(minLength: 0)
              }.padding(.vertical, 6).contentShape(Rectangle())
            }.buttonStyle(.plain).hand().accessibilityElement(children: .ignore).accessibilityLabel("\(Moment.hour(x.at)), \(x.title), \(x.what)" + (x.isSeen ? L(", แอปเห็นเอง", ", the app saw it") : ""))
          }
        }
      }
    }
  }
  private func opens(_ path: [Int]) {
    guard let i = path.first, let m = desk.mission(of: s), m.milestones.indices.contains(i) else { return }
    let isAt = m.milestones[i].state == .now || m.milestones[i].state == .blocked
    if isAt { turned.remove(i) } else { turned.insert(i) }
    // (it may be folded away among those that are through)
    if m.milestones[i].state == .done, let k = Self.runs(m.milestones.map(\.state), whole: false).first(where: { $0.at.contains(i) })?.key { past.insert("m\(k)") }
    for n in 1...2 where path.count > n { past.insert(path.prefix(n).map(String.init).joined(separator: ".")) }
    for n in 2...3 where path.count >= n { opened.insert(path.prefix(n).map(String.init).joined(separator: ".")) }
  }
  /// Every one of them says when. One that has no time says that, too: it is the first thing to ask about
  @ViewBuilder private func clock(_ told: Mission.Stamps?, _ seen: Mission.Stamps?, _ state: Mission.State) -> some View {
    if let c = Moment.line(told, seen, state) { Txt(c, .small, T.text2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) } else { Txt(L("ไม่มีเวลา", "no time"), .small, state == .next ? T.text3 : T.needsText) }
  }
  /// both clocks, and what was said in the chat meanwhile: a step can be held against what really happened at that time
  @ViewBuilder private func times(_ told: Mission.Stamps?, _ seen: Mission.Stamps?, _ state: Mission.State) -> some View {
    if let t = Moment.span(seen, state) { HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: "eye").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.done); Txt(L("แอปเห็นเอง ", "The app’s own clock: ") + t, .small, T.text) } }
    if let t = Moment.span(told, state) {
      let off = Moment.apart(told, seen)
      HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: "pencil").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2); Txt(L("\(name) บอกว่า ", "\(name) says: ") + t, .small, T.text2) }
      if let off { Txt(L("สองเวลานี้ห่างกัน \(off) นาที", "These two are \(off) minutes apart"), .small, T.needsText) }
    }
    if let d = Moment.due(told, state) { HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: "flag.checkered").font(.system(size: 11, weight: .semibold)).foregroundStyle(d.isLate ? T.needsText : T.text2); Txt(d.words, .small, d.isLate ? T.needsText : T.text2) } }
    if let r = Moment.range(told, seen, state) {
      let all = (w.isAll ? w.everywhere.map(\.message) : w.lines), some = all.filter { x in x.author != .note && !x.text.isEmpty && ((x.said ?? x.at).map { r.contains($0) } ?? false) }, first = all.compactMap { $0.said ?? $0.at }.min()
      if !some.isEmpty {
        VStack(alignment: .leading, spacing: 5) {
          Txt(L("ในแชทช่วงนั้น", "In the chat at that time"), .small.weight(.semibold), T.text2)
          ForEach(some.suffix(4)) { x in
            HStack(alignment: .firstTextBaseline, spacing: 9) { Text(Moment.hour((x.said ?? x.at ?? .distantPast).timeIntervalSince1970 * 1000)).font(.system(size: 12.5, weight: .medium)).monospacedDigit().foregroundStyle(T.text2)
              Txt((x.author == .me ? L("คุณ: ", "You: ") : "") + String(x.text.split(whereSeparator: \.isNewline).joined(separator: " ").prefix(160)), .small, T.text).lineLimit(2) }.accessibilityElement(children: .combine)
          }
          if some.count > 4 { Txt(L("และอีก \(some.count - 4) ข้อความ", "and \(some.count - 4) more"), .small, T.text2) }
        }.padding(11).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 12, style: .continuous))
      } else if let first, first > r.lowerBound, w.hasOlder {
        HStack(alignment: .firstTextBaseline, spacing: 10) { Txt(L("แชทที่โหลดไว้ยังไม่ถึงช่วงนั้น", "The chat is not loaded back to that time"), .small, T.text2); Button(L("โหลดเพิ่ม", "Load more")) { w.older(desk.reach) }.buttonStyle(Pill(height: 30)) }
      }
    }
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
        let title = HStack(alignment: .top, spacing: 8) { VStack(alignment: .leading, spacing: 0) { Txt(x.title, isAt ? .row.weight(.semibold) : .row, x.state == .next ? T.text2 : T.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); clock(x.told, x.seen, x.state) }; Spacer(minLength: 0); marks(x.afk, x.proof, x.state).padding(.top, 3); Chevron(open: open).padding(.top, 5) }.contentShape(Rectangle()), says = "\(x.title), \(MissionMark.words(x.state))"
        Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { turned.formSymmetricDifference([i]) } } label: { title }.buttonStyle(.plain).hand().accessibilityLabel(says).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
        if open {
          if let t = x.say { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
          if !x.flow.isEmpty { flow(x.flow) }
          if x.detail != nil || x.proof != nil || x.steps.isEmpty { more(x.title, x.state, x.detail, x.proof) }
          times(x.told, x.seen, x.state)
          VStack(alignment: .leading, spacing: 2) { steps(x.steps, "\(i)") }
        }
      }.padding(.bottom, isLast ? 14 : 20)
    }.fixedSize(horizontal: false, vertical: true)
  }
  /// Those that are through and stand together are one line. key: the first of them; nil: they are shown as they are. (Where nothing else is left there is nothing to fold them away for)
  private struct Run { let at: [Int], key: Int?; var first: Int { at[0] } }
  private static func runs(_ all: [Mission.State], whole: Bool) -> [Run] {
    guard !whole else { return all.isEmpty ? [] : [Run(at: Array(all.indices), key: nil)] }
    var out: [Run] = []
    for (i, x) in all.enumerated() { if x == .done, let l = out.last, let k = l.key { out[out.count - 1] = Run(at: l.at + [i], key: k) } else { out.append(Run(at: [i], key: x == .done ? i : nil)) } }
    return out
  }
  /// all the steps that are through in one line, wherever they stand, and those that are not under it
  @ViewBuilder private func steps(_ all: [Mission.Item], _ at: String, isSmall: Bool = false) -> some View {
    let done = all.indices.filter { all[$0].state == .done }, folds = !done.isEmpty && done.count < all.count
    if folds { through(at, L("เสร็จแล้ว \(done.count) ขั้น", done.count == 1 ? "1 step done" : "\(done.count) steps done")).padding(.vertical, 4) }
    ForEach(all.indices.filter { !folds || past.contains(at) || all[$0].state != .done }, id: \.self) { n in step(all[n], "\(at).\(n)", isSmall: isSmall) }
  }
  private func through(_ key: String, _ words: String) -> some View {
    let open = past.contains(key)
    return Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { past.formSymmetricDifference([key]) } } label: {
      HStack(spacing: 7) { Image(systemName: "checkmark").font(.system(size: 10.5, weight: .bold)).foregroundStyle(T.done); Txt(words, .small.weight(.medium), T.text2).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2).rotationEffect(.degrees(open ? 180 : 0)) }
        .padding(.horizontal, 12).frame(height: Hand.hasTouch ? 36 : 28).background(T.ink(0.06), in: .capsule).contentShape(Capsule())
    }.buttonStyle(.plain).hand().accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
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
            clock(t.told, t.seen, t.state)
            if let d = Moment.due(t.told, t.state) { Txt(d.words, .small, d.isLate ? T.needsText : T.text2) }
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
          times(t.told, t.seen, t.state)
          if !few.isEmpty { VStack(alignment: .leading, spacing: 0) { steps(few, at, isSmall: true) } }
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
            VStack(alignment: .leading, spacing: 0) { Txt(p.title, .body, T.text).lineLimit(2).multilineTextAlignment(.leading); Txt((p.at.map { Moment.hour($0) + " · " } ?? "") + (u.host() ?? "") + u.path(), .small, T.text2).lineLimit(1).truncationMode(.middle) }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2)
          }.padding(.horizontal, 12).padding(.vertical, 8).background(T.ink(over ? 0.12 : 0.07), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().onHover { over = $0 }.accessibilityLabel(L("เปิด \(p.title) ที่ \(u.host() ?? "")", "Open \(p.title) at \(u.host() ?? "")"))
      } else { HStack(alignment: .firstTextBaseline, spacing: 8) { Image(systemName: p.code == nil ? "checkmark.seal" : "chevron.left.forwardslash.chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2); Txt(p.title + (p.at.map { " · " + Moment.hour($0) } ?? ""), .small.weight(.semibold), T.text2).fixedSize(horizontal: false, vertical: true) } }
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

/// One time in a mission: what began, ended or was proven then
struct Moment: Identifiable {
  enum Kind: String { case began, ended, proof }
  let at: Double, title: String, kind: Kind, isSeen: Bool, path: [Int]
  var id: String { "\(kind.rawValue) \(path) \(at) \(title)" }
  @MainActor var what: String { switch kind { case .began: L("เริ่ม", "began"); case .ended: L("เสร็จ", "was through"); case .proof: L("หลักฐาน", "proof") } }
  /// the app's own clock comes before what somebody wrote down
  static func all(_ m: Mission) -> [Moment] {
    var out: [Moment] = []
    func add(_ title: String, _ told: Mission.Stamps?, _ seen: Mission.Stamps?, _ proof: [Mission.Proof]?, _ path: [Int]) {
      if let t = seen?.began ?? told?.began { out.append(Moment(at: t, title: title, kind: .began, isSeen: seen?.began != nil, path: path)) }
      if let t = seen?.ended ?? told?.ended { out.append(Moment(at: t, title: title, kind: .ended, isSeen: seen?.ended != nil, path: path)) }
      for p in proof ?? [] { if let t = p.at { out.append(Moment(at: t, title: p.title, kind: .proof, isSeen: false, path: path)) } }
    }
    for (i, x) in m.milestones.enumerated() {
      add(x.title, x.told, x.seen, x.proof, [i])
      for (n, t) in x.steps.enumerated() { add(t.title, t.told, t.seen, t.proof, [i, n]); for (k, y) in (t.steps ?? []).enumerated() { add(y.title, y.told, y.seen, y.proof, [i, n, k]) } }
    }
    return out.enumerated().sorted { ($0.element.at, $0.offset) > ($1.element.at, $1.offset) }.map(\.element)
  }
  @MainActor static func hour(_ ms: Double) -> String { Say.hour(Date(timeIntervalSince1970: ms / 1000)) }
  @MainActor static func day(_ d: Date) -> String { Calendar.current.isDateInToday(d) ? L("วันนี้", "Today") : Calendar.current.isDateInYesterday(d) ? L("เมื่อวาน", "Yesterday") : String(Say.day(d).dropLast(6)) }
  /// "22:41 – 22:58 · 17 min". (Another day than today says which)
  @MainActor static func span(_ s: Mission.Stamps?, _ state: Mission.State) -> String? {
    guard let s else { return nil }
    func at(_ ms: Double) -> String { let d = Date(timeIntervalSince1970: ms / 1000); return Calendar.current.isDateInToday(d) ? Say.hour(d) : Say.day(d) }
    func long(_ ms: Double) -> String { let n = max(1, Int((ms / 60_000).rounded())); return n < 60 ? L("\(n) นาที", "\(n) min") : L("\(n / 60) ชม. \(n % 60) นาที", "\(n / 60) h \(n % 60) min") }
    switch (s.began, s.ended) {
    case (let b?, let e?): return "\(at(b)) – \(hour(e)) · \(long(e - b))"
    // (how long it has been at it says more than when it began)
    case (let b?, nil): return state == .now ? L("ทำมา \(long(max(0, Date.now.timeIntervalSince1970 * 1000 - b))) · ตั้งแต่ ", "at it for \(long(max(0, Date.now.timeIntervalSince1970 * 1000 - b))) · since ") + at(b) : L("เริ่ม ", "since ") + at(b)
    case (nil, let e?): return L("เสร็จ ", "through at ") + at(e)
    default: return nil
    }
  }
  /// In a few words, for a row: what the app saw comes first, then what was told
  @MainActor static func line(_ told: Mission.Stamps?, _ seen: Mission.Stamps?, _ state: Mission.State) -> String? {
    func at(_ ms: Double) -> String { let d = Date(timeIntervalSince1970: ms / 1000); return Calendar.current.isDateInToday(d) ? Say.hour(d) : Say.day(d) }
    let began = told?.began ?? seen?.began, ended = state == .done ? seen?.ended ?? told?.ended : nil
    if began != nil { return span(Mission.Stamps(began: began, ended: ended), state) }
    if let a = told?.asked { return L("สั่ง ", "asked ") + at(a) + (ended.map { L(" → เสร็จ ", " → through ") + at($0) } ?? "") }
    if let e = ended { return L("เสร็จ ", "through at ") + at(e) }
    return seen?.added.map { L("เพิ่ม ", "added ") + at($0) }
  }
  /// when it shall be through, as long as it is not
  @MainActor static func due(_ told: Mission.Stamps?, _ state: Mission.State) -> (words: String, isLate: Bool)? {
    guard state != .done, let t = told?.due else { return nil }
    let d = Date(timeIntervalSince1970: t / 1000), at = Calendar.current.isDateInToday(d) ? Say.hour(d) : Say.day(d), isLate = d < .now
    return (isLate ? L("เลยกำหนด \(at)", "was due \(at)") : L("กำหนด \(at)", "due \(at)"), isLate)
  }
  /// so many minutes lie between what was told and what was seen, when that is more than ten
  static func apart(_ told: Mission.Stamps?, _ seen: Mission.Stamps?) -> Int? {
    let all = [(told?.began, seen?.began), (told?.ended, seen?.ended)].compactMap { a, b in a.flatMap { a in b.map { abs(a - $0) / 60_000 } } }
    return all.max().flatMap { $0 > 10 ? Int($0.rounded()) : nil }
  }
  /// the time to look for in the chat, a little wider than it was
  static func range(_ told: Mission.Stamps?, _ seen: Mission.Stamps?, _ state: Mission.State) -> ClosedRange<Date>? {
    let b = told?.began ?? seen?.began, e = seen?.ended ?? told?.ended
    guard let from = b ?? e.map({ $0 - 900_000 }) else { return nil }
    let to = e ?? (state == .now ? Date.now.timeIntervalSince1970 * 1000 : from + 900_000)
    return Date(timeIntervalSince1970: from / 1000 - 60)...Date(timeIntervalSince1970: max(from, to) / 1000 + 120)
  }
}
