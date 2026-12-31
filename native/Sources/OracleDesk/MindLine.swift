import OracleCore
import OracleKit
import SwiftUI

// Over the field of a chat, at the right, small: with which model this one thinks, and how hard. Pressed, another one is chosen, for this one alone (OracleCore/Reach/Minds.swift)

struct MindLine: View {
  let desk: Desk, w: Watch, s: Session
  @State private var asks: String?
  var body: some View {
    let mind = s.agent == "claude" && !s.isAsleep ? w.mind : nil, by = w.voice.by
    if mind != nil || by != nil || !s.isAsleep {
      HStack(spacing: 6) {
        if !s.isAsleep { AloudButton(desk: desk, w: w, s: s) }
        // (who turned into words what was said, for a moment)
        if let by { Txt(L("แปลงโดย \(by)", "Words by \(by)"), .small, T.text2).lineLimit(1).padding(.leading, 6).task(id: by) { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { w.voice.by = nil } } }
        Spacer(minLength: 0)
        if let t = w.mindTrouble { Txt(t, .small, T.needsText).lineLimit(2).multilineTextAlignment(.trailing) }
        if let mind { chooser(mind) }
      }.padding(.trailing, 2).padding(.vertical, Hand.hasTouch ? -9 : -2)
        .alert(L("เปลี่ยนเป็น \(asks ?? "")", "Change to \(asks ?? "")?"), isPresented: Binding(get: { asks != nil }, set: { if !$0 { asks = nil } })) {
          Button(L("เปลี่ยน", "Change")) { if let a = asks { w.thinks(desk.reach, a, nil) } }
          Button(L("ยกเลิก", "Cancel"), role: .cancel) {}
        } message: { Text(L("รอบถัดไปมันต้องอ่านบทสนทนาใหม่ทั้งหมด จึงช้ากว่าและใช้โทเคนมากกว่าปกติ", "Its next answer reads the whole conversation anew: slower, and more tokens than usual")) }
    }
  }
  private func chooser(_ m: Mind) -> some View {
      let works = Mood(s) == .works || w.isAtWork, going = w.isThinking
      return Menu {
          Section(L("โมเดล", "Model")) { ForEach(Mind.families, id: \.self) { f in Button { f == m.family ? () : (asks = f) } label: { if f == m.family { Label(m.name, systemImage: "checkmark") } else { Text(f) } }.disabled(works) } }
          if let e = m.effort { Section("Effort") { ForEach(Mind.efforts, id: \.self) { x in Button { w.thinks(desk.reach, m.family, x) } label: { if x == e { Label(x, systemImage: "checkmark") } else { Text(x) } }.disabled(works || x == e) } } }
          Section(works ? L("มันทำงานอยู่ เปลี่ยนได้เมื่อจบรอบนี้", "It is at work. You can change this when it is through") : L("เปลี่ยนเฉพาะตัวที่ \(desk.at(s))", "Changes this one at \(desk.at(s)) alone")) {}
        } label: {
          HStack(spacing: 5) {
            if going { SpinArc(T.text2, width: 1.5, part: 0.7).frame(width: 11, height: 11) }
            Text([m.name, m.effort].compactMap { $0 }.joined(separator: " · ")).font(Role.small.weight(.medium).font).lineLimit(1)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 8.5, weight: .bold))
          }.foregroundStyle(T.text2).padding(.horizontal, 8).frame(height: Hand.hasTouch ? 38 : 24).contentShape(Rectangle())
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().disabled(going)
          .help(L("โมเดลและ effort ของตัวนี้", "The model and the effort of this one")).accessibilityLabel(L("โมเดล \(m.name)", "Model \(m.name)") + (m.effort.map { ", effort \($0)" } ?? ""))
  }
}
/// with which model each of them thinks, as far as its chat was looked at
@MainActor @Observable final class Minds {
  static let shared = Minds()
  private(set) var of: [String: Mind] = [:]
  /// what the conversation says. What was chosen since is newer, until it has said something with that
  func reads(_ id: String, _ all: [WireMessage]) { if let m = Mind(all), m != of[id], (m.at ?? 0) >= (of[id]?.at ?? 0) { of[id] = m } }
  func chose(_ id: String, _ m: Mind) { of[id] = m }
}
extension Watch {
  /// of the one that hears what is written, also while all its places are read together
  var mind: Mind? { session.flatMap { Minds.shared.of[$0.id] } }
  /// this one alone
  func thinks(_ reach: any Reaching, _ family: String, _ effort: String?) {
    guard let id = session?.id, !isThinking else { return }
    (isThinking, mindTrouble) = (true, nil)
    Task {
      do { Minds.shared.chose(id, try await reach.think(id, model: family, effort: effort)) } catch {
        if session?.id == id { mindTrouble = Say.problem((error as? PurrError)?.message ?? error.localizedDescription) }
        Task { try? await Task.sleep(for: .seconds(8)); mindTrouble = nil }
      }
      isThinking = false
    }
  }
}
