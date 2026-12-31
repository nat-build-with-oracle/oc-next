import OracleCore
import OracleKit
import SwiftUI

/// a new worktree: on which computer, what it shall do there, and what it is called
struct BranchForm: View {
  let nav: Nav
  @State private var it: Branching
  init(nav: Nav, soul: Soul, from: ChatID?) { self.nav = nav; _it = State(initialValue: Branching(soul, from: from, nav)) }
  var body: some View {
    PaperPage(L("worktree ใหม่", "New worktree")) {
      HStack(spacing: 14) {
        FaceView(Here.face(it.soul), size: 48)
        VStack(alignment: .leading, spacing: 1) {
          Txt(it.soul.name, .heading, T.text).whole().accessibilityAddTraits(.isHeader)
          Txt(L("โฟลเดอร์กับ branch แยกของตัวเอง และแชทใหม่ในนั้น แชทเดิมไม่ถูกแตะ", "A folder and a branch of its own, and a new chat there. The others are not touched."), .preview, T.text2).whole()
        }
      }.padding(.horizontal, 6)
      Group {
        if it.homes.count > 1 { PaperBlock(L("เครื่องไหน", "On which computer")) { ForEach(it.homes) { home($0) } } }
        PaperBlock(L("ให้ทำอะไรในนั้น", "What shall it do there")) { WordsField(L("บอกว่าให้เริ่มจากอะไร ไม่ใส่ก็ได้", "Tell it what to begin with, or nothing"), text: $it.words, lines: 3...8).fieldGround() }
        PaperBlock(L("ชื่อ", "Name"), note: it.folder ?? L("ไม่ใส่ก็ได้ จะตั้งให้เอง (ตัวอักษรอังกฤษกับตัวเลข)", "Left empty, one is made up for it. (Letters a to z and numbers)")) {
          WordsField(it.called.isEmpty ? "fix-gate" : it.called, text: $it.name).textInputAutocapitalization(.never).autocorrectionDisabled().fieldGround().accessibilityLabel(L("ชื่อ", "Name"))
        }
      }.disabled(it.isFixed).opacity(it.isFixed ? 0.5 : 1)
    } foot: { foot }
  }
  private func home(_ h: ChatRow) -> some View {
    let on = it.at == h.id, place = Here.home(h.body)
    return Button { it.at = h.id } label: {
      HStack(spacing: 10) {
        Txt(place, .body.weight(.medium), T.text); Txt(h.body.hsession, .preview, T.text2).lineLimit(1)
        Spacer(minLength: 8)
        if on { Image(systemName: "checkmark").sign(16, .semibold).foregroundStyle(T.accentText) }
      }.padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(Press(shape: Rectangle())).accessibilityLabel(L("บน \(place)", "On \(place)")).accessibilityAddTraits(on ? .isSelected : [])
  }
  private var place: String { it.homes.first { $0.id == it.at }.map { Here.home($0.body) } ?? "" }
  @ViewBuilder private var foot: some View {
    switch it.step {
    case .choosing: FormFoot(words: L("สร้าง", "Make it"), can: it.canMake) { it.make() }
    case .failed(let why): FormFoot(words: L("สร้าง", "Make it"), can: it.canMake, problem: why) { it.make() }
    case .making: FormFoot(words: L("กำลังสร้างบน \(place)", "Making it on \(place)"), can: true, busy: true) {}
    case .saying: FormFoot(words: L("กำลังส่งงานแรก", "Sending its first task"), can: true, busy: true) {}
    case .trust(let r):
      ask(L("Claude ถามว่าเชื่อไฟล์ในโฟลเดอร์นี้ไหม", "Claude asks whether you trust the files in this folder")) {
        Button(L("ไม่เชื่อ ลบทิ้ง", "No, take it away")) { it.drop(r) }.buttonStyle(Pill(kind: .quiet, wide: true)); Button(L("เชื่อ ไปต่อ", "Yes, go on")) { it.trust(r) }.buttonStyle(Pill(kind: .ink, wide: true))
      }
    case .asks(let r, let screen):
      ask(L("ยังเริ่มคุยไม่ได้ หน้าจอของมันบอกว่า", "It cannot begin yet. Its screen says"), screen: screen.trimmingCharacters(in: .newlines)) {
        Button(L("ลบทิ้ง", "Take it away")) { it.drop(r) }.buttonStyle(Pill(kind: .quiet, wide: true)); Button(L("ลองดูอีกที", "Look again")) { it.again(r) }.buttonStyle(Pill(kind: .ink, wide: true))
      }
    case .half(let id, let why): ask(why) { Button(L("ไปที่แชท", "Go to the chat")) { Task { await it.arrive(id) } }.buttonStyle(Pill(kind: .ink, wide: true)) }
    }
  }
  private func ask(_ words: String, screen: String? = nil, @ViewBuilder _ buttons: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Txt(words, .body.weight(.medium), T.text).whole()
      if let screen { ScrollView([.horizontal, .vertical]) { Text(screen).font(.system(size: 12, design: .monospaced)).foregroundStyle(T.text2).padding(10) }.frame(maxWidth: .infinity, maxHeight: 180, alignment: .leading).background(T.ink(0.06), in: .rect(cornerRadius: 12)) }
      HStack(spacing: 10) { buttons() }
    }.padding(14).background(T.side, in: .rect(cornerRadius: 20))
  }
}

/// the end of a worktree: what is in it only, and the two ways
struct CloseForm: View {
  @State private var it: Closing
  let nav: Nav
  init(_ row: ChatRow, _ nav: Nav) { self.nav = nav; _it = State(initialValue: Closing(row, nav)) }
  var body: some View {
    let b = it.row.body, place = Here.home(b)
    PaperPage(L("ปิดงานนี้", "Close this worktree")) {
      HStack(spacing: 14) {
        FaceView(Here.face(it.row.soul), size: 48)
        VStack(alignment: .leading, spacing: 1) { Txt(Here.job(b) ?? "", .heading, T.text).whole().accessibilityAddTraits(.isHeader); Txt("\(it.row.soul.name) · \(place) · \(b.hsession)", .preview, T.text2).whole() }
      }.padding(.horizontal, 6)
      PaperBlock {
        ForEach(it.facts, id: \.words) { f in
          HStack(alignment: .firstTextBaseline, spacing: 12) { Image(systemName: f.symbol).sign(16).foregroundStyle(f.isOpen ? T.needs : T.text2).frame(width: 24); Txt(f.words, .body, T.text).whole() }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
        }
        if it.unsaved == nil, it.problem == nil { HStack(spacing: 12) { ProgressView().frame(width: 24); Txt(L("กำลังดูว่ามีอะไรค้างอยู่ไหม", "Looking whether anything is left over"), .body, T.text2) }.padding(.horizontal, 16).frame(minHeight: 50) }
        if let p = it.problem { Txt(p, .body, T.danger).whole().padding(16) }
        if let s = it.serves, !s.all.isEmpty {
          VStack(alignment: .leading, spacing: 6) {
            Txt(Resting.servers(s.all.count), .body, T.text).whole()
            ServerTicks(s, size: Role.body.size, text: T.text, soft: T.text2, on: T.accent) { it.tick($0) }
          }.padding(16)
        }
      }
      PaperBlock {
        if it.canFinish { way("sparkles", L("ให้มันปิดงานเอง", "Let it finish by itself"), L("มันเก็บงานที่ค้าง เขียนรายงาน แล้วเก็บกวาดโฟลเดอร์ของตัวเอง", "It saves what is left over, writes its report, and clears its folder away."), it.finish) }
        way("xmark.circle", L("ปิดตอนนี้", "Close it now"), L("ปิดแค่แชท โฟลเดอร์กับ branch ยังอยู่บน \(place)", "Only the chat goes. Its folder and its branch stay on \(place)."), it.close)
      }.disabled(it.isBusy).opacity(it.isBusy ? 0.5 : 1)
      if it.isBusy { ProgressView().frame(maxWidth: .infinity) }
    }.task { await it.look() }
  }
  private func way(_ symbol: String, _ title: String, _ words: String, _ run: @escaping () -> Void) -> some View {
    Button(action: run) {
      HStack(spacing: 12) {
        Image(systemName: symbol).sign(18).foregroundStyle(T.text2).frame(width: 28)
        VStack(alignment: .leading, spacing: 2) { Txt(title, .body.weight(.semibold), T.text).whole(); Txt(words, .preview, T.text2).whole().multilineTextAlignment(.leading) }
        Spacer(minLength: 0)
      }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, minHeight: 64, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(Press(shape: Rectangle())).accessibilityLabel(title).accessibilityHint(words)
  }
}
