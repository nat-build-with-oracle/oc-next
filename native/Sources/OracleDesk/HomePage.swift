import OracleCore
import OracleKit
import SwiftUI

// The home of an oracle, a tab in its own app (Solo.swift): what came into its inbox, the pull requests and issues of its repository, its notes to look through, and its labs. What is opened stands in
// the same place, with a way back. (Where it comes from: OracleCore/Reach/HomeFiles.swift)

extension Desk {
  /// what somebody has read of an inbox, on this device. What lay there when it was first looked at counts as read: thousands of old letters are no news
  struct HomeRead: Codable { var from: Double, read: Set<String> = [] }
  static func homeRead(_ id: String) -> HomeRead {
    if let d = UserDefaults.standard.data(forKey: "home.read." + id), let r = try? JSONDecoder().decode(HomeRead.self, from: d) { return r }
    let r = HomeRead(from: Date.now.timeIntervalSince1970 * 1000 - 86_400_000)
    keep(r, id)
    return r
  }
  static func keep(_ r: HomeRead, _ id: String) { if !Boot.shared.isStage, let d = try? JSONEncoder().encode(r) { UserDefaults.standard.set(d, forKey: "home.read." + id) } }
}

struct HomePage: View {
  enum Part: String, CaseIterable {
    case inbox, pulls, issues, notes, map, labs, apps
    /// what is read from its folder and from GitHub
    static let home: [Part] = [.inbox, .pulls, .issues, .notes, .map, .labs]
    @MainActor var words: String { switch self { case .inbox: L("กล่องเข้า", "Inbox"); case .pulls: "PR"; case .issues: "Issue"; case .notes: L("ความจำ", "Memory"); case .map: L("แผนที่ความจำ", "Map"); case .labs: "Labs"; case .apps: L("แอป", "Apps") } }
    /// in the menu at the side there is room for the whole word
    @MainActor var long: String { switch self { case .pulls: "Pull requests"; case .issues: "Issues"; default: words } }
    var symbol: String { switch self { case .inbox: "tray"; case .pulls: "arrow.triangle.pull"; case .issues: "circle.dotted"; case .notes: "brain"; case .map: "sparkles"; case .labs: "flask"; case .apps: "circle.grid.3x3.fill" } }
  }
  enum Open: Equatable { case paper(HomePaper), work(HomeWork) }
  let desk: Desk, w: Watch, s: Session, name: String
  private var own: OwnHome { desk.own }
  private var home: OracleHome? { own.home }
  private var trouble: String? { own.trouble }
  @State private var open: Open?
  @State private var words = ""
  @State private var hits: [HomePaper]?
  @State private var isLooking = false
  /// what is looked for; and by its meaning, as far as the notes are read
  @State private var asked = ""
  @State private var isOn = true
  @State private var meant: HomeMeant?
  private var id: String { desk.soul(s) }
  private var part: Part { get { Part(rawValue: w.homePart) ?? .inbox } }

  var body: some View {
    VStack(spacing: 0) {
      if part == .map, open == nil { if desk.hasMenu { Color.clear.frame(height: 12) } else { parts }; MapPage(desk: desk, w: w, s: s, name: name) { open = .paper($0) } } else if part == .apps { if desk.hasMenu { Color.clear.frame(height: 12) } else if w.homeApp == nil { parts } else { Color.clear.frame(height: 12) }; SoloApps(desk: desk, w: w, s: s, name: name) } else if let open { Opened(desk: desk, w: w, s: s, repo: home?.repo, o: open, back: { self.open = nil }, goes: { self.open = .paper($0) }).id(key(open)) } else { if desk.hasMenu { Color.clear.frame(height: 12) } else { parts }; list }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .onAppear { isOn = true }.onChange(of: w.homeTurn) { open = nil }.onDisappear { isOn = false }
      .onChange(of: w.homeAsk, initial: true) { if let q = w.homeAsk { w.homeAsk = nil; open = nil; words = q; look() } }
      // (the menu at the side reads it, where there is one)
      .task(id: "\(s.id) \(own.tries) \(desk.hasMenu)") { if !desk.hasMenu { await own.follows(desk, s, looks: true) } }
  }
  private func key(_ o: Open) -> String { switch o { case .paper(let p): p.path; case .work(let x): x.id } }
  private func isNew(_ p: HomePaper) -> Bool { own.isNew(p) }
  private var parts: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 6) {
        ForEach(Part.allCases, id: \.self) { p in
          let on = p == part, n = own.many(p) ?? 0
          Button { w.homePart = p.rawValue; w.homeApp = nil } label: {
            HStack(spacing: 6) { Txt(p.words, .small.weight(.semibold), on ? T.onText : T.text); if n > 0 { Txt("\(n)", .small, on ? T.onText : p == .inbox ? T.needsText : T.text2).monospacedDigit() } }
              .fixedSize().padding(.horizontal, 14).frame(height: Hand.hasTouch ? 40 : 30).background(on ? T.text : T.ink(0.07), in: .capsule).contentShape(Capsule())
          }.buttonStyle(.plain).hand().accessibilityLabel(n > 0 ? "\(p.words), \(n)" : p.words).accessibilityAddTraits(on ? .isSelected : [])
        }
      }.padding(.horizontal, 20).padding(.vertical, 12)
    }.scrollIndicators(.hidden)
  }
  @ViewBuilder private var list: some View {
    if let h = home {
      if part == .notes { notes(h) } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 2) {
            switch part {
            case .inbox:
              let new = h.inbox.filter(isNew)
              if !new.isEmpty { HStack { Txt(L("ใหม่ \(new.count)", "\(new.count) new"), .small, T.text2); Spacer(); Button(L("อ่านหมดแล้ว", "All read")) { reads(h.inbox) }.buttonStyle(Pill(height: Hand.hasTouch ? 36 : 28)) }.padding(.horizontal, 12).padding(.bottom, 6) }
              ForEach(h.inbox) { p in row(p.title, [p.folder, Desk.ago(p.at)], isNew: isNew(p)) { reads([p]); open = .paper(p) } }
              if h.inbox.isEmpty { nothing("tray", h.hasFolder ? L("กล่องเข้าว่าง", "Nothing in the inbox") : noFolder) } else if h.all > h.inbox.count { Txt(L("ใหม่สุด \(h.inbox.count) จาก \(h.all)", "The newest \(h.inbox.count) of \(h.all)"), .small, T.text2).padding(12) }
            case .pulls, .issues:
              let all = h.work.filter { $0.isPull == (part == .pulls) }
              ForEach(all) { x in row(x.title, ["#\(x.number)", x.who, x.note, Desk.ago(x.at)]) { open = .work(x) } }
              if let t = h.trouble { failed(t) } else if all.isEmpty { nothing(part == .pulls ? "arrow.triangle.pull" : "circle.dotted", h.repo == nil ? L("ไม่รู้ว่า repo ไหน", "Its repository is not known") : part == .pulls ? L("ไม่มี PR เปิดอยู่", "No pull request is open") : L("ไม่มี issue เปิดอยู่", "No issue is open")) }
            case .labs:
              ForEach(h.labs) { p in row(p.title, [Desk.ago(p.at)], symbol: "flask") { open = .paper(p) } }
              if h.labs.isEmpty { nothing("flask", h.hasFolder ? L("ยังไม่มี lab", "No labs yet") : noFolder) }
            case .notes, .map, .apps: EmptyView()
            }
          }.padding(.horizontal, 12).padding(.bottom, 20)
        }
      }
    } else if let trouble { failed(trouble).padding(.top, 40); Spacer(minLength: 0) } else {
      HStack(spacing: 9) { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 13, height: 13); Txt(L("กำลังเปิดบ้านของ \(name)", "Opening \(name)'s home"), .body, T.text2) }.padding(.top, 60)
      Spacer(minLength: 0)
    }
  }
  private var noFolder: String { L("\(name) ไม่มีโฟลเดอร์ ψ", "\(name) has no folder ψ") }
  private func reads(_ all: [HomePaper]) { own.reads(all, id) }

  // ── its memory ──
  @ViewBuilder private func notes(_ h: OracleHome) -> some View {
    HStack(spacing: 8) {
      TextField(L("หาในโน้ตทั้งหมดของ \(name)", "Look through all notes of \(name)"), text: $words).textFieldStyle(.plain).font(Role.body.font).submitLabel(.search).onSubmit(look)
        .padding(.horizontal, 14).frame(height: Hand.hasTouch ? 44 : 34).background(T.ink(0.07), in: .capsule)
      Button(L("หา", "Find"), action: look).buttonStyle(Pill(kind: .primary, height: Hand.hasTouch ? 44 : 34)).disabled(words.trimmingCharacters(in: .whitespaces).isEmpty || isLooking)
    }.padding(.horizontal, 20).padding(.bottom, 10)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 2) {
        if let m = meant, m.isThere, m.read < m.all { Txt(L("อ่านเพื่อเข้าใจความหมายแล้ว \(m.read.formatted()) จาก \(m.all.formatted()) โน้ต เปิดหน้านี้ไว้จะอ่านต่อ", "\(m.read.formatted()) of \(m.all.formatted()) notes read for their meaning. It reads on while this page is open"), .small, T.text2).monospacedDigit().padding(12) }
        if isLooking { HStack(spacing: 9) { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 13, height: 13); Txt(L("กำลังหา", "Looking"), .body, T.text2) }.padding(12) }
        if let hits {
          ForEach(hits) { p in row(p.title, [(p.path as NSString).deletingLastPathComponent, Desk.ago(p.at)], words: p.words) { open = .paper(p) } }
          if hits.isEmpty, !isLooking { nothing("magnifyingglass", L("ไม่เจอเรื่องนี้", "Nothing says that")) }
          if meant?.isThere == false, !isLooking { Txt(L("หาตามคำเท่านั้น ถ้าจะให้หาตามความหมายด้วย ติดตั้ง Ollama และโมเดล embeddinggemma บน Mac", "By the words only. To look by meaning, too, the Mac needs Ollama with the model embeddinggemma"), .small, T.text2).padding(12) }
        } else if !isLooking { nothing("brain", h.hasFolder ? L("ถามเป็นประโยคได้เลย ค้นทั้งบทเรียน บันทึก และจดหมายของ \(name)", "Ask in a sentence: its learnings, its diary and its letters") : noFolder) }
      }.padding(.horizontal, 12).padding(.bottom, 20)
    }
  }
  private func look() {
    let q = words.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !q.isEmpty, !isLooking else { return }
    (isLooking, hits, meant, asked) = (true, nil, nil, q)
    Task {
      // (the words are there at once; the meaning may have to read first, and who looks for something else has no use for it)
      async let near = try? desk.reach.homeMean(s.id, q)
      var exact: [HomePaper] = [], wrong: String?
      do { exact = try await desk.reach.homeSeek(s.id, q) } catch { wrong = Say.problem(error.localizedDescription) }
      if !exact.isEmpty { hits = exact }
      meant = await near
      if let m = meant, m.isThere { wrong = nil }
      hits = HomeMeant.blend(exact, meant?.papers ?? [])
      if let wrong, hits?.isEmpty != false { own.trouble = wrong }
      isLooking = false
      var pause = 2.0
      while let m = meant, m.isThere, m.read < m.all, asked == q, isOn {
        try? await Task.sleep(for: .seconds(pause)); pause = min(20, pause * 1.5)
        guard asked == q, isOn, let m = try? await desk.reach.homeMean(s.id, q), asked == q else { return }
        meant = m
        let now = HomeMeant.blend(exact, m.papers)
        if now != hits { hits = now }
      }
    }
  }

  // ── what the lists are made of ──
  private func row(_ title: String, _ facts: [String?], symbol: String? = nil, isNew: Bool = false, words: String? = nil, _ then: @escaping () -> Void) -> some View {
    let low = facts.compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
    return Hover("home:" + title + low) { over in
      Button(action: then) {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Circle().fill(isNew ? T.needs : .clear).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 2 }
          if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2) }
          VStack(alignment: .leading, spacing: 2) {
            Txt(title, .row.weight(isNew ? .semibold : .regular), T.text).lineLimit(2).multilineTextAlignment(.leading)
            if let words { Txt(words, .small, T.text2).lineLimit(2).multilineTextAlignment(.leading) }
            Txt(low, .small, T.text2).lineLimit(1).truncationMode(.middle)
          }
          Spacer(minLength: 0)
        }.padding(.horizontal, 12).padding(.vertical, 9).frame(minHeight: 44).background(T.ink(over ? 0.055 : 0), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel([title, words, low].compactMap { $0 }.joined(separator: ", ")).accessibilityValue(isNew ? L("ใหม่", "new") : "")
    }
  }
  private func nothing(_ symbol: String, _ words: String) -> some View {
    VStack(spacing: 10) { Image(systemName: symbol).font(.system(size: 26, weight: .medium)).foregroundStyle(T.text3); Txt(words, .body, T.text2).multilineTextAlignment(.center) }.frame(maxWidth: .infinity).padding(.vertical, 50).padding(.horizontal, 24)
  }
  private func failed(_ t: String) -> some View {
    VStack(spacing: 10) { Txt(t, .body, T.danger).multilineTextAlignment(.center); Button(L("ลองอีกครั้ง", "Try again")) { own.trouble = nil; own.tries += 1 }.buttonStyle(Pill(height: 36)) }.frame(maxWidth: .infinity).padding(24)
  }
}

/// a letter, a note, a lab, a pull request or an issue
private struct Opened: View {
  let desk: Desk, w: Watch, s: Session, repo: String?, o: HomePage.Open, back: () -> Void, goes: (HomePaper) -> Void
  @State private var text: HomeText?
  @State private var said: IssueText?
  @State private var trouble: String?
  private var title: String { switch o { case .paper(let p): p.title; case .work(let x): x.title } }
  private var facts: String { switch o { case .paper(let p): "ψ/" + p.path; case .work(let x): ["#\(x.number)", x.who, x.note, Desk.ago(x.at)].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ") } }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Button(action: back) { HStack(spacing: 5) { Image(systemName: "chevron.left").font(.system(size: 12, weight: .bold)); Text(L("กลับ", "Back")) } }.buttonStyle(Pill(height: Hand.hasTouch ? 40 : 30))
        Spacer(minLength: 0)
        if case .work(let x) = o, let repo { Button("GitHub") { desk.goes(to: "https://github.com/\(repo)/\(x.isPull ? "pull" : "issues")/\(x.number)") }.buttonStyle(Pill(height: Hand.hasTouch ? 40 : 30)) }
        // (the words go into the field, and the person sends them)
        Button(L("คุยเรื่องนี้", "Talk about it")) { w.draft = about + w.draft; w.toChat(); w.focus.call() }.buttonStyle(Pill(kind: .primary, height: Hand.hasTouch ? 40 : 30)).disabled(s.isAsleep)
      }.padding(.horizontal, 20).padding(.vertical, 12)
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          Txt(title, .crew, T.text).fixedSize(horizontal: false, vertical: true)
          Txt(facts, .small, T.text2).textSelection(.enabled)
          if let trouble { Txt(trouble, .body, T.danger) }
          else if let t = text {
            if !t.text.isEmpty { if isMarkdown { MarkdownView(t.text, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) } else { Text(t.text).font(Role.mono.font).foregroundStyle(T.text).frame(maxWidth: .infinity, alignment: .leading) } }
            if t.isCut { Txt(L("ยาวกว่านี้ แสดงส่วนต้นเท่านั้น", "It is longer: this is its beginning"), .small, T.text2) }
            if case .paper(let p) = o { ForEach(t.inside, id: \.self) { f in Button { goes(HomePaper(path: p.path + "/" + f, at: p.at)) } label: { Txt(f, .body, T.accentText).frame(minHeight: Hand.hasTouch ? 40 : 24, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).hand() } }
            if t.text.isEmpty, t.inside.isEmpty { Txt(L("ไม่มีข้อความให้อ่าน", "There are no words in it"), .body, T.text2) }
          } else if let t = said {
            if t.body.isEmpty { Txt(L("ไม่มีเนื้อหา", "Nothing is written in it"), .body, T.text2) } else { MarkdownView(t.body, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) }
            ForEach(Array(t.said.enumerated()), id: \.offset) { _, x in
              VStack(alignment: .leading, spacing: 4) { Txt([x.who, x.at > 0 ? Desk.ago(x.at) : nil].compactMap { $0 }.joined(separator: " · "), .small.weight(.semibold), T.text2); MarkdownView(x.text, style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) }
                .padding(.top, 10).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
            }
            if t.isCut || t.before > 0 { Txt(L("ยาวกว่านี้ ดูทั้งหมดใน GitHub", "There is more of it on GitHub"), .small, T.text2) }
          } else { HStack(spacing: 9) { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 13, height: 13); Txt(L("กำลังอ่าน", "Reading it"), .body, T.text2) } }
        }.textSelection(.enabled).padding(.horizontal, 20).padding(.bottom, 24).frame(maxWidth: .infinity, alignment: .leading)
      }
    }.task { do { switch o { case .paper(let p): text = try await desk.reach.homeRead(s.id, p.path); case .work(let x): said = try await desk.reach.homeWork(s.id, x.id) } } catch { if !Task.isCancelled { trouble = Say.problem(error.localizedDescription) } } }
  }
  private var isMarkdown: Bool { if case .paper(let p) = o { ["md", "txt", ""].contains((p.path as NSString).pathExtension.lowercased()) || text?.inside.isEmpty == false } else { true } }
  private var about: String { switch o { case .paper(let p): L("เรื่องใน ψ/\(p.path): ", "About ψ/\(p.path): "); case .work(let x): L("เรื่อง \(x.isPull ? "PR" : "issue") #\(x.number) “\(x.title)”: ", "About \(x.isPull ? "PR" : "issue") #\(x.number) “\(x.title)”: ") } }
}
