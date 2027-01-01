import OracleCore
import OracleKit
import SwiftUI

// The box of an oracle: words that are written and not sent yet (Core: Box.swift). The send button is held, "Keep" comes up over it, and the field is free for the next thought. Over the field stands how many
// wait there. Opened, each can be sent, taken back into the field, or thrown away; or all of them go as one message, so that they are read together. By themselves they go as soon as that one is free, unless the person switches that off.

extension Desk {
  /// (what is on its way right now is not shown; what was on its way when the app ended is there again after a minute)
  func box(_ s: Session) -> [Note] { let to = s.spot, late = Note.now - 60_000; return files.notes.values.filter { n in n.kept.map { $0.to == to && ($0.going ?? 0) < late } == true }.sorted { ($0.at, $0.id) < ($1.at, $1.id) } }
  func keeps(_ w: Watch) {
    guard let s = w.session else { return }
    let text = w.draft.trimmingCharacters(in: .whitespacesAndNewlines), bags = w.bags, there = box(s)
    // (on from the first one: whoever keeps something wants it said later, and not to think of it again. Once the person switched it off it stays off for as long as something lies there)
    let auto = there.isEmpty || there.contains { $0.kept?.whenFree == true }
    guard !text.isEmpty || !bags.isEmpty else { return }
    let put = { (paths: [String]) in withAnimation(Motion.isLess ? nil : .spring(duration: 0.28, bounce: 0.2)) { self.files.note([Note(text.isEmpty ? "·" : text, for: KeptWords(to: s.spot, files: paths, whenFree: auto ? true : nil))]) } }
    if bags.isEmpty { put([]); w.draft = ""; return w.focus.take() }
    // (its pictures have to be on the Mac first: until then the words stay in the field)
    Task {
      do { var paths: [String] = []; for b in bags { paths.append(try await b.arrives()) }; put(paths); if w.session?.spot == s.spot { w.draft = ""; for b in bags { w.drop(b) } } }
      catch { w.problem = Say.problem((error as? PurrError)?.message ?? error.localizedDescription) }
    }
  }
  func throwsAway(_ n: Note) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { _ = files.note(n.id) { $0.kept = nil } } }
  func sendsBox(_ all: [Note], _ w: Watch) {
    let one = Note.joined(all)
    // (They stay in the box, out of sight, until they got there: an app that ends meanwhile loses nothing. The Mac must not send them, too, so they do not go by themselves any more)
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { for n in all { files.note(n.id) { $0.kept?.going = Note.now; $0.kept?.whenFree = nil; $0.kept?.why = nil } } }
    Task { let isThere = await w.tells(one.text, one.files, reach); for n in all { if isThere { throwsAway(n) } else { files.note(n.id) { $0.kept?.going = nil } } } }
  }
  func goByThemselves(_ all: [Note], _ on: Bool) { for n in all { files.note(n.id) { $0.kept?.whenFree = on ? true : nil; $0.kept?.why = nil } } }
}

/// how many wait, over the field; and pressed, all of them
struct BoxOf: View {
  let desk: Desk, w: Watch, s: Session, name: String
  @State private var isOpen = false
  var body: some View {
    let all = desk.box(s), auto = all.contains { $0.kept?.whenFree == true }, why = all.compactMap { $0.kept?.why }.first ?? (all.contains { $0.kept?.going != nil } ? L("อาจส่งไปแล้ว ดูในแชทก่อน", "It may have been sent. Look at the chat first") : nil)
    if !all.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 8) {
          Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.18)) { isOpen.toggle() } } label: {
            HStack(spacing: 7) {
              Image(systemName: "tray.full").font(.system(size: 13, weight: .semibold)).foregroundStyle(auto ? T.worksText : T.text2)
              Txt(L("เก็บไว้ \(all.count)", "\(all.count) kept"), .small.weight(.semibold), T.text).fixedSize()
              if auto { Txt(L("ส่งเองเมื่อว่าง", "goes when it is free"), .small, T.worksText).lineLimit(1) }
              Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(T.text2).rotationEffect(.degrees(isOpen ? 90 : 0))
            }.padding(.horizontal, 12).frame(minHeight: 40).contentShape(Rectangle())
          }.buttonStyle(.plain).hand().accessibilityLabel(L("เก็บไว้ \(all.count) ข้อความ", "\(all.count) messages kept")).accessibilityValue(isOpen ? L("กางอยู่", "unfolded") : "")
          Spacer(minLength: 0)
          if isOpen { Button(all.count > 1 ? L("ส่งรวมเป็นข้อความเดียว", "Send as one") : L("ส่ง", "Send")) { isOpen = false; desk.sendsBox(all, w) }.buttonStyle(Pill(kind: .primary, height: 32)).disabled(w.asks != nil).padding(.trailing, 7) }
        }
        if let why { Txt(why, .small, T.danger).lineLimit(2).padding(.horizontal, 12).padding(.bottom, 6) }
        if isOpen {
          ScrollView { VStack(spacing: 0) { ForEach(all) { row($0) } }.thinScrollers() }.frame(maxHeight: min(CGFloat(all.count) * 54, 220))
          Rectangle().fill(T.line).frame(height: 1)
          Toggle(isOn: Binding { auto } set: { desk.goByThemselves(all, $0) }) { VStack(alignment: .leading, spacing: 0) { Txt(L("ส่งให้เองเมื่อ \(name) ว่าง", "Send by itself when \(name) is free"), .small.weight(.medium), T.text).lineLimit(1); Txt(L("ทั้งชุดเป็นข้อความเดียว", "All of them as one message"), .small, T.text2).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch).controlSize(.small).padding(.horizontal, 12).frame(minHeight: 50)
        }
      }.background(T.ink(0.06), in: .rect(cornerRadius: 16, style: .continuous)).transition(.opacity)
    }
  }
  private func row(_ n: Note) -> some View {
    let pictures = n.kept?.files.count ?? 0
    return HStack(spacing: 6) {
      Button { w.draft = w.draft.isEmpty ? n.text : w.draft + "\n" + n.text; desk.throwsAway(n); w.focus.call() } label: {
        VStack(alignment: .leading, spacing: 0) {
          Txt(n.text == "·" ? L("รูปอย่างเดียว", "Pictures only") : n.text.replacingOccurrences(of: "\n", with: " "), .row, T.text).lineLimit(1)
          Txt(Date(timeIntervalSince1970: n.at / 1000).formatted(date: .omitted, time: .shortened) + (pictures > 0 ? L(" · ไฟล์ \(pictures)", " · \(pictures) \(pictures == 1 ? "file" : "files")") : L(" · แตะเพื่อแก้", " · press to change it")), .small, T.text2).lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().disabled(pictures > 0).accessibilityLabel(L("แก้: \(n.text)", "Change: \(n.text)"))
      Button { desk.throwsAway(n) } label: { Image(systemName: "trash").font(.system(size: 13)).foregroundStyle(T.text2).frame(width: 36, height: 36).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ทิ้ง: \(n.text)", "Throw away: \(n.text)"))
      Button(L("ส่ง", "Send")) { desk.sendsBox([n], w) }.buttonStyle(Pill(height: 32)).disabled(w.asks != nil).accessibilityLabel(L("ส่งเลย: \(n.text)", "Send now: \(n.text)"))
    }.padding(.leading, 12).padding(.trailing, 7).frame(height: 54).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
  }
}

/// The send button is held: keep it, begin it in a worktree of its own, or tell all places. The finger goes on to one and lets go, or lets go at once and taps
struct SendMoons: ViewModifier {
  let desk: Desk, w: Watch, s: Session, isOn: Bool, isMany: Bool
  private enum Kind: String { case keep, tree, all }
  @State private var isOpen = false
  @State private var over: Kind?
  @State private var places: [Kind: CGRect] = [:]
  func body(content: Content) -> some View {
    content.held(isOn: isOn) { state, _, there in
      switch state {
      case .began: over = nil; withAnimation(Motion.isLess ? nil : .spring(duration: 0.28, bounce: 0.28)) { isOpen = true }
      case .changed: let now = places.first { $0.value.insetBy(dx: -12, dy: -12).contains(there) }?.key; if over != now { over = now }
      case .ended: if let k = over { takes(k) }
      default: close()
      }
    }
    .overlay(alignment: .bottomTrailing) {
      if isOpen {
        ZStack(alignment: .bottomTrailing) {
          Color.black.opacity(0.001).frame(width: 2400, height: 3000).contentShape(Rectangle()).onTapGesture { close() }.accessibilityHidden(true)
          HStack(alignment: .bottom, spacing: 14) {
            if isMany { moon(.all, "megaphone.fill", L("บอกทุกที่", "Tell all")).padding(.bottom, 14) }
            if desk.splitsFrom(s) != nil { moon(.tree, "arrow.triangle.branch", "Worktree").padding(.bottom, 8) }
            moon(.keep, "tray.and.arrow.down.fill", L("เก็บไว้", "Keep"))
          }.padding(.bottom, 64)
        }.frame(width: 34, height: 34, alignment: .bottomTrailing).transition(.scale(scale: 0.4, anchor: .bottomTrailing).combined(with: .opacity))
      }
    }
    .onChange(of: isOn) { if !isOn { close() } }
    .sensoryFeedback(.impact(weight: .medium), trigger: isOpen) { _, new in new }.sensoryFeedback(.selection, trigger: over) { _, new in new != nil }
    .accessibilityActions { if isOn { Button(L("เก็บไว้ก่อน", "Keep it for later")) { takes(.keep) }; if desk.splitsFrom(s) != nil { Button(Self.tree) { takes(.tree) } } } }
  }
  private func close() { over = nil; withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.14)) { isOpen = false } }
  private static var tree: String { L("เริ่มใน worktree ใหม่", "Begin it in a worktree of its own") }
  private func takes(_ k: Kind) { close(); switch k { case .keep: desk.keeps(w); case .tree: desk.splitsOff(w); case .all: w.toChat(); w.turn(all: true) } }
  private func moon(_ k: Kind, _ symbol: String, _ words: String) -> some View {
    let on = over == k
    return Button { takes(k) } label: {
      VStack(spacing: 6) {
        Image(systemName: symbol).font(.system(size: 20, weight: .medium)).foregroundStyle(on || k == .keep ? T.onText : T.text).frame(width: 58, height: 58).background(on || k == .keep ? T.text : T.float, in: .circle).overlay(Circle().strokeBorder(T.ink(0.2), lineWidth: 1)).shadow(color: .black.opacity(0.45), radius: 14, y: 6)
        Text(words).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).lineLimit(1).fixedSize().padding(.horizontal, 9).frame(height: 24).background(T.float.opacity(0.95), in: .capsule)
      }.scaleEffect(on ? 1.12 : 1).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Desk.space)) } action: { places[k] = $0 }.accessibilityLabel(k == .keep ? L("เก็บไว้ก่อน", "Keep it for later") : k == .tree ? Self.tree : L("บอกทุกที่", "Tell all places"))
  }
}
