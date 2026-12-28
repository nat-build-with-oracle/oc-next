import OracleCore
import OracleKit
import SwiftUI

/// Whoever is looked at now. They stand in the right corner, over the page: read there, written to in Oracle One
@MainActor @Observable final class Watch {
  /// the card, a face in the corner, or half of one at the edge
  enum Stand: String { case open, small, away }
  private(set) var session: Session?
  var stand = Stand.open { didSet { if stand == .open { news = 0; word = nil } } }
  private(set) var talk: [Message] = []
  /// the question on its screen while it waits for the person: to read, not to answer here
  private(set) var asks: WireMenu?
  /// the first look at it is over
  private(set) var isRead = false
  private(set) var trouble: String?
  /// where the card is scrolled to, and how many of its messages are there by now: further up more of them come
  let scroller = ChatScroller()
  private(set) var shown = Watch.some
  private static let some = 24
  /// what came while the card was not open, and the newest of it for a moment
  private(set) var news = 0
  private(set) var word: String?
  /// what was read last, and of whom: it is asked for again only when it has changed
  @ObservationIgnored private var mark: (of: String, etag: String?) = ("", nil)
  /// a conversation begun anew in the same pane is still the one that is looked at
  private static func seat(_ s: Session) -> String { "\(s.place) \(s.pane)" }

  func look(_ s: Session) {
    if session.map(Self.seat) != Self.seat(s) { (talk, asks, isRead, trouble, mark, shown) = ([], nil, false, nil, ("", nil), Self.some) }
    session = s
    if stand != .open || talk.isEmpty { scroller.waitsAbove(false); scroller.jump(animated: false) }
    stand = .open
  }
  func close() { (session, talk, asks, isRead, trouble, news, word, mark) = (nil, [], nil, false, nil, 0, nil, ("", nil)) }
  /// what the board says of it by now. It stays as it was last seen when it is there no more
  func meets(_ all: [Session]) { if let s = session, let now = all.first(where: { $0.id == s.id }) ?? all.first(where: { Self.seat($0) == Self.seat(s) }), now != s { session = now } }

  /// reads it again and again, for as long as somebody looks: often while it works, seldom while only its face is there
  func follow(_ reach: any Reaching, isSeen: @escaping () -> Bool) async {
    while !Task.isCancelled {
      if let s = session, isSeen() {
        do {
          try await read(s, reach)
          // hours of work and hardly a word in them: once further up by itself, so that there is something to read
          if lines.count < 8, lines.prefix(2).contains(where: Self.isCut), !isRead, reach.readsMore(s.id) { try await read(s, reach) }
          let asks = Mood(s) == .needs ? try? await reach.menu(s.id) : nil
          if session?.id == s.id { (self.asks, isRead, trouble) = (asks, true, nil) }
        } catch { if Task.isCancelled { return }; if session?.id == s.id { (isRead, trouble) = (true, (error as? PurrError)?.message ?? error.localizedDescription) } }
      }
      let pause = stand != .open ? 8.0 : session.map(Mood.init) == .works ? 2 : 4
      try? await Task.sleep(for: .seconds(pause))
    }
  }
  private func read(_ s: Session, _ reach: any Reaching) async throws {
    if mark.of != s.id { mark = (s.id, nil) }
    guard let r = try await reach.transcript(s.id, etag: mark.etag), session?.id == s.id else { return }
    let all = await Self.messages(r.messages)
    guard session?.id == s.id else { return }
    mark.etag = r.etag
    if isRead, stand != .open, let now = Self.last(all), now != Self.last(talk) { news += 1; word = Transcript.oneLine(Transcript.plain(now), 90) }
    talk = all
  }
  /// (hours of work are thousands of lines: they are put together beside the window, not in it)
  static func messages(_ wire: [WireMessage]) async -> [Message] { await Task.detached { Transcript.messages(wire) }.value }

  /// What an oracle said in one turn: its answer, and until there is one the words it wrote between its steps
  static func words(_ m: Message) -> String { m.text.isEmpty ? m.steps.filter { $0.kind == .say }.compactMap(\.text).joined(separator: "\n\n") : m.text }
  private static func last(_ all: [Message]) -> String? {
    guard let m = all.last(where: { $0.author == .oracle && !words($0).isEmpty }) else { return nil }
    return m.text.isEmpty ? m.steps.last { $0.kind == .say && $0.text?.isEmpty == false }?.text : m.text
  }

  /// what can be read of it, without what it only did
  var lines: [Message] { talk.filter { $0.author == .note ? Self.isCut($0) : !Self.words($0).isEmpty || !$0.files.isEmpty || $0.failure != nil } }
  /// the end of a long transcript was read, not all of it
  static func isCut(_ m: Message) -> Bool { m.author == .note && (m.text == "cut" || m.text == "gap") }
  var hasOlder: Bool { let l = lines; return l.count > shown || l.prefix(2).contains(where: Self.isCut) }
  /// somebody scrolled up to the first message that is there: first those that are read already, then further up in the transcript
  func older(_ reach: any Reaching) {
    if lines.count > shown { shown += Self.some; return }
    guard let s = session, reach.readsMore(s.id) else { scroller.waitsAbove(false); return }
    shown += Self.some
    Task { try? await read(s, reach); try? await Task.sleep(for: .seconds(0.3)); scroller.waitsAbove(false) }
  }
  func hush() { word = nil }
  /// what it does at this moment: the last thing it began
  static func doing(_ all: [Message]) -> String {
    guard let last = all.last, last.author == .oracle, let step = last.steps.last(where: { $0.kind == .tool }) else { return L("กำลังทำ", "At work") }
    return [Say.tool(step.tool).now, step.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
  }
  /// all of it in a line or two: what it does, else what it said last, else what it was asked
  static func gist(_ all: [Message], _ s: Session) -> String {
    if Mood(s) == .works, let m = all.last, words(m).isEmpty, !m.steps.isEmpty { return Transcript.oneLine(doing(all), 150) }
    return (last(all) ?? all.last { $0.author != .oracle && $0.author != .note && !$0.text.isEmpty }?.text).map { Transcript.oneLine(Transcript.plain($0), 150) } ?? L("ยังไม่มีข้อความ", "Nothing was said yet")
  }
  /// so much of the page's end lies under it: the page scrolls that much further, and nothing stays out of reach
  var covers: CGFloat { session == nil ? 0 : stand == .open ? Hand.card.height : stand == .small ? Hand.bubble + 56 : 0 }
}

extension Hand {
  #if os(macOS)
  static let card = CGSize(width: 380, height: 590), corner: CGFloat = 16, art: CGFloat = 188, bubble: CGFloat = 64
  #else
  static let card = CGSize(width: 440, height: 690), corner: CGFloat = 20, art: CGFloat = 226, bubble: CGFloat = 76
  #endif
}

/// the right corner: the one that is looked at, as a card, as a face, or half behind the edge
struct Corner: View {
  let desk: Desk
  var body: some View {
    let w = desk.corner
    GeometryReader { g in
      let side = g.size.width < 600 ? 12 : Hand.corner
      ZStack(alignment: .bottomTrailing) {
        Color.clear.allowsHitTesting(false)
        if let s = w.session {
          switch w.stand {
          case .open: WatchCard(desk: desk, w: w, s: s).frame(width: min(Hand.card.width, g.size.width - 2 * side), height: min(Hand.card.height, g.size.height - 2 * side - 40)).padding(side).transition(.scale(scale: 0.12, anchor: .bottomTrailing).combined(with: .opacity))
          case .small: WatchFace(desk: desk, w: w, s: s).padding(side + 6).transition(.scale(scale: 0.4, anchor: .bottomTrailing).combined(with: .opacity))
          case .away: WatchEdge(desk: desk, w: w, s: s).padding(.bottom, side + 70).transition(.move(edge: .trailing))
          }
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }
    .moves(.spring(duration: 0.34, bounce: 0.18), "\(w.stand) \(w.session?.pane ?? "")")
    // (opened again it is read at once, not when the slow round of the small face is over)
    .task(id: "\(w.session?.pane ?? "") \(w.session?.place ?? "") \(w.stand == .open)") { if w.session != nil { await w.follow(desk.reach) { desk.isSeen } } }
    .onChange(of: desk.reach.board.looked) { if w.session != nil { w.meets(desk.machines.flatMap(\.sessions)) } }
  }
}

/// a picture as large as the card, or the letters on their colour
private struct Art: View {
  let face: Face, height: CGFloat
  var body: some View {
    let c = RGB(face.color)
    ZStack {
      if let url = face.image, let img = Pictures.image(url, max: 460) {
        // a face looks out of the upper half of its picture: so much more is taken from the foot than from the top
        GeometryReader { g in
          let all = g.size.width * img.size.height / max(1, img.size.width)
          Image(platform: img).resizable().interpolation(.high).frame(width: g.size.width, height: max(all, g.size.height)).offset(y: -max(0, all - g.size.height) * 0.3)
        }
      }
      else { LinearGradient(colors: [c.color, c.mixed(.black, 0.45).color], startPoint: .topLeading, endPoint: .bottomTrailing); Text(face.emoji).font(.system(size: height * 0.62, weight: .bold)).foregroundStyle(.white.opacity(0.2)).fixedSize() }
    }
    .frame(maxWidth: .infinity).frame(height: height).clipped()
    .overlay(LinearGradient(stops: [.init(color: .black.opacity(0.32), location: 0), .init(color: .clear, location: 0.34), .init(color: T.float.opacity(0.62), location: 0.68), .init(color: T.float, location: 1)], startPoint: .top, endPoint: .bottom))
    .accessibilityHidden(true)
  }
}

private struct WatchCard: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let mood = Mood(s), all = desk.spots(of: s), name = desk.names[s.id] ?? s.soul, one = OneApp.shared.canOpen
    VStack(spacing: 0) {
      Art(face: desk.face(s), height: Hand.art).overlay(alignment: .top) {
        HStack(spacing: 8) {
          HStack(spacing: 7) { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.7).frame(width: 13, height: 13) } else { Circle().fill(mood == .free ? Color.white.opacity(0.5) : mood.ink).frame(width: 9, height: 9) }; Txt(mood.words, .small.weight(.semibold), .white) }
            .padding(.horizontal, 12).frame(height: Hand.level + 4).background(.black.opacity(0.5), in: .capsule)
          Spacer(minLength: 0)
          let on = desk.isPinned(s)
          round(on ? "pin.slash.fill" : "pin.fill", on ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้ด้านบน", "Pin to the top")) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.pin(s, !on) } }
          round("minus", L("ย่อ", "Make it small")) { w.stand = .small }
          round("xmark", L("ปิด", "Close")) { w.close() }
        }.padding(14)
      }.overlay(alignment: .bottomLeading) {
        VStack(alignment: .leading, spacing: 2) {
          Txt(name, .title, T.text).lineLimit(1)
          HStack(spacing: 6) {
            if s.worktree != nil { Image(systemName: "arrow.triangle.branch").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.worksText) }
            if let what = s.job(desk.me) ?? s.says(desk.me) { Txt(what, .row, s.worktree != nil ? T.worksText : T.text).lineLimit(1).padding(.trailing, 4) }
            Image(systemName: desk.symbol(of: s)).font(.system(size: 12)).foregroundStyle(T.text2); Txt(desk.at(s), .body, T.text2).lineLimit(1).fixedSize()
          }
        }.padding(.horizontal, 20).padding(.bottom, 10)
      }
      if all.count > 1 { places(all) }
      WatchTalk(desk: desk, w: w, s: s)
      Rectangle().fill(T.line).frame(height: 1)
      HStack(spacing: 7) {
        Image(systemName: "eye").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text3)
        Txt(L("อ่านอย่างเดียว", "read only"), .small, T.text3).lineLimit(1)
        Spacer(minLength: 6)
        if one {
          Button { OneApp.shared.open(s.chat) } label: { HStack(spacing: 8) { Text(mood == .needs ? L("ไปตอบใน Oracle One", "Answer in Oracle One") : L("ส่งข้อความใน Oracle One", "Message in Oracle One")); Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)) } }
            .buttonStyle(Pill(kind: .primary, height: 44))
        }
      }.padding(.leading, 20).padding(.trailing, 14).frame(height: 66)
    }
    .background(T.float).clipShape(.rect(cornerRadius: 34, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(T.ink(0.16), lineWidth: 1)).shadow(color: .black.opacity(0.45), radius: 36, y: 16)
    .gesture(DragGesture(minimumDistance: 24).onEnded { d in if d.translation.width > 90, abs(d.translation.height) < 80 { w.stand = .away } })
    .background { if desk.held == nil { Button("") { w.stand = .small }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) } }
    .accessibilityElement(children: .contain).accessibilityLabel(L("กำลังดู \(name)", "Looking at \(name)"))
  }
  private func round(_ symbol: String, _ words: String, _ then: @escaping () -> Void) -> some View {
    Button(action: then) { Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(.white).frame(width: 36, height: 36).background(.black.opacity(0.5), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
  }
  /// every computer and worktree it is on: one after another, to read what goes on at each
  @ViewBuilder private func places(_ all: [Spot]) -> some View {
    // three of them are all to be seen at once; more go past
    if all.count < 4 { HStack(spacing: 8) { ForEach(all) { tile($0).frame(maxWidth: .infinity) } }.padding(.horizontal, 18).padding(.vertical, 6) } else {
    ScrollViewReader { to in
      ScrollView(.horizontal) {
        HStack(spacing: 8) { ForEach(all) { tile($0).frame(maxWidth: 150).id($0.id) } }.padding(.horizontal, 18).thinScrollers()
      }.scrollIndicators(.hidden).padding(.vertical, 6).onAppear { to.scrollTo(s.id, anchor: .center) }.onChange(of: s.id) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { to.scrollTo(s.id, anchor: .center) } }
    }.fixedSize(horizontal: false, vertical: true)
    }
  }
  private func tile(_ p: Spot) -> some View {
    let on = p.id == s.id
    return Button { desk.corner.look(p.session) } label: {
      VStack(alignment: .leading, spacing: 3) {
        Txt(p.what, .small.weight(.semibold), on ? T.onText : T.text).lineLimit(1)
        HStack(spacing: 5) { Circle().fill(Mood(p.session).ink).frame(width: 8, height: 8); Image(systemName: p.symbol).font(.system(size: 11)).foregroundStyle(on ? T.onText.opacity(0.7) : T.text2); Txt(p.at, .small, on ? T.onText.opacity(0.7) : T.text2).lineLimit(1) }
      }.padding(.horizontal, 11).frame(minWidth: 104, maxWidth: .infinity, minHeight: 56, alignment: .leading).background(on ? T.text : T.ink(0.08), in: .rect(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().accessibilityLabel("\(p.words), \(p.about)").accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// its last words, and what it does at this moment
private struct WatchTalk: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let mood = Mood(s), lines = w.lines, all = lines.suffix(w.shown), older = w.hasOlder
    ChatScroll(w.scroller, hasOlder: older, short: .top, loadOlder: { w.older(desk.reach) }) {
      VStack(alignment: .leading, spacing: 14) {
        if !w.isRead { wait(L("กำลังอ่าน", "Reading")) }
        else if let t = w.trouble, all.isEmpty { Txt(t, .body, T.danger).fixedSize(horizontal: false, vertical: true) }
        else if all.isEmpty { Txt(L("ยังไม่มีข้อความ", "Nothing was said yet"), .body, T.text2) }
        else if older { wait(L("กำลังเปิดข้อความเก่า", "Loading what came before")) }
        else { Txt(L("จุดเริ่มต้นของแชท", "The start of this chat"), .small, T.text3).frame(maxWidth: .infinity) }
        ForEach(all) { m in row(m).message(m.id) }
        if let q = w.asks { question(q) }
        else if mood == .needs { note("exclamationmark.circle.fill", L("รอคำตอบจากคุณ", "Waits for your answer"), T.needsText) }
        else if mood == .works, w.isRead { wait(Watch.doing(w.talk)) }
      }.scrollTargetLayout().padding(.horizontal, 20).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
    }.id(s.id).frame(maxHeight: .infinity)
  }
  private func wait(_ words: String) -> some View { HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(words, .body, T.worksText).lineLimit(2).truncationMode(.middle) } }
  private func note(_ symbol: String, _ words: String, _ ink: Color) -> some View { HStack(spacing: 9) { Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(ink); Txt(words, .body.weight(.semibold), ink) } }
  @ViewBuilder private func row(_ m: Message) -> some View {
    if m.author == .oracle {
      if let f = m.failure { Txt(f.detail, .body, T.danger).fixedSize(horizontal: false, vertical: true) } else { MarkdownView(Watch.words(m), style: T.markdown).frame(maxWidth: .infinity, alignment: .leading) }
    } else if m.author == .note {
      Button { w.scroller.waitsAbove(true); w.older(desk.reach) } label: { Txt("\(Say.note(m)) · \(L("โหลดเพิ่ม", "Load more"))", .small, T.text2).lineLimit(1).frame(maxWidth: .infinity, minHeight: 30).contentShape(Rectangle()) }.buttonStyle(.plain).hand()
    } else {
      let c = RGB(desk.face(s).color)
      VStack(alignment: .trailing, spacing: 5) {
        if !m.files.isEmpty { HStack(spacing: 6) { Image(systemName: m.files.allSatisfy(\.isImage) ? "photo" : "paperclip").font(.system(size: 12, weight: .medium)); Txt(L("\(m.files.count) ไฟล์", m.files.count == 1 ? "1 file" : "\(m.files.count) files"), .small, T.text2) }.foregroundStyle(T.text2) }
        if !m.text.isEmpty { Txt(m.text, .chat, T.text).fixedSize(horizontal: false, vertical: true).lineLimit(8).padding(.horizontal, 15).padding(.vertical, 9).background(Color(light: RGB.white.mixed(c, 0.20), dark: RGB("#1B1B1D").mixed(c, 0.30)), in: .rect(cornerRadius: 20, style: .continuous)) }
      }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
    }
  }
  /// what it asks, as it stands on its screen
  private func question(_ q: WireMenu) -> some View {
    VStack(alignment: .leading, spacing: 9) {
      Txt((q.question ?? []).joined(separator: "\n"), .chat.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true)
      ForEach(q.options, id: \.n) { o in HStack(alignment: .firstTextBaseline, spacing: 10) { Txt("\(o.n)", .small.weight(.semibold), T.text2).frame(width: 24, height: 24).background(T.ink(0.09), in: .circle); Txt(o.label, .chat, T.text).fixedSize(horizontal: false, vertical: true) } }
    }.padding(15).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.05), in: .rect(cornerRadius: 18, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.needs.opacity(0.45), lineWidth: 1))
  }
}

/// only the face: a click opens it again, and what it says meanwhile stands beside it for a moment
private struct WatchFace: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let mood = Mood(s), name = desk.names[s.id] ?? s.soul, size = Hand.bubble
    HStack(spacing: 10) {
      if let word = w.word {
        Button { w.stand = .open } label: { VStack(alignment: .leading, spacing: 1) { Txt(word, .row, T.onText).lineLimit(1); Txt("\(name) · \(desk.at(s))", .small, T.onText.opacity(0.65)).lineLimit(1) }.padding(.horizontal, 18).padding(.vertical, 11).frame(maxWidth: 320, alignment: .leading).fixedSize(horizontal: false, vertical: true).background(T.text, in: .rect(cornerRadius: 24, style: .continuous)) }
          .buttonStyle(.plain).hand().shadow(color: .black.opacity(0.3), radius: 16, y: 6).transition(.move(edge: .trailing).combined(with: .opacity)).task(id: word) { try? await Task.sleep(for: .seconds(7)); if !Task.isCancelled { w.hush() } }
      }
      Button { w.stand = .open } label: {
        FaceView(desk.face(s), size: size).padding(10).background(T.float, in: .circle).overlay { if mood == .works { Comet(T.works, width: 3.5).padding(2) } else { Circle().strokeBorder(mood == .needs ? T.needs : T.ink(0.16), lineWidth: mood == .needs ? 3.5 : 1).padding(2) } }.contentShape(Circle())
      }.buttonStyle(.plain).hand().shadow(color: .black.opacity(0.4), radius: 20, y: 8)
        .overlay(alignment: .topTrailing) { if w.news > 0 { Text("\(w.news)").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 7).frame(minWidth: 26, minHeight: 26).background(T.accent, in: .capsule).overlay(Capsule().strokeBorder(T.float, lineWidth: 2.5)) } }
        .accessibilityLabel(L("\(name) ย่อไว้ กดเพื่อเปิด", "\(name), made small. Open")).help(L("กดเพื่อเปิด ลากไปทางขวาเพื่อซ่อน", "Click to open, drag to the right to put away"))
    }
    .moves(.easeOut(duration: 0.22), w.word)
    .gesture(DragGesture(minimumDistance: 14).onEnded { d in if d.translation.width > 24 { w.stand = .away } else if d.translation.height < -40 { w.stand = .open } })
  }
}

/// half a face at the edge
private struct WatchEdge: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let mood = Mood(s), size = Hand.bubble, name = desk.names[s.id] ?? s.soul
    Button { w.stand = .open } label: {
      FaceView(desk.face(s), size: size).padding(8).background(T.float, in: .circle).overlay { if mood == .works { Comet(T.works, width: 3).padding(2) } else { Circle().strokeBorder(mood == .needs ? T.needs : T.ink(0.16), lineWidth: mood == .needs ? 3 : 1).padding(2) } }
        .overlay(alignment: .topLeading) { if w.news > 0 { Circle().fill(T.accent).frame(width: 15, height: 15).overlay(Circle().strokeBorder(T.float, lineWidth: 2)).offset(x: 6, y: 8) } }.contentShape(Circle())
    }.buttonStyle(.plain).hand().offset(x: (size + 16) * 0.5).accessibilityLabel(L("\(name) ซ่อนอยู่ที่ขอบ กดเพื่อเปิด", "\(name), put away at the edge. Open")).help(L("กดเพื่อเปิด", "Open"))
      .gesture(DragGesture(minimumDistance: 14).onEnded { d in if d.translation.width < -20 { w.stand = .open } })
  }
}
