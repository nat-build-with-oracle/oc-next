import OracleCore
import OracleKit
import SwiftUI

// What runs the oracles, under Apps: Claude Code, Codex (also as omx) and omp each have a card, as packages that come with the app. Nothing on it is written by hand: what works with one and
// what does not comes from the table of the kinds (OracleCore/Reach/AgentKind.swift), where it is and where it runs from the computers themselves.

/// What was found on the computers. Asked for when somebody looks at it, and again after ten minutes: the cards and the page for a new session know the same
@MainActor @Observable final class Runs {
  static let shared = Runs()
  private(set) var on: [Account: AgentKind.Found] = [:]
  @ObservationIgnored private var asked: [Account: Date] = [:]
  func look(_ all: [Account], _ reach: any Reaching) {
    for a in all where asked[a].map({ Date.now.timeIntervalSince($0) > 600 }) ?? true {
      asked[a] = .now
      // (one that does not answer is asked again the next time somebody looks)
      Task { if let f = try? await reach.ways(of: a) { on[a] = f } else { asked[a] = nil } }
    }
  }
}

extension AgentKind {
  /// its name on the card, with what may start it: "Codex + omx"
  var title: String { ([name] + AgentKind.ways.filter { $0.kind == self && $0.name != name }.map(\.name)).joined(separator: " + ") }
}
extension Desk {
  /// where this kind is installed, or runs: each computer with the names of its programs for it, how many run there, and the one line that helps
  struct KindAt: Identifiable { let id: String, names: [String], count: Int, helps: String? }
  func places(of k: AgentKind) -> [KindAt] {
    machines.compactMap { m in
      let found = m.accounts.compactMap { Runs.shared.on[$0.account] }, n = m.sessions.count { $0.kind == k }
      let names = AgentKind.ways.map(\.name).filter { w in found.contains { $0.names(k).contains(w) } }
      // (Claude Code is offered everywhere, also where nobody has looked yet)
      return n == 0 && (names.isEmpty || found.allSatisfy { $0.told == nil }) ? nil : KindAt(id: m.id, names: names, count: n, helps: found.lazy.compactMap { $0.helps(k) }.first)
    }
  }
}
extension AppFind {
  func fits(_ k: AgentKind) -> Bool {
    let w = words.trimmingCharacters(in: .whitespaces)
    return w.isEmpty || ([k.name] + AgentKind.ways.filter { $0.kind == k }.map(\.name)).contains { $0.range(of: w, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
  }
}

/// one line for each of them, below the apps
struct AgentShelf: View {
  let desk: Desk, kinds: [AgentKind], side: CGFloat
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Txt(L("สิ่งที่รัน oracle", "What runs the oracles"), .crew, T.text).accessibilityAddTraits(.isHeader).padding(.horizontal, side + 16).padding(.top, 20)
      Tiles(least: 310, gap: 12) { ForEach(kinds) { line($0) } }.padding(.horizontal, side).padding(.top, 11)
    }.onAppear { Runs.shared.look(desk.machines.flatMap { $0.accounts.map(\.account) }, desk.reach) }
  }
  private func line(_ k: AgentKind) -> some View {
    let all = desk.places(of: k), n = all.map(\.count).reduce(0, +), at = all.map(\.id).joined(separator: ", ")
    return AppLine(title: k.title, beside: nil, words: all.isEmpty ? L("ไม่มีในเครื่องของคุณ", "On none of your computers") : [n > 0 ? L("กำลังรัน \(n) ตัว", "\(n) run now") : nil, L("ที่ \(at)", "on \(at)")].compactMap { $0 }.joined(separator: " · "), least: 76, isStrong: false) {
      PackIcon(k.sign, k.colour, size: 44, state: all.isEmpty ? .shelf : .on, ground: T.well)
    } button: {
      Button(L("ดู", "Look")) { desk.showsKind = k }.buttonStyle(Pill(height: Hand.act)).accessibilityLabel(L("\(k.title) ทำอะไรได้บ้าง", "What works with \(k.title)"))
    }.contentShape(.rect).onTapGesture { desk.showsKind = k }
  }
}

/// The card of one, over the page. What does not work stands beside what does, as large and with its reason
struct AgentCard: View {
  let desk: Desk
  /// two lists side by side need this much
  @State private var narrow = false
  var body: some View {
    ZStack {
      if let k = desk.showsKind {
        Veil { desk.showsKind = nil }
        VStack(alignment: .leading, spacing: 0) {
          ViewThatFits(in: .vertical) { about(k); ScrollView { about(k) }.scrollBounceBehavior(.basedOnSize) }
          HStack { Spacer(minLength: 0); Button(L("ปิด", "Close")) { desk.showsKind = nil }.buttonStyle(Pill(height: 44)).keyboardShortcut(.cancelAction) }.padding(.top, 14)
        }.padding(narrow ? 20 : 26).frame(maxWidth: 720).background(T.float, in: .rect(cornerRadius: 28, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1))
          .padding(.horizontal, narrow ? 12 : 24).padding(.vertical, 40).transition(.scale(scale: 0.95).combined(with: .opacity)).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityLabel(k.title)
          .onAppear { Runs.shared.look(desk.machines.flatMap { $0.accounts.map(\.account) }, desk.reach) }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).onGeometryChange(for: Bool.self) { $0.size.width < 620 } action: { narrow = $0 }.moves(.easeOut(duration: 0.18), desk.showsKind?.id)
  }
  private func about(_ k: AgentKind) -> some View {
    let all = desk.places(of: k), n = all.map(\.count).reduce(0, +), notes = AgentKind.ways.filter { $0.kind == k }.compactMap { Say.about($0) }
    return VStack(alignment: .leading, spacing: 22) {
      HStack(spacing: 16) {
        PackIcon(k.sign, k.colour, size: 60, state: all.isEmpty ? .shelf : .on, ground: T.float)
        VStack(alignment: .leading, spacing: 1) { Txt(k.title, .title, T.text); Txt(all.isEmpty ? L("ไม่มีในเครื่องของคุณ", "On none of your computers") : n > 0 ? L("กำลังรัน oracle ของคุณ \(n) ตัว", "Runs \(n) of your oracles now") : L("ตอนนี้ไม่มีตัวไหนใช้", "None of your oracles runs in it now"), .body, T.text2) }
        Spacer(minLength: 0)
      }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      (narrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 22)) : AnyLayout(HStackLayout(alignment: .top, spacing: 30))) {
        list(L("ทำได้", "Works"), "checkmark", T.done, Self.always + AgentKind.Can.allCases.filter(k.can.contains).compactMap { Say.can($0) })
        let lacks = AgentKind.Can.allCases.filter { !k.can.contains($0) && Say.can($0) != nil }.map { Say.cannot(k, $0) }
        list(L("ยังทำไม่ได้", "Does not work"), "xmark", T.needsText, lacks, none: L("ทุกอย่างในแอปนี้ใช้กับมันได้", "Everything in this app works with it."))
      }
      if !notes.isEmpty { part(L("ควรรู้", "Good to know")) { ForEach(notes, id: \.self) { Txt($0, .body, T.text).fixedSize(horizontal: false, vertical: true) } } }
      if !all.isEmpty { part(L("ในเครื่องของคุณ", "On your computers")) { ForEach(all) { at(k, $0) } } }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  /// what every one of them does here
  private static var always: [String] { [L("อ่านแชทและเขียนถึงมันได้", "Its chat is read here, and you write to it"), L("ตอบคำถามของมันได้จากแอปนี้", "What it asks is answered from here"), L("เปิดตัวใหม่ได้", "A new one is opened from here"), L("ค้นในแชทเก่าของมันได้", "Its old chats are searched")] }
  private func part(_ title: String, @ViewBuilder _ it: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 8) { Txt(title, .crew, T.text).accessibilityAddTraits(.isHeader); it() }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func list(_ title: String, _ sign: String, _ colour: Color, _ all: [String], none: String = "") -> some View {
    part(title) {
      if all.isEmpty { Txt(none, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
      ForEach(all, id: \.self) { s in
        HStack(alignment: .firstTextBaseline, spacing: 10) { Image(systemName: sign).font(.system(size: 12, weight: .bold)).foregroundStyle(colour).frame(width: 16).accessibilityHidden(true); Txt(s, .body, T.text).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine)
      }
    }
  }
  private func at(_ k: AgentKind, _ p: Desk.KindAt) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline, spacing: 8) { Txt(p.id, .row, T.text); Txt(([p.names.joined(separator: ", ")] + [p.count > 0 ? L("รันอยู่ \(p.count) ตัว", "\(p.count) run") : ""]).filter { !$0.isEmpty }.joined(separator: " · "), .body, T.text2); Spacer(minLength: 0) }.accessibilityElement(children: .combine)
      // (herdr sees only its screen then: what it does, and which conversation it has, this app finds out by itself, later and not always)
      if let line = p.helps {
        Txt(L("ที่นี่ herdr เห็นแค่หน้าจอของ \(k.name) พิมพ์บรรทัดนี้ในเทอร์มินัลของเครื่องนั้น แล้ว \(k.name) จะบอกเองว่ากำลังทำหรือรออะไร", "Here herdr sees only the screen of \(k.name). With this line, typed in a terminal there, \(k.name) says itself whether it works or waits."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 10) {
          Txt(line, .mono, T.text).textSelection(.enabled).lineLimit(2).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0)
          Button { Clip.copy(line); copied = p.id } label: { Image(systemName: copied == p.id ? "checkmark" : "doc.on.doc").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text2).frame(width: 32, height: 32).contentShape(.rect) }.buttonStyle(.plain).hand().accessibilityLabel(copied == p.id ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"))
        }.padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 6).background(T.card, in: .rect(cornerRadius: 10, style: .continuous))
      }
    }.padding(.vertical, 2)
  }
  @State private var copied: String?
}
