import OracleCore
import OracleKit
import SwiftUI

/// the bodies of the open oracle, one tab each: the same oracle in another place is another talk
struct BodyTabs: View {
  let nav: Nav, soul: Soul
  static let height: CGFloat = 34
  var body: some View {
    ScrollViewReader { reader in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 6) { ForEach(soul.bodies) { b in tab(b).id(b.id) } }.padding(.horizontal, 12)
      }
      .onChange(of: nav.chat, initial: true) { if let b = soul.bodies.first(where: { $0.chat == nav.chat }) { reader.scrollTo(b.id) } }
    }.frame(height: Self.height)
  }
  private func tab(_ b: OracleCore.Body) -> some View {
    let on = b.chat == nav.chat, many = soul.bodies.filter { $0.host == b.host }.count > 1, news = nav.store.chat(b.chat)?.unread == true
    // the shortest words that tell it from its neighbours
    let more = b.worktree ?? (many || !b.hsession.isEmpty ? [soul.bodies.contains { $0.host == b.host && $0.user != b.user } ? b.user : nil, b.hsession].compactMap { $0 }.joined(separator: " · ") : "")
    return Button { nav.go(b.chat) } label: {
      HStack(spacing: 6) {
        BodyDot(status: b.status)
        Text(b.host).font(.system(size: 13, weight: .medium)).foregroundStyle(on ? T.onPrimary : T.text)
        if !more.isEmpty { Text(more).font(.system(size: 12)).foregroundStyle(on ? T.onPrimary.opacity(0.8) : T.text2).lineLimit(1).frame(maxWidth: 170).fixedSize() }
        if b.isTwin { Image(systemName: "rectangle.on.rectangle").font(.system(size: 10)).foregroundStyle(on ? T.onPrimary : T.needs) }
        if news { Circle().fill(T.accent).frame(width: 7, height: 7) }
      }.padding(.horizontal, 12).frame(height: 28).background(on ? T.primary : T.sheet, in: .capsule).overlay(Capsule().strokeBorder(T.ink(on ? 0 : 0.12), lineWidth: 0.5)).contentShape(Capsule())
    }.buttonStyle(.plain).hand().help([b.place + " · " + b.pane, b.title, BodyDot.words(b.status), b.isTwin ? L("คุยเรื่องเดียวกันนี้เปิดอยู่สองที่", "This same talk is open in two places") : ""].filter { !$0.isEmpty }.joined(separator: "\n"))
      .accessibilityLabel("\(b.host) \(more) \(BodyDot.words(b.status))").accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// what stands on the terminal of this body right now
struct BodyScreen: View {
  let b: OracleCore.Body
  @State private var words: String?
  @State private var why: String?
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("หน้าจอเทอร์มินัล", "Terminal screen"))
      ScrollView([.horizontal, .vertical]) {
        Text(why ?? words ?? "…").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(why == nil ? T.text : T.danger).textSelection(.enabled).fixedSize().padding(10).frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 220).background(T.codeBlock, in: .rect(cornerRadius: 12, style: .continuous)).defaultScrollAnchor(.bottomLeading)
    }
    .task(id: b.id) {
      while !Task.isCancelled {
        do { let s = try await Here.reach.screen(b.id); (words, why) = (s.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .newlines), nil) } catch { why = error.localizedDescription }
        try? await Task.sleep(for: .seconds(3))
      }
    }
  }
}
