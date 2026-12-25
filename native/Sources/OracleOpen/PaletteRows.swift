import OracleCore
import OracleKit
import SwiftUI

/// the list under a search field: ⌘K and "whom to write to" draw the same rows. Keys and pointer move one chosen line.
struct PickList: View {
  let model: PaletteModel, nav: Nav
  /// said when nothing matches
  let nothing: String
  /// the chosen oracle also offers a new topic
  var offersTopic = false
  /// where the pointer was: rows that scroll under a still pointer must not take the line away from the keys
  @State private var pointer: CGPoint?

  var body: some View {
    let sections = model.sections, chosen = model.chosen
    ScrollViewReader { to in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          if sections.isEmpty {
            VStack(spacing: 4) {
              let none = model.words.isEmpty
              Txt(none ? L("ยังไม่มี oracle", "No oracles yet") : L("ไม่พบ “\(model.words)”", "Nothing for “\(model.words)”"), .cardTitle, T.text).lineLimit(1)
              Txt(none ? L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นในรายชื่อเอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in show up in the list by themselves while purrbot runs") : nothing, .preview, T.text3)
            }.frame(maxWidth: .infinity).padding(.vertical, 36)
          }
          ForEach(sections) { s in
            Txt(s.title, .section, T.text3).frame(minHeight: Self.head, alignment: .bottomLeading).padding(.horizontal, 10).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
            ForEach(s.items) { i in
              row(i, on: i.id == chosen).id(i.id).onContinuousHover(coordinateSpace: .global) { p in
                guard case .active(let at) = p, at != pointer else { return }
                if pointer != nil { model.point(at: i.id) }
                pointer = at
              }
            }
          }
        }.padding(.horizontal, 8).padding(.bottom, 8)
      }
      .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
      .onChange(of: chosen) { if let chosen { to.scrollTo(chosen) } }
    }
  }
  static let head: CGFloat = 30, line: CGFloat = 44
  /// how tall the whole list is, to make a panel that fits it
  static func height(_ s: [PaletteSection]) -> CGFloat { s.isEmpty ? 120 : s.reduce(8) { $0 + head + 2 + CGFloat($1.items.count) * line } }

  private func row(_ i: PaletteItem, on: Bool) -> some View {
    let chat = nav.store.chat(i.id)
    return HStack(spacing: 0) {
      Button { i.run() } label: {
        HStack(spacing: 10) {
          if let chat { ChatFace(chat: chat, size: 28) } else if let f = i.face { FaceView(f, size: 28, corner: Face.soft) }
          else { Image(systemName: i.symbol ?? "circle").font(.system(size: 14)).foregroundStyle(T.text2).frame(width: 28, height: 28).background(T.ink(0.06), in: .rect(cornerRadius: 28 * Face.soft, style: .continuous)) }
          Txt(i.title, Role.name.weight(.medium), T.text).lineLimit(1).layoutPriority(1)
          Txt(i.hint, .preview, chat.map { $0.needsYou && Say.line($0).text == i.hint } == true ? T.needsText : T.text3).lineLimit(1)
          Spacer(minLength: 4)
          if let k = i.keys { KeyCap(k) }
        }.padding(.horizontal, 8).frame(minHeight: Self.line).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel(i.hint.isEmpty ? i.title : "\(i.title), \(i.hint)").accessibilityAddTraits(on ? .isSelected : [])
      if offersTopic, on, chat?.kind == .oracle {
        Button(L("เรื่องใหม่", "New topic")) { nav.newTopic(with: i.id) }.buttonStyle(SoftButton(height: 24)).padding(.trailing, 8).help(L("เริ่มแชทแยกกับ \(i.title)", "Start a separate chat with \(i.title)"))
      }
    }.background(on ? T.ink(0.09) : .clear, in: .rect(cornerRadius: 10, style: .continuous))
      .contextMenu { if let chat { RowMenu(nav: nav, chat: chat) } }
  }
}
