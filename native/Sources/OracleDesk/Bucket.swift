import OracleCore
import OracleKit
import SwiftUI

// The sleep bucket: whoever may well sleep, side by side, each with what it said last, and one button for all of them. The app fills it (Smart.swift), and the person takes out who shall stay
// awake. It is the sheet of names (ManySheet) with more room: the same ticks, the same numbers, the same button. Nobody sleeps before the press.

/// the end of a conversation: what the person said last, and what came back
struct Murmur {
  var asked = "", said = ""
  /// its last line is a question, and nobody has answered it
  var isOpen: Bool { said.split(separator: "\n").last.map { l in l.contains("?") || l.range(of: "(ไหม|มั้ย|หรือเปล่า|แบบไหน|อันไหน|ยังไงดี|อะไรดี)(ครับ|คะ|ค่ะ|นะ|ดี)*[ .!]*$", options: .regularExpression) != nil } ?? false }
}

extension Many {
  /// Read once, four at a time, those first who would sleep: what they said last is what one decides by
  func listen(_ reach: any Reaching) async {
    let new = all.filter { picked.contains($0.id) } + all.filter { !picked.contains($0.id) }
    await inTurn(new.map(\.id).filter { heard[$0] == nil }, most: 4) { @MainActor id in
      guard !Task.isCancelled else { return false }
      let got = try? await reach.transcript(id, etag: nil), all = got == nil ? [] : await Watch.messages(got!.messages)
      self.heard[id] = Murmur(asked: all.last { $0.author == .me && !$0.text.isEmpty }.map { Transcript.oneLine(Transcript.plain($0.text), 120) } ?? "", said: Watch.last(all).map { Self.trimmed(Transcript.plain($0)) } ?? "")
      return true
    }
  }
  /// (no line without a word, and not more than one can see)
  private static func trimmed(_ s: String) -> String { String(s.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n").prefix(700)) }
}

struct BucketPage: View {
  let desk: Desk, m: Many
  var body: some View {
    GeometryReader { g in
      let slim = g.size.width < 640, side: CGFloat = slim ? 12 : 20, advisor = Advisor(desk), parts = Dictionary(grouping: m.all) { advisor.advice($0, m.stirs[$0.id] ?? []) }
      VStack(spacing: 0) {
        head(slim).padding(.leading, slim ? 18 : 26).padding(.trailing, side).padding(.top, Self.top).padding(.bottom, 10)
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 0) {
            ForEach([Advice.now, .look], id: \.self) { a in
              if let some = parts[a] {
                HStack(alignment: .firstTextBaseline, spacing: 8) { Txt("\(a.words) \(some.count)", .small.weight(.semibold), T.text).fixedSize(); Txt(a.why, .small, T.text2).lineLimit(1) }.padding(.leading, 6).padding(.top, a == .now ? 6 : 22).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) { ForEach(some) { BucketSeat(desk: desk, m: m, s: $0) } }
              }
            }
          }.padding(.horizontal, side).padding(.bottom, 20).thinScrollers()
        }
        foot.padding(.horizontal, side).padding(.top, 12).padding(.bottom, slim ? 10 : 18)
      }.frame(width: g.size.width, height: g.size.height)
    }.background { T.page.ignoresSafeArea() }.background { Button("") { desk.many = nil }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
      .task(id: m.id) { await m.listen(desk.reach) }.accessibilityElement(children: .contain).accessibilityLabel(Self.name)
  }
  static var name: String { L("ถังหลับ", "Sleep bucket") }
  #if os(macOS)
  private static let top: CGFloat = 46
  #else
  private static let top: CGFloat = 8
  #endif
  private func head(_ slim: Bool) -> some View {
    HStack(spacing: 10) {
      VStack(alignment: .leading, spacing: 0) {
        Txt(Self.name, slim ? .crew : .title, T.text).lineLimit(1).accessibilityAddTraits(.isHeader)
        Txt(L("ดูคำสุดท้ายของแต่ละตัว แตะตัวที่อยากให้ตื่นไว้", "What each said last. Touch whoever shall stay awake"), .small, T.text2).lineLimit(slim ? 2 : 1).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 8)
      round("list.bullet", L("ดูเป็นรายชื่อ", "As a list of names")) { m.isFull = false }
      round("xmark", L("ปิด", "Close")) { desk.many = nil }
    }
  }
  private func round(_ symbol: String, _ words: String, _ act: @escaping () -> Void) -> some View {
    Button(action: act) { Image(systemName: symbol).font(.system(size: 14, weight: .bold)).foregroundStyle(T.text).frame(width: Hand.level + 8, height: Hand.level + 8).background(T.ink(0.09), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
  }
  /// where a room has its field: what comes back, and the button
  private var foot: some View {
    let who = m.goers, ram = m.ram(who), n = who.count
    return HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 0) {
        Txt(n == 0 ? L("ไม่มีใครหลับ", "Nobody sleeps") : L("ได้ RAM คืน \(m.isWeighed ? "" : "ราว ")\(Claim.words(ram))", "\(m.isWeighed ? "" : "About ")\(Claim.words(ram)) of memory back"), .row, T.text).monospacedDigit().lineLimit(1)
        Txt(L("บทสนทนาอยู่ครบ ปลุกเมื่อไหร่ก็คุยต่อได้", "Every conversation stays. Wake it, and you go on"), .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
      Button { desk.go(m) } label: { HStack(spacing: 7) { Image(systemName: Resting.moon).font(.system(size: 13, weight: .bold)); Text(L("ให้ \(n) ตัวหลับ", "Let \(n) sleep")) } }.buttonStyle(Pill(kind: .primary, height: 44)).disabled(n == 0 || !m.isRead).fixedSize()
    }.padding(.leading, 20).padding(.trailing, 10).padding(.vertical, 9).background(T.float, in: .rect(cornerRadius: 26, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(T.ink(0.16), lineWidth: 1).allowsHitTesting(false)).frame(maxWidth: 900).frame(maxWidth: .infinity)
  }
}

/// one of them: who, since when it is quiet, and what was said last. A press takes it out of the bucket, and another one puts it back
private struct BucketSeat: View {
  let desk: Desk, m: Many, s: Session
  /// all that the card shows
  private func spoken(_ name: String, _ quiet: String, _ w: Murmur?, _ on: Bool) -> String {
    [name, quiet, on ? "" : L("ตื่นไว้", "stays awake"), w.map { $0.asked.isEmpty ? "" : L("คุณ: ", "You: ") + $0.asked } ?? "", w?.said ?? "", w?.isOpen == true ? L("ถามคุณค้างไว้", "It asked you something") : ""].filter { !$0.isEmpty }.joined(separator: ", ")
  }
  var body: some View {
    let on = m.picked.contains(s.id), name = desk.names[s.id] ?? s.soul, at = desk.heard(s), murmur = m.heard[s.id], can = desk.canSleep(s), quiet = at > 0 ? Desk.quiet(at) : L("ไม่รู้ว่าเมื่อไร", "nobody knows since when")
    Hover("bucket:" + s.id) { over in
      Button { if on { m.picked.remove(s.id) } else { m.picked.insert(s.id) } } label: {
        VStack(alignment: .leading, spacing: 9) {
          HStack(spacing: 10) {
            FaceView(desk.face(s), size: 34).opacity(on ? 0.55 : 1).overlay(alignment: .bottomTrailing) { if on { Image(systemName: "moon.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(T.text).padding(3).background(T.float, in: .circle).offset(x: 4, y: 4) } }
            VStack(alignment: .leading, spacing: 0) {
              HStack(spacing: 7) { Txt(name, .row, T.text).lineLimit(1); if !on { HStack(spacing: 4) { Image(systemName: Resting.sun).font(.system(size: 10, weight: .bold)); Txt(L("ตื่นไว้", "stays awake"), .small.weight(.semibold), T.text) }.foregroundStyle(T.text).padding(.horizontal, 8).padding(.vertical, 1).background(T.ink(0.1), in: .capsule).fixedSize() } }.frame(height: 22)
              Txt([desk.at(s), quiet].filter { !$0.isEmpty }.joined(separator: " · "), .small, T.text2).monospacedDigit().lineLimit(1)
            }
            Spacer(minLength: 40)
          }
          if let murmur {
            if !murmur.asked.isEmpty { Txt(L("คุณ: ", "You: ") + murmur.asked, .small, T.text2).lineLimit(1) }
            Txt(murmur.said.isEmpty ? L("ยังไม่ได้ตอบอะไร", "It has not said anything yet") : murmur.said, .small, murmur.said.isEmpty ? T.text2 : T.text).lineLimit((murmur.asked.isEmpty ? 7 : 6) - (murmur.isOpen ? 1 : 0)).multilineTextAlignment(.leading)
          } else { VStack(alignment: .leading, spacing: 8) { ForEach([1, 0.86, 0.5], id: \.self) { w in Capsule().fill(T.ink(0.08)).frame(width: 230 * w, height: 9) } }.padding(.top, 4).accessibilityHidden(true) }
          Spacer(minLength: 0)
          if murmur?.isOpen == true { HStack(spacing: 5) { Image(systemName: "questionmark.circle.fill").font(.system(size: 12, weight: .semibold)); Txt(L("ถามคุณค้างไว้", "It asked you something"), .small.weight(.semibold), T.needsText) }.foregroundStyle(T.needsText) }
        }.padding(14).frame(maxWidth: .infinity, minHeight: 224, maxHeight: 224, alignment: .topLeading).background(on ? T.float : .clear, in: .rect(cornerRadius: 22, style: .continuous))
          // (all of them are in it at first: that is the quiet look. Whoever is taken out has a dashed line and says so)
          .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(T.ink(over ? 0.04 : 0)).strokeBorder(T.ink(on ? 0.14 : 0.42), style: StrokeStyle(lineWidth: on ? 1 : 1.5, dash: on ? [] : [5, 5])).allowsHitTesting(false)).contentShape(.rect(cornerRadius: 22, style: .continuous)).opacity(can ? 1 : 0.5)
      }.buttonStyle(.plain).hand(can).disabled(!can).accessibilityLabel(spoken(name, quiet, murmur, on)).accessibilityAddTraits(on ? .isSelected : []).accessibilityHint(on ? L("จะหลับ แตะเพื่อให้ตื่นไว้", "It will sleep. Touch to leave it awake") : L("ตื่นอยู่ แตะเพื่อใส่ถัง", "It stays awake. Touch to put it into the bucket"))
        .overlay(alignment: .topTrailing) {
          Button { desk.many = nil; desk.look(s) } label: { Image(systemName: "arrow.up.forward").font(.system(size: 12, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.level + 2, height: Hand.level + 2).background(T.ink(0.07), in: .circle).contentShape(Circle()) }.buttonStyle(.plain).hand().padding(10).help(L("เปิดแชทของ \(name)", "Open the chat of \(name)")).accessibilityLabel(L("เปิดแชทของ \(name)", "Open the chat of \(name)"))
        }
    }
  }
}
