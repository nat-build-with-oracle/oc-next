import LocalAuthentication
import OracleCore
import OracleKit
import SwiftUI

/// An app waits for a yes, and it can be said here: the Mac tells what it asks for, a finger or a face signs the answer in this device's chip, and the Mac looks at the signature. The first time
/// the Mac has to allow the device: six figures stand on both screens. What only the Mac can say yes to, or a Mac that knows none of this, is told as before (ElsewhereCard)
struct YesCard: View {
  let desk: Desk
  enum Step: Equatable { case asking, first, code(String), offer, signing, done, mac(Bool), no(String) }
  @State private var step = Step.asking
  @State private var offer: PluginOffer?
  @State private var granted: Set<Want> = []
  private var kind: LABiometryType { YesKey.kind ?? .faceID }
  private var finger: String { kind == .touchID ? "Touch ID" : kind == .opticID ? "Optic ID" : "Face ID" }
  private var sign: String { kind == .touchID ? "touchid" : kind == .opticID ? "opticid" : "faceid" }
  private var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

  var body: some View {
    let p = desk.shelf.elsewhere.flatMap(desk.pack), waits = p?.plugin.map { $0.state != .on || $0.next != nil } ?? false
    ZStack {
      if let p, !waits || isMac { ElsewhereCard(desk: desk) }
      else if let p {
        Veil { if step != .signing { close() } }
        ViewThatFits(in: .vertical) { card(p); ScrollView { card(p) }.scrollBounceBehavior(.basedOnSize) }
          .frame(maxWidth: 460).background(T.float, in: .rect(cornerRadius: 28, style: .continuous)).clipShape(.rect(cornerRadius: 28, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 1))
          .padding(20).transition(.scale(scale: 0.94).combined(with: .opacity)).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
      }
    }.moves(.easeOut(duration: 0.18), p?.id).moves(.easeOut(duration: 0.18), "\(step)")
      .onChange(of: desk.shelf.elsewhere) { _, now in (offer, granted, step) = (nil, [], .asking); if now != nil, waits { Task { await asks() } } }
      // (while the figures stand there the person is at the Mac)
      .task(id: step) { if case .code = step { await waitsForMac() } else if step == .done { try? await Task.sleep(for: .seconds(1.3)); if !Task.isCancelled { close() } } }
  }
  private var isMac: Bool { if case .mac = step { true } else { false } }
  private func close() { desk.shelf.elsewhere = nil }

  private func card(_ p: Pack) -> some View {
    let s = p.plugin, by = desk.soul(s?.maker)?.name
    return VStack(spacing: 0) {
      PackIcon(p.symbol, p.colour, size: 76, state: step == .done ? .on : .waits, corner: desk.corner(p), ground: T.float)
      Txt(p.name, .title, T.text).multilineTextAlignment(.center).padding(.top, 12)
      Txt(p.about, .body, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
      Txt([by.map { L("จาก \($0)", "from \($0)") }, (offer?.number ?? s?.next ?? s?.version).map { L("รุ่น \($0)", "version \($0)") }].compactMap { $0 }.joined(separator: " · "), .small, T.text2).padding(.top, 8)
      inner(p).padding(.top, 18)
    }.padding(24).frame(maxWidth: .infinity)
  }
  @ViewBuilder private func inner(_ p: Pack) -> some View {
    switch step {
    case .asking: SpinArc(T.text2, width: 2).frame(width: 22, height: 22).padding(.vertical, 20)
    case .first:
      line(sign, L("ผูก \(device) เครื่องนี้กับ \(desk.home) ครั้งเดียว", "Connect this \(device), only once"), L("ครั้งนี้ต้องกดยืนยันที่ \(desk.home) หลังจากนั้นเปิดใช้แอปได้จากที่นี่ด้วย \(finger)", "Press Allow on \(desk.home) this one time. After that you activate apps right here with \(finger)"))
      buttons(L("ไว้ก่อน", "Not now")) { Button(L("ผูกเครื่องนี้", "Connect it")) { Task { await binds() } }.buttonStyle(Pill(kind: .primary, height: 48)) }
    case .code(let c):
      Txt(L("ที่ \(desk.home) มีการ์ดขึ้นมา เลขตรงกันแล้วกด อนุญาต", "A card is on \(desk.home). Press Allow there if the figures are the same"), .row, T.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      Text(c).font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(T.text).padding(.vertical, 16).accessibilityLabel(c.map(String.init).joined(separator: " "))
      HStack(spacing: 9) { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(L("รอ \(desk.home)", "Waiting for \(desk.home)"), .small, T.text2) }
      buttons(L("ยกเลิก", "Cancel")) { EmptyView() }
    case .offer, .signing:
      if let o = offer { asked(o) }
      buttons(L("ไว้ก่อน", "Not now")) { Button { Task { await says(p) } } label: { HStack(spacing: 8) { Image(systemName: sign); Text(words) } }.buttonStyle(Pill(kind: .primary, height: 48)) }.disabled(step == .signing)
    case .done: line("checkmark.circle.fill", L("เปิดใช้แล้ว", "It is on"), L("ดูได้ที่หน้านี้", "It stands on this page now"), T.done).padding(.bottom, 8)
    case .no(let why): line("exclamationmark.circle", L("ยังไม่ได้เปิดใช้", "Nothing was activated"), why, T.needsText); buttons(L("ปิด", "Close")) { Button(L("ลองใหม่", "Try again")) { step = .asking; Task { await asks() } }.buttonStyle(Pill(kind: .primary, height: 48)) }
    case .mac: EmptyView()
    }
  }
  private var words: String {
    let n = granted.count, all = offer?.asks.count ?? 0
    return L("เปิดใช้", "Activate") + (all == 0 ? "" : n == 0 ? L(" โดยไม่อนุญาตอะไร", ", allow nothing") : n == all ? L(" และอนุญาตที่ขอ", ", allow it") : L(" และอนุญาต \(n) จาก \(all)", ", allow \(n) of \(all)"))
  }
  private func buttons<V: View>(_ away: String, @ViewBuilder _ then: () -> V) -> some View {
    HStack(spacing: 10) { Button(away, action: close).buttonStyle(Pill(height: 48)).keyboardShortcut(.cancelAction); then() }.padding(.top, 20)
  }
  private func line(_ symbol: String, _ a: String, _ b: String, _ ink: Color = T.text) -> some View {
    HStack(alignment: .top, spacing: 13) {
      Image(systemName: symbol).font(.system(size: 21, weight: .medium)).foregroundStyle(ink).frame(width: 26).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) { Txt(a, .row, T.text).fixedSize(horizontal: false, vertical: true); Txt(b, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
      Spacer(minLength: 0)
    }.padding(.horizontal, 14).padding(.vertical, 11)
  }
  private func asked(_ o: PluginOffer) -> some View {
    VStack(spacing: 0) {
      ForEach(o.asks) { a in
        Toggle(isOn: Binding(get: { granted.contains(a.want) }, set: { if $0 { granted.insert(a.want) } else { granted.remove(a.want) } })) {
          VStack(alignment: .leading, spacing: 2) { Txt(a.words, .row, T.text).fixedSize(horizontal: false, vertical: true); Txt(a.reason, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
        }.tint(T.accent).padding(.horizontal, 14).padding(.vertical, 11)
        Rectangle().fill(T.ink(0.08)).frame(height: 1)
      }
      if !o.tools.isEmpty { line("wrench.and.screwdriver", L("ที่ agent เรียกได้", "What agents can call"), o.tools.map { "\($0.name): \($0.about)" }.joined(separator: "\n")); Rectangle().fill(T.ink(0.08)).frame(height: 1) }
      line("lock", o.asks.isEmpty ? L("มันไม่แตะอะไรของคุณ", "It reaches nothing of yours") : L("นอกจากนี้มันไม่แตะอะไรของคุณ", "Beyond that it reaches nothing of yours"), L("ไม่เห็นไฟล์ เครือข่าย แชท หรือคีย์ของคุณ", "It sees no files, no network, no chats, no keys"), T.done)
    }.background(T.well, in: .rect(cornerRadius: 16, style: .continuous))
  }

  // ── with the Mac ──
  private struct Said: Decodable { var error: String? }
  private enum Heard<V> { case it(V), no(FarNo?), nobody }
  private func ask<V: Decodable>(_ q: PluginAsk, _ kind: V.Type) async -> Heard<V> {
    var q = q
    q.lang = Prefs.shared.lang.rawValue
    guard let d = await desk.shelf.ask(q) else { return .nobody }
    if let e = (try? JSONDecoder().decode(Said.self, from: d))?.error { return .no(FarNo(rawValue: e)) }
    return (try? JSONDecoder().decode(V.self, from: d)).map(Heard.it) ?? .no(nil)
  }
  private func asks() async {
    guard let id = desk.shelf.elsewhere else { return }
    guard YesKey.kind != nil else { step = .mac(true); return }
    guard FarMark.shared.isBound, let hand = YesKey.id else { step = .first; return }
    var q = PluginAsk(do: "offer", id: id); q.hand = hand
    let r = await ask(q, PluginOffer.self)
    guard desk.shelf.elsewhere == id else { return }
    switch r {
    case .it(let o): (offer, granted, step) = (o, Set(o.asks.filter(\.isOn).map(\.want)), .offer)
    case .no(.stranger): FarMark.shared.isBound = false; step = .first
    case .no(.mac): step = .mac(true)
    case .no(let n): step = .no(told(n))
    case .nobody: step = .mac(false)
    }
  }
  private func binds() async {
    do {
      var q = PluginAsk(do: "bind"); (q.key, q.name) = (try YesKey.open(), UIDevice.current.name)
      switch await ask(q, FarBound.self) {
      case .it(let b): if b.state == .yes { bound() } else if let w = b.word, let k = q.key { step = .code(FarYes.code(w, k)) } else { step = .no(told(nil)) }
      case .no(let n): step = .no(told(n))
      case .nobody: step = .no(L("\(desk.home) ไม่ตอบ หรือ Oracle One ที่นั่นยังเป็นรุ่นเก่า", "\(desk.home) does not answer, or its Oracle One is older"))
      }
    } catch { step = .no(told(error)) }
  }
  private func waitsForMac() async {
    var q = PluginAsk(do: "bound"); q.hand = YesKey.id
    while !Task.isCancelled {
      try? await Task.sleep(for: .seconds(1.2))
      guard !Task.isCancelled, desk.shelf.elsewhere != nil else { return }
      if case .it(let b) = await ask(q, FarBound.self), !Task.isCancelled { if b.state == .yes { return bound() } else if b.state == .no { step = .no(told(.refused)); return } }
    }
  }
  private func bound() { FarMark.shared.isBound = true; step = .asking; Task { await asks() } }
  private func says(_ p: Pack) async {
    guard let o = offer, step == .offer else { return }
    step = .signing
    let all = granted.sorted()
    do {
      var q = PluginAsk(do: "say", id: o.id)
      (q.hand, q.hash, q.granted, q.word) = (YesKey.id, o.hash, all, o.word)
      q.sign = try await YesKey.sign(FarYes.said(o.word, o.id, o.hash, all), why: L("เปิดใช้ \(p.name) บน \(desk.home)", "Activate \(p.name) on \(desk.home)"))
      switch await ask(q, Fine.self) {
      case .it: step = .done; await desk.shelf.look()
      case .no(.stranger): FarMark.shared.isBound = false; step = .no(told(.stranger))
      case .no(let n): step = .no(told(n))
      case .nobody: step = .no(L("\(desk.home) ไม่ตอบ ดูที่หน้าแอปว่าเปิดแล้วหรือยัง", "\(desk.home) does not answer. Look in Apps whether it is on"))
      }
    } catch YesKey.No.cancelled { step = .offer } catch { step = .no(told(error)) }
  }
  private struct Fine: Decodable { var ok: Bool }
  private func told(_ e: Error) -> String {
    switch e as? YesKey.No {
    case .nothingHere: L("เปิด \(finger) ในการตั้งค่าของ \(device) ก่อน", "Turn \(finger) on in the settings of this \(device) first")
    case .locked: L("สแกนพลาดหลายครั้ง ล็อกหน้าจอแล้วปลดด้วยรหัสก่อน", "Too many tries. Lock the \(device) and open it with its code first")
    case .gone: { YesKey.forget(); FarMark.shared.isBound = false; return L("นิ้วหรือใบหน้าในเครื่องนี้เปลี่ยนไป ต้องผูกใหม่", "The fingers or faces of this \(device) have changed. Connect it once more") }()
    case .other(let w): w
    default: e.localizedDescription
    }
  }
  private func told(_ n: FarNo?) -> String {
    switch n {
    case .late: L("นานเกินไป ลองใหม่", "That took too long. Try again")
    case .changed: L("มีรุ่นใหม่กว่าเข้ามาระหว่างนี้ ดูอีกครั้ง", "Another version has come meanwhile. Look again")
    case .nothing: L("ไม่มีอะไรรอแล้ว", "Nothing waits any more")
    case .refused: L("ที่ \(desk.home) ไม่ได้กดอนุญาต", "It was not allowed on \(desk.home)")
    case .busy: L("\(desk.home) ยังไม่รับเครื่องใหม่ รอหนึ่งนาที", "\(desk.home) takes no new device yet. Wait a minute")
    case .stranger: L("\(desk.home) ไม่รู้จักเครื่องนี้แล้ว ผูกใหม่", "\(desk.home) does not know this device any more. Connect it again")
    case .mac, nil: L("\(desk.home) ไม่รับ", "\(desk.home) said no")
    }
  }
}
