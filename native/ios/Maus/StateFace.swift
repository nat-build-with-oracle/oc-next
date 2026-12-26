import OracleCore
import OracleKit
import SwiftUI

/// A face that tells how its oracle is. The ring is the sign of this look: open and turning while an answer is being made,
/// closed when the answer is there and nobody has read it, gone once it was read. Amber with a hand: it waits for the
/// person. Paler: it sleeps. The system turns the open ring, so it costs no battery.
struct StateFace: View {
  let chat: Chat
  var size: CGFloat = 52
  /// what lies behind it shows between the face and its badge
  var ground = T.side
  /// the ring of an unread answer; not where the open chat itself is shown
  var tellsNews = true
  private enum Ring { case none, turning, closed, waits }
  private var ring: Ring { chat.needsYou ? .waits : chat.state.isWorking ? .turning : chat.unread && tellsNews ? .closed : .none }
  /// asleep, and nothing new from it: news stand out also when their oracle has gone to sleep again
  private var isPale: Bool { chat.state == .asleep && ring == .none }
  private var line: CGFloat { size >= 60 ? 3 : size >= 40 ? 2.5 : 2 }
  private var gap: CGFloat { size >= 40 ? 3 : 2 }
  private var ink: Color { ring == .waits ? T.needs : chat.muted && ring == .closed ? T.ink(0.3) : Tint.of(chat).name }
  var body: some View {
    Group {
      if chat.kind == .group { GroupFace(members: chat.members, size: size) }
      else { FaceView(chat.face, size: size).opacity(isPale ? 0.72 : 1).saturation(isPale ? 0.8 : 1) }
    }
    .overlay {
      ZStack {
        // the ring closes itself when the answer is there
        Circle().trim(from: 0, to: ring == .closed || ring == .waits ? 1 : 0.7).stroke(ink, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90)).padding(line / 2)
          .opacity(ring == .closed || ring == .waits ? 1 : 0).moves(.easeOut(duration: 0.35), ring)
        if ring == .turning { SpinArc(ink, width: line, part: 0.7, seconds: 1.6) }
      }.padding(-(gap + line))
    }
    .overlay(alignment: .bottomTrailing) { badge }
    .accessibilityHidden(true)
  }
  @ViewBuilder private var badge: some View {
    if chat.needsYou { sign("hand.raised.fill", T.needs) }
    else if chat.state == .failed { sign("exclamationmark", T.danger) }
    else if chat.state == .awake, chat.kind != .group { Circle().fill(T.success).frame(width: size * 0.21, height: size * 0.21).padding(2).background(ground, in: .circle).offset(x: 1, y: 1) }
  }
  private func sign(_ symbol: String, _ color: Color) -> some View {
    let d = max(16, size * 0.36)
    return Image(systemName: symbol).font(.system(size: d * 0.54, weight: .bold)).foregroundStyle(T.onInk).frame(width: d, height: d).background(color, in: .circle).padding(2).background(ground, in: .circle).offset(x: gap + line, y: gap + line)
  }
}

/// the faces of a group in one round nest
struct GroupFace: View {
  let members: [Member]
  var size: CGFloat = 52
  var body: some View {
    let few = Array(members.prefix(3)), s = size * (few.count > 2 ? 0.44 : 0.5)
    ZStack {
      Circle().fill(T.ink(0.09))
      if few.isEmpty { Image(systemName: "person.2.fill").font(.system(size: size * 0.38)).foregroundStyle(T.text2) }
      ForEach(Array(few.enumerated()), id: \.element.id) { i, m in FaceView(m.face, size: s).offset(place(i, of: few.count)) }
    }.frame(width: size, height: size).accessibilityHidden(true)
  }
  private func place(_ i: Int, of n: Int) -> CGSize {
    let r = size * 0.19
    switch (n, i) {
    case (1, _): return .zero
    case (2, 0): return CGSize(width: -r * 0.8, height: -r * 0.8)
    case (2, _): return CGSize(width: r * 0.8, height: r * 0.8)
    case (_, 0): return CGSize(width: 0, height: -r * 1.12)
    case (_, 1): return CGSize(width: -r * 1.16, height: r * 0.86)
    default: return CGSize(width: r * 1.16, height: r * 0.86)
    }
  }
}

/// who is inside something that is closed: a few small faces, one over the other
struct FaceRow: View {
  let faces: [Face]
  var size: CGFloat = 26
  var ground = T.side
  var most = 4
  var body: some View {
    HStack(spacing: -size * 0.3) { ForEach(Array(faces.prefix(most).enumerated()), id: \.offset) { _, f in FaceView(f, size: size).padding(1.5).background(ground, in: .circle) } }.accessibilityHidden(true)
  }
}

/// what an oracle does now, calm: a new step waits until the last one stood for a while, so a list never flickers
struct CalmStep: View {
  let words: String, role: Role, color: Color
  @State private var shown = ""
  @State private var since = Date.distantPast
  var body: some View {
    Txt(shown.isEmpty ? words : shown, role, color).task(id: words) {
      let left = 4 - Date.now.timeIntervalSince(since)
      if left > 0 { try? await Task.sleep(for: .seconds(left)) }
      guard !Task.isCancelled else { return }
      // the first words are often only "thinking": the step after them may come at once
      since = shown.isEmpty ? .distantPast : .now
      shown = words
    }
  }
}
