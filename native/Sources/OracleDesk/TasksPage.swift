import OracleCore
import OracleKit
import SwiftUI

// How the level "Tasks" looks: a field to write something down, what the reader is not through with, and everything that is open. Nothing here turns or blinks by itself,
// and no clock runs: the page lies open for hours

extension Hand {
  /// what one presses in a line of this page
  #if os(iOS)
  static let press: CGFloat = 44, hasTouch = true
  #else
  static let press: CGFloat = 32, hasTouch = false
  #endif
}

struct TasksPage: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let side: CGFloat = narrow ? 16 : 40
    VStack(alignment: .leading, spacing: desk.pad.isBoard ? 14 : 26) {
      VStack(alignment: .leading, spacing: 14) { TasksHead(desk: desk); if !desk.pad.isBoard, !desk.pad.isSplit { JotField(desk: desk).id("jot") } }.padding(.horizontal, side)
      if desk.pad.isSplit { SplitPage(desk: desk, side: side) } else if desk.pad.isBoard { BoardPage(desk: desk, side: side) } else {
        Group {
          JustWritten(desk: desk)
          OpenJobs(desk: desk)
          DoneToday(desk: desk)
        }.padding(.horizontal, side)
      }
    }.padding(.top, 20).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, narrow ? 8 : 24) }
  }
}

/// how many are open, in the place of how many sessions there are
struct TaskFigures: View {
  let desk: Desk
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let n = desk.openCount, all = n.issues + n.tasks
    HStack(alignment: .bottom, spacing: narrow ? 12 : 16) {
      Text("\(all)").tracking(narrow ? -3 : -4).foregroundStyle(T.text).figures(narrow ? Role.totalNarrow : .total).contentTransition(.numericText()).moves(.easeOut(duration: 0.25), all)
      VStack(alignment: .leading, spacing: 0) {
        Txt(L("\(n.issues) issue + \(n.tasks) สิ่งที่ต้องทำ", "\(n.issues == 1 ? "1 issue" : "\(n.issues) issues") + \(n.tasks == 1 ? "1 task" : "\(n.tasks) tasks")"), .beside, T.text).lineLimit(1).minimumScaleFactor(0.7)
        Txt(L("ใน \(n.repos) repo", n.repos == 1 ? "in 1 repo" : "in \(n.repos) repos"), .beside.weight(.regular), T.text2).lineLimit(1)
      }.padding(.bottom, narrow ? 2 : 8)
    }.accessibilityElement(children: .combine)
  }
}

private struct Head<Beside: View>: View {
  let words: String, count: Int
  @ViewBuilder let beside: () -> Beside
  var body: some View {
    FlowEnds {
      HStack(spacing: 8) { Txt(words, .crew, T.text).fixedSize(); if count > 0 { Txt("\(count)", .crew.weight(.regular), T.text2).monospacedDigit() } }.frame(minHeight: Hand.press).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      beside()
    }
  }
}
/// two things at the two ends of a line, or under each other where there is no room
struct FlowEnds<C: View>: View {
  @ViewBuilder let it: () -> C
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    ViewThatFits(in: .horizontal) { HStack(spacing: 12) { Group(subviews: it()) { all in all.first; Spacer(minLength: 12); all.dropFirst() } }; VStack(alignment: .leading, spacing: 4) { it() } }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
/// rows in one box, with a line between them
struct Box<C: View>: View {
  @ViewBuilder let rows: () -> C
  var body: some View {
    VStack(spacing: 0) { Group(subviews: rows()) { all in ForEach(Array(all.enumerated()), id: \.element.id) { i, r in r.overlay(alignment: .top) { if i > 0 { Rectangle().fill(T.line).frame(height: 1).padding(.leading, 16) } } } } }
      .background(T.well, in: .rect(cornerRadius: 16, style: .continuous))
  }
}

// ── writing one down ──
struct JotField: View {
  let desk: Desk
  /// it lies over a page, was asked for, and takes the cursor at once (Idea.swift)
  var isAsked = false
  #if os(iOS)
  // (our own field, as in a chat: that of SwiftUI said nothing of words that were dictated until one pressed somewhere, and the first press on the + did nothing)
  @State private var field = ComposerFocus()
  private var on: Bool { field.isOn }
  private func writes() { field.call() }
  #else
  @FocusState private var on: Bool
  private func writes() { on = true }
  #endif
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    @Bindable var pad = desk.pad
    VStack(spacing: 0) {
      HStack(alignment: .bottom, spacing: 8) {
        Group {
          let hint = pad.gives != nil ? L("ให้ทำอะไร", "What shall it do?") : narrow ? L("จดอะไรก็ได้", "Write something down") : L("จดอะไรก็ได้ แล้วกด Return", "Write something down, then Return")
          #if os(iOS)
          ComposerField(text: $pad.draft, focus: field, placeholder: hint, size: Role.machine.size, color: T.text, hint: T.text3, maxHeight: ComposerField.line(Role.machine.size) * 6, keys: ComposerKeys { add() }, onFiles: { _ in })
          #else
          TextField(hint, text: $pad.draft, axis: .vertical).textFieldStyle(.plain).font(Role.machine.weight(.regular).font).lineLimit(1...6).focused($on).onSubmit(add)
          #endif
        }
          // (on an iPad a Return is a new line in such a field. One that was typed is meant as a Return; those in a text that was pasted stay)
          .onChange(of: pad.draft) { was, now in if now.count == was.count + 1, let at = Self.typedReturn(was, now) { pad.draft.remove(at: at); add() } }
          .padding(.vertical, 11).accessibilityLabel(L("จดสิ่งที่ต้องทำ", "Write a note"))
        Button { add() } label: {
          Image(systemName: "plus").font(.system(size: 19, weight: .bold)).foregroundStyle(T.onText).frame(width: 46, height: 46).background(T.text, in: .circle).contentShape(Circle())
        }.buttonStyle(.plain).hand().help(L("เพิ่ม (↩)", "Add (↩)")).accessibilityLabel(L("เพิ่มโน้ต", "Add the note"))
      }.padding(.leading, 20).padding(.trailing, 8).padding(.vertical, 8).contentShape(Rectangle()).onTapGesture { writes() }
      // (a task for somebody goes there as it is: nobody sorts it)
      if pad.gives == nil { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, 20)
      HStack(spacing: 10) {
        Toggle(isOn: $pad.sorts) { Txt(L("ให้ AI จัดให้", "AI sorts it"), .body, T.text).fixedSize() }.toggleStyle(.switch).controlSize(.small).fixedSize().accessibilityLabel(L("ให้ AI จัดให้", "AI sorts it"))
        Txt(pad.sorts ? L("เป็น issue หรือสิ่งที่ต้องทำ", "into an issue or a task") : L("เป็นสิ่งที่ต้องทำทันที", "it is a task at once"), .small, T.text2).lineLimit(1)
        Spacer(minLength: 0)
      }.padding(.horizontal, 20).frame(minHeight: desk.isPhone ? 44 : Hand.press + 4)
        // (the switch itself is 28 points high: on a phone its whole line turns it)
        .contentShape(Rectangle()).onTapGesture { if desk.isPhone { pad.sorts.toggle() } } }
    }.background(T.card, in: .rect(cornerRadius: 18, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.ink(on ? 0.28 : 0), lineWidth: 1.5))
      .onChange(of: on) { if !isAsked { desk.pad.isJotting = on } }
      .task { if isAsked { try? await Task.sleep(for: .milliseconds(120)); writes() } }
      // (the page never takes the cursor by itself: one that blinks keeps a whole screen at work)
      .background { Button("") { writes() }.keyboardShortcut("n", modifiers: [.command, .shift]).buttonStyle(.plain).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
  }
  private func add() {
    #if os(iOS)
    if let now = field.commits(), now != desk.pad.draft { desk.pad.draft = now }
    #endif
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { desk.jotDraft() }; writes()
  }
  static func typedReturn(_ was: String, _ now: String) -> String.Index? {
    let at = zip(was.indices, now.indices).first { was[$0] != now[$1] }?.1 ?? now.index(before: now.endIndex)
    guard now[at].isNewline else { return nil }
    var rest = now
    rest.remove(at: at)
    return rest == was ? at : nil
  }
}

// ── what the reader is not through with ──
private struct JustWritten: View {
  let desk: Desk
  var body: some View {
    let all = desk.justWritten
    VStack(alignment: .leading, spacing: 8) {
      Head(words: L("เพิ่งจด", "Just written"), count: all.count) { if desk.files.reader != nil { ReaderMenu(desk: desk) } }
      if desk.files.reader == nil {
        FlowEnds {
          Txt(L("ยังไม่มีใครอ่านโน้ต โน้ตจะรออยู่ตรงนี้จนกว่าจะเลือก", "Nobody reads your notes yet. They wait here until you choose somebody."), .body, T.needsText).fixedSize(horizontal: false, vertical: true)
          ReaderMenu(desk: desk)
        }.padding(.bottom, 4)
      }
      if all.isEmpty { if desk.files.reader != nil { Txt(L("ไม่มีอะไรรออ่าน", "Nothing waits to be read"), .body, T.text2) } } else { Box { ForEach(all) { NewNote(desk: desk, n: $0) } } }
    }
  }
}

/// everybody who could read them, and nobody: for a menu here and in the settings of both systems
struct ReaderPicker: View {
  let desk: Desk, words: String
  var body: some View {
    let all = desk.oracles, now = desk.files.reader
    Picker(words, selection: Binding { now ?? "" } set: { desk.files.reads($0.isEmpty ? nil : $0) }) {
      Text(L("ไม่มีใคร", "Nobody")).tag("")
      // (one that sleeps at the moment is still the reader)
      if let now, !all.contains(where: { $0.id == now }) { Text(desk.soul(called: now).name).tag(now) }
      ForEach(all) { Text($0.name).tag($0.id) }
    }
  }
}
struct ReaderMenu: View {
  let desk: Desk
  var body: some View {
    let reader = desk.files.reader
    Menu { ReaderPicker(desk: desk, words: "").pickerStyle(.inline).labelsHidden() } label: {
      HStack(spacing: 7) {
        if let reader { FaceView(desk.face(of: reader), size: Hand.tiny); Txt(L("\(desk.soul(called: reader).name) เป็นคนอ่าน", "\(desk.soul(called: reader).name) reads them"), .body, T.text).lineLimit(1) } else { Txt(L("เลือกคนอ่าน", "Choose a reader"), .body.weight(.semibold), T.text).lineLimit(1) }
        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2)
      }.padding(.leading, reader == nil ? 14 : 8).padding(.trailing, 12).frame(height: Hand.press).background(T.ink(0.08), in: .capsule).contentShape(Capsule())
    }.menuIndicator(.hidden).buttonStyle(.plain).fixedSize().accessibilityLabel(reader.map { L("คนอ่านคือ \(desk.soul(called: $0).name) เปลี่ยน", "\(desk.soul(called: $0).name) reads the notes. Change") } ?? L("เลือกคนอ่าน", "Choose a reader"))
  }
}

/// what was ticked or thrown away a moment ago, and the way back
private struct GoneRow: View {
  let desk: Desk, n: Note, words: String
  var body: some View {
    HStack(spacing: 4) {
      Image(systemName: n.state == .done ? "checkmark.square.fill" : "trash").font(.system(size: 18)).foregroundStyle(T.text2).frame(width: Hand.press).accessibilityHidden(true)
      Text(words).strikethrough().font(Role.row.font).foregroundStyle(T.text2).lineLimit(1)
      Spacer(minLength: 8)
      Button(L("ย้อน", "Undo")) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { desk.putBack(n) } }.buttonStyle(Pill(height: Hand.press)).accessibilityLabel(L("ย้อน \(words)", "Undo, \(words)"))
    }.padding(.leading, 6).padding(.trailing, 12).frame(minHeight: Hand.tile)
  }
}

/// one the reader is not through with: it waits, it is read, it asks something, or it would be an issue that everybody can see
struct NewNote: View {
  let desk: Desk, n: Note
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    if desk.pad.gone[n.id] != nil { GoneRow(desk: desk, n: n, words: n.text) } else {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: sign.symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(sign.ink).frame(width: 24, height: 24).padding(.top, 13).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 10) {
          VStack(alignment: .leading, spacing: 2) {
            Txt(n.text, .row, T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            Txt([state, n.by.isEmpty ? nil : L("จาก \(desk.soul(called: n.by).name)", "from \(desk.soul(called: n.by).name)"), Say.time(Date(timeIntervalSince1970: n.at / 1000))].compactMap { $0 }.joined(separator: " · "), .small, sign.ink == T.needs ? T.needsText : T.text2)
          }
          if n.state == .asking { question }
          if n.state == .proposed { proposal }
          if n.state == .waiting, let a = n.answer { Txt([n.question, a].compactMap { $0 }.joined(separator: " → "), .small, T.text2).fixedSize(horizontal: false, vertical: true) }
        }.padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
        Menu {
          Button { desk.keep(n) } label: { Label(L("เก็บเป็นสิ่งที่ต้องทำ", "Keep as a task"), systemImage: "square") }
          Button(role: .destructive) { desk.leave(n, as: .dropped) } label: { Label(L("ทิ้ง", "Throw away"), systemImage: "trash") }
        } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(T.text2).frame(width: Hand.press, height: Hand.press).contentShape(Rectangle()) }
          .menuIndicator(.hidden).buttonStyle(.plain).fixedSize().padding(.top, 4).accessibilityLabel(L("เพิ่มเติม: \(n.text)", "More: \(n.text)"))
      }.padding(.leading, 16).padding(.trailing, 6)
    }
  }
  private var sign: (symbol: String, ink: Color) {
    switch n.state { case .asking: ("questionmark.bubble", T.needs); case .proposed where n.wish == nil: ("eye", T.needs); case .reading: ("text.magnifyingglass", T.worksText); default: ("clock", T.text2) }
  }
  private var state: String {
    switch n.state {
    case .asking: L("ถามคุณ", "asks you")
    case .proposed: n.wish == .approve ? L("กำลังเปิด issue", "the issue is being opened") : L("รอคุณตกลง", "waits for your yes")
    case .reading: L("กำลังอ่าน", "is being read")
    default: desk.files.reader == nil ? L("ยังไม่มีคนอ่าน", "nobody reads it yet") : L("รออ่าน", "waits to be read")
    }
  }
  @ViewBuilder private var question: some View {
    @Bindable var pad = desk.pad
    let all = n.choices ?? [], own = Binding { pad.answers[n.id] ?? "" } set: { pad.answers[n.id] = $0 }, isLong = all.contains { $0.count > (narrow ? 26 : 44) }
    VStack(alignment: .leading, spacing: 10) {
      if let q = n.question { Txt(q, .row.weight(.semibold), T.text).fixedSize(horizontal: false, vertical: true) }
      if isLong { VStack(alignment: .leading, spacing: 8) { choices(all) } } else if !all.isEmpty { FlowRow(spacing: 8) { choices(all) } }
      HStack(spacing: 6) {
        TextField(L("ตอบเอง", "In your own words"), text: own).textFieldStyle(.plain).font(Role.body.font).onSubmit { desk.answer(n, own.wrappedValue) }.accessibilityLabel(L("ตอบเอง: \(n.question ?? "")", "Your own answer: \(n.question ?? "")"))
        Button { desk.answer(n, own.wrappedValue) } label: { Image(systemName: "arrow.up").font(.system(size: 13, weight: .bold)).foregroundStyle(own.wrappedValue.isEmpty ? T.text2 : T.text).frame(width: Hand.press, height: Hand.press).contentShape(Rectangle()) }.buttonStyle(.plain).hand().disabled(own.wrappedValue.isEmpty).accessibilityLabel(L("ส่งคำตอบ", "Send the answer"))
      }.padding(.leading, 14).frame(height: Hand.press + 2).background(T.tile, in: Capsule(style: .circular)).overlay(PillRim(T.line, lineWidth: 1)).frame(maxWidth: 420)
    }
  }
  /// (what an AI wrote may be longer than a pill: then it goes on in the next line)
  private func choices(_ all: [String]) -> some View {
    ForEach(Array(all.enumerated()), id: \.offset) { _, c in
      Button { desk.answer(n, c) } label: { Txt(c, .row, T.text).multilineTextAlignment(.leading).padding(.horizontal, 16).padding(.vertical, 6).frame(minHeight: Hand.press).background(T.ink(0.08), in: .rect(cornerRadius: Hand.press / 2)).contentShape(.rect(cornerRadius: Hand.press / 2)) }.buttonStyle(.plain).hand().accessibilityLabel(c)
    }
  }
  /// all of it can be read before it goes where others see it, as it is and not made up as Markdown
  @ViewBuilder private var proposal: some View {
    let text = n.body ?? "", isOpen = desk.pad.opened.contains(n.id), isLong = text.count > 220 || text.count { $0.isNewline } > 3
    VStack(alignment: .leading, spacing: 6) {
      Txt(L("จะเปิด issue ใน \(n.repo ?? "?") ซึ่งคนอื่นเห็นได้", "Would open an issue in \(n.repo ?? "?"), where others can see it"), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      Txt(n.title ?? n.text, .row.weight(.semibold), T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      if !text.isEmpty { Text(text).font(Role.body.font).lineSpacing(3).foregroundStyle(T.text).lineLimit(isOpen || !isLong ? nil : 3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
      if isLong { Button { desk.pad.open(n.id) } label: { Txt(isOpen ? L("ย่อ", "Show less") : L("อ่านทั้งหมด", "Read all of it"), .small.weight(.semibold), T.accentText).frame(minHeight: Hand.press).contentShape(Rectangle()) }.buttonStyle(.plain).hand() }
    }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(T.tile, in: .rect(cornerRadius: 12, style: .continuous))
    if n.wish == nil {
      FlowRow(spacing: 8) {
        Button(L("เปิด issue", "Open the issue")) { desk.approve(n) }.buttonStyle(Pill(kind: .primary, height: Hand.press)).disabled(n.repo == nil)
        Button(L("เก็บเป็นสิ่งที่ต้องทำ", "Keep as a task")) { desk.keep(n) }.buttonStyle(Pill(height: Hand.press))
      }
    }
  }
}

// ── everything that is open ──
private struct OpenJobs: View {
  let desk: Desk
  var body: some View {
    let pad = desk.pad, all = desk.jobs, some = all.filter { pad.only == .all || $0.isIssue == (pad.only == .issues) }, shown = Array(some.prefix(pad.showsAll ? .max : TaskPad.most)), rest = some.count - shown.count
    // (somebody who is on the way with a line that is not among them may still ask something)
    let hidden = pad.givings.values.filter { g in !shown.contains { $0.id == g.job.id } }.sorted { $0.job.id < $1.job.id }
    VStack(alignment: .leading, spacing: 8) {
      Head(words: L("ค้างอยู่", "Open"), count: some.count { pad.gone[$0.id] == nil }) { filter }
      if let t = desk.files.issues.trouble, !t.isEmpty { Txt(L("GitHub ไม่ตอบ: ", "GitHub did not answer: ") + Transcript.oneLine(t, 140), .small, T.text2).lineLimit(1).truncationMode(.tail).help(t) }
      ForEach(hidden, id: \.job.id) { g in VStack(alignment: .leading, spacing: 0) { Txt(g.job.title, .row, T.text).lineLimit(1).padding(.horizontal, 16).padding(.top, 12); GivingBox(desk: desk, g: g) }.background(T.well, in: .rect(cornerRadius: 16, style: .continuous)) }
      if some.isEmpty { Txt(L("ไม่มีอะไรค้าง", "Nothing is open"), .body, T.text2) } else { Box { ForEach(shown) { JobRow(desk: desk, j: $0) } } }
      if rest > 0 || pad.showsAll && some.count > TaskPad.most {
        Button(pad.showsAll ? L("โชว์น้อยลง", "Show fewer") : L("โชว์อีก \(rest)", "Show \(rest) more")) { pad.showsAll.toggle() }.buttonStyle(Pill(height: Hand.press)).padding(.top, 4)
      }
    }
  }
  private var filter: some View { OneOf(all: TaskPad.Only.allCases, on: desk.pad.only, words: \.words) { desk.pad.only = $0 } }
}
/// one of a few: the chosen part lies higher
struct OneOf<V: Hashable>: View {
  let all: [V], on: V, words: (V) -> String, pick: (V) -> Void
  var body: some View {
    HStack(spacing: 2) {
      ForEach(all, id: \.self) { o in
        let on = on == o
        Button { pick(o) } label: {
          Txt(words(o), .small.weight(.medium), on ? T.text : T.text2).fixedSize().padding(.horizontal, 12).frame(height: Hand.level).background { if on { Capsule().fill(T.chosen).shadow(color: .black.opacity(0.14), radius: 1, y: 1) } }.frame(height: Hand.press).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().accessibilityLabel(L("ดู\(words(o))", "Show \(words(o).lowercased())")).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.headText().padding(.horizontal, 2).background { Capsule().fill(T.ink(0.07)).frame(height: Hand.level + 4) }.frame(height: Hand.press)
  }
}

/// A box for a task, a circle for an issue; what it is and where; and at the end who does it. A press on an issue leads to GitHub, one on a task shows its own words
private struct JobRow: View {
  let desk: Desk, j: Job
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    if let n = j.note, !j.isIssue, desk.pad.gone[n.id] != nil { GoneRow(desk: desk, n: n, words: j.title) } else {
      let isOpen = desk.pad.opened.contains(j.id), origins = j.origins, own = origins.filter { $0.text != j.title }, isUndone = j.notes.contains { $0.wish == .undo }
      VStack(alignment: .leading, spacing: 0) {
        Hover("job:" + j.id) { over in
          HStack(alignment: .top, spacing: 4) {
            if let n = j.note, !j.isIssue {
              Button { desk.leave(n, as: .done) } label: { Image(systemName: "square").font(.system(size: 19)).foregroundStyle(T.text2).frame(width: Hand.press, height: Hand.press).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("เสร็จแล้ว", "Done")).accessibilityLabel(L("เสร็จแล้ว: \(j.title)", "Done: \(j.title)"))
            } else { Image(systemName: j.issue?.hasPR == true ? "arrow.triangle.pull" : "smallcircle.filled.circle").font(.system(size: 17)).foregroundStyle(T.done).frame(width: Hand.press, height: Hand.press).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 0) {
              Button { if j.isIssue { desk.visit(j) } else { desk.pad.open(j.id) } } label: {
                VStack(alignment: .leading, spacing: 1) { Txt(j.title, .row, T.text).lineLimit(isOpen ? nil : 2).multilineTextAlignment(.leading); Txt(place, .small, T.text2).lineLimit(1).truncationMode(.middle) }.frame(maxWidth: .infinity, minHeight: Hand.press, alignment: .leading).contentShape(Rectangle())
              }.buttonStyle(.plain).hand().accessibilityLabel(j.isIssue ? L("เปิดใน GitHub: \(j.title), \(place)", "Open on GitHub: \(j.title), \(place)") : "\(j.title), \(place)").accessibilityValue(isOpen ? L("กางอยู่", "unfolded") : "")
              if j.isIssue, let n = origins.first {
                Button { desk.pad.open(j.id) } label: { HStack(spacing: 5) { Image(systemName: "pencil.line").font(.system(size: 11)); Txt(from(n), .small, T.accentText).lineLimit(1); Chevron(open: isOpen) }.foregroundStyle(T.accentText).frame(minHeight: Hand.hasTouch ? Hand.press : Hand.press - 8).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel("\(from(n)): \(j.title)").accessibilityValue(isOpen ? L("กางอยู่", "unfolded") : "")
                  // (a finger has its room, and the lines still stand together)
                  .padding(.top, Hand.hasTouch ? -8 : 0).padding(.bottom, Hand.hasTouch ? -10 : 0)
              }
            }
            who.disabled(isUndone)
          }.padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 9).background(T.ink(over ? 0.03 : 0))
        }
        if isOpen {
          VStack(alignment: .leading, spacing: 8) {
            ForEach(own) { n in Txt((n.by.isEmpty ? "" : desk.soul(called: n.by).name + ": ") + n.text, .body, T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
            if own.isEmpty, let n = origins.first { Txt(from(n) + ", " + Say.time(Date(timeIntervalSince1970: n.at / 1000)), .small, T.text2) }
            // what the reader made of it can be taken back: its issue is closed then, and the note waits again
            if j.isIssue, let n = origins.first(where: { $0.reads }) {
              if isUndone { Txt(L("กำลังย้อน", "It is being taken back"), .small, T.text2) } else { HStack(spacing: 10) { Button(L("ย้อน", "Undo")) { desk.unmake(n) }.buttonStyle(Pill(height: Hand.press)).accessibilityLabel(L("ย้อน issue: \(j.title)", "Undo the issue: \(j.title)")); Txt(n.joined == true ? L("แยกออกจาก issue นี้ แล้วรออ่านใหม่", "The note leaves this issue and waits again") : L("ปิด issue นี้ แล้วโน้ตรออ่านใหม่", "Closes the issue, and the note waits again"), .small, T.text2).fixedSize(horizontal: false, vertical: true) } }
            }
          }.padding(.leading, Hand.press + 10).padding(.trailing, 16).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading)
        }
        if let g = desk.pad.givings[j.id] { GivingBox(desk: desk, g: g) }
      }
    }
  }
  private var place: String {
    let by = j.isIssue ? nil : j.note.flatMap { $0.by.isEmpty ? nil : L("จาก \(desk.soul(called: $0.by).name)", "from \(desk.soul(called: $0.by).name)") }
    return [j.name ?? j.repo ?? L("สิ่งที่ต้องทำ", "Task"), by, j.issue?.hasPR == true ? L("มี PR แล้ว", "has a pull request") : nil].compactMap { $0 }.joined(separator: " · ")
  }
  private func from(_ n: Note) -> String {
    let who = n.by.isEmpty ? nil : desk.soul(called: n.by).name
    return n.joined == true ? who.map { L("รวมโน้ตของ \($0)", "with \($0)'s note in it") } ?? L("รวมโน้ตของคุณ", "with your note in it") : who.map { L("มาจากโน้ตของ \($0)", "from \($0)'s note") } ?? L("มาจากโน้ตของคุณ", "from your note")
  }
  /// whoever has it and what they do now, or the way to give it to somebody
  @ViewBuilder private var who: some View {
    if let s = desk.holder(j) {
      let mood = Mood(s), name = desk.names[s.id] ?? s.soul
      Button { desk.look(s) } label: {
        HStack(spacing: 8) {
          FaceView(desk.face(s), size: Hand.tiny + 6).overlay(alignment: .bottomTrailing) { Circle().fill(mood.ink).frame(width: 8, height: 8).padding(2).background(T.well, in: .circle).offset(x: 3, y: 3) }
          if !narrow { VStack(alignment: .leading, spacing: 0) { Txt(name, .small.weight(.semibold), T.text).lineLimit(1); Txt(mood.words, .small, mood == .needs ? T.needsText : mood == .works ? T.worksText : T.text2).lineLimit(1) }.frame(width: Hand.hasTouch ? 122 : 104, alignment: .leading) }
        }.padding(.horizontal, 4).frame(minWidth: Hand.press, minHeight: Hand.press).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().fixedSize().accessibilityLabel(L("\(name) ทำอยู่: \(mood.words)", "\(name) has it: \(mood.words)"))
    } else if desk.pad.givings[j.id] == nil {
      // (its session ended, or its computer does not answer now)
      if j.given != nil, !narrow { Txt(L("เคยมอบแล้ว ตอนนี้ไม่เห็น", "given, not seen now"), .small, T.text2).fixedSize() }
      GiveMenu(desk: desk, j: j, short: narrow)
    }
  }
}

/// Those who live in the repository of the issue stand first. One that is on several computers is asked for once more, by computer
struct GiveMenu: View {
  let desk: Desk, j: Job, short: Bool
  var body: some View {
    let all = desk.oracles, own = all.filter { $0.id.lowercased() == j.repo?.lowercased() }, others = all.filter { s in !own.contains { $0.id == s.id } }
    Menu {
      if !own.isEmpty { Section(j.repo ?? "") { ForEach(own) { one($0) } } }
      Section { ForEach(others) { one($0) } }
    } label: {
      Group { if short { Image(systemName: "person.badge.plus").font(.system(size: 16, weight: .medium)).frame(width: Hand.press, height: Hand.press) } else { Txt(L("มอบให้…", "Give it to…"), .small.weight(.semibold), T.text).padding(.horizontal, 14).frame(height: Hand.press).background(T.ink(0.08), in: .capsule) } }.foregroundStyle(T.text).contentShape(Rectangle())
    }.menuIndicator(.hidden).buttonStyle(.plain).fixedSize().disabled(all.isEmpty).opacity(all.isEmpty ? 0.4 : 1).accessibilityLabel(L("มอบให้: \(j.title)", "Give it to: \(j.title)"))
  }
  @ViewBuilder private func one(_ s: Soul) -> some View {
    let homes = desk.homes(s)
    if homes.count == 1 { Button("\(s.name) · \(desk.at(homes[0]))") { desk.give(j, to: homes[0]) } } else { Menu(s.name) { ForEach(homes) { h in Button(desk.at(h)) { desk.give(j, to: h) } } } }
  }
}

/// how far it is on its way to somebody, and whatever stands in the way
struct GivingBox: View {
  let desk: Desk, g: Giving
  var lead = Hand.press + 10
  var body: some View {
    Group {
      switch g.step {
      case .making: busy(L("กำลังทำ worktree ให้ \(g.name) บน \(desk.at(g.home))", "Making a worktree for \(g.name) on \(desk.at(g.home))"))
      case .saying: busy(L("เปิดแล้ว กำลังส่งงาน", "It is open. Sending the task"))
      case .trust(let r):
        ask(L("Claude ยังไม่เคยเปิดโฟลเดอร์นี้ เชื่อไฟล์ในนี้ไหม", "Claude was never in this folder. Do you trust the files in it?"), L("ไฟล์ในโฟลเดอร์นี้สั่งให้โปรแกรมทำงานได้เองโดยไม่ถาม", "Files in it can make programs run without asking."), r.made.map { "wt/" + $0 }) {
          Button(L("เชื่อ เปิดต่อ", "Yes, go on")) { g.trust(r) }.buttonStyle(Pill(kind: .primary, height: Hand.press)); Button(L("ไม่เชื่อ ปิดทิ้ง", "No, close it")) { g.drop(r) }.buttonStyle(Pill(height: Hand.press))
        }
      case .asks(let r, let screen):
        ask(L("เปิดแล้ว แต่ยังไม่พร้อมคุย", "It is open, but not ready to talk"), L("ไปดูที่เทอร์มินัล \(r.session) บน \(desk.at(g.home)) แล้วกดดูอีกครั้ง", "See to it in the terminal \(r.session) on \(desk.at(g.home)), then look again."), screen.split(separator: "\n").filter { !$0.allSatisfy { " ─━".contains($0) } }.suffix(8).joined(separator: "\n")) {
          Button(L("ดูอีกครั้ง", "Look again")) { g.again(r) }.buttonStyle(Pill(kind: .primary, height: Hand.press)); Button(L("ปิดทิ้ง", "Close it")) { g.drop(r) }.buttonStyle(Pill(height: Hand.press))
        }
      case .half(let r, let b, let why):
        ask(L("เปิดแล้ว แต่ยังไม่ได้ส่งงาน", "It is open, but the task was not sent"), why, nil) {
          Button(L("ส่งอีกครั้ง", "Send it again")) { g.again(r) }.buttonStyle(Pill(kind: .primary, height: Hand.press)); Button(L("ดูแชท", "Look at its chat")) { desk.read(b) }.buttonStyle(Pill(height: Hand.press)); Button(L("พอแค่นี้", "Leave it")) { g.end() }.buttonStyle(Pill(kind: .plain, height: Hand.press))
        }
      case .failed(let why):
        ask(L("ยังไม่ได้มอบให้ \(g.name)", "\(g.name) did not get it"), why, nil) { Button(L("ลองอีกครั้ง", "Try again")) { g.start() }.buttonStyle(Pill(kind: .primary, height: Hand.press)); Button(L("พอแค่นี้", "Leave it")) { g.end() }.buttonStyle(Pill(kind: .plain, height: Hand.press)) }
      }
    }.padding(.leading, lead).padding(.trailing, 16).padding(.bottom, 14).padding(.top, 4)
  }
  private func busy(_ s: String) -> some View { HStack(spacing: 8) { Image(systemName: "hourglass").font(.system(size: 13)).foregroundStyle(T.worksText); Txt(s, .body, T.worksText) }.accessibilityElement(children: .combine) }
  private func ask(_ title: String, _ more: String, _ mono: String?, @ViewBuilder _ buttons: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Txt(title, .row.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true)
      Txt(more, .body, T.text2).fixedSize(horizontal: false, vertical: true)
      if let mono, !mono.isEmpty { Txt(mono, .mono, T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(T.tile, in: .rect(cornerRadius: 10, style: .continuous)) }
      FlowRow(spacing: 8) { buttons() }
    }
  }
}

// ── what is done ──
private struct DoneToday: View {
  let desk: Desk
  var body: some View {
    let all = desk.doneToday, open = desk.pad.showsDone
    if !all.isEmpty {
      VStack(alignment: .leading, spacing: 4) {
        Button { desk.pad.showsDone.toggle() } label: { HStack(spacing: 8) { Txt(L("เสร็จวันนี้", "Done today"), .crew, T.text); Txt("\(all.count)", .crew.weight(.regular), T.text2).monospacedDigit(); Chevron(open: open); Spacer(minLength: 0) }.frame(minHeight: Hand.press).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().accessibilityLabel(L("เสร็จวันนี้ \(all.count)", "Done today, \(all.count)")).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
        if open {
          Box { ForEach(all) { n in
            HStack(spacing: 4) {
              Image(systemName: n.issue == nil ? "checkmark.square.fill" : "checkmark.circle.fill").font(.system(size: 18)).foregroundStyle(T.text2).frame(width: Hand.press).accessibilityHidden(true)
              Txt(n.title ?? n.text, .row, T.text2).lineLimit(1); Spacer(minLength: 8)
              // (an issue is opened again where it was closed)
              if n.issue == nil { Button(L("เอากลับ", "Put back")) { desk.putBack(n) }.buttonStyle(Pill(height: Hand.press)).accessibilityLabel(L("เอากลับ: \(n.title ?? n.text)", "Put back: \(n.title ?? n.text)")) } else { Txt(n.issue ?? "", .small, T.text2).lineLimit(1) }
            }.padding(.leading, 6).padding(.trailing, 12).frame(minHeight: Hand.tile)
          } }
        }
      }
    }
  }
}
