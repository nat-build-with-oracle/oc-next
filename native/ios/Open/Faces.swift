import OracleCore
import OracleKit
import SwiftUI

extension Chat {
  /// its colour: your bubbles, working dots, a drop target
  @MainActor var tint: RGB { kind == .group ? T.group : RGB(face.color) }
}

/// a chat's art: an oracle's face, or a room with the faces of the first four in it
struct ChatFace: View {
  let chat: Chat, size: CGFloat
  var body: some View {
    if chat.kind == .group { GroupFace(faces: chat.members.prefix(4).map(\.face), size: size) } else { FaceView(chat.face, size: size, corner: Face.soft) }
  }
}

struct GroupFace: View {
  let faces: [Face], size: CGFloat
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * Face.soft, style: .continuous).fill(T.accent.opacity(0.18))
      if faces.isEmpty { Image(systemName: "number").font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(T.accentText) } else { FaceGrid(faces: faces, size: size) }
    }.frame(width: size, height: size).accessibilityHidden(true)
  }
}
/// one to four small faces in a square: two sit on a diagonal, three and four fill the corners
struct FaceGrid: View {
  let faces: [Face], size: CGFloat
  var body: some View {
    let n = faces.count, s = size * (n == 1 ? 0.62 : 0.39)
    ZStack {
      ForEach(Array(faces.enumerated()), id: \.offset) { i, f in
        let left = i % 2 == 0, top = i < 2 && !(n == 2 && i == 1)
        FaceView(f, size: s, corner: Face.soft).offset(x: n == 1 ? 0 : (left ? -1 : 1) * s * 0.55, y: n == 1 ? 0 : (top ? -1 : 1) * s * 0.55)
      }
    }.frame(width: size, height: size)
  }
}

/// the face with the one badge that matters most at its corner: waits, failed, at work, new. This is what one sees first
struct BadgedFace: View {
  let chat: Chat, size: CGFloat
  /// what lies behind it: the badge's ring has this colour
  var ground = T.page
  var body: some View {
    let k = size >= 48 ? 1 : size >= 36 ? 0.8 : 0.66
    ChatFace(chat: chat, size: size)
      .opacity(chat.isAsleep && !chat.unread ? 0.62 : 1)
      .overlay(alignment: .bottomTrailing) { Badge(chat: chat, k: k, ground: ground).offset(x: 6 * k, y: 4 * k) }
      .accessibilityHidden(true)
  }
}

private struct Badge: View {
  let chat: Chat, k: CGFloat, ground: Color
  var body: some View {
    if chat.needsYou { mark("hand.raised.fill", T.needs, .black, 25, 13) }
    else if chat.state == .failed { mark("xmark", T.danger, .white, 23, 12) }
    else if chat.state.isWorking {
      PulseDots(Color(light: chat.tint.readable(on: .white, 3), dark: chat.tint.readable(on: RGB("#22242A"), 3)), size: 5.5 * k, gap: 3 * k, rise: 2.5 * k, seconds: 0.9).frame(height: 8 * k)
        .frame(width: 34 * k, height: 19 * k).background(T.raised, in: .capsule).ring(ground)
    }
    else if chat.unread, !chat.muted {
      Text(chat.news > 99 ? "99+" : "\(max(1, chat.news))").font(.system(size: 13 * k, weight: .bold)).monospacedDigit().foregroundStyle(.white)
        .padding(.horizontal, 6 * k).frame(minWidth: 22 * k, minHeight: 22 * k).background(T.unread, in: .capsule).fixedSize().ring(ground)
    }
  }
  private func mark(_ symbol: String, _ fill: Color, _ ink: Color, _ side: CGFloat, _ size: CGFloat) -> some View {
    Image(systemName: symbol).font(.system(size: size * k, weight: .bold)).foregroundStyle(ink).frame(width: side * k, height: side * k).background(fill, in: .circle).ring(ground)
  }
}
extension View {
  /// a gap in the ground's colour, so that a badge stands off what is under it
  func ring(_ c: Color, _ width: CGFloat = 2) -> some View { padding(width).background(c, in: .capsule).padding(-width) }
}

/// what a topic's row or chip says about itself: waits, works, failed, new
struct TopicMark: View {
  let chat: Chat
  var body: some View {
    if chat.needsYou { Icon("hand.raised.fill", 13, T.needsText) }
    else if chat.state.isWorking { PulseDots(T.ink(of: chat.face, 3), size: 5, gap: 3, rise: 2, seconds: 0.9).frame(height: 7) }
    else if chat.state == .failed { Icon("xmark.circle.fill", 13, T.dangerText) }
    else if chat.unread, !chat.muted { Circle().fill(T.accent).frame(width: 9, height: 9) }
  }
}
