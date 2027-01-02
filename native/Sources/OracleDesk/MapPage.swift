import OracleCore
import OracleKit
import SwiftUI

// The memory of an oracle as a night sky (OracleCore/Reach/HomeMap.swift): each note is a star, and who means nearly the same stands nearby. A question lights the stars that answer it, and the oracle's kitten runs
// to the nearest one. Nothing moves by itself: the sky is drawn when somebody moves it, and the kitten sits still as soon as it is there.

struct MapPage: View {
  let desk: Desk, w: Watch, s: Session, name: String, opens: (HomePaper) -> Void
  @State private var size = CGSize.zero
  /// how large, and what stands in the middle
  @State private var zoom: CGFloat = 1
  @State private var mid = CGPoint.zero
  @State private var from: (zoom: CGFloat, mid: CGPoint)?
  @State private var words = ""
  @State private var isLooking = false
  @State private var trouble: String?
  /// the notes that answer, the best one first; and which one the kitten sits at
  @State private var hits: [Int] = []
  @State private var at: Int?
  @State private var walk: Walk?
  @State private var cheers = false
  private struct Walk { var from: CGPoint, to: CGPoint, began = Date.now, long: Double }
  private var map: HomeMap? { desk.own.map }
  private static let sky = Color(light: "#0C0F1A", dark: "#0A0C14"), ink = Color.white
  private static let kinds: [(folder: String, colour: Color)] = [("learnings", Color(hex: 0x6FD3DC)), ("retrospectives", Color(hex: 0xB79BFF)), ("inbox", Color(hex: 0xFF9C6B)), ("writing", Color(hex: 0xF3CF6B)), ("", Color(hex: 0x8FA3C4))]
  private static func kind(_ p: String) -> Int { p.contains("/learnings/") ? 0 : p.contains("/retrospectives/") ? 1 : p.hasPrefix("inbox/") || p.hasPrefix("outbox/") ? 2 : p.hasPrefix("writing/") ? 3 : 4 }
  @MainActor private static func said(_ k: Int) -> String { switch k { case 0: L("บทเรียน", "Learnings"); case 1: L("ทบทวน", "Retros"); case 2: L("จดหมาย", "Letters"); case 3: L("งานเขียน", "Writing"); default: L("อื่น ๆ", "Other") } }

  var body: some View {
    ZStack {
      Self.sky
      if let m = map, !m.papers.isEmpty {
        sky(m)
        kitten(m)
        VStack(spacing: 10) { ask; if let trouble { Txt(trouble, .small, .white).padding(.horizontal, 14).frame(height: 32).background(.black.opacity(0.6), in: .capsule) }; Spacer(minLength: 0); foot(m) }.padding(14)
      } else if let m = map, !m.isThere { said("sparkles", L("แผนที่ต้องใช้โมเดลบน Mac ติดตั้ง Ollama และ embeddinggemma ก่อน", "The map needs a model on the Mac: Ollama with embeddinggemma")) }
      else if let t = trouble { said("exclamationmark.triangle", t) } else { VStack(spacing: 12) { SpinArc(.white, width: 2, part: 0.7).frame(width: 20, height: 20); Txt(L("กำลังวางดาวของ \(name)", "Laying out \(name)'s stars"), .body, .white.opacity(0.75)) } }
    }
    .clipShape(.rect(cornerRadius: 24, style: .continuous)).padding(.horizontal, 14).padding(.bottom, 12).environment(\.colorScheme, .dark)
    .onGeometryChange(for: CGSize.self) { CGSize(width: max(1, $0.size.width - 28), height: max(1, $0.size.height - 12)) } action: { size = $0 }
    .task(id: s.id) { _ = KittenWalk.isHere; await follows() }
    .onChange(of: w.mapAsk, initial: true) { if let q = w.mapAsk, map != nil { w.mapAsk = nil; words = q; look() } }.onChange(of: map == nil) { if let q = w.mapAsk, map != nil { w.mapAsk = nil; words = q; look() } }
  }
  /// until all is read: the sky fills while one looks at it
  private func follows() async {
    while !Task.isCancelled {
      if desk.isSeen { do { let m = try await desk.reach.homeMap(s.id); if Task.isCancelled { return }; took(m); trouble = nil; if !m.isThere || m.read >= m.all { return } } catch { if Task.isCancelled { return }; trouble = Say.problem(error.localizedDescription) } }
      try? await Task.sleep(for: .seconds(trouble == nil ? 5 : 20))
    }
  }
  private func took(_ m: HomeMap) {
    guard m != map else { return }
    // (it is another sheet, and the same notes stand elsewhere on it)
    if let old = map, old.papers.count != m.papers.count { let ids = Dictionary(m.papers.enumerated().map { ($1.path, $0) }) { a, _ in a }; hits = hits.compactMap { old.papers.indices.contains($0) ? ids[old.papers[$0].path] : nil }; at = at.flatMap { old.papers.indices.contains($0) ? ids[old.papers[$0].path] : nil } }
    desk.own.map = m
  }

  // ── where things stand ──
  private var unit: CGFloat { min(size.width, size.height) * 0.44 * zoom }
  private func place(_ p: [Double]) -> CGPoint { CGPoint(x: size.width / 2 + (p[0] - mid.x) * unit * wide, y: size.height / 2 + (p[1] - mid.y) * unit * tall) }
  /// the sheet is a square, the window is not
  private var wide: CGFloat { max(1, min(1.7, size.width / max(1, size.height))) }
  private var tall: CGFloat { max(1, min(1.7, size.height / max(1, size.width))) }

  private func sky(_ m: HomeMap) -> some View {
    let lit = Set(hits)
    return Canvas { c, box in
      let r = min(4.5, 1.25 * sqrt(zoom) + 0.35), view = CGRect(origin: .zero, size: box).insetBy(dx: -8, dy: -8)
      var all = [Path](repeating: Path(), count: Self.kinds.count)
      for (i, p) in m.papers.enumerated() where m.spots.indices.contains(i) && !lit.contains(i) { let q = place(m.spots[i]); if view.contains(q) { all[Self.kind(p.path)].addEllipse(in: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r)) } }
      for (k, p) in all.enumerated() { c.fill(p, with: .color(Self.kinds[k].colour.opacity(lit.isEmpty ? 0.8 : 0.28))) }
      for g in m.regions { let t = c.resolve(Text(g.words).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(lit.isEmpty ? 0.85 : 0.4))), z = t.measure(in: box), q = place([g.x, g.y]); c.fill(Path(roundedRect: CGRect(x: q.x - z.width / 2 - 7, y: q.y - z.height / 2 - 3, width: z.width + 14, height: z.height + 6), cornerRadius: 9), with: .color(Self.sky.opacity(0.72))); c.draw(t, at: q) }
      for (n, i) in hits.enumerated().reversed() where m.spots.indices.contains(i) {
        let q = place(m.spots[i]), big: CGFloat = i == at ? 7 : max(3.5, 6 - CGFloat(n) * 0.25), glow = big * 4
        c.fill(Path(ellipseIn: CGRect(x: q.x - glow, y: q.y - glow, width: 2 * glow, height: 2 * glow)), with: .radialGradient(Gradient(colors: [Self.kinds[Self.kind(m.papers[i].path)].colour.opacity(0.55), .clear]), center: q, startRadius: 0, endRadius: glow))
        c.fill(Path(ellipseIn: CGRect(x: q.x - big, y: q.y - big, width: 2 * big, height: 2 * big)), with: .color(.white))
      }
    }
    .contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance: 4).onChanged { d in let b = from ?? (zoom, mid); from = b; walk = nil; mid = CGPoint(x: clamp(b.mid.x - d.translation.width / (unit * wide)), y: clamp(b.mid.y - d.translation.height / (unit * tall))) }.onEnded { _ in from = nil })
    .simultaneousGesture(MagnifyGesture().onChanged { g in let b = from ?? (zoom, mid); from = b; walk = nil; zoom = min(14, max(0.8, b.zoom * g.magnification)) }.onEnded { _ in from = nil })
    .onTapGesture { q in
      // (a finger is wider than a star: the nearest one within its reach)
      let reach: CGFloat = Hand.hasTouch ? 24 : 14, near = m.spots.enumerated().map { (i, p) in let a = place(p); return (i, hypot(a.x - q.x, a.y - q.y)) }.min { $0.1 < $1.1 }
      if let near, near.1 < reach { goes(near.0, m) } else { withAnimation(.easeOut(duration: 0.15)) { at = nil } }
    }
    .accessibilityElement().accessibilityLabel(L("แผนที่ความจำ \(m.papers.count) โน้ต", "A map of \(m.papers.count) notes")).accessibilityHint(L("ถามด้านบนเพื่อหาโน้ต", "Ask above to find a note"))
  }
  private func clamp(_ x: CGFloat) -> CGFloat { min(1.2, max(-1.2, x)) }

  // ── its kitten ──
  @ViewBuilder private func kitten(_ m: HomeMap) -> some View {
    let colour = desk.face(s).color, tall: CGFloat = 76
    if let i = at, m.spots.indices.contains(i) {
      let home = place(m.spots[i])
      if let k = walk {
        TimelineView(.animation) { t in
          let p = min(1, max(0, t.date.timeIntervalSince(k.began) / k.long)), e = p * p * (3 - 2 * p), q = CGPoint(x: k.from.x + (k.to.x - k.from.x) * e, y: k.from.y + (k.to.y - k.from.y) * e), f = Kittens.frames("walk", colour, isLeft: k.to.x < k.from.x)
          figure(f.isEmpty ? Kittens.picture("idle", colour) : f[Int(t.date.timeIntervalSince(k.began) * 12) % f.count], tall).position(x: q.x, y: q.y - tall * 0.48)
        }.allowsHitTesting(false)
      } else { figure(Kittens.picture(isLooking ? "thinks" : cheers ? "cheers" : "idle", colour), tall).position(x: home.x, y: home.y - tall * 0.48).allowsHitTesting(false) }
    } else if hits.isEmpty { figure(Kittens.picture(isLooking ? "thinks" : rests, colour), tall).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, 22).padding(.bottom, 58).allowsHitTesting(false) }
  }
  /// while nothing is asked it does what its oracle does
  private var rests: String { if s.isAsleep { return "sleeps" }; return switch Mood(s) { case .needs: "calls"; case .works: "works"; case .done: "cheers"; case .free: "idle" } }
  @ViewBuilder private func figure(_ i: CGImage?, _ tall: CGFloat) -> some View { if let i { Image(decorative: i, scale: 1).resizable().scaledToFit().frame(height: tall).accessibilityHidden(true) } }
  /// It runs there; the note is told of as soon as it has come
  private func goes(_ i: Int, _ m: HomeMap) {
    let to = place(m.spots[i]), was = walk == nil ? at.flatMap { m.spots.indices.contains($0) ? place(m.spots[$0]) : nil } : walk?.to, from = was ?? CGPoint(x: size.width - 60, y: size.height - 70), far = hypot(to.x - from.x, to.y - from.y)
    at = i; cheers = false
    guard !Motion.isLess, far > 30 else { walk = nil; return }
    let k = Walk(from: from, to: to, long: min(1.1, max(0.35, far / 620))); walk = k
    Task { try? await Task.sleep(for: .seconds(k.long)); guard walk?.began == k.began else { return }; walk = nil; cheers = hits.first == i; try? await Task.sleep(for: .seconds(1.6)); if at == i { cheers = false } }
  }

  // ── asking ──
  private var ask: some View {
    HStack(spacing: 8) {
      Image(systemName: "sparkle.magnifyingglass").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.7))
      TextField("", text: $words, prompt: Text(L("ถามความจำของ \(name) แล้วแหมวจะวิ่งไปหา", "Ask \(name)'s memory: the kitten runs to it")).foregroundStyle(.white.opacity(0.55))).textFieldStyle(.plain).font(Role.body.font).foregroundStyle(.white).submitLabel(.search).onSubmit(look)
      if isLooking { SpinArc(.white, width: 1.5, part: 0.7).frame(width: 15, height: 15) } else if !hits.isEmpty { Button { (hits, at, words) = ([], nil, ""); home() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(.white.opacity(0.6)).frame(width: 30, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ล้าง", "Clear")) }
    }.padding(.horizontal, 16).frame(height: Hand.hasTouch ? 46 : 38).background(.black.opacity(0.55), in: .capsule).overlay(PillRim(Color.white.opacity(0.18), lineWidth: 1).allowsHitTesting(false)).frame(maxWidth: 560)
  }
  private func home() { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { (zoom, mid) = (1, .zero) } }
  private func look() {
    let q = words.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !q.isEmpty, !isLooking else { return }
    isLooking = true; trouble = nil
    Task {
      async let near = try? desk.reach.homeMean(s.id, q)
      let exact = (try? await desk.reach.homeSeek(s.id, q)) ?? [], all = HomeMeant.blend(exact, await near?.papers ?? [])
      isLooking = false
      guard let m = map else { return }
      let ids = Dictionary(m.papers.enumerated().map { ($1.path, $0) }) { a, _ in a }
      hits = Array(all.compactMap { ids[$0.path] }.prefix(12))
      guard let first = hits.first else { trouble = L("ไม่เจอเรื่องนี้", "Nothing says that"); at = nil; return }
      home(); goes(first, m)
    }
  }

  // ── what the kitten sits at ──
  private func foot(_ m: HomeMap) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      if let i = at, m.papers.indices.contains(i), walk == nil {
        let p = m.papers[i], n = hits.firstIndex(of: i)
        HStack(spacing: 12) {
          Circle().fill(Self.kinds[Self.kind(p.path)].colour).frame(width: 9, height: 9)
          VStack(alignment: .leading, spacing: 1) { Txt(p.title, .row.weight(.semibold), .white).lineLimit(2); Txt([p.folder ?? Self.said(Self.kind(p.path)), Desk.ago(p.at)].joined(separator: " · "), .small, .white.opacity(0.65)).lineLimit(1) }
          Spacer(minLength: 6)
          if let n, hits.count > 1 { Button { goes(hits[(n + 1) % hits.count], m) } label: { Text(L("ถัดไป \(n + 1)/\(hits.count)", "Next \(n + 1)/\(hits.count)")).font(Role.small.weight(.semibold).font).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 13).frame(height: Hand.hasTouch ? 40 : 30).background(.white.opacity(0.14), in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand() }
          Button { opens(p) } label: { Text(L("อ่าน", "Read")).font(Role.small.weight(.semibold).font).foregroundStyle(.black).padding(.horizontal, 16).frame(height: Hand.hasTouch ? 40 : 30).background(.white, in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand()
        }.padding(.leading, 16).padding(.trailing, 10).padding(.vertical, 10).background(.black.opacity(0.66), in: .rect(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 1).allowsHitTesting(false)).transition(.opacity)
      }
      HStack(spacing: 14) {
        let there = Set(m.papers.lazy.map { Self.kind($0.path) })
        ForEach(0..<Self.kinds.count, id: \.self) { k in if there.contains(k) { HStack(spacing: 5) { Circle().fill(Self.kinds[k].colour).frame(width: 7, height: 7); Txt(Self.said(k), .small, .white.opacity(0.7)) }.fixedSize() } }
        Spacer(minLength: 0)
        Txt(m.read < m.all ? L("อ่านแล้ว \(m.read.formatted()) จาก \(m.all.formatted())", "\(m.read.formatted()) of \(m.all.formatted()) read") : L("\(m.papers.count.formatted()) โน้ต", "\(m.papers.count.formatted()) notes"), .small, .white.opacity(0.7)).monospacedDigit().lineLimit(1)
      }
    }
  }
  private func said(_ symbol: String, _ t: String) -> some View { VStack(spacing: 10) { Image(systemName: symbol).font(.system(size: 26, weight: .medium)).foregroundStyle(.white.opacity(0.7)); Txt(t, .body, .white.opacity(0.8)).multilineTextAlignment(.center) }.padding(30) }
}
private extension Color { init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) } }
