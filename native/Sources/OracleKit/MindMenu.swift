import OracleCore
import SwiftUI

// With which model somebody thinks, and another one for them: what stands in the menu at the field of a chat, what is asked first and what is said, the same in Oracle Desk and in Oracle One. Only the
// look is each app's own. How it is changed: OracleCore/Reach/Minds.swift

extension OracleCore.Body {
  /// Claude Code, and awake: only there a model can be told, and changed
  public var hasMind: Bool { agent == "claude" && !pane.isEmpty && !isWaking }
}

/// Another model on its way to somebody, and why that did not work. Each card of Oracle Desk has one of these, and in Oracle One each chat
@MainActor @Observable public final class MindTurn {
  public private(set) var isGoing = false
  public var trouble: String?
  public init() {}
  /// the one of a chat, by the id of its session: it goes on while one looks at another chat
  public static func of(_ id: String) -> MindTurn { if let t = all[id] { return t }; let t = MindTurn(); all[id] = t; return t }
  private static var all: [String: MindTurn] = [:]
  /// for this one alone. isSeen: whoever pressed still looks at it, else nobody is told that it did not work
  public func takes(_ id: String, _ reach: any Reaching, _ family: String, _ effort: String?, isSeen: @escaping () -> Bool = { true }) {
    guard !isGoing else { return }
    (isGoing, trouble) = (true, nil)
    Task {
      do { Minds.shared.chose(id, try await reach.think(id, model: family, effort: effort)) } catch {
        if isSeen() { trouble = Say.problem((error as? PurrError)?.message ?? error.localizedDescription) }
        Task { try? await Task.sleep(for: .seconds(8)); trouble = nil }
      }
      isGoing = false
    }
  }
}

/// "Opus 5.6 · medium", small. Pressed, another model or another effort. Another model has to read the whole conversation anew, so that is asked for once more first
public struct MindMenu: View {
  let mind: Mind, turn: MindTurn, works: Bool, at: String, font: Font, ink: Color, height: CGFloat, takes: (_ family: String, _ effort: String?) -> Void
  @State private var asks: String?
  /// works: it is at work, and nothing is changed under it. at: where this one is, for only this one is changed
  public init(_ mind: Mind, _ turn: MindTurn, works: Bool, at: String, font: Font, ink: Color, height: CGFloat, takes: @escaping (_ family: String, _ effort: String?) -> Void) {
    (self.mind, self.turn, self.works, self.at, self.font, self.ink, self.height, self.takes) = (mind, turn, works, at, font, ink, height, takes)
  }
  public var body: some View {
    let m = mind, going = turn.isGoing
    Menu {
      Section(L("โมเดล", "Model")) { ForEach(Mind.families, id: \.self) { f in Button { f == m.family ? () : (asks = f) } label: { if f == m.family { Label(m.name, systemImage: "checkmark") } else { Text(f) } }.disabled(works) } }
      if let e = m.effort { Section("Effort") { ForEach(Mind.efforts, id: \.self) { x in Button { takes(m.family, x) } label: { if x == e { Label(x, systemImage: "checkmark") } else { Text(x) } }.disabled(works || x == e) } } }
      Section(works ? L("มันทำงานอยู่ เปลี่ยนได้เมื่อจบรอบนี้", "It is at work. You can change this when it is through") : L("เปลี่ยนเฉพาะตัวที่ \(at)", "Changes this one at \(at) alone")) {}
    } label: {
      HStack(spacing: 5) {
        if going { SpinArc(ink, width: 1.5, part: 0.7).frame(width: 11, height: 11) }
        Text([m.name, m.effort].compactMap { $0 }.joined(separator: " · ")).font(font).lineLimit(1)
        Image(systemName: "chevron.up.chevron.down").font(.system(size: 8.5, weight: .bold))
      }.foregroundStyle(ink).padding(.horizontal, 8).frame(height: height).contentShape(Rectangle())
    }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().hand().disabled(going)
      .help(L("โมเดลและ effort ของตัวนี้", "The model and the effort of this one")).accessibilityLabel(L("โมเดล \(m.name)", "Model \(m.name)") + (m.effort.map { ", effort \($0)" } ?? ""))
      .alert(L("เปลี่ยนเป็น \(asks ?? "")", "Change to \(asks ?? "")?"), isPresented: Binding(get: { asks != nil }, set: { if !$0 { asks = nil } })) {
        Button(L("เปลี่ยน", "Change")) { if let a = asks { takes(a, nil) } }
        Button(L("ยกเลิก", "Cancel"), role: .cancel) {}
      } message: { Text(L("รอบถัดไปมันต้องอ่านบทสนทนาใหม่ทั้งหมด จึงช้ากว่าและใช้โทเคนมากกว่าปกติ", "Its next answer reads the whole conversation anew: slower, and more tokens than usual")) }
  }
}
