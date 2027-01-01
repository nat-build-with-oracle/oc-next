import OracleCore
import OracleKit
import SwiftUI

// Its token is used up, and it says so in its chat: here is the way on. Which others there are and how much is left of each, the best one chosen already, and one press: it ends, comes up again with
// the same conversation on that one, and hears that it shall go on. The same card starts somebody again on the token it has. (What is done: Tokens.swift. No key is ever seen here, only names)

@MainActor @Observable final class Tokens {
  static let shared = Tokens()
  /// "18:00"
  static func clock(_ ms: Double) -> String { let c = Calendar.current.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms / 1000)); return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) }
  /// by the id of a session
  private(set) var books: [String: TokenBook] = [:]
  private(set) var trouble: [String: String] = [:]
  /// who is on the way, and to which token ("": the same)
  private(set) var going: [String: String] = [:]
  /// up again a moment ago: what its chat said of the token before does not count any more
  private var moved: [String: Date] = [:]
  func hasMoved(_ id: String) -> Bool { moved[id].map { Date.now.timeIntervalSince($0) < 180 } ?? false }
  private(set) var isLooking: Set<String> = []
  @ObservationIgnored private var lookedAt: [String: Date] = [:]
  /// for the name in the line over the field: what was heard a few minutes ago is as good
  func knows(_ s: Session, _ reach: any Reaching) async { if books[s.id] == nil || Date.now.timeIntervalSince(lookedAt[s.id] ?? .distantPast) > 300 { lookedAt[s.id] = .now; await look(s, reach) } }

  func look(_ s: Session, _ reach: any Reaching) async {
    guard isLooking.insert(s.id).inserted else { return }
    defer { isLooking.remove(s.id) }
    do { books[s.id] = try await reach.tokens(s.id); trouble[s.id] = nil } catch { trouble[s.id] = Say.problem(error.localizedDescription) }
  }
  /// true: it is up again
  func go(_ id: String, _ token: String?, _ reach: any Reaching) async -> Bool {
    guard going[id] == nil else { return false }
    (going[id], trouble[id]) = (token ?? "", nil)
    defer { going[id] = nil }
    let words = token.map { L("[desk] token เปลี่ยนเป็น \($0) แล้ว เพราะตัวเดิมหมดโควตา คุณเพิ่งเริ่มใหม่ในบทสนทนาเดิม ทำต่อจากที่ค้างอยู่ งานเบื้องหลังก่อนหน้านี้หยุดไป ถ้ายังต้องใช้ให้เริ่มใหม่",
      "[desk] You are on the token \($0) now: the one before was used up. It is the same conversation, just started again. Go on where you stopped. What ran in the background has ended: start it again if you still need it.") }
      ?? L("[desk] คุณเพิ่งเริ่มใหม่ในบทสนทนาเดิม ทำต่อจากที่ค้างอยู่ งานเบื้องหลังก่อนหน้านี้หยุดไป ถ้ายังต้องใช้ให้เริ่มใหม่", "[desk] You were just started again, in the same conversation. Go on where you stopped. What ran in the background has ended: start it again if you still need it.")
    do {
      if case .ready = try await reach.restart(id, token: token, words: words).opened { books[id] = nil; moved[id] = .now; return true }
      trouble[id] = L("มันเปิดขึ้นมาแล้ว แต่ในหน้าจอมีคำถามรอคุณอยู่", "It is up again, and something on its screen waits for you")
    } catch { trouble[id] = Say.problem(error.localizedDescription) }
    return false
  }
}

/// On which token this one runs, and what is left of its week: small, beside its model (Nat, 1 Jan 2027: "how do we know which token it is on?"). Pressed, the card with the others comes
struct TokenName: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    let b = Tokens.shared.books[s.id], now = Date.now.timeIntervalSince1970 * 1000, it = b.flatMap { b in b.all.first { $0.name == b.current } }, left = it?.left(now), rests = it?.rests(now)
    ZStack {
      if let n = b?.current {
        Button { w.wantsToken.toggle(); if w.wantsToken { w.scroller.jump() } } label: {
          HStack(spacing: 5) { Image(systemName: "key.horizontal.fill").font(.system(size: 10, weight: .semibold)); Text(n + (rests.map { L(" ถึง ", " until ") + Tokens.clock($0) } ?? left.map { " \($0)%" } ?? "")).font(Role.small.weight(.medium).font).monospacedDigit().lineLimit(1) }
            .foregroundStyle(rests != nil || (left ?? 100) < 15 ? T.needsText : T.text2).fixedSize().padding(.horizontal, 6).frame(height: Hand.hasTouch ? 38 : 24).contentShape(Rectangle())
        }.buttonStyle(.plain).hand().help(L("ใช้ token \(n) อยู่ กดเพื่อเปลี่ยน", "On the token \(n). Press to change it")).accessibilityLabel(L("ใช้ token \(n) อยู่", "On the token \(n)") + (left.map { L(", สัปดาห์นี้เหลือ \($0)%", ", \($0) % of the week is left") } ?? ""))
      }
    }.task(id: s.id) { while !Task.isCancelled { if desk.isSeen { await Tokens.shared.knows(s, desk.reach) }; try? await Task.sleep(for: .seconds(310)) } }
      // (started again on another one: its name is asked for once more)
      .onChange(of: b == nil) { _, gone in if gone { Task { await Tokens.shared.look(s, desk.reach) } } }
  }
}
struct TokenCard: View {
  let desk: Desk, w: Watch, s: Session
  /// its chat says that it is used up; else the person asked for this card
  let isSpent: Bool
  @State private var chosen: String?
  @State private var all = false
  private var it: Tokens { Tokens.shared }
  private var now: Double { Date.now.timeIntervalSince1970 * 1000 }
  var body: some View {
    let book = it.books[s.id], going = it.going[s.id]
    VStack(alignment: .leading, spacing: 13) {
      HStack(alignment: .firstTextBaseline, spacing: 9) {
        Image(systemName: "key.horizontal.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(isSpent ? T.needsText : T.text2)
        VStack(alignment: .leading, spacing: 1) {
          Txt(title(book), .row.weight(.semibold), T.text).fixedSize(horizontal: false, vertical: true)
          if let t = mine(book) { Txt(t, .small, T.text2) }
        }
        Spacer(minLength: 0)
        if !isSpent, going == nil { Button { w.wantsToken = false } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2).frame(width: 30, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ปิด", "Close")) }
      }
      if let going {
        HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 16, height: 16); Txt(going.isEmpty ? L("กำลังเริ่มใหม่ในแชทเดิม…", "Starting it again, in the same chat …") : L("กำลังเปิดต่อด้วย \(going)…", "Going on with \(going) …"), .body, T.text) }
      } else if let book {
        let some = book.choices(now)
        VStack(spacing: 6) { ForEach(some.prefix(5)) { row($0, chosen ?? some.first?.name) } }
        if book.same.count > 0, book.current != nil {
          Button { all.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: all ? "checkmark.circle.fill" : "circle").font(.system(size: 17)).foregroundStyle(all ? T.text : T.text3); Txt(L("ย้ายอีก \(book.same.count) ตัวที่ใช้ \(book.current!) ด้วย: ", "Also the \(book.same.count) others on \(book.current!): ") + names(book), .small, T.text2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }.contentShape(Rectangle())
          }.buttonStyle(.plain).hand().accessibilityAddTraits(all ? .isSelected : [])
        }
        FlowRow(spacing: 8) {
          if let to = chosen ?? some.first?.name { Button(L("ใช้ \(to) แล้วเปิดต่อ", "Go on with \(to)")) { go(to, book) }.buttonStyle(Pill(kind: .primary, height: 42)) }
          Button(L("เริ่มใหม่เฉยๆ", "Only restart")) { go(nil, book) }.buttonStyle(Pill(kind: .quiet, height: 42))
        }
        if !s.stirs.isEmpty { Txt(L("มันกำลังทำงานอยู่ งานเบื้องหลังจะหยุด แชทไม่หาย", "It is at work. What runs in the background stops, the chat stays"), .small, T.needsText).fixedSize(horizontal: false, vertical: true) }
      } else if it.trouble[s.id] == nil { HStack(spacing: 10) { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(L("กำลังดูว่าแต่ละตัวเหลือเท่าไร…", "Looking what is left of each …"), .small, T.text2) } }
      if let t = it.trouble[s.id] {
        Txt(t, .small, T.danger).fixedSize(horizontal: false, vertical: true)
        if book == nil { Button(L("ลองใหม่", "Try again")) { Task { await it.look(s, desk.reach) } }.buttonStyle(Pill(height: 32)) }
      }
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(isSpent ? T.needs.opacity(0.12) : T.ink(0.06), in: .rect(cornerRadius: 20, style: .continuous))
      .task(id: s.id) { await it.look(s, desk.reach) }
  }
  private func title(_ b: TokenBook?) -> String {
    guard let n = b?.current else { return isSpent ? L("Token หมดแล้ว", "Its token is used up") : L("Token", "Token") }
    return isSpent ? L("Token \(n) หมดแล้ว", "The token \(n) is used up") : L("ใช้ token \(n) อยู่", "On the token \(n)")
  }
  private func mine(_ b: TokenBook?) -> String? {
    guard let n = b?.current, let t = b?.all.first(where: { $0.name == n }) else { return nil }
    // (1 Jan 2027: it said "whole again 8 Jan" of one that went on a quarter of an hour later, for only its five hours were used up)
    if let e = t.rests(now) { return L("หมดแค่รอบ 5 ชั่วโมง ใช้ต่อได้ตอน \(Tokens.clock(e))", "Only its five hours: it goes on at \(Tokens.clock(e))") + (t.left(now).map { L(" · สัปดาห์นี้เหลือ \($0)%", " · \($0) % of the week is left") } ?? "") }
    if let e = t.weekEnds, e > now, isSpent && (t.left(now) ?? 0) < 2 || (t.left(now) ?? 100) < 25 { return L("เต็มอีกครั้ง ", "Whole again ") + Say.day(Date(timeIntervalSince1970: e / 1000)) }
    return t.left(now).map { L("สัปดาห์นี้เหลือ \($0)%", "\($0) % of the week is left") }
  }
  private func names(_ b: TokenBook) -> String {
    let of = Dictionary(desk.machines.flatMap(\.sessions).map { ($0.session, desk.names[$0.id] ?? $0.soul) }) { a, _ in a }, some = b.same.compactMap { of[$0] }
    return some.prefix(4).joined(separator: ", ") + (some.count > 4 ? "…" : "")
  }
  private func row(_ t: TokenShare, _ on: String?) -> some View {
    let left = t.left(now), isOn = t.name == on, spent = t.isSpent(now), old = t.seen.map { now - $0 > 2 * 86_400_000 } ?? false
    return Button { chosen = t.name } label: {
      HStack(spacing: 11) {
        Image(systemName: isOn ? "largecircle.fill.circle" : "circle").font(.system(size: 17)).foregroundStyle(isOn ? T.text : T.text3)
        Txt(t.name, .row, T.text).lineLimit(1).frame(minWidth: 62, alignment: .leading)
        if let left, !old { Capsule().fill(T.ink(0.12)).frame(height: 7).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(left < 15 ? T.needs : T.done).frame(width: max(4, g.size.width * CGFloat(left) / 100)) } }.frame(maxWidth: 150) } else { Spacer(minLength: 0) }
        Spacer(minLength: 0)
        Txt(spent ? L("หมด", "used up") : old || left == nil ? L("ไม่รู้ว่าเหลือเท่าไร", "not known") : L("เหลือ \(left!)%", "\(left!) % left"), .small, spent || (left ?? 100) < 15 ? T.needsText : T.text2).monospacedDigit().fixedSize()
      }.padding(.horizontal, 12).frame(minHeight: 42).background(T.ink(isOn ? 0.12 : 0.05), in: .rect(cornerRadius: 13, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand(!spent).disabled(spent).opacity(spent ? 0.5 : 1).accessibilityAddTraits(isOn ? .isSelected : [])
  }
  private func go(_ to: String?, _ b: TokenBook) {
    let others = all ? desk.machines.flatMap(\.sessions).filter { b.same.contains($0.session) } : [], reach = desk.reach, name = desk.names[s.id] ?? s.soul
    Task {
      if await it.go(s.id, to, reach) { w.wantsToken = false; desk.told = Desk.Told(face: desk.face(s), who: name, what: to.map { L("ใช้ \($0) แล้ว และกำลังทำต่อ", "is on \($0) now, and goes on") } ?? L("เริ่มใหม่แล้ว ในแชทเดิม", "is up again, in the same chat"), undo: nil) }
    }
    // (one after the other: each is a program that starts)
    guard !others.isEmpty else { return }
    Task {
      var up = 0
      for o in others { if await it.go(o.id, to, reach) { up += 1 } }
      desk.told = Desk.Told(face: desk.face(s), who: to ?? "", what: L("อีก \(up) จาก \(others.count) ตัวย้ายมาแล้ว", "has \(up) of the \(others.count) others now"), undo: nil)
    }
  }
}
