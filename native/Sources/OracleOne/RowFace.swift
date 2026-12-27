import OracleCore
import OracleKit
import SwiftUI

/// a face and what it does: a turning ring at work, a dot for waits / failed / awake, paler asleep
struct RowFace: View {
  let chat: Chat
  var size: CGFloat = 36
  /// what lies behind it: the dot is cut out of it
  var ground: Color = T.side
  var body: some View {
    Group {
      if chat.kind == .group { GroupFaces(members: chat.members, size: size, ground: ground) }
      else { FaceView(chat.face, size: size).opacity(chat.state == .asleep ? 0.6 : 1) }
    }
    .overlay { if chat.state.isWorking, !chat.needsYou { SpinArc(Tint.of(chat.face).name, width: size > 30 ? 2 : 1.5, part: 0.7).padding(size > 60 ? -6 : size > 30 ? -3.5 : -2.5) } }
    .overlay(alignment: .bottomTrailing) {
      if let dot {
        let d: CGFloat = size > 60 ? 14 : size > 30 ? 10 : 8, out: CGFloat = size > 60 ? -3 : 3
        Circle().fill(dot).frame(width: d, height: d).padding(2).background(ground, in: .circle).offset(x: out, y: out)
      }
    }
  }
  private var dot: Color? {
    if chat.needsYou { return T.needs }
    switch chat.state {
    case .failed: return T.danger
    case .awake: return chat.kind == .group ? nil : T.success
    default: return nil
    }
  }
}

/// two of a group's faces, one over the other
struct GroupFaces: View {
  let members: [Member]
  var size: CGFloat = 36
  var ground: Color = T.side
  var body: some View {
    let s = size * 0.68
    ZStack {
      if members.count < 2 { Image(systemName: "person.2.fill").font(.system(size: size * 0.4)).foregroundStyle(T.text2).frame(width: size, height: size).background(T.ink(0.07), in: .circle) }
      else {
        FaceView(members[0].face, size: s).frame(width: size, height: size, alignment: .topLeading)
        FaceView(members[1].face, size: s).padding(1.5).background(ground, in: .circle).padding(-1.5).frame(width: size, height: size, alignment: .bottomTrailing)
      }
    }.accessibilityHidden(true)
  }
}

/// what an oracle does now, calm: a new step waits until the last one stood for a while, so a list never flickers
struct CalmStep: View {
  let words: String, role: Role, color: Color
  @State private var shown = ""
  @State private var since = Date.distantPast
  var body: some View {
    Txt(shown.isEmpty ? words : shown, role, color).lineLimit(1).task(id: words) {
      let left = 4 - Date.now.timeIntervalSince(since)
      if left > 0 { try? await Task.sleep(for: .seconds(left)) }
      guard !Task.isCancelled else { return }
      // the first words are often only "thinking": the step after them may come at once
      since = shown.isEmpty ? .distantPast : .now
      shown = words
    }
  }
}

/// the ground of everything in the list one can click
struct RowStyle: ButtonStyle {
  let on: Bool, over: Bool
  var radius: CGFloat = 12
  func makeBody(configuration c: Configuration) -> some View {
    c.label.background(on ? T.raised : T.ink(c.isPressed ? 0.09 : over ? 0.06 : 0), in: .rect(cornerRadius: radius, style: .continuous))
      .contentShape(.rect(cornerRadius: radius, style: .continuous)).hand().animation(.easeOut(duration: 0.12), value: over)
  }
}

/// state colours that still read on the grey of a selected row
enum RowInk {
  static let needs = Color(light: "#864D00", dark: "#FF9800")
  static let danger = Color(light: "#B81F2B", dark: "#FF6E7D")
  static func tone(_ t: Say.Tone) -> Color {
    switch t { case .needs: needs; case .failed: danger; default: T.text2 }
  }
}
