import OracleCore
import OracleKit
import SwiftUI

// The canvases, as the page, the item and the sidebar show them, and what a press on one does. What lies there comes out of the files (OracleCore/Slate); a word of the person is
// written down first and then goes into the oracle's chat, the way of every message. Nobody there: it is told as soon as the oracle is back

/// what stands on the page of canvases beside the rows themselves
@MainActor @Observable final class SlatePad {
  /// whose canvas one looks at, "": one's own. nil: where one has to look. While the page is there it stays on one, whatever arrives elsewhere
  var whose: String?
  /// one picture, large, over the page
  var near: Near?
  struct Near: Equatable { var of: String, target: SlateTarget }
  /// the minute in which the page was drawn last: how long ago something was follows it, and no clock of its own
  var minute = 0

  /// what the person dropped, and it could not be taken
  var trouble: String?
  /// pictures of theirs that are on their way there
  var coming = 0
  /// on a device: fetches the pictures that are on the screen
  @ObservationIgnored var fetcher: SlateFetcher?
  /// somebody can see the window: what comes while nobody does stays new
  var isLooked = true
  @ObservationIgnored var isTelling = false
  @ObservationIgnored var again = Date.distantPast
  @ObservationIgnored var swept = 0
}
extension View {
  /// Whoever shows a canvas asks for its rows, and again when another mark comes. (On a Mac they are there)
  @ViewBuilder func reads(_ of: String?, _ desk: Desk) -> some View {
    #if os(iOS)
    task(id: of.map(desk.freshness)) { if let of { await desk.readSlate(of) } }
    #else
    self
    #endif
  }
}

extension Desk {
  /// the canvas of whoever something is called: "Pigment", "pigment-oracle"
  struct Painter: Identifiable { let id: String, name: String, face: Face; var soul: Soul? = nil }
  func painter(_ of: String) -> Painter {
    if of.isEmpty { return Painter(id: "", name: L("คุณ", "You"), face: Face(emoji: "", color: "#8A8A8E")) }
    let s = reach.board.souls.first { ($0.id as NSString).lastPathComponent.lowercased() == of }
    let named = s ?? Soul(id: of, name: OracleStore.title(of), bodies: [])
    return Painter(id: of, name: named.name, face: named.face(reach.board), soul: s)
  }
  func rows(of: String) -> [SlateRow] { Slate.rows(files.slates.values, of: of) }
  /// all who have one, whoever put something last first
  var painters: [String] { files.slateHeads.filter { !$0.key.isEmpty }.sorted { $0.value.at == $1.value.at ? $0.key < $1.key : $0.value.at > $1.value.at }.map(\.key) }
  /// where one has to look: at a question, else at what came last
  var foremost: String? { let all = painters; return all.first { files.slateHeads[$0]?.asks == true } ?? all.first }
  /// where the button in the bar leads: and then at something new
  var toSee: String? { let all = painters; return all.first { files.slateHeads[$0]?.asks == true } ?? all.first { files.slateHeads[$0]?.isNew == true } ?? all.first }
  /// something lies on one, or did
  var hasCanvas: Bool { !files.slateHeads.isEmpty }
  /// questions that wait for the person, on all of them
  var slatesForMe: Int { files.slateHeads.values.count { $0.asks == true } }
  var hasNewSlates: Bool { files.slateHeads.values.contains { $0.isNew == true } }
  /// the one that is looked at
  var easel: String { slate.whose ?? foremost ?? "" }
  func paint(_ of: String?) { slate.whose = of; slate.near = nil }
  func openCanvas(_ of: String?) { show(.canvas); paint(of) }
  func folder(of s: Session) -> String? { Slate.folder(of: soul(s)) }

  /// what can be done with a row, for whatever draws it
  func does(_ of: String) -> SlateDoes {
    let _ = slate.minute, folder = SlatePictures.folder(files), who = painter(of).name
    var d = SlateDoes()
    d.near = { [slate] r, t, at in slate.near = SlatePad.Near(of: of, target: SlateTarget(row: r.id, thing: t.id, from: at)) }
    d.take = { [weak self] in self?.take($1, of: $0) }
    d.none = { [weak self] in self?.refuse($0, $1) }
    d.seen = { [files] r in files.slate(SlateDeed(r) { $0.seen = r.changed }) }
    d.down = { [weak self] in self?.takeDown($0) }
    d.top = { [files] r, up in files.slate(SlateDeed(r) { $0.top = up }) }
    d.visit = { l in if let u = URL(string: l), u.scheme == "https" { Self.browse(u) } }
    d.picture = { SlatePictures.url($0, large: $1, in: folder) }
    d.ago = { Self.ago($0) }
    d.isLooked = slate.isLooked
    d.again = { [weak self] r, more in self?.did(r) { $0.again = more } }
    d.waits = { [weak self] r in r.mine?.owed?.contains { $0.stuck == true } == true ? L("ไม่รู้ว่า \(who) ได้ยินหรือยัง", "Nobody knows whether \(who) heard it") : r.mine?.owed?.isEmpty == false && self?.hears(r) == nil ? L("ตอนนี้ \(who) ไม่อยู่ กลับมาแล้วจะได้ยิน", "\(who) is not there now. It hears it as soon as it is back") : nil }
    return d
  }
  private static func browse(_ u: URL) {
    // (a check wants to see where it would go)
    if Boot.shared.isStage { print("VISIT \(u.absoluteString)"); return }
    #if os(macOS)
    Mac.open(u)
    #else
    UIApplication.shared.open(u)
    #endif
  }

  // ── the person's hand ──
  private func did(_ r: SlateRow, _ what: (inout SlateDeed) -> Void) {
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { _ = files.slate(SlateDeed(r, thai: Prefs.shared.lang == .th, what)) }
    tellSlates()
  }
  func take(_ t: SlateThing, of r: SlateRow) { did(r) { $0.takes = t.id } }
  func refuse(_ r: SlateRow, _ why: String) { did(r) { $0.none = why } }
  /// a word about one thing. at: where they pointed
  func say(_ r: SlateRow, _ s: SlateSay) { did(r) { ($0.says, $0.to, $0.at, $0.about) = (s.words, s.thing.id, s.at, s.about) } }
  func takeDown(_ r: SlateRow) {
    let who = painter(r.of)
    did(r) { $0.isDown = true; if r.waits { $0.none = "" } }
    told = Told(face: r.of.isEmpty ? Face(emoji: "—", color: "#4E6470") : who.face, who: L("คุณ", "You"), what: L("เอา “\(r.title ?? r.ask ?? L("รูป", "Picture"))” ลงแล้ว", "took “\(r.title ?? r.ask ?? "Picture")” down")) { [weak self] in self?.did(r) { $0.isDown = false } }
  }
  /// Pictures of the person's own: each drop is a row. On an oracle's canvas that one gets them in its chat, too. From a device they go through its Mac
  func put(_ files: [URL], on of: String) {
    guard !files.isEmpty else { return }
    slate.trouble = nil
    Task {
      slate.coming += 1
      defer { slate.coming -= 1 }
      let thai = Prefs.shared.lang == .th
      do {
        if let far = reach as? FarReach { for f in files { try await far.putPicture(f, on: of, thai: thai) } } else { _ = try await self.files.putSlate(files, on: of, thai: thai); tellSlates() }
      } catch let e as PurrError where e.status == 0 || e.status >= 500 { slate.trouble = Say.problem(e.message) } catch { slate.trouble = L("วางไม่ได้: รูปนี้อ่านไม่ออก หรือใหญ่เกิน 20 MB", "This picture cannot be read, or is larger than 20 MB") }
    }
  }

  // ── on a device: what the Mac has, and only what somebody looks at ──
  /// another one: these rows have to be asked for (again)
  func freshness(_ of: String) -> String { "\(of) \(files.slateHeads[of]?.mark ?? "") \(files.slateLine)" }
  func readSlate(_ of: String) async { await (reach as? FarReach)?.canvas(of) }

  // ── and the oracle hears it ──
  /// the chat that takes it. nil: nobody is there
  func hears(_ r: SlateRow) -> Session? { reach.board.hears(r, said: said) }
  /// What waits to be told. What did not get there is tried again after half a minute. (A device's Mac tells it)
  func tellSlates(now: Bool = true) {
    guard !(reach is FarReach), !slate.isTelling, now || slate.again < .now, files.owesSlates else { return }
    slate.isTelling = true
    Task {
      let fine = await files.tellSlates(through: reach, hears: hears) { files.wrote(to: $0) }
      (slate.isTelling, slate.again) = (false, fine ? .now : .now + 30)
    }
  }
  /// with every look at the computers: what lies in the folders, and what still has to be told
  func looksAtSlates() {
    let now = Int(Date.now.timeIntervalSince1970 / 60)
    if slate.minute != now { slate.minute = now }
    #if os(macOS)
    if Allow.shared.canvas { Task { await files.lookForSlates() } }
    #endif
    if now / 60 != slate.swept { slate.swept = now / 60; files.sweepSlates() }
    tellSlates(now: false)
  }
}
