import OracleCore
import OracleKit
import SwiftUI

extension Here {
  /// Who shares a chat from here: this Mac, or for a device the Mac beside it. nil: nobody can
  static var sharing: (any Sharing)? {
    #if os(macOS)
    if let far = Boot.shared.far { return far }
    return Boot.shared.sharing
    #else
    return reach as? any Sharing
    #endif
  }
}
extension ShareNow {
  /// in a Thai line a Thai name stands without a gap: "รอแอนเปิดลิงก์", and "รอ Kim เปิดลิงก์"
  var gap: String { friend.isThai ? "" : " " }
  /// somebody stands at the door, or their words wait: that is the person's
  var isWaiting: Bool { stand == .knocks || stand != .over && free == nil && words.contains { $0.isGoing != true } }
  /// how it stands, for a line
  @MainActor var said: String {
    switch stand {
    case .waits: L("รอ\(gap)\(friend)\(gap)เปิดลิงก์", "Waiting for \(friend) to open the link")
    case .knocks: L("มีคนเปิดลิงก์ของ\(gap)\(friend)", "Somebody has opened \(friend)'s link")
    // (what one writes now does not go out yet, and one would think that it does)
    case .here where opens == true, .away where opens == true: L("\(friend)\(gap)จะเริ่มเห็นเมื่อ AI ว่าง", "\(friend) sees nothing until the AI is done")
    case .here: L("\(friend)\(gap)เห็นแชทนี้อยู่", "\(friend) sees this chat")
    case .away: L("\(friend)\(gap)ไม่อยู่ตอนนี้", "\(friend) is away now")
    case .rests: L("พักอยู่ \(friend)\(gap)ไม่เห็นอะไรใหม่", "Paused. \(friend) sees nothing new")
    case .over:
      switch why {
      case "left": L("\(friend)\(gap)ออกจากแชทนี้ไปแล้ว", "\(friend) has left this chat")
      case "code": L("ลิงก์ของ\(gap)\(friend)\(gap)ปิดแล้ว เลขผิดหลายครั้งเกินไป", "\(friend)'s link is closed: too many wrong figures")
      case "late": L("ลิงก์ของ\(gap)\(friend)\(gap)หมดเวลาแล้ว", "\(friend)'s link has run out")
      case "site": L("ที่อยู่ของตัวกลางที่ตั้งไว้ใช้ไม่ได้", "What is set for the server is no address")
      case "moved": L("แชทนี้เริ่มใหม่ การแชร์กับ\(gap)\(friend)\(gap)จบแล้ว", "This chat began anew, so sharing it with \(friend) is over")
      default: L("หยุดแชร์กับ\(gap)\(friend)\(gap)แล้ว", "Sharing with \(friend) has ended")
      }
    }
  }
}

/// Over the text field of a chat that is open to a friend: whoever writes there writes for two. Here one does what cannot wait, the figures of somebody at the door, what the friend would like to say, and the end
/// of it; how a share begins, and the rest, is Oracle Desk's. Of another chat only what waits is told
struct SharedNotes: View {
  let nav: Nav, chat: ChatID
  var body: some View {
    let all = Here.sharing?.shares ?? []
    ForEach(all.filter { $0.chat(is: chat) && ($0.stand != .over || $0.why != "stopped") }) { SharedNote(s: $0).id($0.id) }
    ForEach(all.filter { !$0.chat(is: chat) && $0.isWaiting }) { s in
      NoteBox(waits: true) {
        HStack(spacing: 10) {
          NoteSign("person.fill", T.needs)
          NoteWords(s.stand == .knocks ? s.said : L("\(s.friend)\(s.gap)เสนอข้อความ", "\(s.friend) suggests something"), more: Here.board.soul(of: "s:" + s.chat)?.name)
          Button(L("ไปที่แชท", "Go there")) { nav.go("s:" + s.chat) }.buttonStyle(NoteButton.usual)
        }
      }
    }
  }
}
private extension ShareNow { func chat(is id: ChatID) -> Bool { "s:" + chat == id } }

private struct SharedNote: View {
  let s: ShareNow
  @State private var code = ""
  @State private var trouble: String?
  @State private var isBusy = false
  @Environment(\.scenePhase) private var phase
  var body: some View {
    let waiting = s.free == nil ? s.words : []
    NoteBox(waits: s.isWaiting) {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 10) {
          NoteSign(s.stand == .knocks ? "figure.wave" : "person.fill", s.stand == .knocks ? T.needs : T.text2)
          NoteWords(s.said, more: way)
          // (after two hours without a person it rests by itself)
          if s.stand == .rests { Button(L("แชร์ต่อ", "Go on")) { does(.goesOn) }.buttonStyle(NoteButton.main) }
          if s.stand == .over { Button(L("ปิด", "Close")) { does(.forgets) }.buttonStyle(NoteButton.usual) } else { Button(L("หยุดแชร์", "Stop sharing")) { does(.stops) }.buttonStyle(NoteButton.usual).accessibilityLabel(L("หยุดแชร์กับ\(s.gap)\(s.friend)", "Stop sharing with \(s.friend)")) }
        }
        if s.stand == .knocks {
          HStack(spacing: 10) {
            NoteWords(L("ถามเลข 6 ตัวจาก\(s.gap)\(s.friend) แล้วพิมพ์ตรงนี้", "Ask \(s.friend) for the six figures, and type them here"))
            // (the sixth figure lets them in: there is no button that could be pressed by habit)
            TextField("", text: $code, prompt: Text(L("เลข 6 ตัว", "6 figures")).font(.system(size: NoteWords.size))).textFieldStyle(.plain).font(.system(size: 17, weight: .medium, design: .rounded)).monospacedDigit().multilineTextAlignment(.center).frame(width: 104, height: 32).background(T.ink(0.07), in: .rect(cornerRadius: 9, style: .continuous)).disabled(isBusy)
              .accessibilityLabel(L("เลข 6 ตัว", "The six figures"))
              #if os(iOS)
              .keyboardType(.numberPad)
              #endif
              .onChange(of: code) { if !code.isEmpty { trouble = nil }; if code.count(where: \.isNumber) == 6 { does(.types, code) } }
          }.padding(.leading, 28)
        }
        ForEach(waiting) { w in SaidThere(s: s, w: w, isBusy: isBusy) { does($0, w.id) } }
        if let trouble { NoteWords(trouble, ink: T.danger).padding(.leading, 28) }
      }
    }.onChange(of: s.stand) { trouble = nil }
    // Whoever has this chat before their eyes has the sign, too: that is said now and then, or it rests after two hours
    .task(id: phase == .active && (s.stand == .here || s.stand == .away)) {
      while phase == .active, s.stand == .here || s.stand == .away, !Task.isCancelled { try? await Task.sleep(for: .seconds(300)); if !Task.isCancelled { try? await Here.sharing?.does(ShareDeed(.sees, s.id)) } }
    }
  }
  private var way: String? {
    if s.isCutOff == true { return L("ต่อตัวกลางไม่ได้", "no line to the server") }
    if s.stand == .waits { return nil }
    if s.stand == .knocks { return (s.came ?? 1) > 1 ? L("เปิดมาแล้ว \(s.came!) คน", "\(s.came!) have come") : nil }
    guard s.stand == .here else { return nil }
    return s.types == true ? L("กำลังพิมพ์", "is writing") : s.isDirect == true ? L("ต่อตรง", "direct") : L("ผ่านตัวกลาง อ่านไม่ได้", "through a server that cannot read it")
  }
  private func does(_ what: ShareDeed.What, _ said: String? = nil) {
    guard let k = Here.sharing, !isBusy else { return }
    (isBusy, trouble) = (true, nil)
    Task {
      do { try await k.does(ShareDeed(what, s.id, said)) } catch { trouble = (error as? PurrError) == .noFigures ? L("ไม่มีใครที่หน้าประตูมีเลขนี้ ถามอีกครั้ง", "Nobody at the door has this number. Ask once more") : Say.problem(error.localizedDescription) }
      (isBusy, code) = (false, "")
    }
  }
}
/// Words of a friend that wait for the person's press. All of them stand there; and no press counts in the first moment, because they may come up under a finger that meant something else
private struct SaidThere: View {
  let s: ShareNow, w: ShareNow.Words, isBusy: Bool, then: (ShareDeed.What) -> Void
  @State private var isSeen = false
  var body: some View {
    let going = w.isGoing == true
    VStack(alignment: .leading, spacing: 6) {
      NoteWords(L("\(s.friend)\(s.gap)เสนอ", "\(s.friend) suggests"), ink: T.text2)
      if w.text.count > 500 || w.text.count(where: \.isNewline) > 7 { ScrollView { words }.frame(height: 180) } else { words }
      if let t = w.trouble { NoteWords(Say.problem(t), ink: T.danger) }
      HStack(spacing: 8) {
        Spacer(minLength: 0)
        Button(L("ไม่ส่ง", "Do not send")) { then(.drops) }.buttonStyle(NoteButton.usual)
        Button(going ? L("กำลังส่ง…", "Sending…") : L("ส่งให้ \(name)", "Send to \(name)")) { then(.sends) }.buttonStyle(NoteButton.main)
      }.disabled(!isSeen || isBusy || going)
    }.padding(10).background(T.ink(0.05), in: .rect(cornerRadius: 11, style: .continuous)).task { try? await Task.sleep(for: .milliseconds(600)); isSeen = true }
  }
  private var name: String { Here.board.soul(of: "s:" + s.chat)?.name ?? "" }
  private var words: some View { NoteWords(w.text).textSelection(.enabled) }
}

// ── how a note looks: as the others over this field do, on the Mac and on a device ──
private struct NoteBox<V: View>: View {
  let waits: Bool
  @ViewBuilder let content: () -> V
  var body: some View {
    #if os(macOS)
    content().padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 6).background { let s = RoundedRectangle(cornerRadius: 12, style: .continuous); s.fill(T.sheet); if waits { s.fill(T.needs.opacity(0.1)) }; s.strokeBorder(waits ? T.needs.opacity(0.35) : T.ink(0.14), lineWidth: 0.5) }.padding(.leading, 12)
    #else
    content().padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8).background { if waits { T.needs.opacity(0.1) } }
    Hair()
    #endif
  }
}
private struct NoteSign: View {
  let symbol: String, ink: Color
  init(_ symbol: String, _ ink: Color) { (self.symbol, self.ink) = (symbol, ink) }
  var body: some View { Image(systemName: symbol).font(.system(size: NoteWords.size, weight: .medium)).foregroundStyle(ink).frame(width: 18).accessibilityHidden(true) }
}
private struct NoteWords: View {
  #if os(macOS)
  static let size: CGFloat = 12.5
  #else
  static let size: CGFloat = 15
  #endif
  let words: String, more: String?, ink: Color
  init(_ words: String, more: String? = nil, ink: Color = T.text) { (self.words, self.more, self.ink) = (words, more, ink) }
  var body: some View { Text("\(Text(words).foregroundStyle(ink))\(Text(more.map { "  " + $0 } ?? "").foregroundStyle(T.text2))").font(.system(size: Self.size)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
}
private enum NoteButton {
  #if os(macOS)
  static let usual = Pill(height: 28), main = Pill(kind: .primary, height: 28)
  #else
  static let usual = Pill(), main = Pill(kind: .ink)
  #endif
}
