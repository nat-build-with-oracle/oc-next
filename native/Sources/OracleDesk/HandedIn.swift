import OracleCore
import OracleGlance
import OracleKit
import SwiftUI

// What was shared out of another app on the iPad or the iPhone (ios/ShareIn) comes into the field of a chat, as if it had been dropped there. In the app of one oracle it is for that one; in Oracle Desk the person says
// for whom, in the same list that forwards words (Finder.swift). Nothing is sent by it.

extension Desk {
  /// looks whether something lies there. from: a check has a folder of its own
  func takesHanded(from: URL? = HandedFiles.folder) {
    guard let from, let h = HandedFiles.takes(from, into: FileManager.default.temporaryDirectory) else { return }
    guard Solo.isOn else { leave(); menu.close(); pad.hasIdea = false; seek = Seek(carries: h.words, files: h.files); return }
    Task {
      // (the app may have been opened only now, and looks for its oracle)
      for _ in 0..<300 where corner.session == nil { try? await Task.sleep(for: .milliseconds(200)) }
      if corner.session != nil { corner.takesIn(h.words, h.files, reach) }
    }
  }
}
extension Watch {
  func takesIn(_ words: String, _ files: [URL], _ reach: any Reaching) {
    if !words.isEmpty { draft = draft.isEmpty ? words : draft + "\n\n" + words }
    toChat()
    for u in files {
      #if os(iOS)
      // (an iPhone's HEIC becomes a picture that a model reads)
      attach(u.lastPathComponent, nil, reach) { await readied(u) }
      #else
      attach([u], reach)
      #endif
    }
    focus.take()
  }
}
