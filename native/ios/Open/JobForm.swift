import OracleCore
import OracleKit
import SwiftUI

/// give an oracle something to do on its own
struct JobForm: View {
  let nav: Nav
  @State private var form: NewJobForm
  private enum Field { case title, detail }
  @FocusState private var typing: Field?
  @State private var isNew = true
  @State private var picks = false
  @Environment(\.dynamicTypeSize) private var reader
  @Environment(\.verticalSizeClass) private var height
  init(nav: Nav, from: ChatID?) { self.nav = nav; _form = State(initialValue: NewJobForm(nav.store, for: from)) }
  var body: some View {
    if form.workers.isEmpty {
      FormFrame(nav: nav, title: L("ยังไม่มีใครรับงานได้", "Nobody can take tasks yet"),
                words: L("งานมอบได้เฉพาะ oracle ที่อยู่ในทีม เพิ่ม oracle เข้าทีมใน purrbot ก่อน", "Only an oracle in a team can take a task. Add one to a team in purrbot first.")) { EmptyView() }.presentationDetents([.medium])
    } else {
      FormFrame(nav: nav, title: L("มอบงานใหม่", "New task"), words: L("oracle ไปทำเอง เสร็จแล้วผลอยู่ในหน้า “งาน”", "The oracle does it on its own; the result shows under Tasks."),
                main: form.worker == nil ? Say.noWorker : L("มอบงาน", "Give the task"), can: form.worker == nil || form.canMake, busy: form.busy, problem: form.problem,
                action: form.worker == nil ? choose : make) {
        Labelled(label: L("ให้ใครทำ", "Who does it")) { Box { worker } }
        Labelled(label: L("ให้ทำอะไร", "What to do")) { GrowField(L("เช่น ตรวจว่าไฟล์สำรองเปิดได้จริง", "For example: check that the backups open"), text: $form.title, lines: 1...3).focused($typing, equals: .title) }
        Labelled(label: L("รายละเอียด", "Details"), note: L("ไม่ใส่ก็ได้", "optional")) { GrowField(L("อยากได้ผลแบบไหน ห้ามแตะอะไร", "What a good result is, and what to leave alone"), text: $form.detail, lines: 3...8).focused($typing, equals: .detail) }
        let more = form.run ? L("ปิดไว้ถ้าอยากกดเริ่มเอง", "Turn off to start it yourself later") : L("จะรออยู่ในรายการจนกว่าคุณกดเริ่ม", "It waits on the list until you start it")
        Box { SwitchRow(label: L("เริ่มทำทันที", "Start right away"), symbol: "bolt", more: more, isOn: $form.run) }
      }
      // what to do is the one thing that has to be written. Not where a keyboard would leave no room for the rest
      .onAppear { if isNew { isNew = false; typing = height != .compact && !reader.isAccessibilitySize ? .title : nil } }
    }
  }
  /// the list of all who could; with nobody picked yet the button at the foot leads there too. The keyboard goes first: iOS would
  /// bring it back with this page and leave that button under it
  private func choose() {
    typing = nil
    picks = true
  }
  private var worker: some View {
    Button(action: choose) {
      HStack(spacing: 12) {
        if let c = form.worker.flatMap({ nav.store.chat($0) }) {
          ChatFace(chat: c, size: 44)
          VStack(alignment: .leading, spacing: 0) { Txt(c.name, .name, T.text).lines(1); if let a = c.about { Txt(a, .about, T.text3).lines(1) } }
        } else {
          // one came from a chat that cannot take a task: nobody is picked for them, because the work may begin at once
          Icon("person.fill", 18, T.text3).frame(width: 44, height: 44).background(T.ink(0.07), in: .rect(cornerRadius: 44 * Face.soft, style: .continuous))
          VStack(alignment: .leading, spacing: 0) { Txt(Say.noWorker, .name, T.text); Txt(Say.whoCan, .about, T.text3) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        // with very large letters the name needs the room
        if form.workers.count > 1 { if form.worker != nil, !reader.isAccessibilitySize { Txt(L("เปลี่ยน", "Change"), .preview, T.accentText).fixedSize() }; Icon("chevron.right", 12, T.text3, .semibold) }
      }.padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 60)
    }.buttonStyle(PressStyle(radius: 0)).disabled(form.workers.count < 2).navigationDestination(isPresented: $picks) { WorkerList(nav: nav, form: form) }
  }
  /// done: the page with the tasks
  private func make() { form.make { TaskPlace.shared.show(nil, nav) } }
}

private struct WorkerList: View {
  let nav: Nav, form: NewJobForm
  @State private var words = ""
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    let found = PickRow.match(form.workers, words)
    ScrollView {
      if found.isEmpty { Txt(L("ไม่พบใครชื่อนี้", "Nobody by that name"), .preview, T.text3).padding(.top, 48) }
      else { Box { ForEach(found) { c in PickRow(chat: c, team: Who.team(c, nav.store), on: form.worker == c.id, many: false) { form.worker = c.id; dismiss() } } }.page() }
    }
    .background(T.page).searchable(text: $words, placement: .navigationBarDrawer(displayMode: .always), prompt: L("ชื่อ หรือเรื่องที่ถนัด", "A name, or what it is good at"))
    .navigationTitle(L("ให้ใครทำ", "Who does it")).navigationBarTitleDisplayMode(.inline)
  }
}

/// someone to pick: the whole row is the switch
struct PickRow: View {
  let chat: Chat
  /// where people of several teams stand together
  var team: String?
  let on: Bool
  /// one of many (a tick) or exactly one
  var many = true
  let action: () -> Void
  var body: some View {
    let line = [team ?? "", chat.about ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    Button(action: action) {
      HStack(spacing: 12) {
        ChatFace(chat: chat, size: 40)
        VStack(alignment: .leading, spacing: 0) { Txt(chat.name, .body.weight(.medium), T.text).lines(1); if !line.isEmpty { Txt(line, .about, T.text3).lines(1) } }
        Spacer(minLength: 4)
        if many || on { Icon(on ? "checkmark.circle.fill" : "circle", 22, on ? T.text : T.text3, .regular) }
      }.padding(.horizontal, 14).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 60)
    }.buttonStyle(PressStyle(radius: 0)).accessibilityAddTraits(on ? .isSelected : [])
  }
  static func match(_ all: [Chat], _ words: String) -> [Chat] {
    let w = words.trimmingCharacters(in: .whitespaces)
    return w.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(w) || ($0.about ?? "").localizedCaseInsensitiveContains(w) }
  }
}
