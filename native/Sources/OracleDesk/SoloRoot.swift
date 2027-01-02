import OracleCore
import OracleKit
import SwiftUI
#if os(macOS)
import AppKit
#endif

// The window of an app for one oracle (Solo.swift): its card, as large as the window, with its places, chat, mission, canvas and screen. The list of computers, the Dock, the faces at the sides and the
// pages of Oracle Desk are not there: who wants to go to somebody else has Oracle Desk for that.

extension Desk {
  /// every place this app is about, awake or asleep
  var ownPlaces: [Session] { machines.flatMap { $0.sessions + $0.asleep }.filter { Solo.isMine(soul($0)) } }
  /// It opens by itself as soon as it is found. Nobody is moved while the place that is open is still there, or its computer only says nothing: the words in the field are meant for that one
  func keepsOwn(patient: Bool = true) {
    meets()
    let all = ownPlaces
    if let s = corner.session {
      guard !all.contains(where: { $0.id == s.id }), reach.board.accounts.contains(where: { $0.account == s.account && $0.answer == .ok && $0.quiet == nil }) else { return }
      // (a conversation begun anew, and one that wakes, are away for a moment)
      guard let g = corner.gone else { corner.gone = .now; return }
      guard g.timeIntervalSinceNow < -20 else { return }
    }
    corner.gone = nil
    let up = all.filter { !$0.isAsleep }
    guard let s = up.first ?? all.first else { return }
    // (the place of the last time may be on a computer that has not answered yet: that one is waited for a little)
    if patient, corner.session == nil, reach.board.isAsking, !up.contains(where: { lastPlace[soul($0)] == $0.spot }) { return }
    readMain(s, beside: false)
  }
  /// how many of its places wait for the person, as the number on the icon
  var ownNeeds: Int { ownPlaces.count { Mood($0) == .needs } }
}

#if os(macOS)
struct SoloRoot: View {
  let desk: Desk, reach: Reach
  var body: some View {
    ZStack {
      // (behind the card: nothing was found yet, or words go to all its places at once)
      SoloGround(desk: desk)
      SoloSplit(desk) { Corner(desk: desk) }
      SoloKeys(desk: desk)
      Idea(desk: desk)
      SlateOver(desk: desk)
      MenuLayer(desk: desk)
      SleepAlert(desk: desk)
      SproutCard(desk: desk)
      ToldBar(desk: desk)
      if desk.askedApp != nil, desk.shelf.card != nil { Veil() }
      SpeedLine().padding(.top, 8).padding(.horizontal, 90).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }.onAppear { Speed.shared.wakes() }
    .coordinateSpace(.named(Desk.space))
    .background(T.page).background { Seen { reach.every = $0 || desk.isShared ? 4 : 60; desk.isSeen = $0 } }.onChange(of: desk.isShared) { reach.every = desk.isSeen || desk.isShared ? 4 : 60 }
    .ignoresSafeArea()
    .onChange(of: reach.board.looked, initial: true) { desk.keepsOwn() }.onChange(of: reach.board.souls) { desk.keepsOwn() }
    .onChange(of: desk.ownNeeds, initial: true) { if !Boot.shared.isStage { NSApp.dockTile.badgeLabel = desk.ownNeeds > 0 ? "\(desk.ownNeeds)" : nil } }
    .task { await desk.watch() }.task { await desk.followShelf() }
    .modifier(TellsWidget(desk: desk))
    .task { try? await Task.sleep(for: .seconds(6)); desk.keepsOwn(patient: false) }
    .task { while !Task.isCancelled { if desk.isSeen { await Boot.shared.store.rereadLasts() }; try? await Task.sleep(for: .seconds(8)) } }
  }
}

/// ⌘1 to ⌘9: its places, as they stand over the chat
private struct SoloKeys: View {
  let desk: Desk
  var body: some View {
    let all = desk.corner.session.map { desk.spots(of: $0) } ?? [], rows = all.filter { !$0.isJob } + all.filter(\.isJob)
    ForEach(Array(rows.prefix(9).enumerated()), id: \.element.id) { i, p in
      Button("") { desk.read(p.session, beside: false) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command).opacity(0).accessibilityHidden(true)
    }
  }
}
#endif

/// whose app this is, while its card is not there: it is looked for, or it is nowhere
struct SoloGround: View {
  let desk: Desk
  var body: some View {
    let b = desk.reach.board, soul = b.souls.first { Solo.isMine($0.id) }, name = soul?.name ?? Solo.name ?? "", face = (soul ?? Soul(id: Solo.id ?? "", name: name, bodies: [])).face(b)
    VStack(spacing: 14) {
      if desk.corner.session == nil {
        FaceView(face, size: 132)
        Txt(name, .title, T.text).lineLimit(1)
        HStack(spacing: 8) {
          if b.isAsking { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 13, height: 13) }
          Txt(words(b.isAsking), .body, T.text2).multilineTextAlignment(.center)
        }
      }
    }.padding(40).frame(maxWidth: .infinity, maxHeight: .infinity)
    #if os(macOS)
    .overlay(alignment: .top) { Color.clear.frame(height: 46).dragsWindow() }
    #endif
  }
  private func words(_ asks: Bool) -> String {
    asks ? L("กำลังหาในทุกเครื่อง", "Looking on every computer") : L("ยังไม่ได้เปิดอยู่ที่เครื่องไหน เปิดใน herdr แล้วหน้านี้จะเจอเอง", "It is open on no computer. Open it in herdr, and this window finds it by itself.")
  }
}
