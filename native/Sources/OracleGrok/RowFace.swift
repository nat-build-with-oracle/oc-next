import OracleCore
import OracleKit
import SwiftUI

/// a face and, on it, how its oracle is: orange ring = waits for you, red dot = failed, breathing blue dot = at work,
/// green dot = awake, faded = asleep
struct RowFace: View {
  let chat: Chat, ground: Color
  var size: CGFloat = 42
  var body: some View {
    let small = size < 34
    face.opacity(chat.state == .asleep && !chat.needsYou && chat.kind != .group ? 0.55 : 1)
      .overlay { if chat.needsYou { Circle().strokeBorder(T.needs, lineWidth: 2).padding(small ? -3 : -4) } }
      .overlay(alignment: .bottomTrailing) { StateDot(chat: chat, size: small ? 7 : 10, ground: ground).offset(x: small ? 2 : 1, y: small ? 2 : 1) }
      .help(Say.state(chat))
  }
  @ViewBuilder private var face: some View {
    if chat.kind == .group, chat.members.count > 1 { PairFace(members: chat.members, size: size, ground: ground) } else { FaceView(chat.face, size: size) }
  }
}

struct StateDot: View {
  let chat: Chat, size: CGFloat, ground: Color
  var body: some View {
    Group {
      if !chat.needsYou {
        switch chat.state {
        case .failed: Circle().fill(T.danger)
        case .working: PulseDots(T.working, size: size, count: 1)
        case .awake: Circle().fill(T.success)
        default: EmptyView()
        }
      }
    }.frame(width: size, height: size).padding(2).background { if shown { Circle().fill(ground) } }.accessibilityHidden(true)
  }
  private var shown: Bool { if chat.needsYou { return false }; switch chat.state { case .failed, .working, .awake: return true; default: return false } }
}

/// a group: two of its faces, one over the other
struct PairFace: View {
  let members: [Member], size: CGFloat, ground: Color
  var body: some View {
    let s = (size * 0.67).rounded()
    ZStack {
      FaceView(members[0].face, size: s).frame(width: size, height: size, alignment: .topLeading)
      FaceView(members[1].face, size: s).padding(2).background(ground, in: .circle).offset(x: 2, y: 2).frame(width: size, height: size, alignment: .bottomTrailing)
    }.frame(width: size, height: size)
  }
}
