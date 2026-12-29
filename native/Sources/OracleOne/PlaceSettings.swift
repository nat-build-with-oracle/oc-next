import OracleCore
import OracleKit
import SwiftUI

/// which computers are looked at, how each one answers, and one more
struct PlaceSettings: View {
  @State private var new = ""
  @State private var places = Boot.shared.reach!.places
  var body: some View {
    let b = Here.board
    VStack(alignment: .leading, spacing: 14) {
      DetailsRows(b.accounts, ground: T.card) { _, a in
        HStack(spacing: 10) {
          Circle().fill(ink(a)).frame(width: 9, height: 9)
          VStack(alignment: .leading, spacing: 1) {
            Txt(a.account.isHere ? L("\(a.user)@\(a.host) (เครื่องนี้)", "\(a.user)@\(a.host) (this account)") : a.account.target, Role(13, .medium, line: 18, thai: 20), T.text).lineLimit(1).truncationMode(.middle)
            Txt(words(a), .small, T.text2).lineLimit(2)
          }
          Spacer(minLength: 8)
          if !a.account.isHere { Button(L("เอาออก", "Remove")) { remove(a.account.target) }.buttonStyle(Pill(height: 28)) }
        }.padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 48)
      }
      adder(L("เพิ่มเครื่อง: user@เครื่อง (หรือ :พอร์ต) หรือ https://เครื่อง:4748 ของ purrbot", "Add: user@computer (or with :port), or a purrbot's https://computer:4748"))
      if !places.purrbots.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          DetailsLabel(L("purrbot (ปลุกและให้หลับได้)", "purrbots (they wake oracles, and let them sleep)"))
          DetailsRows(places.purrbots, ground: T.card) { _, u in
            HStack { Txt(u, .body, T.text).lineLimit(1).truncationMode(.middle); Spacer(minLength: 8); Button(L("เอาออก", "Remove")) { places.purrbots.removeAll { $0 == u }; keep() }.buttonStyle(Pill(height: 28)) }.padding(.horizontal, 14).frame(minHeight: 44)
          }
        }
      }
      Toggle(isOn: Binding(get: { places.asksHerdr }, set: { places.asksHerdr = $0; keep() })) {
        VStack(alignment: .leading, spacing: 1) { Txt(L("ใช้เครื่องที่ herdr จำไว้", "Use the computers herdr has saved"), .body, T.text); Txt("herdr machine list", .small, T.text2) }.frame(maxWidth: .infinity, alignment: .leading)
      }.toggleStyle(.switch).tint(T.accent).hand().padding(.horizontal, 14)
    }
  }
  private func adder(_ hint: String) -> some View {
    HStack(spacing: 8) {
      TextField(hint, text: $new).textFieldStyle(.roundedBorder).onSubmit(add)
      Button(L("เพิ่ม", "Add"), action: add).buttonStyle(Pill(kind: .primary, height: 28)).disabled(!isGood)
    }
  }
  private var typed: String { new.trimmingCharacters(in: .whitespaces) }
  private var isLink: Bool { typed.hasPrefix("https://") || typed.hasPrefix("http://127.0.0.1") }
  private var isGood: Bool { !typed.isEmpty && (isLink ? URL(string: typed)?.host != nil : Account(typed).isSafe) }
  private func add() {
    guard isGood else { return }
    if isLink { if !places.purrbots.contains(typed) { places.purrbots.append(typed) } } else { places.hidden.removeAll { $0 == typed }; if !places.accounts.contains(typed) { places.accounts.append(typed) } }
    new = ""
    keep()
  }
  /// one that herdr has saved would come back by itself: it is remembered as left out
  private func remove(_ t: String) { places.accounts.removeAll { $0 == t }; if !places.hidden.contains(t) { places.hidden.append(t) }; keep() }
  private func keep() { Boot.shared.reach!.set(places) }
  private func ink(_ a: AccountState) -> Color { switch a.answer { case .ok: a.quiet == nil ? T.success : T.danger; case .asking: T.text3; case .failed: T.danger } }
  private func words(_ a: AccountState) -> String {
    switch a.answer {
    case .ok where a.quiet != nil: Say.quiet(a) ?? ""
    case .ok: L("\(a.bodies) แชท", a.bodies == 1 ? "1 chat" : "\(a.bodies) chats")
    case .asking: L("กำลังถาม…", "Asking…")
    case .failed(let why): Say.silence(why)
    }
  }
}
