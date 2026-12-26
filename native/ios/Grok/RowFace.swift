import OracleCore
import OracleKit
import SwiftUI

/// a face and how its oracle is: an amber ring = waits for you, a breathing dot = at work. What went wrong and what is new
/// say the words and the number beside it; no state is told by the face alone.
struct RowFace: View {
  let chat: Chat
  var size: CGFloat = 48
  /// in the list of all chats who sleeps is paler, unless there is something new to read, or nobody has written to him yet.
  /// Where one picks somebody it would look like "cannot be picked"
  var fades = false
  @Environment(\.ground) private var ground
  private var isPale: Bool { fades && chat.state == .asleep && chat.kind != .group && chat.last != nil && !chat.unread && !chat.needsYou }
  var body: some View {
    face.opacity(isPale ? 0.5 : 1)
      .overlay { if chat.needsYou { Circle().strokeBorder(T.needsSign, lineWidth: 2).padding(-4) } }
      .overlay(alignment: .bottomTrailing) {
        if chat.state.isWorking, !chat.needsYou {
          let dot = (size * 0.2).rounded()
          PulseDots(T.text, size: dot, count: 1).frame(width: dot, height: dot).padding(2.5).background(ground, in: .circle)
        }
      }
  }
  @ViewBuilder private var face: some View {
    if chat.kind == .group, chat.members.count > 1 { PairFace(members: chat.members, size: size) } else { FaceView(chat.face, size: size) }
  }
}

/// a group: two of its faces, one over the other
struct PairFace: View {
  let members: [Member], size: CGFloat
  @Environment(\.ground) private var ground
  var body: some View {
    let s = (size * 0.67).rounded()
    ZStack {
      FaceView(members[0].face, size: s).frame(width: size, height: size, alignment: .topLeading)
      FaceView(members[1].face, size: s).padding(2).background(ground, in: .circle).padding(-2).frame(width: size, height: size, alignment: .bottomTrailing)
    }.frame(width: size, height: size).accessibilityHidden(true)
  }
}
