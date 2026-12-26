import OracleCore
import OracleKit
import SwiftUI

/// which task is open, and which were started here. The details and a new task set it from outside
@MainActor @Observable final class TaskPlace {
  static let shared = TaskPlace()
  var path: [String] = []
  /// asked to run, and purrbot has not said so yet
  private(set) var starting: Set<String> = []
  @ObservationIgnored private var began: [String: Date] = [:]
  func show(_ job: Job?, _ nav: Nav) {
    path = job.map { [$0.id] } ?? []
    nav.sheet = nil
    if nav.panelIsLayer { nav.panel = nil }
    nav.page = .tasks
  }
  func state(_ j: Job) -> Job.State { starting.contains(j.id) ? .doing : j.state }
  /// purrbot tells when a task was given, not when it began: right for all that start at once. One that waited and was
  /// started here counts from then
  func since(_ j: Job) -> Date { began[j.id] ?? j.created }
  func run(_ j: Job, _ s: OracleStore) {
    began[j.id] = .now
    starting.insert(j.id)
    s.run(j)
    Task {
      // as long as it stands there as before; a short one may be done already when purrbot speaks of it
      for _ in 0..<80 where s.jobs.first(where: { $0.id == j.id }) == j { try? await Task.sleep(for: .seconds(0.1)) }
      starting.remove(j.id)
    }
  }
}

/// what the oracles were given to do on their own, and what came of it: what runs, what failed, what waits, what is done
struct TasksView: View {
  let nav: Nav
  /// a new task is made at the foot of the window, not up here
  var hasFoot = false
  var close: (() -> Void)?
  @State private var all = false
  /// with none at all the page itself has the button
  private var canAdd: Bool { nav.canGiveJob && !nav.store.jobs.isEmpty }
  var body: some View {
    @Bindable var place = TaskPlace.shared
    let jobs = nav.store.jobs, by = Dictionary(grouping: jobs) { place.state($0) }
    NavigationStack(path: $place.path) {
      Group {
        if nav.store.workers.isEmpty {
          Nothing(symbol: "person.2", title: L("ยังไม่มีใครรับงานได้", "Nobody can take tasks yet"),
                  words: L("งานมอบได้เฉพาะ oracle ที่อยู่ในทีม เพิ่ม oracle เข้าทีมใน purrbot แล้วจะเห็นที่นี่", "Only an oracle in a team can take a task. Add one to a team in purrbot and it shows up here."))
        } else if jobs.isEmpty {
          Nothing(symbol: "checklist", title: L("ยังไม่มีงาน", "No tasks yet"),
                  words: L("มอบงานให้ oracle แล้วไปทำอย่างอื่นได้เลย เสร็จแล้วผลจะอยู่ที่นี่", "Give an oracle a task and do something else. The result shows up here."),
                  button: L("มอบงานใหม่", "New task")) { nav.sheet = .newJob(nav.chat) }
        } else {
          let open = [Job.State.doing, .failed, .todo].filter { by[$0] != nil }, done = by[.done] ?? []
          ScrollView {
            TwoSides(hasBoth: !open.isEmpty && !done.isEmpty) {
              if let t = LineTrouble.now(nav.store) { TroubleCard(trouble: t) }
              ForEach(open, id: \.self) { s in part(s, by[s] ?? []) }
            } second: {
              if !done.isEmpty { part(.done, done) }
            }
          }
        }
      }
      .newHere(nav, canAdd ? .task : nil, hasFoot: hasFoot)
      .frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page).refreshable { await askAgain(nav.store) }
      .navigationTitle(L("งาน", "Tasks")).navigationBarTitleDisplayMode(close == nil ? .large : .inline).closes(close)
      .navigationDestination(for: String.self) { JobView(nav: nav, id: $0) }
    }
  }
  /// the tasks of one state, the newest first; of those that are done only a dozen at first
  private func part(_ s: Job.State, _ jobs: [Job]) -> some View {
    let some = jobs.sorted { ($0.ended ?? $0.created) > ($1.ended ?? $1.created) }, isLong = s == .done && some.count > 12
    return VStack(alignment: .leading, spacing: 0) {
      Head(title: Say.job(s), count: some.count) {}
      ForEach(isLong && !all ? Array(some.prefix(12)) : some) { JobRow(nav: nav, job: $0).padding(.horizontal, -8) }
      if isLong { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด \(some.count)", "Show all \(some.count)")) { all.toggle() }.buttonStyle(SoftButton(kind: .plain, height: 36, fills: true)) }
    }
  }
}

/// one task in the list: who does it, how it stands on the face's corner, and the button that matters now
private struct JobRow: View {
  let nav: Nav, job: Job
  var body: some View {
    let place = TaskPlace.shared, state = place.state(job), who = nav.store.chat(job.bot)
    VStack(alignment: .leading, spacing: 0) {
      Button { place.path = [job.id] } label: {
        HStack(alignment: .top, spacing: 12) {
          Group { if let who { ChatFace(chat: who, size: 48) } else { Sign(symbol: "questionmark", tint: T.text3, ink: T.text2, size: 48) } }.overlay(alignment: .bottomTrailing) { JobSign(state: state).offset(x: 6, y: 5) }.padding(.top, 2)
          VStack(alignment: .leading, spacing: 0) {
            Txt(job.title, .name, T.text).lines(2)
            HStack(spacing: 5) {
              Txt([who?.name ?? "", state == .doing ? "" : JobWords.when(job)].filter { !$0.isEmpty }.joined(separator: " · "), .about, T.text3).lines(1)
              if state == .doing { Txt("·", .about, T.text3); Clock(place.since(job), .about, T.text3) }
            }
            if state == .done || state == .failed, let r = job.result, !r.isEmpty { Txt(Transcript.oneLine(Transcript.plain(r), 200), .preview, state == .failed ? T.dangerText : T.text2).lines(2).padding(.top, 2) }
          }.multilineTextAlignment(.leading)
          Spacer(minLength: 0)
          Icon("chevron.right", 12, T.text3, .semibold).padding(.top, 6)
        }.padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
      }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityValue(Say.job(state))
      JobDeeds(nav: nav, job: job, height: 36).padding(.leading, 72).padding(.top, -8).padding(.bottom, 4)
    }
  }
}

/// what one can do with a task as it stands
struct JobDeeds: View {
  let nav: Nav, job: Job
  var height: CGFloat = 48
  var body: some View {
    Group {
      switch TaskPlace.shared.state(job) {
      case .doing: if job.canStop { Button(L("หยุดงานนี้", "Stop this task")) { nav.store.stop(job) }.buttonStyle(SoftButton(height: height, fills: height == 48)).accessibilityHint(L("จบงานด้วยสิ่งที่เขียนไว้แล้ว", "Ends it with what is written so far")) }
      case .todo: Button(L("เริ่มทำเลย", "Start now")) { TaskPlace.shared.run(job, nav.store) }.buttonStyle(SoftButton(kind: height == 48 ? .primary : .soft, height: height, fills: height == 48))
      case .failed: Button(L("ลองอีกครั้ง", "Try again")) { TaskPlace.shared.run(job, nav.store) }.buttonStyle(SoftButton(kind: height == 48 ? .primary : .soft, height: height, fills: height == 48))
      case .done: EmptyView()
      }
    }.disabled(nav.store.isOffline)
  }
}

/// the state as a badge: a turning ring, a tick, a cross, an empty circle
struct JobSign: View {
  let state: Job.State
  var body: some View {
    Group {
      switch state {
      case .doing: SpinArc(T.accentText, width: 2.5).frame(width: 13, height: 13).frame(width: 22, height: 22).background(T.raised, in: .circle)
      case .done: sign("checkmark", T.success, Color(light: "#FFFFFF", dark: "#15161A"))
      case .failed: sign("xmark", T.danger, .white)
      case .todo: sign("clock", T.text3, T.page)
      }
    }.ring(T.page).accessibilityHidden(true)
  }
  private func sign(_ symbol: String, _ fill: Color, _ ink: Color) -> some View { Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(ink).frame(width: 22, height: 22).background(fill, in: .circle) }
}

@MainActor enum JobWords {
  /// only times purrbot gave: when it was given, when it ended. A task that runs again still carries its last end
  static func when(_ j: Job) -> String {
    let d = Say.day(j.state == .done || j.state == .failed ? j.ended ?? j.created : j.created), day = d.prefix(1).lowercased() + d.dropFirst()
    return switch j.state {
    case .done: L("เสร็จ \(day)", "Finished \(day)")
    case .failed: L("หยุด \(day)", "Stopped \(day)")
    default: L("มอบไว้ \(day)", "Given \(day)")
    }
  }
}

/// a page with nothing on it yet: what would be here, and how it gets here
struct Nothing: View {
  let symbol: String, title: String, words: String
  var button: String?
  var action: () -> Void = {}
  var body: some View {
    VStack(spacing: 6) {
      Sign(symbol: symbol, tint: T.text3, ink: T.text2, size: 64).padding(.bottom, 10)
      Txt(title, .empty, T.text)
      Txt(words, .preview, T.text3).fixedSize(horizontal: false, vertical: true)
      if let button { Button(button, action: action).buttonStyle(SoftButton(kind: .primary)).padding(.top, 14) }
    }.multilineTextAlignment(.center).frame(maxWidth: 380).padding(28).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
