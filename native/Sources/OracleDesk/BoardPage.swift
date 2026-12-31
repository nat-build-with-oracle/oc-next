import OracleCore
import OracleKit
import SwiftUI

// How the board looks: whose cards there are, five columns, and over them the card that was pressed or the small page that makes a file. Few cards stand in a column at first:
// a hundred at once would make every look at the computers slow

/// list or board, and what only the board has
struct TasksHead: View {
  let desk: Desk
  var body: some View {
    let pad = desk.pad
    HStack(spacing: 12) {
      let waits = desk.splitsWaiting
      OneOf(all: [0, 1, 2], on: pad.isSplit ? 2 : pad.isBoard ? 1 : 0, words: { $0 == 2 ? L("แตกงาน", "Worktrees") + (waits > 0 ? " \(waits)" : "") : $0 == 1 ? L("บอร์ด", "Board") : L("รายการ", "List") }) { v in pad.look(nil); pad.isSplit = v == 2; if v < 2 { pad.isBoard = v == 1 } }
      Spacer(minLength: 8)
      if pad.isBoard, !pad.isSplit {
        // (without its word where three others leave no room for it)
        ViewThatFits(in: .horizontal) { share(true); share(false) }
      }
    }
  }
}

private extension TasksHead {
  func share(_ hasWord: Bool) -> some View {
    Button { desk.pad.shares = true } label: { HStack(spacing: 6) { Image(systemName: "square.and.arrow.up").font(.system(size: 12, weight: .semibold)); if hasWord { Text(L("แชร์", "Share")) } } }.buttonStyle(Pill(height: Hand.press)).help(L("ทำเป็นไฟล์ภาพนิ่ง", "Make a still page of it")).accessibilityLabel(L("แชร์บอร์ด", "Share the board"))
  }
}

struct BoardPage: View {
  let desk: Desk, side: CGFloat
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let b = desk.board, whose = desk.pad.whose.flatMap { b.of[$0] }, cards = whose.map { o in b.cards.filter { $0.owner == o.id } } ?? b.cards, by = Dictionary(grouping: cards, by: \.column), narrow = narrow, side = side
    VStack(alignment: .leading, spacing: 20) {
      if let t = desk.files.issues.trouble, !t.isEmpty { Txt(L("GitHub ไม่ตอบ: ", "GitHub did not answer: ") + Transcript.oneLine(t, 140), .small, T.text2).lineLimit(1).help(t).padding(.horizontal, side) }
      if !b.owners.isEmpty {
        let most = b.owners.map { $0.counts.values.reduce(0, +) }.max() ?? 1
        ScrollView(.horizontal) { HStack(spacing: 6) { ForEach(b.owners) { OwnerChip(desk: desk, o: $0, most: most, on: whose?.id == $0.id) } }.padding(.horizontal, side - 8).padding(.vertical, 2).thinScrollers() }.scrollIndicators(.hidden)
        if let whose { CallOwner(desk: desk, id: whose.id, name: whose.name, about: nil).padding(.horizontal, side) }
      }
      ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: 14) {
          ForEach(Column.allCases, id: \.self) { c in
            CardColumn(desk: desk, column: c, cards: by[c] ?? [], of: b.of)
              .containerRelativeFrame(.horizontal, alignment: .topLeading) { w, _ in narrow ? w * 0.8 : max(Hand.column, (w - 2 * side - 4 * 14) / 5) }
          }
        }.padding(.horizontal, side).scrollTargetLayout().thinScrollers()
      }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
  }
}
extension Hand {
  /// a column is never narrower
  static let column: CGFloat = hasTouch ? 264 : 232
}

/// an oracle with its cards as a bar in the colours of the columns. A press shows only these; a card let go here is given to it
private struct OwnerChip: View {
  let desk: Desk, o: BoardOwner, most: Int, on: Bool
  @State private var over = false
  @State private var takes = false
  private var wide: CGFloat { Hand.hasTouch ? 128 : 112 }
  var body: some View {
    let all = o.counts.values.reduce(0, +), box = RoundedRectangle(cornerRadius: 12, style: .continuous), ground: Color = takes ? T.picked : on ? T.card : T.ink(over ? 0.05 : 0)
    Button { desk.pad.whose = on ? nil : o.id } label: {
      HStack(spacing: 9) { OwnerFace(o: o, size: Hand.tiny + 6); words }.padding(.leading, 8).padding(.trailing, 12).padding(.vertical, 7).frame(minHeight: Hand.press)
        .background(ground, in: box).overlay(box.strokeBorder(takes ? T.accent : T.text, lineWidth: takes || on ? 1.5 : 0)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }
      .dropDestination(for: String.self) { words, _ in desk.drop(words.first, on: o) } isTargeted: { takes = $0 }
      .help(Column.allCases.compactMap { c in o.counts[c].map { "\(c.words) \($0)" } }.joined(separator: "\n"))
      .accessibilityLabel(L("ดูเฉพาะ \(o.name) ค้าง \(o.open) จาก \(all)", "Only \(o.name), \(o.open) open of \(all)")).accessibilityAddTraits(on ? .isSelected : [])
  }
  private var words: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 6) { Txt(o.name, .small.weight(.semibold), T.text).lineLimit(1); Spacer(minLength: 0); Txt("\(o.open)", .small, T.text2).monospacedDigit() }
      HStack(spacing: 1.5) { ForEach(Column.allCases, id: \.self) { c in if let n = o.counts[c], n > 0 { Capsule().fill(c.ink).frame(width: long(n), height: 5) } } }
    }.frame(width: wide, alignment: .leading)
  }
  private func long(_ n: Int) -> CGFloat { max(3, wide * CGFloat(n) / CGFloat(most) - 1.5) }
}
/// The oracle whose cards these are comes up in its own chat: to ask it something, before one gives it anything. about: words of the card, put into the field and not sent
private struct CallOwner: View {
  let desk: Desk, id: String, name: String, about: String?
  var body: some View {
    let all = desk.machines.flatMap { $0.sessions + $0.asleep }.filter { desk.soul($0).lowercased() == id }
    if let s = all.first(where: { !$0.isAsleep && $0.worktree == nil }) ?? all.first(where: { !$0.isAsleep }) ?? all.first {
      Button {
        desk.pad.look(nil); desk.read(s)
        if let about, let w = desk.looked(s), w.draft.isEmpty { w.draft = about + "\n"; w.focus.take() }
      } label: { HStack(spacing: 7) { Image(systemName: s.isAsleep ? Resting.moon : "bubble.left.fill").font(.system(size: 12, weight: .semibold)); Text(about == nil ? L("เปิดแชท \(name) · \(desk.at(s))", "Open \(name)'s chat · \(desk.at(s))") : L("ถาม \(name)", "Ask \(name)")) } }.buttonStyle(Pill(height: Hand.press))
    } else if about == nil { Txt(L("\(name) ไม่ได้เปิดอยู่ที่ไหน", "\(name) is not open anywhere"), .small, T.text2) }
  }
}
private struct OwnerFace: View {
  let o: BoardOwner?, size: CGFloat
  var body: some View {
    if let o, !o.id.isEmpty { FaceView(o.face, size: size) } else { Image(systemName: "pencil.line").font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(T.text).frame(width: size, height: size).background(T.ink(0.1), in: .circle).accessibilityHidden(true) }
  }
}

private struct CardColumn: View {
  let desk: Desk, column: Column, cards: [BoardCard], of: [String: BoardOwner]
  private static let few = 8, step = 25
  var body: some View {
    let n = desk.pad.many[column] ?? Self.few, rest = cards.count - n
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 8) { Circle().fill(column.ink).frame(width: 10, height: 10); Txt(column.words, .crew, T.text).lineLimit(1); Spacer(minLength: 4); Txt("\(cards.count)", .crew.weight(.regular), T.text2).monospacedDigit() }
        .padding(.horizontal, 4).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      if cards.isEmpty { Txt(column.empty, .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(14).frame(maxWidth: .infinity, alignment: .leading).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.line, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))) }
      ForEach(cards.prefix(n)) { CardView(desk: desk, c: $0, o: of[$0.owner]) }
      if rest > 0 { Button(L("อีก \(rest)", "\(rest) more")) { desk.pad.many[column] = n + Self.step }.buttonStyle(Pill(height: Hand.press)).accessibilityLabel(L("\(column.words) อีก \(rest)", "\(column.words), \(rest) more")) }
    }
  }
}

private struct CardView: View {
  let desk: Desk, c: BoardCard, o: BoardOwner?
  @State private var over = false
  var body: some View {
    let title = Transcript.oneLine(c.job.title, 300), why = why, box = RoundedRectangle(cornerRadius: 12, style: .continuous)
    Button { desk.pad.look(c.id) } label: {
      VStack(alignment: .leading, spacing: 7) {
        Txt(title, .row, T.text).lineLimit(3).multilineTextAlignment(.leading)
        if let why { Txt(Transcript.oneLine(why, 200), .small, c.column == .waiting ? T.needsText : T.worksText).lineLimit(2).multilineTextAlignment(.leading) }
        HStack(spacing: 6) { OwnerFace(o: o, size: Hand.tiny - 2); Txt(place, .small.weight(.medium), T.text).lineLimit(1).truncationMode(.middle); Spacer(minLength: 4); Txt(Desk.ago(c.at), .small, T.text2).lineLimit(1).fixedSize() }
        if !more.isEmpty { Txt(more, .small, T.text2).lineLimit(2).multilineTextAlignment(.leading) }
      }.padding(.horizontal, 12).padding(.vertical, 11).frame(maxWidth: .infinity, alignment: .leading).background(T.card, in: box).overlay(box.strokeBorder(T.ink(over ? 0.25 : 0), lineWidth: 1))
    }.holdable().hand().onHover { over = $0 }.carries(c.isFree, Desk.carried + c.id, title)
      .accessibilityLabel(L("การ์ด: \(title), \(place)", "Card: \(title), \(place)")).accessibilityValue([c.column.words, why].compactMap { $0 }.joined(separator: ", "))
  }
  /// "Solis #12"
  private var place: String { [o?.name ?? "", c.job.name.map { "#" + ($0.split(separator: "#").last ?? "") }].compactMap { $0 }.joined(separator: " ") }
  private var more: String {
    let i = c.job.issue, pr = i?.pr.map { "PR #\($0)" }, sub = i?.sub.map { L("งานย่อย \($0[0])/\($0[1])", "\($0[0])/\($0[1]) sub-issues") }
    return [pr, sub, c.who.map { L("\($0) ทำ", "\($0) has it") }].compactMap { $0 }.joined(separator: " · ")
  }
  /// why it waits for the person, or how far it is on its way to somebody
  private var why: String? {
    if let g = desk.pad.givings[c.id] { return g.isBusy ? L("กำลังส่งให้ \(g.name)", "On its way to \(g.name)") : L("\(g.name) ยังไม่ได้รับ", "\(g.name) did not get it yet") }
    guard c.column == .waiting else { return nil }
    return c.job.issue?.why ?? c.job.note?.question ?? (c.job.note?.state == .proposed ? L("จะเปิด issue ให้ทุกคนเห็น", "Would open an issue others can see") : nil)
  }
}
private extension View {
  /// it can be taken to an oracle in the row above
  @ViewBuilder func carries(_ on: Bool, _ word: String, _ title: String) -> some View {
    if on { draggable(word) { Txt(title, .row, T.text).lineLimit(2).padding(12).frame(width: Hand.column, alignment: .leading).background(T.bar, in: .rect(cornerRadius: 12, style: .continuous)) } } else { self }
  }
}

// ── over the board ──
struct BoardOver: View {
  let desk: Desk
  var body: some View {
    let b = desk.board, c = b.cards.first { $0.id == desk.pad.card }
    ZStack {
      T.page.opacity(0.7).contentShape(Rectangle()).onTapGesture { close() }.accessibilityHidden(true)
      Group {
        if desk.pad.shares { Float(title: L("แชร์บอร์ด", "Share the board"), close: close) { SharePage(desk: desk) } }
        else if let c { Float(title: c.column.words, ink: c.column.ink, close: close) { CardPage(desk: desk, c: c, o: b.of[c.owner]) } }
      }.frame(maxWidth: 640).padding(16)
    }
    // (it went: thrown away, or it became an issue and is another card)
    .onChange(of: c == nil && !desk.pad.shares, initial: true) { _, gone in if gone { close() } }
  }
  private func close() { desk.pad.look(nil); desk.pad.shares = false }
}
private struct Float<C: View>: View {
  let title: String
  var ink: Color?
  let close: () -> Void
  @ViewBuilder let it: () -> C
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        if let ink { Circle().fill(ink).frame(width: 10, height: 10) }
        Txt(title, .crew, T.text)
        Spacer(minLength: 8)
        Button(action: close) { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.press, height: Hand.press).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).help(L("ปิด (esc)", "Close (esc)")).accessibilityLabel(L("ปิด", "Close"))
      }.padding(.leading, 20).padding(.trailing, 6).padding(.vertical, 4)
      ViewThatFits(in: .vertical) { inside; ScrollView { inside } }
    }.background { RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.bar).shadow(color: .black.opacity(0.35), radius: 26, y: 10) }.overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5))
      .accessibilityElement(children: .contain).accessibilityLabel(title)
  }
  private var inside: some View { it().padding(.horizontal, 20).padding(.bottom, 20).frame(maxWidth: .infinity, alignment: .leading) }
}

/// What stands in the issue, and what was said under it, as GitHub shows it: one need not go there to decide. It is asked for when the card is opened, and gone with it
private struct IssueWords: View {
  let desk: Desk, id: String
  @State private var text: IssueText?
  @State private var trouble: String?
  @State private var tries = 0
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let t = text {
        if t.body.isEmpty { Txt(L("ไม่มีเนื้อหาใน issue นี้", "Nothing is written in this issue"), .body, T.text2) } else { MarkdownView(t.body, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) }
        if !t.said.isEmpty {
          Txt(L("ความเห็น \(t.said.count + t.before)", t.said.count + t.before == 1 ? "1 comment" : "\(t.said.count + t.before) comments"), .small.weight(.semibold), T.text2).padding(.top, 4)
          ForEach(Array(t.said.enumerated()), id: \.offset) { _, x in
            VStack(alignment: .leading, spacing: 4) {
              Txt([x.who, x.at > 0 ? Desk.ago(x.at) : nil].compactMap { $0 }.joined(separator: " · "), .small.weight(.semibold), T.text2)
              MarkdownView(x.text, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.top, 10).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
          }
        }
        if t.isCut || t.before > 0 { Txt(L("ยาวกว่านี้ ดูทั้งหมดใน GitHub", "There is more of it on GitHub"), .small, T.text2) }
      } else if let trouble {
        HStack(spacing: 10) { Txt(L("อ่านเนื้อหาไม่ได้: ", "Could not read it: ") + trouble, .small, T.danger).fixedSize(horizontal: false, vertical: true); Button(L("ลองอีกครั้ง", "Try again")) { self.trouble = nil; tries += 1 }.buttonStyle(Pill(height: 32)) }
      } else { HStack(spacing: 9) { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 13, height: 13); Txt(L("กำลังอ่านเนื้อหา", "Reading it"), .small, T.text2) }.frame(minHeight: 60, alignment: .topLeading) }
    }.textSelection(.enabled).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(T.well, in: .rect(cornerRadius: 12, style: .continuous))
      .task(id: "\(id) \(tries)") { do { let t = try await desk.reach.issueText(id); if !Task.isCancelled { text = t } } catch { if !Task.isCancelled { trouble = Say.problem(error.localizedDescription) } } }
  }
}

/// everything of one card, and what one does with it: the same as in the list
private struct CardPage: View {
  let desk: Desk, c: BoardCard, o: BoardOwner?
  private var facts: String {
    let i = c.job.issue, isDone = c.column == .done, ago = Desk.ago(c.at)
    var all: [String] = []
    if let pr = i?.pr { all.append(isDone ? "PR #\(pr)" : L("มี PR #\(pr) เปิดอยู่", "pull request #\(pr) is open")) }
    if let s = i?.sub { all.append(L("งานย่อยเสร็จ \(s[0]) จาก \(s[1])", "\(s[0]) of \(s[1]) sub-issues done")) }
    if let w = c.who { all.append(L("\(w) ทำ", isDone ? "by \(w)" : "\(w) has it")) }
    all.append(isDone ? L("เสร็จ \(ago)", "done \(ago)") : L("ขยับล่าสุด \(ago)", "last change \(ago)"))
    if i?.isPrivate == false { all.append(L("ทุกคนเห็นได้", "everybody can see it")) }
    return all.joined(separator: " · ")
  }
  var body: some View {
    let j = c.job, i = j.issue, holder = c.column == .done ? nil : desk.holder(j)
    if let n = j.note, !j.isIssue, n.isNew { NewNote(desk: desk, n: n).padding(.leading, -16).padding(.trailing, -6) } else {
      VStack(alignment: .leading, spacing: 14) {
        Text(j.title).font(Role.crew.font).lineSpacing(3).foregroundStyle(T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) { OwnerFace(o: o, size: Hand.tiny); Txt(j.name ?? o?.name ?? "", .body, T.text).lineLimit(1).truncationMode(.middle) }
          Txt(facts, .small, T.text2).fixedSize(horizontal: false, vertical: true)
        }
        if c.column == .waiting, j.isIssue {
          VStack(alignment: .leading, spacing: 4) {
            Txt(i?.why ?? L("มีป้ายว่ารอคุณ", "Its label says that it waits for you"), .row.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            Txt(L("ตอบใน GitHub แล้วบอกคนที่ทำอยู่", "Answer on GitHub, and tell whoever has it"), .small, T.text2)
          }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(T.well, in: .rect(cornerRadius: 12, style: .continuous))
        }
        if j.isIssue, let id = i?.id ?? j.name { IssueWords(desk: desk, id: id).id(id) }
        ForEach(j.origins.filter { $0.text != j.title }) { n in Txt((n.by.isEmpty ? "" : desk.soul(called: n.by).name + ": ") + n.text, .body, T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
        if let s = desk.pad.wants, c.isFree {
          let homes = desk.homes(s)
          VStack(alignment: .leading, spacing: 8) {
            Txt(homes.isEmpty ? L("\(s.name) ไม่ได้เปิดอยู่", "\(s.name) is not open anywhere") : L("ให้ \(s.name) ทำบนเครื่องไหน", "On which computer shall \(s.name) do it?"), .row.weight(.semibold), T.text)
            FlowRow(spacing: 8) { ForEach(homes) { h in Button(desk.at(h)) { desk.pad.wants = nil; desk.give(j, to: h) }.buttonStyle(Pill(height: Hand.press)) } }
          }
        }
        if let g = desk.pad.givings[c.id] { GivingBox(desk: desk, g: g, lead: 0) }
        FlowRow(spacing: 8) {
          if let holder { Button(L("ดูแชทของ \(desk.names[holder.id] ?? holder.soul)", "Look at \(desk.names[holder.id] ?? holder.soul)'s chat")) { desk.pad.look(nil); desk.look(holder) }.buttonStyle(Pill(height: Hand.press)) }
          else if c.isFree, desk.pad.givings[c.id] == nil { GiveMenu(desk: desk, j: j, short: false) }
          if holder == nil, c.column != .done, let o, !o.id.isEmpty { CallOwner(desk: desk, id: o.id, name: o.name, about: [j.name, j.title].compactMap { $0 }.joined(separator: " ")) }
          if j.isIssue { Button(L("เปิดใน GitHub", "Open on GitHub")) { desk.visit(j) }.buttonStyle(Pill(height: Hand.press)) }
          else if let n = j.note { if c.column == .done { Button(L("เอากลับ", "Put back")) { desk.putBack(n) }.buttonStyle(Pill(height: Hand.press)) } else { Button(L("เสร็จแล้ว", "Done")) { desk.leave(n, as: .done) }.buttonStyle(Pill(height: Hand.press)) } }
        }
      }
    }
  }
}

/// a file of the board, and what is in it
private struct SharePage: View {
  let desk: Desk
  var body: some View {
    @Bindable var pad = desk.pad
    let all = BoardFile.cards(desk, privates: true, without: nil), open = all.count(where: BoardFile.isPublic), n = pad.privates ? all.count : open
    VStack(alignment: .leading, spacing: 14) {
      Txt(L("ได้ไฟล์ HTML หนึ่งไฟล์ เป็นภาพนิ่งของตอนนี้ เปิดได้ทุกเครื่องโดยไม่ต้องต่อเน็ต แอปแค่เขียนไฟล์ ไม่ได้ส่งขึ้นที่ไหน", "One HTML file, a still picture of this moment, that opens anywhere without a network. The app only writes it, and sends it nowhere."), .body, T.text).fixedSize(horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 6) {
        Toggle(isOn: $pad.privates) { Txt(L("ใส่ repo ส่วนตัวและโน้ตด้วย", "Private repositories and notes, too"), .body, T.text) }.toggleStyle(.switch).controlSize(.small).accessibilityLabel(L("ใส่ repo ส่วนตัวและโน้ตด้วย", "Private repositories and notes, too"))
        Txt(pad.privates ? L("ใครได้ไฟล์นี้จะอ่านชื่องานส่วนตัว \(all.count - open) ใบได้ และเรียกคืนไม่ได้", "Whoever gets this file can read the titles of \(all.count - open) private cards, and you cannot take it back.") : L("ตอนนี้มีเฉพาะ repo ที่ทุกคนเห็นได้อยู่แล้ว ไม่มีโน้ตและไม่มีชื่องานส่วนตัว", "Now only repositories that everybody can see are in it: no notes and nothing private."), .small, pad.privates ? T.needsText : T.text2).fixedSize(horizontal: false, vertical: true)
      }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(T.well, in: .rect(cornerRadius: 12, style: .continuous))
      HStack(spacing: 12) {
        #if os(macOS)
        Button(L("บันทึกไฟล์…", "Save the file…")) { save() }.buttonStyle(Pill(kind: .primary)).disabled(n == 0)
        #else
        ShareLink(item: BoardPicture { [desk, privates = pad.privates] in BoardFile.page(desk, privates: privates).html }, preview: SharePreview(L("บอร์ดงานของ oracle", "What the oracles do"))) { Text(L("ส่งไฟล์…", "Send the file…")) }.buttonStyle(Pill(kind: .primary, height: 44)).disabled(n == 0)
        #endif
        Txt(L("\(n) การ์ด", n == 1 ? "1 card" : "\(n) cards"), .body, T.text2).monospacedDigit()
      }
    }
  }
  #if os(macOS)
  /// written where the person says, and shown in the Finder
  private func save() {
    let p = NSSavePanel()
    (p.nameFieldStringValue, p.allowedContentTypes) = (BoardFile.name, [.html])
    let html = BoardFile.page(desk, privates: desk.pad.privates).html
    p.begin { if $0 == .OK, let u = p.url { do { try Data(html.utf8).write(to: u, options: .atomic); Mac.reveal(u.path); desk.pad.shares = false } catch { NSAlert(error: error).runModal() } } }
  }
  #endif
}
