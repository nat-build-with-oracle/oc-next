import OracleCore
import OracleKit
import SwiftUI

extension Desk {
  /// On a device: its Mac has not said anything yet since the app was opened, so nobody knows who is there. (Nat, 2 Jan 2027: that was three dots, "asking", four noughts, a grey button and an empty page.)
  /// A Mac looks around itself, and never waits for another one
  @MainActor var isWaiting: Bool {
    #if os(iOS)
    reach.board.accounts.isEmpty
    #else
    false
    #endif
  }
  /// and the page one looks at would show them. Ideas and canvases are on the device already
  @MainActor var showsWait: Bool { isWaiting && pile == nil && (page.isList || page == .apps) }
}

#if os(iOS)
/// The page until the Mac has answered: one picture, which computer it is, and what helps when it takes long. high: the room it stands in
struct WaitPage: View {
  let desk: Desk, high: CGFloat
  /// most of the time the Mac answers at once, and then nothing of this is seen
  @State private var isSlow = false
  /// The last reason stays while it tries again: else the words would change with every try
  @State private var last: LineTrouble?
  @Environment(\.isNarrow) private var narrow
  var body: some View {
    let now = LineTrouble.now(Boot.shared.store), t = now ?? last
    VStack(spacing: 0) {
      // (it sits still: one layer that moves for ever keeps the whole screen busy, docs/heat.md)
      if let i = Kittens.picture(t == nil ? "thinks" : "sleeps", "#E8A33D") { Image(decorative: i, scale: 1).resizable().scaledToFit().frame(height: high < 420 ? 84 : 132).padding(.bottom, 20) }
      Txt(t == nil ? L("กำลังต่อ \(name)", "Connecting to \(name)") : L("ยังต่อ \(name) ไม่ได้", "Not connected to \(name) yet"), .crew, T.text).multilineTextAlignment(.center)
      // (the line over the page says both in one sentence; here the first half stands above already)
      Txt(t.map { $0.symbol == "wifi.slash" ? L("กำลังลองใหม่ให้เอง", "It keeps trying by itself.") : $0.words } ?? L("ต่อได้แล้วทุกตัวจะขึ้นมาเอง", "Everybody comes up here as soon as it answers."), .body, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
      // (its place is kept, so that nothing moves when it comes)
      Button(t?.button ?? L("ลองตอนนี้", "Try now")) { t?.run() }.buttonStyle(Pill(height: 44)).padding(.top, 22).opacity(t == nil ? 0 : 1).disabled(t == nil).accessibilityHidden(t == nil)
    }
    .frame(maxWidth: 420).padding(.horizontal, narrow ? 24 : 40).frame(maxWidth: .infinity, minHeight: high).accessibilityElement(children: .contain)
    .opacity(isSlow || t != nil ? 1 : 0).moves(.easeOut(duration: 0.25), isSlow || t != nil)
    .task { try? await Task.sleep(for: .seconds(0.7)); isSlow = true }
    .onChange(of: now?.words, initial: true) { if let now { last = now } }
  }
  private var name: String { Boot.shared.server?.name ?? "Mac" }
}
#endif
