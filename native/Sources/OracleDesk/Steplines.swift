import OracleCore
import OracleKit
import SwiftUI

/// What an oracle did on the way to an answer: one quiet line over it, "7 steps". Opened, every step is a line on a rail, and every line opens too, with what it was asked and what came back
struct StepsFold: View {
  let w: Watch, m: Message, live: Bool, chat: ChatID
  private static let few = 12
  var body: some View {
    let open = w.unfolded.contains(m.id), all = w.unfolded.contains(m.id + " all"), no = m.steps.contains { $0.state == .denied }, failed = Say.failedSteps(m), n = m.steps.count
    VStack(alignment: .leading, spacing: 8) {
      Button { turn(m.id) } label: {
        HStack(spacing: 7) {
          if live { SpinArc(T.works, width: 1.5, part: 0.7).frame(width: 11, height: 11) } else { Image(systemName: failed != nil ? "exclamationmark" : no ? "hand.raised" : "checkmark").font(.system(size: 10.5, weight: .bold)).foregroundStyle(failed != nil ? T.needsText : no ? T.text2 : T.done) }
          Txt(live ? L("ทำไปแล้ว \(n) ขั้น", n == 1 ? "1 step so far" : "\(n) steps so far") : Say.folded(m), .small.weight(.medium), T.text2).lineLimit(1)
          if let failed, !live { Txt("· " + failed, .small, T.needsText).lineLimit(1) }
          Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2).rotationEffect(.degrees(open ? 180 : 0))
        }.padding(.horizontal, 12).frame(height: Hand.hasTouch ? 36 : 28).background(T.ink(0.06), in: .capsule).padding(.vertical, Hand.hasTouch ? 4 : 0).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityValue(open ? L("กางอยู่", "unfolded") : "").padding(.vertical, Hand.hasTouch ? -4 : 0)
      if open {
        // (while it works the newest count; afterwards one reads from the start)
        let shown = all || n <= Self.few + 1 ? m.steps[...] : live ? m.steps.suffix(Self.few) : m.steps.prefix(Self.few)
        VStack(alignment: .leading, spacing: 0) {
          if live, shown.count < n { more(n) }
          ForEach(shown) { s in StepLine(w: w, chat: chat, id: m.id + " " + s.id, step: s, isFirst: s.id == shown.first?.id, isLast: s.id == shown.last?.id) }
          if !live, shown.count < n { more(n) }
        }.transition(.opacity)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func turn(_ id: String) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { w.unfolded.formSymmetricDifference([id]) } }
  private func more(_ n: Int) -> some View { Button { turn(m.id + " all") } label: { Txt(L("ดูทั้ง \(n) ขั้น", "Show all \(n) steps"), .small.weight(.semibold), T.accentText).padding(.leading, StepLine.sign + 10).frame(maxWidth: .infinity, minHeight: Hand.hasTouch ? 40 : 30, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).hand() }
}

private struct StepLine: View {
  let w: Watch, chat: ChatID, id: String, step: Step, isFirst: Bool, isLast: Bool
  static let sign: CGFloat = Hand.hasTouch ? 28 : 24
  private static let tall: CGFloat = Hand.hasTouch ? 44 : 34
  var body: some View {
    let s = Say.step(step), open = w.unfolded.contains(id), opens = !step.pictures.isEmpty || [step.input, step.text].contains { $0?.isEmpty == false }, bad = step.state == .failed, looks = open ? nil : looked
    VStack(alignment: .leading, spacing: 0) {
      Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { w.unfolded.formSymmetricDifference([id]) } } label: {
        HStack(spacing: 10) {
          Image(systemName: bad ? "xmark" : step.pictures.isEmpty ? s.symbol : "photo").font(.system(size: Hand.hasTouch ? 12 : 10.5, weight: .medium)).foregroundStyle(bad ? T.danger : T.text2).frame(width: Self.sign, height: Self.sign).background(T.float, in: .circle).background(T.ink(0.08), in: .circle).overlay(Circle().fill(T.ink(0.07)))
          Txt(s.text, .body, bad ? T.danger : T.text).lineLimit(1).truncationMode(.middle)
          Spacer(minLength: 4)
          if looks != nil { Color.clear.frame(width: StepGlance.room, height: 1) }
          if step.state == .running { SpinArc(T.works, width: 1.5, part: 0.7).frame(width: 11, height: 11) } else if opens { Image(systemName: "chevron.right").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(T.text3).rotationEffect(.degrees(open ? 90 : 0)) }
        }.frame(height: Self.tall).contentShape(Rectangle())
      }.buttonStyle(.plain).hand(opens).disabled(!opens).accessibilityValue(open ? L("กางอยู่", "unfolded") : "")
        // (it fits in the line, and its place is there before it is: nothing moves when it comes. A press on it shows it large)
        .overlay(alignment: .trailing) { if let looks { StepGlance(file: looks).padding(.trailing, 20) } }
      if open {
        VStack(alignment: .leading, spacing: 8) {
          if step.kind == .tool {
            // (what it looked at, or made: that is why one opens such a step. What it was asked stands under it)
            let shots = Boot.shared.store.pictures(of: step, in: chat)
            if !shots.isEmpty { StepShots(w: w, id: id, files: Array(shots.prefix(4))) }
            if let i = step.input, !i.isEmpty { box(L("สั่งว่า", "Asked"), i, " in") }
            if let t = step.text, !t.isEmpty { box(Say.outcome(step, L("ได้ผลว่า", "Result")), t, " out") }
          } else if let t = step.text { Txt(t, .body, T.text2).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
        }.padding(.leading, Self.sign + 10).padding(.top, 2).padding(.bottom, 10).transition(.opacity)
      }
    }
    // (the rail goes behind the signs, from the first to the last)
    .background(alignment: .topLeading) { GeometryReader { g in Rectangle().fill(T.ink(0.14)).frame(width: 1, height: isLast ? (isFirst ? 0 : Self.tall / 2) : g.size.height - (isFirst ? Self.tall / 2 : 0)).offset(x: Self.sign / 2, y: isFirst ? Self.tall / 2 : 0) } }
  }
  /// the picture it looked at. (Not those that a command only names: most of them are not there yet, or not any more)
  private var looked: Attachment? { step.state == .ok && (step.tool == "Read" || !step.pictures.isEmpty) ? Boot.shared.store.pictures(of: step, in: chat).first : nil }
  /// as it was, eight lines of it; the rest with a press
  private func box(_ title: String, _ text: String, _ part: String) -> some View {
    let all = w.unfolded.contains(id + part), long = text.count > 600 || text.split(separator: "\n", omittingEmptySubsequences: false).count > 9
    return VStack(alignment: .leading, spacing: 4) {
      HStack { Txt(title, .small, T.text2); Spacer(minLength: 0); StepCopy(text: text) }
      Text(all || !long ? text : String(text.prefix(1200))).font(Role.mono.font).foregroundStyle(T.text).lineLimit(all || !long ? nil : 8).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
      if long { Button { w.unfolded.formSymmetricDifference([id + part]) } label: { Txt(all ? L("ย่อ", "Show less") : L("ดูทั้งหมด", "Show all"), .small.weight(.semibold), T.accentText).frame(minHeight: Hand.hasTouch ? 34 : 24).contentShape(Rectangle()) }.buttonStyle(.plain).hand() }
    }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 10).background(T.well, in: .rect(cornerRadius: 12, style: .continuous))
  }
}

/// A picture in the line of its step, as large as the line is high. Where power or data is saved it does not come by itself: the line opens as before
private struct StepGlance: View {
  let file: Attachment
  static let box = CGSize(width: Hand.hasTouch ? 48 : 38, height: Hand.hasTouch ? 34 : 26)
  @MainActor static var room: CGFloat { Thrift.shared.saves ? 0 : box.width }
  @State private var isSeen = false
  @State private var isGone = false
  var body: some View {
    if !Thrift.shared.saves {
      ZStack { if isSeen, !isGone { Picture(file, width: Self.box.width, height: Self.box.height, radius: 7) { isGone = true } } else if !isGone { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(T.ink(0.06)) } }
        .frame(width: Self.box.width, height: Self.box.height).onScrollVisibilityChange(threshold: 0.01) { if $0 { isSeen = true } }
    }
  }
}

/// What it looks at now, under the line that says so. Its box is there from the beginning, so the chat moves once when it comes and once when it goes. The picture is held by this view alone and by
/// no store: gone from the screen it is gone from memory. (The file it was fetched into stays, so that the step can be opened later without fetching it again)
struct LiveShot: View {
  let step: Step, chat: ChatID
  static let high: CGFloat = Hand.hasTouch ? 168 : 132
  @State private var picture: PlatformImage?
  @State private var isGone = false
  var body: some View {
    ZStack(alignment: .topLeading) {
      if let p = picture {
        let k = min(1, 300 / max(1, p.size.width), Self.high / max(1, p.size.height))
        Image(platform: p).resizable().interpolation(.high).frame(width: p.size.width * k, height: p.size.height * k).clipShape(.rect(cornerRadius: 12, style: .continuous)).transition(.opacity)
          .accessibilityLabel(L("รูปที่กำลังดู", "The picture it looks at"))
      } else if !isGone { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.ink(0.06)).frame(width: Self.high * 1.3, height: Self.high) }
    }.frame(height: Self.high, alignment: .topLeading)
      .task(id: step.state) {
        guard picture == nil, let f = Boot.shared.store.pictures(of: step, in: chat).first else { return }
        let url: URL? = if let l = f.local { l } else { await Boot.shared.store.shown(f) }
        guard !Task.isCancelled else { return }
        let p = if let url { await Pictures.prepare(url, max: 300, keeps: false) } else { PlatformImage?.none }
        guard !Task.isCancelled else { return }
        withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { picture = p; isGone = p == nil }
      }
  }
}

/// The pictures of a step. They come only when one has opened it and they are on the screen, no larger than they stand there. On a phone's line and in Low Power Mode one press more
/// brings them: nothing large comes by itself then
private struct StepShots: View {
  let w: Watch, id: String, files: [Attachment]
  @State private var isSeen = false
  /// named in the command, and not there: it was never made, or is gone again. No empty box for it
  @State private var missing: Set<String> = []
  /// (as wide as the last one found it: a new one does not begin smaller and grow)
  @State private var room = Self.lastRoom
  @MainActor private static var lastRoom: CGFloat = 230
  /// (as it was when the step was opened: a picture that is there does not go because the power changed)
  @State private var saves = Thrift.shared.saves
  var body: some View {
    let asked = !saves || w.unfolded.contains(id + " shots"), one = files.count == 1, wide: CGFloat = one ? min(320, room) : min(144, (room - 8) / 2), high: CGFloat = one ? 220 : wide * 0.75
    Group {
      if asked {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: max(40, wide), maximum: max(40, wide)), spacing: 8, alignment: .topLeading)], alignment: .leading, spacing: 8) {
          ForEach(files.filter { !missing.contains($0.id) }) { f in if isSeen { Picture(f, width: wide, height: high, radius: 12, crop: !one) { missing.insert(f.id) }.frame(height: high, alignment: .topLeading) } else { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(T.ink(0.06)).frame(width: wide, height: high) } }
        }
      } else {
        Button { w.unfolded.formUnion([id + " shots"]) } label: {
          HStack(spacing: 9) { Image(systemName: "photo").font(.system(size: 14, weight: .medium)); Txt(files.count == 1 ? L("ดูรูป", "Show the picture") : L("ดูรูป \(files.count) รูป", "Show \(files.count) pictures"), .small.weight(.semibold), T.text).lineLimit(1).fixedSize(); Txt(L("ประหยัดอยู่", "saving power or data"), .small, T.text2).lineLimit(1) }.foregroundStyle(T.text)
            .padding(.horizontal, 14).frame(minHeight: Hand.hasTouch ? 44 : 32).background(T.well, in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain).hand()
      }
    }.frame(maxWidth: .infinity, alignment: .leading).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 60, room != $0 { room = $0; Self.lastRoom = $0 } }.onScrollVisibilityChange(threshold: 0.01) { if $0 { isSeen = true } }
  }
}

private struct StepCopy: View {
  let text: String
  @State private var done = false
  var body: some View {
    Button {
      #if os(macOS)
      NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
      #else
      UIPasteboard.general.string = text
      #endif
      done = true
      Task { try? await Task.sleep(for: .seconds(1.2)); done = false }
    } label: { Image(systemName: done ? "checkmark" : "doc.on.doc").font(.system(size: 12, weight: .medium)).foregroundStyle(done ? T.done : T.text2).frame(width: 30, height: Hand.hasTouch ? 34 : 24).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(done ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"))
  }
}
