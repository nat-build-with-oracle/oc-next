import OracleCore
import OracleKit
import SwiftUI

/// on which computer, with whom sitting beside it, which oracle, and what it shall do first
struct NewSession: View {
  let desk: Desk
  @Bindable var o: Opener
  @Environment(\.isNarrow) private var narrow
  @FocusState private var focus: Field?
  enum Field { case search, words }
  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 52).dragsWindow()
      ScrollViewReader { to in ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          Txt(L("เปิด session ใหม่", "New session"), .title, T.text).headText().accessibilityAddTraits(.isHeader)
          part(L("เครื่องไหน", "On which computer")) { machines }
          if let m = o.at, m.crews.count > 1 { part(L("ทีมไหน", "In which team")) { crews(m) } }
          part(L("oracle ตัวไหน", "Which oracle")) { oracle }.id("who")
          if o.ways.count > 1 { part(L("ใช้อะไรรัน", "What runs it")) { ways } }
          part(L("งานแรก (ไม่ใส่ก็ได้)", "Its first task (you may leave it empty)")) { words }
        }.disabled(isFixed).opacity(isFixed ? 0.45 : 1).padding(.horizontal, narrow ? 20 : 40).padding(.top, 8).padding(.bottom, 24).frame(maxWidth: 900, alignment: .leading).frame(maxWidth: .infinity).thinScrollers()
      }.scrollBounceBehavior(.basedOnSize)
        // (on a phone the keyboard takes the half of the page in which the names stand)
        .onChange(of: focus) { if focus == .search, narrow, Hand.hasTouch { Task { try? await Task.sleep(for: .seconds(0.4)); withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { to.scrollTo("who", anchor: .top) } } } }
      }
      foot
    }.background(T.page)
      .onAppear { if Hand.hasKeys { focus = .search } }
      .background { Button("") { if !o.isBusy { o.leave() } }.keyboardShortcut(.cancelAction).buttonStyle(.plain).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
  }
  /// what was chosen stands still while it is done, and while something asks for an answer
  private var isFixed: Bool { switch o.step { case .choosing, .failed: false; default: true } }
  private func part(_ title: String, @ViewBuilder _ it: () -> some View) -> some View { VStack(alignment: .leading, spacing: 10) { Txt(title, .body, T.text2); it() } }

  private var machines: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
      ForEach(o.choices) { m in
        let on = o.machine == m.id, works = m.sessions.count(.works)
        Choice(on: on, .rect(cornerRadius: 14, style: .continuous)) { o.pick(machine: m.id) } label: {
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) { Txt(m.id, .machine, T.text).lineLimit(1); Spacer(minLength: 0); Image(systemName: m.symbol).font(.system(size: 18)).foregroundStyle(on ? T.accentText : T.text2) }
            Txt(m.sessions.count == 1 ? "1 session" : L("\(m.sessions.count) session", "\(m.sessions.count) sessions"), .small, T.text2)
            Txt(works == 0 ? L("ไม่มีใครทำงานอยู่", "nobody works") : L("กำลังทำ \(works)", "\(works) working"), .small, on ? T.accentText : T.text2).lineLimit(1)
          }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
  }
  private func crews(_ m: Machine) -> some View {
    FlowRow(spacing: 8) {
      ForEach(m.crews) { c in
        let called = desk.called(c)
        Choice(on: o.crew == c.id, Capsule(style: .circular)) { o.pick(crew: c.id) } label: {
          HStack(spacing: 6) { Txt(called.name, .row, T.text); if let u = called.user { Txt(u, .small, T.text2) }; Txt("\(c.sessions.count)", .small, T.text2).monospacedDigit() }.padding(.horizontal, 14).frame(height: 38)
        }.accessibilityLabel([called.name, called.user ?? "", "\(c.sessions.count) session"].filter { !$0.isEmpty }.joined(separator: " "))
      }
    }
  }

  private var ways: some View {
    VStack(alignment: .leading, spacing: 10) {
      FlowRow(spacing: 8) {
        ForEach(o.ways) { w in
          Choice(on: o.way == w, Capsule(style: .circular)) { o.pick(way: w.id) } label: { Txt(w.name, .row, T.text).padding(.horizontal, 14).frame(height: 38) }
        }
      }
      if let s = Say.about(o.way) { Txt(s, .small, T.text2).fixedSize(horizontal: false, vertical: true) }
    }
  }

  // ── the oracle: found by a few letters, and then it stands there alone ──
  @ViewBuilder private var oracle: some View {
    if let f = o.folder {
      HStack(spacing: 12) {
        FaceView(desk.face(f), size: 36)
        VStack(alignment: .leading, spacing: 0) { Txt(f.name, .crew, T.text).lineLimit(1); Txt(f.soul, .small, T.text2).lineLimit(1).truncationMode(.middle) }
        Spacer(minLength: 8)
        if o.already(f) > 0 { Txt(already(f), .small, T.text2).fixedSize() }
        Button(L("เปลี่ยน", "Change")) { o.folder = nil; focus = .search }.buttonStyle(Pill(height: 30))
      }.padding(.horizontal, 16).frame(minHeight: 58).background(T.card, in: .rect(cornerRadius: 14, style: .continuous))
    } else {
      let a = o.to?.account, all = o.found
      VStack(spacing: 0) {
        HStack(spacing: 9) {
          Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(T.text2)
          TextField(L("ค้นชื่อ oracle หรือโฟลเดอร์", "Find an oracle or a folder"), text: $o.search).textFieldStyle(.plain).font(Role.row.weight(.regular).font).focused($focus, equals: .search).onSubmit { if let f = all.first { choose(f) } }
        }.padding(.horizontal, 16).frame(height: 46)
        Rectangle().fill(T.line).frame(height: 1)
        if let a, let why = o.troubles[a] { line(why, T.danger) }
        else if a.map({ o.folders[$0] == nil }) ?? true { line(L("กำลังดูว่ามีใครบ้าง", "Looking who is there"), T.text2) }
        else if all.isEmpty { line(o.search.isEmpty ? L("ไม่มีโฟลเดอร์ของ oracle บนเครื่องนี้", "No oracle has a folder on this computer") : L("ไม่มีชื่อนี้บนเครื่องนี้", "Nobody of this name on this computer"), T.text2) }
        else {
          ScrollView { LazyVStack(spacing: 0) { ForEach(all) { row($0) } }.padding(6).thinScrollers() }.frame(height: min(CGFloat(all.count) * Hand.row + 12, Hand.row * 5 + 12))
        }
      }.background(T.card, in: .rect(cornerRadius: 14, style: .continuous))
    }
  }
  private func line(_ s: String, _ ink: Color) -> some View { Txt(s, .small, ink).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 14) }
  private func choose(_ f: Folder) { o.folder = f; focus = .words }
  private func row(_ f: Folder) -> some View {
    Hover("folder:" + f.path) { over in
      Button { choose(f) } label: {
        HStack(spacing: 10) {
          FaceView(desk.face(f), size: 26)
          Txt(f.name, .row, T.text).lineLimit(1).layoutPriority(1)
          Txt(f.soul, .small, T.text2).lineLimit(1).truncationMode(.middle)
          Spacer(minLength: 8)
          if o.already(f) > 0 { Txt(already(f), .small, T.text2).fixedSize() }
        }.padding(.horizontal, 10).frame(minHeight: Hand.row).background(T.ink(over ? 0.06 : 0), in: .rect(cornerRadius: 9, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand()
    }
  }
  private func already(_ f: Folder) -> String { let n = o.already(f); return L("เปิดอยู่แล้ว \(n)", "\(n) open there") }

  private var words: some View {
    TextField(L("บอกว่าให้เริ่มจากอะไร", "Tell it what to begin with"), text: $o.words, axis: .vertical).textFieldStyle(.plain).font(Role.row.weight(.regular).font).lineLimit(3...8).focused($focus, equals: .words)
      .padding(.horizontal, 16).padding(.vertical, 13).background(T.card, in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle()).onTapGesture { focus = .words }
  }

  // ── the foot: what is going on, and what one can do about it ──
  @ViewBuilder private var foot: some View {
    VStack(spacing: 0) {
      Rectangle().fill(T.line).frame(height: 1)
      Group {
        switch o.step {
        case .choosing: HStack(spacing: 8) { Spacer(minLength: 0); cancel; go }
        case .failed(let why): HStack(spacing: 8) { Txt(why, .body, T.danger).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 12); cancel; go }
        case .opening: busy(L("กำลังเปิดบน \(o.machine ?? "")", "Opening it on \(o.machine ?? "")"))
        case .saying: busy(L("เปิดแล้ว กำลังส่งงานแรก", "It is open. Sending its first task"))
        case .trust(let r):
          let name = r.way == nil ? "Claude" : r.kind.name
          ask(L("\(name) ยังไม่เคยเปิดโฟลเดอร์นี้ เชื่อไฟล์ในนี้ไหม", "\(name) was never in this folder. Do you trust the files in it?"), L("ไฟล์ในโฟลเดอร์นี้สั่งให้โปรแกรมทำงานได้เองโดยไม่ถาม", "Files in it can make programs run without asking."), o.folder?.path) {
            Button(L("ไม่เชื่อ ปิดทิ้ง", "No, close it")) { o.drop(r) }.buttonStyle(Pill())
            Button(L("เชื่อ เปิดต่อ", "Yes, go on")) { o.trust(r) }.buttonStyle(Pill(kind: .primary))
          }
        // (what it asks before anything else, about its hooks or an update, is answered here. Nobody has to walk to its terminal)
        case .asks(let r, let screen) where r.kind.question(on: screen) != nil:
          if let q = r.kind.question(on: screen) {
            VStack(alignment: .leading, spacing: 12) {
              head(L("\(r.kind.name) ถามก่อนเริ่ม", "\(r.kind.name) asks something first"), (q.question ?? []).joined(separator: "\n"))
              VStack(spacing: 8) { ForEach(q.options, id: \.n) { c in
                Choice(on: false, RoundedRectangle(cornerRadius: 13, style: .continuous)) { o.take(r, c.label) } label: {
                  HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Txt("\(c.n)", .small.weight(.semibold), T.text2).frame(width: 24, height: 24).background(T.ink(0.09), in: .circle)
                    VStack(alignment: .leading, spacing: 1) { Txt(c.label, .row, T.text).fixedSize(horizontal: false, vertical: true); if let sub = c.sub, !sub.isEmpty { Txt(sub, .small, T.text2).fixedSize(horizontal: false, vertical: true) } }
                    Spacer(minLength: 0)
                  }.padding(.horizontal, 10).padding(.vertical, 9).frame(minHeight: 44)
                }
              } }
              HStack { Spacer(minLength: 0); Button(L("ปิดทิ้ง", "Close it")) { o.drop(r) }.buttonStyle(Pill(kind: .plain)) }
            }
          }
        case .asks(let r, let screen):
          ask(L("เปิดแล้ว แต่ยังไม่พร้อมคุย", "It is open, but not ready to talk"), L("ไปดูที่เทอร์มินัล \(r.session) บน \(o.machine ?? "") แล้วกดดูอีกครั้ง", "See to it in the terminal \(r.session) on \(o.machine ?? ""), then look again."), screen.split(separator: "\n").filter { !$0.allSatisfy { " ─━".contains($0) } }.suffix(8).joined(separator: "\n")) {
            Button(L("ปิดทิ้ง", "Close it")) { o.drop(r) }.buttonStyle(Pill())
            Button(L("ดูอีกครั้ง", "Look again")) { o.again(r) }.buttonStyle(Pill(kind: .primary))
          }
        case .half(_, let why):
          ask(L("เปิดแล้ว แต่ยังไม่ได้ส่งงานแรก", "It is open, but its first task was not sent"), why, nil) { Button(L("กลับหน้ารวม", "Back to all")) { o.leave() }.buttonStyle(Pill(kind: .primary)) }
        }
      }.padding(.horizontal, narrow ? 20 : 40).padding(.vertical, 16).frame(maxWidth: 900).frame(maxWidth: .infinity)
    }
  }
  private var cancel: some View { Button(L("ยกเลิก", "Cancel")) { o.leave() }.buttonStyle(Pill(kind: .plain)) }
  private var go: some View { Button(o.machine.map { L("เปิดบน \($0)", "Open on \($0)") } ?? L("เปิด", "Open")) { o.open() }.buttonStyle(Pill(kind: .primary)).keyboardShortcut(.return, modifiers: .command).disabled(!o.canOpen).help("⌘↩") }
  private func busy(_ s: String) -> some View { HStack(spacing: 10) { SpinArc(T.accent, width: 2).frame(width: 14, height: 14); Txt(s, .body, T.text); Spacer(minLength: 0) }.frame(minHeight: 40).accessibilityElement(children: .combine) }
  private func head(_ title: String, _ more: String) -> some View {
    HStack(alignment: .top, spacing: 14) {
      Image(systemName: "exclamationmark.shield").font(.system(size: 22)).foregroundStyle(T.needsText).frame(width: 28).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 3) { Txt(title, .crew, T.text).fixedSize(horizontal: false, vertical: true); Txt(more, .body, T.text2).fixedSize(horizontal: false, vertical: true) }
    }
  }
  private func ask(_ title: String, _ more: String, _ mono: String?, @ViewBuilder _ buttons: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      head(title, more)
      if let mono, !mono.isEmpty { Txt(mono, .mono, T.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(T.card, in: .rect(cornerRadius: 10, style: .continuous)) }
      HStack(spacing: 8) { Spacer(minLength: 0); buttons() }
    }
  }
}

/// one of several, with a ring when it is the one
private struct Choice<Label: View>: View {
  let on: Bool, shape: AnyInsettableShape, action: () -> Void
  @ViewBuilder let label: () -> Label
  @State private var over = false
  init(on: Bool, _ shape: some InsettableShape, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) { self.on = on; self.shape = AnyInsettableShape(shape); self.action = action; self.label = label }
  var body: some View {
    Button(action: action) {
      label().background(on ? T.picked : T.card, in: shape).overlay(shape.fill(T.ink(over && !on ? 0.05 : 0))).overlay(shape.strokeBorder(on ? T.accent : .clear, lineWidth: 2)).contentShape(shape)
    }.buttonStyle(.plain).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over).accessibilityAddTraits(on ? .isSelected : [])
  }
}
private struct AnyInsettableShape: InsettableShape {
  private let draw: @Sendable (CGRect) -> Path
  private var by: CGFloat = 0
  init(_ s: some InsettableShape) { draw = { s.path(in: $0) } }
  func path(in r: CGRect) -> Path { draw(r.insetBy(dx: by, dy: by)) }
  func inset(by n: CGFloat) -> AnyInsettableShape { var s = self; s.by += n; return s }
}
