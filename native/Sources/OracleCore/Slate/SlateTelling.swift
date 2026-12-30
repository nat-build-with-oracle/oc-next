import Foundation

// What the person did on a canvas goes into the oracle's chat, the way of every message. Any app of this Mac may do it (Oracle Desk does, and Oracle One can for a device). Whoever
// sends a word writes that beside it, with the other apps kept out, and takes it away when it got there: so none is told twice, and none is lost if the app ends meanwhile. What
// surely did not get there goes out with a later look. Of the rest nobody knows (the line broke while it was sent): its chat is asked first whether the words stand in it

extension Files {
  /// so long nobody else sends what one app sends (a picture has a long way), unless that app is gone
  private static func isSent(_ o: SlateOwed, _ now: Double) -> Bool { o.claimed.map { $0 > now - 200_000 } == true && o.by.map { kill($0, 0) == 0 } != false }
  /// something waits to be told, and not for the person
  public var owesSlates: Bool { slates.values.contains { r in r.isGone != true && !r.of.isEmpty && r.mine?.owed?.contains { $0.stuck != true } == true } }
  /// the first word that this row still has to say, and nobody else sends it now
  private func claimSlate(_ key: String) -> SlateOwed? {
    var out: SlateOwed?
    slate(key) { m in
      guard var all = m.owed else { return }
      let now = Note.now
      guard !all.contains(where: { Self.isSent($0, now) }) else { return }
      // (they have changed their mind since: only the last choice counts)
      if let last = all.lastIndex(where: { $0.isChoice == true }) { all = all.enumerated().filter { $0.offset == last || $0.element.isChoice != true }.map(\.element) }
      if let i = all.firstIndex(where: { $0.stuck != true }) {
        // (whoever sent it is gone, and did not say how it went)
        if let was = all[i].claimed, all[i].unsure == nil { all[i].unsure = was }
        (all[i].claimed, all[i].by) = (now, getpid())
        out = all[i]
      }
      m.owed = all
    }
    return out
  }
  /// how it went with the word that was claimed. nil: it got there
  private func settle(_ key: String, _ o: SlateOwed, _ then: ((inout SlateOwed) -> Void)?) {
    slate(key) { m in
      guard var all = m.owed, let i = all.firstIndex(where: { $0.claimed == o.claimed && $0.words == o.words }) else { return }
      if let then { (all[i].claimed, all[i].by) = (nil, nil); then(&all[i]) } else { all.remove(at: i) }
      m.owed = all.isEmpty ? nil : all
    }
  }
  private enum Heard { case yes, no, unknown }
  /// do the words stand in that chat, since then? While it works they may still wait in its terminal
  @MainActor private func isHeard(_ o: SlateOwed, since: Double, by to: Body, _ reach: any Reaching) async -> Heard {
    guard let r = try? await reach.transcript(to.id, etag: nil) else { return .unknown }
    func plain(_ s: String) -> String { s.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
    let words = plain(o.words)
    // (the clock of another computer may be some minutes away)
    if r.messages.contains(where: { m in m.role == "user" && (m.at ?? since) > since - 180_000 && m.blocks.contains { plain($0.text ?? "").contains(words) } }) { return .yes }
    return to.status == "working" ? .unknown : .no
  }
  /// hears: the chat that takes it; nil: nobody is there. heard: it got there. false: something did not, and one tries later
  @MainActor public func tellSlates(through reach: any Reaching, hears: (SlateRow) -> Body?, heard: (Body) -> Void) async -> Bool {
    var fine = true
    for r in slates.values.sorted(by: { ($0.mine?.touched ?? 0, $0.key) < ($1.mine?.touched ?? 0, $1.key) }) where r.mine?.owed?.isEmpty == false && r.isGone != true && !r.of.isEmpty {
      // (while its terminal asks something, words would be the answer to that)
      while let to = hears(r), to.status != "blocked", let o = claimSlate(r.key) {
        if let since = o.unsure {
          switch await isHeard(o, since: since, by: to, reach) {
          case .yes: settle(r.key, o, nil); heard(to); continue
          case .unknown:
            // (after ten minutes it is for the person to say)
            settle(r.key, o) { if Note.now - since > 600_000 { $0.stuck = true } }
            fine = false
          case .no:
            // (the words are there a moment after they were sent)
            settle(r.key, o) { if Note.now - since > 20_000 { $0.unsure = nil } }
            if Note.now - since > 20_000 { continue }
            fine = false
          }
          break
        }
        do {
          var with: [String] = []
          if let u = o.sum.flatMap({ SlatePictures.url($0, large: true, in: SlatePictures.folder(self)) }), let d = SlatePictures.ringed(u, o.at) {
            let f = FileManager.default.temporaryDirectory.appending(path: "canvas-\(UUID().uuidString.prefix(8)).jpg")
            try d.write(to: f)
            defer { try? FileManager.default.removeItem(at: f) }
            with = [try await reach.upload(f, name: "canvas.jpg", mediaType: "image/jpeg").path]
          }
          try await reach.type(o.words, files: with, into: to.id)
          settle(r.key, o, nil)
          heard(to)
        } catch {
          let e = error as? PurrError
          // (status 0: nobody knows. And where the picture did not arrive the words may stand in its terminal: once more, and they are there twice)
          settle(r.key, o) { if e?.message == PurrError.noPicture { $0.stuck = true } else if e?.status == 0 { $0.unsure = o.claimed } }
          fine = false
          break
        }
      }
    }
    return fine
  }
}
