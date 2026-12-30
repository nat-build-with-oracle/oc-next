import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// An app of the menu, drawn without a window: its line, and beside it what opens (`desk plugin try … view oracle --shot`)
@MainActor enum MenuStill {
  static func picture(_ p: Plugin, _ line: Parts?, _ open: Parts?, _ w: PluginWorld, dark: [Bool], to f: URL) throws {
    Prefs.shared.speak(Lang(rawValue: w.lang) ?? .en)
    let who = w.oracle!, face = PluginWorld.face("a" + who.agent.id.dropFirst()) ?? Face(emoji: String(who.agent.name.prefix(2)), color: "#4E6470"), name = p.about.name.said(w.lang), colour = p.about.colour(of: p.id)
    let mood: Mood = switch who.agent.state { case .waiting: .needs; case .working: .works; case .finished: .done; case .free: .free }
    func card(_ c: some View) -> some View {
      VStack(alignment: .leading, spacing: 0) { c }.padding(6).frame(width: Hand.menu, alignment: .leading)
        .background(alignment: .top) { LinearGradient(colors: [RGB(face.color).color.opacity(0.42), RGB(face.color).color.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: Hand.glow) }.background(T.bar).clipShape(.rect(cornerRadius: 18, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.ink(0.16), lineWidth: 0.5))
    }
    let word = line?.short(w.now), all = HStack(alignment: .top, spacing: 16) {
      card(VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 11) { MenuFace(face: face, mood: mood == .works ? .done : mood, size: Hand.whose); VStack(alignment: .leading, spacing: 0) { Txt(who.agent.name, .crew, T.text); if let a = who.about { Txt(a, .small, T.text2) } } }.padding(8)
        HStack(spacing: 11) { PackIcon(p.about.icon, colour, size: Hand.sign); Txt(name, .row, T.text).lineLimit(1); Spacer(minLength: 8); if let word { Txt(word.words, .small.weight(.medium), word.ink.map { T.parts.ink($0).words } ?? T.text2).monospacedDigit().fixedSize() }; Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text3) }
          .padding(.horizontal, 10).frame(height: Hand.deed).background(T.ink(0.12), in: .rect(cornerRadius: 12, style: .continuous))
      })
      card(VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 9) { Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text).frame(width: 24, height: 28); PackIcon(p.about.icon, colour, size: 24); Txt(name, .crew, T.text).lineLimit(1); Spacer(minLength: 6); MenuFace(face: face, mood: mood == .works ? .done : mood, size: 22) }.padding(.leading, 2).padding(.trailing, 8).padding(.vertical, 6)
        if let open { PartsMenu(open, look: T.parts, now: w.now, saying: PartsSaying(title: L("ส่งให้ \(who.agent.name)", "Send to \(who.agent.name)")) { _ in }, agent: { id in w.agents.first { $0.id == id }.map { PartsAgent(name: $0.name, computer: $0.computer, face: PluginWorld.face(id) ?? face) } }, does: { _ in }) } else { Txt(L("ตอนนี้ไม่มีอะไร", "Nothing now"), .body, T.text2).padding(10) }
        Txt(AppSign.mark(p.id), .small, T.text3).padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 5)
      })
    }.padding(20).background(T.page)
    let drawn = dark.compactMap { Still.png(AnyView(all), dark: $0) }
    guard drawn.count == dark.count, let d = drawn.count == 1 ? drawn[0] : PluginWords.joined(drawn, isBelow: true) else { throw PluginRefused("no picture: this Mac cannot draw it now") }
    try d.write(to: f, options: .atomic)
  }
}
