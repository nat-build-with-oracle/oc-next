#if os(iOS)
import OracleCore
import OracleKit
import SwiftUI

// The empty field is held, and what one wants most often there comes up over it, round, as the satellites of a face do: the last picture of the screen, a new state of the mission, a worktree
// for what one writes next, a picture on the canvas; and Paste, when there is something to paste. The finger goes on to one and lets go, or lets go at once and taps. (Somebody who has begun to write keeps what iPadOS does with a hold.)

extension Watch {
  /// the last picture of the screen goes into the message that is being written, and the cursor waits behind it. Nothing is sent
  func takesLastShot(_ reach: any Reaching) {
    let of = session?.id
    Task {
      guard await LastShot.allow() else { tells(L("แอปยังไม่ได้รับอนุญาตให้ดูรูป เปิดได้ที่ Settings > Apps > Oracle Desk > Photos", "This app may not see your photos yet. Settings > Apps > Oracle Desk > Photos")); return }
      guard let f = await LastShot.file() else { tells(L("ไม่พบภาพแคปหน้าจอ", "There is no picture of the screen")); return }
      // (somebody else is open by now: it is not for them)
      guard session?.id == of else { return }
      attach(f.lastPathComponent, f, reach) { f }
      focus.take()
    }
  }
}

extension Both {
  /// the same, for the field of several
  func takesLastShot(_ reach: any Reaching) {
    Task {
      guard await LastShot.allow() else { problem = L("แอปยังไม่ได้รับอนุญาตให้ดูรูป เปิดได้ที่ Settings > Apps > Oracle Desk > Photos", "This app may not see your photos yet. Settings > Apps > Oracle Desk > Photos"); return }
      guard let f = await LastShot.file() else { problem = L("ไม่พบภาพแคปหน้าจอ", "There is no picture of the screen"); return }
      attach(f.lastPathComponent, f, reach) { f }
      focus.take()
    }
  }
}

/// over the field of one chat; and over the one of several, where nothing is asked of all of them by one touch: there it is the picture and Paste
struct FieldMoons: ViewModifier {
  let desk: Desk
  private let one: (w: Watch, s: Session)?, b: Both?, focus: ComposerFocus, draft: String, id: String, mayOpen: Bool
  init(desk: Desk, w: Watch, s: Session) { (self.desk, one, b, focus, draft, id, mayOpen) = (desk, (w, s), nil, w.focus, w.draft, s.id, w.asks == nil) }
  init(desk: Desk, b: Both, isOpen: Bool) { (self.desk, one, self.b, focus, draft, id, mayOpen) = (desk, nil, b, b.focus, b.draft, "", isOpen) }
  private enum Kind: String, CaseIterable { case shot, mission, tree, canvas, paste }
  @State private var isOpen = false
  @State private var over: Kind?
  @State private var places: [Kind: CGRect] = [:]
  @State private var look: UIImage?
  /// (a worktree only where there is a repository to branch from)
  private var known: [Kind] { one.map { o in Kind.allCases.filter { $0 != .tree || desk.splitsFrom(o.s) != nil } } ?? [.shot, .paste] }
  private var kinds: [Kind] { known.filter { $0 != .paste || UIPasteboard.general.hasStrings || UIPasteboard.general.hasImages } }
  func body(content: Content) -> some View {
    content.overlay(alignment: .top) {
      if isOpen {
        ZStack(alignment: .bottom) {
          LinearGradient(stops: [.init(color: T.float.opacity(0), location: 0), .init(color: T.float.opacity(0.94), location: 0.5), .init(color: T.float, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: 230).allowsHitTesting(false).transition(.opacity)
          Color.clear.contentShape(Rectangle()).frame(height: 3000).onTapGesture { close() }.accessibilityHidden(true)
          HStack(alignment: .bottom, spacing: kinds.count > 4 ? 0 : 12) { ForEach(Array(kinds.enumerated()), id: \.element) { i, k in moon(k, i) } }
            .padding(.bottom, 14).transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
        }.frame(height: 1, alignment: .bottom)
      }
    }
    .onAppear { focus.held = held }.onChange(of: id) { close(); focus.held = held }.onChange(of: draft) { if isOpen { close() } }.onDisappear { focus.held = nil }
    .sensoryFeedback(.selection, trigger: over) { _, new in new != nil }.sensoryFeedback(.impact(weight: .medium), trigger: isOpen) { _, new in new }
    .accessibilityActions { if mayOpen { ForEach(known, id: \.self) { k in Button(words(k).full) { takes(k) } } } }
  }
  private func held(_ state: UIGestureRecognizer.State, _ p: CGPoint) {
    switch state {
    case .began:
      guard mayOpen else { return }
      (over, look) = (nil, nil)
      withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.28)) { isOpen = true }
      Task { look = await LastShot.look() }
    case .changed:
      let now = places.first { $0.value.insetBy(dx: -8, dy: -10).contains(p) }?.key
      if over != now { over = now }
    case .ended: if let k = over { takes(k) }
    default: close()
    }
  }
  private func close() { over = nil; withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { isOpen = false } }
  private func words(_ k: Kind) -> (short: String, full: String, symbol: String) {
    switch k {
    case .shot: (L("แคปล่าสุด", "Last shot"), L("แนบภาพแคปหน้าจอล่าสุด", "Attach the last picture of the screen"), "camera.viewfinder")
    case .mission: (L("ภารกิจ", "Mission"), L("ขออัปเดตภารกิจ", "Ask for the state of its mission"), "flag.fill")
    case .tree: ("Worktree", L("ให้ทำใน worktree ใหม่", "Have it done in a new worktree"), "arrow.triangle.branch")
    case .canvas: (L("กระดาน", "Canvas"), L("ขออัปเดตภาพบนกระดาน", "Ask for a new picture on its canvas"), Level.canvas.symbol)
    case .paste: (L("วาง", "Paste"), L("วาง", "Paste"), "doc.on.clipboard")
    }
  }
  private func moon(_ k: Kind, _ i: Int) -> some View {
    let t = words(k), on = over == k, last = kinds.count - 1, lift = CGFloat(min(i, last - i)) * 16, isDim = one?.s.isAsleep == true && (k == .mission || k == .canvas)
    return Button { takes(k) } label: {
      VStack(spacing: 6) {
        ZStack {
          Circle().fill(on ? T.text : T.float)
          if k == .shot, let look { Image(uiImage: look).resizable().scaledToFill().frame(width: 52, height: 52).clipShape(.circle) } else { Image(systemName: t.symbol).font(.system(size: 21, weight: .medium)).foregroundStyle(on ? T.onText : T.text) }
          Circle().strokeBorder(on ? T.text : T.ink(0.2), lineWidth: on ? 3 : 1)
        }.frame(width: 58, height: 58).shadow(color: .black.opacity(0.4), radius: 14, y: 6)
        Text(t.short).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).lineLimit(1).fixedSize().padding(.horizontal, 9).frame(height: 24).background(T.float.opacity(0.95), in: .capsule)
      }.scaleEffect(on ? 1.12 : 1).frame(width: 74).contentShape(Rectangle())
    }.buttonStyle(.plain).disabled(isDim).opacity(isDim ? 0.4 : 1).padding(.bottom, lift).accessibilityLabel(t.full)
      .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { places[k] = $0 }.animation(.easeOut(duration: 0.12), value: on)
  }
  private func takes(_ k: Kind) {
    close()
    if let b { if k == .shot { b.takesLastShot(desk.reach) } else { b.focus.pastes() }; return }
    guard let (w, s) = one else { return }
    switch k {
    case .shot:
      w.takesLastShot(desk.reach)
    case .mission: if !s.isAsleep { desk.asksForMission(s, w, isNew: desk.mission(of: s) == nil) }
    // (what one writes next begins it. Nothing has been begun yet)
    case .tree: w.toChat(); w.turn(all: false); w.isApart = true; w.focus.call()
    case .canvas: if !s.isAsleep { w.toChat(); w.says(Watch.canvasAsk(L("งานของคุณตอนนี้ทำถึงไหนแล้ว", "where your work stands now"), s), desk.reach) }
    case .paste: w.focus.pastes()
    }
  }
}
#endif
