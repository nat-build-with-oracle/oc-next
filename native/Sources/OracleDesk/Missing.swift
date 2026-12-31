#if os(macOS)
import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// What a Mac lacks so that somebody could stand on the page. Asked only while nobody does, on no computer: whoever has their agents elsewhere needs nothing here
enum Missing: String {
  case herdr, nobody
  @MainActor init?(_ all: [Machine]) {
    guard let here = all.first(where: \.isHere), !all.contains(where: { $0.isAsking || !$0.sessions.isEmpty || !$0.asleep.isEmpty }) else { return nil }
    if here.accounts.contains(where: { $0.account.isHere && $0.lacksHerdr }) { self = .herdr } else if !here.isLost, !here.isQuiet { self = .nobody } else { return nil }
  }
  @MainActor var title: String { self == .herdr ? L("Mac เครื่องนี้ยังไม่มี herdr", "This Mac has no herdr yet") : L("ยังไม่มี AI เปิดอยู่ใน herdr", "No agent is open in herdr yet") }
  @MainActor var words: String {
    self == .herdr ? L("Oracle Desk แสดง AI ที่เปิดอยู่ใน herdr วางบรรทัดนี้ใน Terminal แล้วหน้านี้จะเจอเอง", "Oracle Desk shows the AI agents that run in herdr. Paste this line into Terminal, and this page finds it by itself.")
      : L("วางบรรทัดนี้ใน Terminal ไปที่โฟลเดอร์งานของคุณในหน้าต่างที่เปิดขึ้น แล้วพิมพ์ claude", "Paste this line into Terminal, go to the folder of your work in the window that opens, and type claude.")
  }
  /// (with its folder: the installer leaves PATH alone, and a new Terminal would not find it)
  var line: String { self == .herdr ? "curl -fsSL https://herdr.dev/install.sh | sh" : #"PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH" herdr"# }

  /// The made-up computers, in a window of their own beside this one: they keep nothing and touch nothing of the person's
  @MainActor static func play() {
    let args = ["--demo", "--lang", Prefs.shared.lang.rawValue], app = Bundle.main.bundleURL
    func says(_ pid: Int32?, _ e: Error?) { if Boot.shared.isStage { print("PLAY \(pid.map(String.init) ?? "failed: \(e?.localizedDescription ?? "")")"); fflush(stdout) } }
    if app.pathExtension == "app" {
      let c = NSWorkspace.OpenConfiguration()
      (c.arguments, c.createsNewApplicationInstance) = (args, true)
      NSWorkspace.shared.openApplication(at: app, configuration: c) { a, e in let pid = a?.processIdentifier; Task { @MainActor in says(pid, e) } }
    } else if let exe = Bundle.main.executableURL {
      // (a build that is no app yet: a check)
      let p = Process()
      (p.executableURL, p.arguments, p.environment) = (exe, args, ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("OC_NEXT_") })
      do { try p.run(); says(p.processIdentifier, nil) } catch { says(nil, error) }
    }
  }
}

/// one sentence, one line to copy, and the way to look around first
struct MissingCard: View {
  let what: Missing
  @State private var copied = false
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 6) { Txt(what.title, .machine, T.text); Txt(what.words, .body, T.text2) }.fixedSize(horizontal: false, vertical: true)
      Txt(what.line, .mono, T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.06), in: .rect(cornerRadius: 10, style: .continuous))
      HStack(spacing: 8) {
        Button { Clip.copy(what.line); copied = true } label: { Text(copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอกบรรทัดนี้", "Copy the line")) }.buttonStyle(Pill(kind: .primary))
        Button { Missing.play() } label: { Text(L("ลองเล่นกับ AI สมมติก่อน", "Play with made-up agents first")) }.buttonStyle(Pill())
      }
    }.padding(20).frame(maxWidth: 620, alignment: .leading).background(T.ink(0.04), in: .rect(cornerRadius: 18, style: .continuous)).padding(.horizontal, narrow ? 16 : 40).padding(.top, 8).padding(.bottom, 16)
      .onChange(of: what) { copied = false }
  }
}
#endif
