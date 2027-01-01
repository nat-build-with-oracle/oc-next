import OracleCore
import OracleKit
import SwiftUI

// Several ideas at once, each apart from the others: one line is an issue, a worktree and somebody in it. The number of the issue stands in all their names. What is done about them is the work of Oracle One of
// the Mac (Splitter.swift); here one writes, looks, and says merge or more

extension Desk {
  /// what was split off, what the person has to look at first, then what runs, then what waits, and at the end what is through
  var splits: [(note: Note, split: Split)] {
    func rank(_ s: Split) -> Int { if s.why != nil && s.step != .merged || s.stays != nil { return 0 }; return switch s.step { case .review: 1; case .working, .making, .issuing: 2; case .queued: 3; case .merged: 4; case .stopped: 5 } }
    let old = Note.now - 86_400_000
    return files.notes.values.compactMap { n in n.split.map { (n, $0) } }.filter { $0.1.stays != nil || $0.1.step != .stopped && ($0.1.step != .merged || ($0.1.ended ?? 0) > old) }.sorted { (rank($0.1), $1.0.at) < (rank($1.1), $0.0.at) }
  }
  /// so many wait for the person
  var splitsWaiting: Int { splits.count { $0.split.step == .review || $0.split.stays != nil || $0.split.why != nil && $0.split.step != .merged } }
  /// from whom one can split: a chat that is awake and stands in a repository, whom one talks to most in front
  var splitHomes: [Session] {
    let heats = heats
    return reach.board.souls.filter { $0.id.contains("/") }.compactMap { o in o.bodies.first { canSprout($0) }.map { (heats[o.id]?.rank ?? 999, names[$0.id] ?? $0.soul, main(of: $0)) } }.filter { canSprout($0.2) }.sorted { ($0.0, $0.1.lowercased()) < ($1.0, $1.1.lowercased()) }.map(\.2)
  }
  var splitHome: Session? { let all = splitHomes; return all.first { $0.spot == pad.splitFrom } ?? all.first { s in pad.splitFrom.map { $0.hasPrefix(s.soul + "@") } ?? false } ?? all.first }
  func splits(from s: Session) { pad.splitFrom = s.spot; pad.isSplit = true; show(.tasks); pad.splitFocus.take() }
  func split() {
    let t = pad.splitWords.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty, let home = splitHome else { return }
    if begins(t, from: home) { pad.splitWords = "" }
  }
  /// now: it does not wait for one of those at work to be through
  @discardableResult private func begins(_ words: String, from home: Session, pictures: [String] = [], now: Bool = false) -> Bool {
    var n = Note(words, reads: false), s = Split(home: home.spot)
    // (once said for a repository it is not asked again)
    if splits.contains(where: { $0.split.isOpen == true && $0.note.issue?.hasPrefix((reach.board.soul(of: home.chat)?.id ?? "?") + "#") == true }) { s.isOpen = true }
    if now { s.wish = .start }
    if !pictures.isEmpty { s.pictures = pictures }
    n.split = s
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { files.note([n]) }
    return files.notes[n.id] != nil
  }
  /// a chat from which one can split off: it stands in a repository of GitHub, or another place of its oracle does
  func splitsFrom(_ s: Session) -> Session? { let m = main(of: s); return canSprout(m) ? m : canSprout(s) ? s : nil }
  /// What stands in the field of a chat goes apart from it: an issue, a worktree and somebody in it, at once, while this one goes on with what it does (Nat, 31 Dec 2026)
  func splitsOff(_ w: Watch) {
    guard let s = w.session, let home = splitsFrom(s) else { return }
    let text = w.draft.trimmingCharacters(in: .whitespacesAndNewlines), bags = w.bags, who = names[s.id] ?? s.soul
    guard !text.isEmpty else { w.problem = L("เขียนก่อนว่าอยากให้ทำอะไร รูปอย่างเดียวเปิด issue ไม่ได้", "Say first what shall be done. A picture alone makes no issue"); return }
    let go = { (paths: [String]) in
      guard self.begins(text, from: home, pictures: paths, now: true) else { return }
      self.told = Told(face: self.face(s), who: who, what: L("แยกไปทำใน worktree ใหม่", "begins it in a worktree of its own"), undo: nil, yes: (L("ดู", "Look"), { [weak self] in self?.splits(from: home) }))
    }
    if bags.isEmpty { go([]); (w.draft, w.isApart) = ("", false); return w.focus.take() }
    // (its pictures have to be on the Mac first: until then the words stay in the field)
    Task {
      do { var paths: [String] = []; for b in bags { paths.append(try await b.arrives()) }; go(paths); if w.session?.spot == s.spot { (w.draft, w.isApart) = ("", false); for b in bags { w.drop(b) } } }
      catch { w.problem = Say.problem((error as? PurrError)?.message ?? error.localizedDescription) }
    }
  }
  /// agreed: what the pull request stood at when the person first pressed Merge. What comes in between that press and the second is not agreed to
  func wants(_ n: Note, _ w: Split.Wish, more: String? = nil, agreed: String? = nil) { files.note(n.id) { if var s = $0.split { (s.wish, s.more) = (w, more ?? s.more); s.agreed = agreed; $0.split = s } } }
}

struct SplitPage: View {
  let desk: Desk, side: CGFloat
  var body: some View {
    let all = desk.splits, at = all.count { $0.split.isAtIt }, waits = desk.splitsWaiting, queued = all.count { $0.split.step == .queued && $0.split.why == nil }
    VStack(alignment: .leading, spacing: 18) {
      field
      if all.isEmpty { empty } else {
        VStack(alignment: .leading, spacing: 10) {
          Txt([at > 0 ? L("กำลังทำ \(at)", "\(at) at work") : nil, waits > 0 ? L("รอคุณ \(waits)", "\(waits) wait for you") : nil, queued > 0 ? L("รอคิว \(queued)", "\(queued) in line") : nil].compactMap { $0 }.joined(separator: " · "), .small.weight(.medium), T.text2)
          VStack(spacing: 0) { ForEach(all, id: \.note.id) { x in SplitRow(desk: desk, n: x.note, s: x.split, isFirst: x.note.id == all.first?.note.id) } }.background(T.well, in: .rect(cornerRadius: 18, style: .continuous))
        }
      }
    }.padding(.horizontal, side)
  }
  private var field: some View {
    @Bindable var pad = desk.pad
    let home = desk.splitHome, size = Role.chat.size, line = ComposerField.line(size), isEmpty = pad.splitWords.allSatisfy(\.isWhitespace), repo = home.flatMap { desk.reach.board.soul(of: $0.chat)?.id }
    var keys: ComposerKeys { ComposerKeys { desk.split() } }
    return VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 10) {
        Menu {
          ForEach(desk.splitHomes.prefix(24)) { s in Button { pad.splitFrom = s.spot } label: { Text("\(desk.names[s.id] ?? s.soul) · \(desk.at(s))") } }
        } label: {
          HStack(spacing: 9) {
            if let home { FaceView(desk.face(home), size: 30); VStack(alignment: .leading, spacing: 0) { Txt(L("แตกงานจาก \(desk.names[home.id] ?? home.soul)", "Split off from \(desk.names[home.id] ?? home.soul)"), .row.weight(.semibold), T.text).lineLimit(1); Txt([repo, desk.at(home)].compactMap { $0 }.joined(separator: " · "), .small, T.text2).lineLimit(1) } } else { Txt(L("ยังไม่มี oracle ที่เปิดอยู่ใน repo", "No oracle is open in a repository"), .row, T.text2) }
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2)
          }.frame(minHeight: Hand.press).contentShape(Rectangle())
        }.menuIndicator(.hidden).buttonStyle(.plain).fixedSize().accessibilityLabel(L("แตกงานจากใคร", "From whom"))
        Spacer(minLength: 0)
      }
      HStack(alignment: .bottom, spacing: 8) {
        ComposerField(text: $pad.splitWords, focus: pad.splitFocus, placeholder: L("ให้ทำอะไร หนึ่งเรื่องต่อหนึ่งครั้ง", "What shall be done? One thing at a time"), size: size, color: T.text, hint: T.text3, maxHeight: line * 6, keys: keys, onFiles: { _ in }).padding(.vertical, (44 - line) / 2)
        Button { desk.split() } label: { Image(systemName: "arrow.triangle.branch").font(.system(size: 14, weight: .bold)).foregroundStyle(isEmpty ? T.text3 : T.onText).frame(width: 34, height: 34).background(isEmpty ? T.ink(0.1) : T.text, in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand(!isEmpty).disabled(isEmpty || home == nil).padding(.bottom, 5).accessibilityLabel(L("แตกงาน", "Split it off"))
      }.padding(.leading, 16).padding(.trailing, 5).frame(minHeight: 44).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous)).overlay(PillRim(T.ink(0.14), lineWidth: 1, corner: 22))
      Txt(L("หนึ่งเรื่องได้หนึ่ง issue และหนึ่ง worktree ทำพร้อมกัน \(Split.most) เรื่อง ที่เหลือรอคิว", "Each gets an issue and a worktree of its own. \(Split.most) at a time, the others wait in line"), .small, T.text2).fixedSize(horizontal: false, vertical: true)
    }.padding(16).background(T.card, in: .rect(cornerRadius: 22, style: .continuous))
  }
  private var empty: some View {
    VStack(alignment: .leading, spacing: 5) {
      Txt(L("ยังไม่มีงานที่แตกออกไป", "Nothing is split off yet"), .crew, T.text)
      Txt(L("เขียนหนึ่งเรื่องด้านบน ได้ issue แล้วมีคนทำใน worktree ของมันเอง พอ PR มา worktree ปิดเอง คุณตรวจแล้วกดรวม หรือขอเพิ่ม", "Write one thing above. It becomes an issue, and somebody does it in a worktree of its own. When the pull request is there the worktree is put away; you look at it, and merge or ask for more."), .body, T.text2).fixedSize(horizontal: false, vertical: true)
    }.padding(.vertical, 8)
  }
}

private struct SplitRow: View {
  let desk: Desk, n: Note, s: Split, isFirst: Bool
  @State private var asksMore = false
  @State private var words = ""
  @State private var isSure = false
  /// what the person has before their eyes, and may say yes to: nothing that comes in between goes along with that press
  @State private var asked: Ignored?
  @State private var seen: String?
  @State private var focus = ComposerFocus()
  @Environment(\.isNarrow) private var narrow
  /// who is at it now
  private var who: Session? { s.chat.flatMap { c in desk.reach.board.souls.lazy.flatMap(\.bodies).first { $0.spot == c && !$0.pane.isEmpty } } }
  var body: some View {
    let number = n.issue.flatMap { $0.split(separator: "#").last }.map { "#\($0)" }, who = who, asks = who.map { Mood($0) == .needs } == true
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 14) {
        Group { if let number { Button { open(issue: true) } label: { Text(number).foregroundStyle(T.accentText) }.buttonStyle(.plain).hand() } else { Text("···").foregroundStyle(T.text3) } }.font(.system(size: 16, weight: .bold, design: .monospaced)).frame(width: narrow ? 46 : 58, alignment: .leading).padding(.top, 1)
        VStack(alignment: .leading, spacing: 4) {
          Txt(n.title ?? n.text, .row.weight(.semibold), s.step == .merged ? T.text2 : T.text).lineLimit(3).fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 7) {
            if s.isAtIt, !asks, s.why == nil { SpinArc(T.works, width: 1.5, part: 0.7).frame(width: 11, height: 11) } else { Circle().fill(ink(asks)).frame(width: 9, height: 9) }
            Txt(state(asks), .small.weight(.medium), asks || s.stays != nil || s.why != nil && s.step != .merged ? T.needsText : T.text2).fixedSize(horizontal: false, vertical: true)
          }
          if let more = small { Txt(more, .small, T.text3).lineLimit(1).truncationMode(.middle) }
        }
        Spacer(minLength: 0)
        if !narrow { buttons(who, asks) }
      }
      if narrow { buttons(who, asks).padding(.leading, 60) }
      if let i = s.stays { left(i).padding(.leading, narrow ? 0 : 72) }
      if asksMore { field.padding(.leading, narrow ? 0 : 72) }
    }.padding(.horizontal, 18).padding(.vertical, 15).overlay(alignment: .top) { if !isFirst { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, 18) } }
      .accessibilityElement(children: .contain).accessibilityLabel([number, n.title ?? n.text, state(asks)].compactMap { $0 }.joined(separator: ", "))
  }
  /// what would be lost with its folder. Before one can say yes, all of it stands here
  private func left(_ i: Ignored) -> some View {
    let isAsked = asked?.mark == i.mark, shown = isAsked ? i.things : Array(i.things.prefix(4)), rest = i.count - shown.count
    return VStack(alignment: .leading, spacing: 8) {
      VStack(alignment: .leading, spacing: 3) {
        ForEach(shown, id: \.path) { Txt(Say.thing($0), .small, T.text).fixedSize(horizontal: false, vertical: true) }
        if rest > 0 { Txt(L("และอีก \(rest) รายการ", "and \(rest) more"), .small, T.text2) }
        Txt(L("อยู่ใน wt/\(s.folder ?? "") ที่เดียว git ไม่เก็บไฟล์พวกนี้ จึงไม่อยู่ใน PR", "Only in wt/\(s.folder ?? ""). Git ignores them, so they are not in the pull request"), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        if !i.isNamed { Txt(L("มากเกินกว่าจะบอกครบที่นี่ ดูในโฟลเดอร์นั้นเอง", "Too many to name them all here. Look into that folder yourself"), .small, T.text2).fixedSize(horizontal: false, vertical: true) }
      }
      if i.isNamed, s.wish == nil {
        HStack(spacing: 8) {
          if isAsked {
            pill(L("ลบ \(i.files) ไฟล์ \(Say.size(i.bytes))", "Delete \(i.files == 1 ? "1 file" : "\(i.files) files"), \(Say.size(i.bytes))")) { asked = nil; desk.wants(n, .tidy, agreed: i.mark) }
            pill(L("เก็บไว้", "Keep them")) { asked = nil }
          } else { pill(L("ลบ worktree นี้…", "Delete this worktree…")) { asked = i } }
        }
      }
    }
  }
  private func ink(_ asks: Bool) -> Color { if s.stays != nil || asks || s.why != nil && s.step != .merged { return T.needs }; return switch s.step { case .review: T.done; case .merged: T.done; default: T.free } }
  private func state(_ asks: Bool) -> String {
    if let why = s.why, s.step != .merged { return why == "public" ? L("repo นี้ทุกคนเห็นได้ เปิด issue ไหม", "Everybody can see this repository. Open the issue there?") : why == "trust" ? L("Claude Code ถามว่าเชื่อถือไฟล์ในโฟลเดอร์ใหม่ไหม", "Claude Code asks whether it may trust the files in the new folder") : why }
    if let i = s.stays { return (s.step == .merged ? L("รวมแล้ว PR #\(s.pr ?? 0)", "Merged, pull request #\(s.pr ?? 0)") : L("PR #\(s.pr ?? 0) มาแล้ว", "Pull request #\(s.pr ?? 0) is there")) + " · " + (s.why ?? L("worktree ยังอยู่ เพราะมี \(i.files) ไฟล์ที่อยู่ในนั้นที่เดียว", i.files == 1 ? "its worktree stays: 1 file is only in it" : "its worktree stays: \(i.files) files are only in it")) }
    if asks { return L("ถามคุณอยู่ในแชทของมัน", "It asks you something, in its chat") }
    switch s.step {
    case .queued: return n.issue == nil ? L("รอคิว", "In line") : L("รอคิว · เปิด issue แล้ว", "In line · its issue is open")
    case .issuing: return L("กำลังเปิด issue", "Opening its issue")
    case .making: return L("กำลังสร้าง worktree", "Making its worktree")
    case .working: return L("กำลังทำ", "At work") + (s.round > 1 ? L(" รอบที่ \(s.round)", ", round \(s.round)") : "") + (s.began.map { " · " + Desk.ago($0) } ?? "")
    case .review: return L("PR #\(s.pr ?? 0) มาแล้ว", "Pull request #\(s.pr ?? 0) is there") + (s.isOut == false ? L(" · ปิด worktree แล้ว", " · its worktree is put away") : L(" · กำลังปิด worktree", " · putting its worktree away"))
    case .merged: return L("รวมแล้ว PR #\(s.pr ?? 0)", "Merged, pull request #\(s.pr ?? 0)") + (s.ended.map { " · " + Desk.ago($0) } ?? "")
    case .stopped: return L("ยกเลิกแล้ว", "Called off")
    }
  }
  private var small: String? {
    if s.step == .review { return [s.checks == "ok" ? L("ชุดตรวจผ่าน", "its checks passed") : s.checks == "bad" ? L("ชุดตรวจไม่ผ่าน", "a check failed") : s.checks == "runs" ? L("กำลังตรวจ", "its checks run") : L("repo นี้ไม่มีชุดตรวจ", "no checks in this repository"), s.files.map { L("แก้ \($0) ไฟล์", $0 == 1 ? "1 file changed" : "\($0) files changed") }].compactMap { $0 }.joined(separator: " · ") }
    return s.isAtIt ? s.folder.map { "wt/" + $0 } : nil
  }
  @ViewBuilder private func buttons(_ who: Session?, _ asks: Bool) -> some View {
    HStack(spacing: 8) {
      if s.wish != nil { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 14, height: 14).padding(.horizontal, 10) } else {
        switch s.step {
        case .queued, .issuing, .making:
          if s.why == "public" { pill(L("เปิดเลย", "Open it"), true) { desk.wants(n, .yes) } } else if s.why == "trust" { pill(L("เชื่อถือ", "Trust them"), true) { desk.wants(n, .trust) } } else if s.why != nil || s.step == .queued { pill(s.why == nil ? L("เริ่มเลย", "Start now") : L("ลองอีกครั้ง", "Try again")) { desk.wants(n, .start) } }
          if s.step == .queued { pill(L("ยกเลิก", "Call it off")) { desk.wants(n, .stop) } } else if let who { chat(who, asks) }
        case .working: if let who { chat(who, asks) }
        case .review:
          if s.pr != nil { pill(L("ดู PR", "Look at it")) { open(issue: false) } }
          pill(L("ขอเพิ่ม", "More…")) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { asksMore.toggle() }; if asksMore { focus.take() } }
          // (it goes into everybody's main branch: a second press says so)
          pill(isSure ? L("แน่ใจ รวม #\(s.pr ?? 0)", "Yes, merge #\(s.pr ?? 0)") : L("รวมเลย", "Merge"), true) { if isSure { isSure = false; desk.wants(n, .merge, agreed: seen) } else { (isSure, seen) = (true, s.top); Task { try? await Task.sleep(for: .seconds(5)); isSure = false } } }.disabled(s.checks == "bad" || s.checks == "runs")
        case .merged, .stopped: if s.pr != nil { pill(L("ดู PR", "Look at it")) { open(issue: false) } }
        }
      }
    }.fixedSize()
  }
  private func pill(_ words: String, _ isFirst: Bool = false, _ then: @escaping () -> Void) -> some View { Button(words, action: then).buttonStyle(Pill(kind: isFirst ? .primary : .quiet, height: Hand.hasTouch ? 40 : 32)) }
  private func chat(_ b: Session, _ asks: Bool) -> some View { pill(asks ? L("ไปตอบ", "Answer it") : L("ดูแชท", "Its chat"), asks) { desk.read(b) } }
  private var field: some View {
    let size = Role.chat.size, line = ComposerField.line(size), isEmpty = words.allSatisfy(\.isWhitespace)
    func send() { guard !isEmpty else { return }; desk.wants(n, .more, more: words.trimmingCharacters(in: .whitespacesAndNewlines)); (words, asksMore) = ("", false) }
    var keys: ComposerKeys { var k = ComposerKeys { send() }; k.escape = { asksMore = false; return true }; return k }
    return VStack(alignment: .leading, spacing: 7) {
      HStack(alignment: .bottom, spacing: 8) {
        ComposerField(text: $words, focus: focus, placeholder: L("อยากได้อะไรเพิ่ม", "What more do you want?"), size: size, color: T.text, hint: T.text3, maxHeight: line * 6, keys: keys, onFiles: { _ in }).padding(.vertical, (44 - line) / 2)
        Button { send() } label: { Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(isEmpty ? T.text3 : T.onText).frame(width: 34, height: 34).background(isEmpty ? T.ink(0.1) : T.text, in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand(!isEmpty).disabled(isEmpty).padding(.bottom, 5).accessibilityLabel(L("ส่ง", "Send"))
      }.padding(.leading, 16).padding(.trailing, 5).frame(minHeight: 44).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous)).overlay(PillRim(T.ink(0.14), lineWidth: 1, corner: 22))
      Txt(L("ไปอยู่ใน issue เดิม แล้วทำต่อใน worktree ใหม่ บน PR เดิม", "It goes into the same issue, and on in a new worktree, on the same pull request"), .small, T.text2)
    }
  }
  private func open(issue: Bool) {
    guard let i = n.issue else { return }
    let repo = i.split(separator: "#").first ?? "", to = issue ? "https://github.com/" + i.replacingOccurrences(of: "#", with: "/issues/") : "https://github.com/\(repo)/pull/\(s.pr ?? 0)"
    desk.goes(to: to)
  }
}
