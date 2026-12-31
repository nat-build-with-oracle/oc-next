import OracleCore
import OracleKit
import SwiftUI

/// the dialogs of this app. Root darkens the window behind them
struct SheetView: View {
  let nav: Nav, sheet: Nav.Sheet
  var body: some View {
    Group {
      switch sheet {
      case .branch(let id, let from): if let s = Here.board.souls.first(where: { $0.id == id }) { BranchSheet(nav: nav, soul: s, from: from) }
      case .close(let id): if let s = Here.board.soul(of: id), let b = Here.board.body(id) { CloseSheet(ChatRow(s, b, nav), nav) }
      default: EmptyView()
      }
    }.id(sheet).frame(maxWidth: 460).padding(20).sheetFloats().padding(20)
  }
}

/// over what a dialog is about: whose it is, and a word on what it does
private struct SheetHead: View {
  let soul: Soul, title: String, words: String
  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      FaceView(Here.face(soul), size: 36)
      VStack(alignment: .leading, spacing: 2) {
        Txt(title, Role(16, .semibold, line: 21, thai: 24), T.text).accessibilityAddTraits(.isHeader)
        Txt(words, .body, T.text2).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

/// on which computer, what it shall do, and what it is called
struct BranchSheet: View {
  let nav: Nav
  @State private var it: Branching
  @FocusState private var typing: Bool
  init(nav: Nav, soul: Soul, from: ChatID?) { self.nav = nav; _it = State(initialValue: Branching(soul, from: from, nav)) }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      SheetHead(soul: it.soul, title: L("worktree ใหม่ของ \(it.soul.name)", "New worktree of \(it.soul.name)"), words: L("โฟลเดอร์กับ branch แยกของตัวเอง และแชทใหม่ในนั้น แชทเดิมไม่ถูกแตะ", "A folder and a branch of its own, and a new chat there. The others are not touched."))
      VStack(alignment: .leading, spacing: 18) {
        if it.homes.count > 1 {
          part(L("เครื่องไหน", "On which computer")) {
            FlowRow(spacing: 6) {
              ForEach(it.homes) { h in
                let on = it.at == h.id, place = Here.home(h.body)
                Button { it.at = h.id } label: {
                  HStack(spacing: 6) { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 13)).foregroundStyle(on ? T.accentText : T.text3); Txt(place, .body.weight(.medium), T.text); Txt(h.body.hsession, .small, T.text2) }
                    .padding(.horizontal, 11).frame(height: 30).background(T.ink(on ? 0.09 : 0.04), in: .capsule).contentShape(Capsule())
                }.buttonStyle(.plain).hand().accessibilityLabel(L("บน \(place)", "On \(place)")).accessibilityAddTraits(on ? .isSelected : [])
              }
            }
          }
        }
        part(L("ให้ทำอะไรในนั้น", "What shall it do there")) {
          SheetField(plain: true) {
            TextField(L("บอกว่าให้เริ่มจากอะไร ไม่ใส่ก็ได้", "Tell it what to begin with, or nothing"), text: $it.words, axis: .vertical).textFieldStyle(.plain).font(Role.chat.font).lineLimit(3...8).focused($typing).padding(.horizontal, 12).padding(.vertical, 9).onSubmit { it.make() }
          }
        }
        part(L("ชื่อ", "Name")) {
          SheetField { KeyField(it.called.isEmpty ? "fix-gate" : it.called, text: $it.name, size: 14, color: T.text, hint: T.text2, takesFocus: false) { k in if k == .take { it.make(); return true }; if k == .escape { it.leave(); return true }; return false }.frame(height: 22) }
          Txt(it.folder ?? L("ไม่ใส่ก็ได้ จะตั้งให้เอง (ตัวอักษรอังกฤษกับตัวเลข)", "Left empty, one is made up for it. (Letters a to z and numbers)"), .small, T.text2).lineLimit(1).truncationMode(.middle)
        }
      }.disabled(it.isFixed).opacity(it.isFixed ? 0.5 : 1)
      foot
    }
    // (the field one came from gives the cursor away only once this one stands in the window)
    .task { NSApp.keyWindow?.makeFirstResponder(nil); try? await Task.sleep(for: .milliseconds(60)); typing = true }
  }
  private func part(_ title: String, @ViewBuilder _ content: () -> some View) -> some View { VStack(alignment: .leading, spacing: 7) { Txt(title, .small.weight(.semibold), T.text2); content() } }
  private var place: String { it.homes.first { $0.id == it.at }.map { Here.home($0.body) } ?? "" }
  private var cancel: some View { Button(L("ยกเลิก", "Cancel")) { it.leave() }.buttonStyle(Pill()) }
  @ViewBuilder private var foot: some View {
    switch it.step {
    case .choosing: HStack(spacing: 8) { Spacer(minLength: 0); cancel; go }
    case .failed(let why): HStack(alignment: .center, spacing: 8) { Txt(why, .body, T.danger).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 8); cancel; go }
    case .making: busy(L("กำลังสร้างบน \(place)", "Making it on \(place)"))
    case .saying: busy(L("สร้างแล้ว กำลังส่งงานแรก", "It is there. Sending its first task"))
    case .trust(let r):
      ask(L("Claude ถามว่าเชื่อไฟล์ในโฟลเดอร์นี้ไหม", "Claude asks whether you trust the files in this folder")) {
        Button(L("ไม่เชื่อ ลบทิ้ง", "No, take it away")) { it.drop(r) }.buttonStyle(Pill())
        Button(L("เชื่อ ไปต่อ", "Yes, go on")) { it.trust(r) }.buttonStyle(Pill(kind: .primary))
      }
    case .asks(let r, let screen):
      VStack(alignment: .leading, spacing: 10) {
        Txt(L("ยังเริ่มคุยไม่ได้ หน้าจอของมันบอกว่า", "It cannot begin yet. Its screen says"), .body, T.text)
        ScrollView([.horizontal, .vertical]) { Text(screen.trimmingCharacters(in: .newlines)).font(.system(size: 11, design: .monospaced)).foregroundStyle(T.text2).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10) }.frame(maxHeight: 150).background(T.ink(0.05), in: .rect(cornerRadius: 8))
        HStack(spacing: 8) { Spacer(minLength: 0); Button(L("ลบทิ้ง", "Take it away")) { it.drop(r) }.buttonStyle(Pill()); Button(L("ลองดูอีกที", "Look again")) { it.again(r) }.buttonStyle(Pill(kind: .primary)) }
      }
    case .half(let id, let why):
      ask(why) { Button(L("ไปที่แชท", "Go to the chat")) { Task { await it.arrive(id) } }.buttonStyle(Pill(kind: .primary)) }
    }
  }
  private var go: some View { Button(L("สร้าง", "Make it")) { it.make() }.buttonStyle(Pill(kind: .primary)).disabled(!it.canMake) }
  private func busy(_ words: String) -> some View { HStack(spacing: 9) { SpinArc(T.accent, width: 2).frame(width: 16, height: 16); Txt(words, .body, T.text2); Spacer(minLength: 0) }.frame(minHeight: 36) }
  private func ask(_ words: String, @ViewBuilder _ buttons: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 10) { Txt(words, .body.weight(.medium), T.text).fixedSize(horizontal: false, vertical: true); HStack(spacing: 8) { Spacer(minLength: 0); buttons() } }
  }
}

/// what is in it only, and the two ways to end it
struct CloseSheet: View {
  @State private var it: Closing
  let nav: Nav
  init(_ row: ChatRow, _ nav: Nav) { self.nav = nav; _it = State(initialValue: Closing(row, nav)) }
  var body: some View {
    let b = it.row.body, place = Here.home(b)
    VStack(alignment: .leading, spacing: 18) {
      SheetHead(soul: it.row.soul, title: L("ปิดงาน “\(Here.job(b) ?? "")”", "Close “\(Here.job(b) ?? "")”"), words: "\(it.row.soul.name) · \(place) · \(b.hsession)")
      VStack(alignment: .leading, spacing: 8) {
        let facts = it.facts
        if facts.count > 9 { ScrollView { lines(facts) }.frame(height: 230) } else { lines(facts) }
        if it.unsaved == nil, it.problem == nil { HStack(spacing: 8) { SpinArc(T.text2, width: 2).frame(width: 14, height: 14).frame(width: 18); Txt(L("กำลังดูว่ามีอะไรค้างอยู่ไหม", "Looking whether anything is left over"), .body, T.text2) } }
        if let p = it.problem { Txt(p, .body, T.danger).fixedSize(horizontal: false, vertical: true) }
        if let s = it.serves, !s.all.isEmpty {
          Txt(Resting.servers(s.all.count), .body, T.text).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
          ServerTicks(s, size: Role.body.size, text: T.text, soft: T.text2, on: T.accent) { it.tick($0) }
        }
      }
      VStack(spacing: 8) {
        if it.canFinish { way("sparkles", L("ให้มันปิดงานเอง", "Let it finish by itself"), L("มันเก็บงานที่ค้าง เขียนรายงาน แล้วเก็บกวาดโฟลเดอร์ของตัวเอง", "It saves what is left over, writes its report, and clears its folder away."), it.finish) }
        way("xmark.circle", L("ปิดตอนนี้", "Close it now"), L("ปิดแค่แชท โฟลเดอร์กับ branch ยังอยู่บน \(place)", "Only the chat goes. Its folder and its branch stay on \(place)."), it.close)
      }.disabled(it.isBusy).opacity(it.isBusy ? 0.5 : 1)
      HStack(spacing: 8) { if it.isBusy { SpinArc(T.accent, width: 2).frame(width: 16, height: 16) }; Spacer(minLength: 0); Button(L("ยกเลิก", "Cancel")) { nav.sheet = nil }.buttonStyle(Pill()) }
    }.task { await it.look() }
  }
  private func lines(_ all: [(symbol: String, words: String, isOpen: Bool)]) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(all, id: \.words) { f in
        HStack(alignment: .firstTextBaseline, spacing: 8) { Image(systemName: f.symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(f.isOpen ? T.needs : T.text2).frame(width: 18); Txt(f.words, .body, T.text).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  private func way(_ symbol: String, _ title: String, _ words: String, _ run: @escaping () -> Void) -> some View {
    Hover("way:" + symbol) { over in
      Button(action: run) {
        HStack(spacing: 12) {
          Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(T.text2).frame(width: 24)
          VStack(alignment: .leading, spacing: 1) { Txt(title, .body.weight(.semibold), T.text); Txt(words, .small, T.text2).fixedSize(horizontal: false, vertical: true) }
          Spacer(minLength: 0)
        }.padding(.horizontal, 14).padding(.vertical, 11).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(over ? 0.09 : 0.05), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel(title).accessibilityHint(words)
    }
  }
}
