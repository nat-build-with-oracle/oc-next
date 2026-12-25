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
    if chat.kind == .group { GroupFace(members: chat.members, size: size) } else { FaceView(chat.face, size: size, corner: Face.soft) }
  }
}

struct GroupFace: View {
  let members: [Member], size: CGFloat
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * Face.soft, style: .continuous).fill(T.accent.opacity(0.18))
      if members.isEmpty { Image(systemName: "number").font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(T.accentText) } else { FaceGrid(faces: members.prefix(4).map(\.face), size: size) }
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

/// the face with the one badge that matters most at its corner
struct BadgedFace: View {
  let chat: Chat, size: CGFloat
  /// what lies behind it: the badge's ring has this colour
  var ground = T.side
  var body: some View {
    ChatFace(chat: chat, size: size)
      .opacity(chat.state == .asleep && !chat.unread && chat.kind != .group ? 0.62 : 1)
      .overlay(alignment: .bottomTrailing) { Badge(chat: chat, small: size < 40, ground: ground).offset(x: 5, y: 3) }
  }
}

private struct Badge: View {
  let chat: Chat, small: Bool, ground: Color
  var body: some View {
    if chat.needsYou { mark("hand.raised.fill", T.needs, .black, 22, 11) }
    else if chat.state == .failed { mark("xmark", T.danger, .white, 20, 10) }
    else if chat.state.isWorking {
      PulseDots(Color(light: chat.tint.readable(on: .white, 3), dark: chat.tint.readable(on: RGB("#212121"), 3)), size: small ? 4 : 5, gap: 2.5, rise: 2, seconds: 0.9).frame(height: small ? 6 : 7)
        .frame(width: small ? 24 : 30, height: small ? 13 : 16).background(T.raised, in: .capsule).ring(ground).help(Say.state(chat))
    }
    else if chat.unread, !chat.muted {
      Text(chat.news > 99 ? "99+" : "\(max(1, chat.news))").font(.system(size: 11, weight: .bold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18).background(T.unread, in: .capsule).fixedSize().ring(ground)
        .accessibilityLabel(L("\(chat.news) ข้อความใหม่", "\(chat.news) new"))
    }
  }
  private func mark(_ symbol: String, _ fill: Color, _ ink: Color, _ side: CGFloat, _ size: CGFloat) -> some View {
    let k: CGFloat = small ? 0.75 : 1
    return Image(systemName: symbol).font(.system(size: size * k, weight: .bold)).foregroundStyle(ink).frame(width: side * k, height: side * k).background(fill, in: .circle).ring(ground)
  }
}
private extension View { func ring(_ c: Color) -> some View { padding(2).background(c, in: .capsule).padding(-2) } }
