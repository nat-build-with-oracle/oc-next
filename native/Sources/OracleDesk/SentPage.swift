import OracleCore
import OracleKit
import QuickLook
import SwiftUI

// The pictures, films and files one has sent, by day, each with its size, the newest first (Core: SentShelf.swift). One looks at them large, and puts them into the message that is being written: they are on the Mac already, nothing is
// sent there twice. At the foot stands how many are older than the last so many. They are the person's, so none goes by itself: a list says which, how many and how large, and only that list is deleted.

/// a field that takes what was sent before: the one of a chat, and the one of several (Both.swift)
@MainActor protocol TakesSent: AnyObject {
  var bags: [Watch.Bag] { get }
  var sentAgain: Set<String> { get }
  var focus: ComposerFocus { get }
  func attach(_ p: SentPicture, _ reach: any Reaching)
}
extension Watch: TakesSent {}

struct SentPage: View {
  let w: any TakesSent, reach: any Reaching
  @Environment(\.dismiss) private var dismiss
  @State private var shelf: SentShelf?
  @State private var trouble: String?
  @State private var chosen: [SentPicture] = []
  @State private var large: URL?
  /// which one is on its way to be looked at
  @State private var opening: String?
  /// the old ones that are shown to be deleted. nil: the page with all of them
  @State private var leaving: [SentPicture]?
  @State private var isClearing = false
  private var room: Int { max(0, 10 - w.bags.count) }
  private var days: [(day: String, all: [SentPicture])] {
    var out: [(day: String, all: [SentPicture])] = []
    for p in shelf?.all ?? [] { let d = Moment.day(Date(timeIntervalSince1970: p.at)); if out.last?.day == d { out[out.count - 1].all.append(p) } else { out.append((d, [p])) } }
    return out
  }
  var body: some View {
    VStack(spacing: 0) {
      head
      if let trouble { note(trouble, again: true) } else if let leaving { leavers(leaving) } else if let shelf { if shelf.all.isEmpty { note(L("ยังไม่มีอะไร รูปและไฟล์ที่คุณส่งให้ oracle จะอยู่ที่นี่", "Nothing yet. Pictures and files that you send to an oracle stand here."), again: false) } else { grid; foot(shelf) } } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
    }
    .background(T.page).task { await reads() }.quickLookPreview($large)
    #if os(macOS)
    .frame(width: 640, height: 620)
    #endif
  }
  private var head: some View {
    HStack(spacing: 10) {
      Txt(leaving == nil ? L("รูปและไฟล์ที่ส่ง", "Pictures and files sent") : L("ลบของเก่า", "Delete old ones"), .crew, T.text).lineLimit(1)
      Spacer(minLength: 8)
      if !chosen.isEmpty, leaving == nil {
        Button(L("แนบ \(chosen.count) รายการ", "Attach \(chosen.count)")) { for p in chosen { w.attach(p, reach) }; dismiss(); w.focus.take() }.buttonStyle(Pill(kind: .primary, height: 36))
      }
      Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).frame(width: 36, height: 36).background(T.ink(0.08), in: .circle).frame(width: 44, height: 44).contentShape(Circle()) }
        .buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).accessibilityLabel(L("ปิด", "Close"))
    }.headText().padding(.leading, 20).padding(.trailing, 12).frame(height: 60).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
  }
  private var grid: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 180), spacing: 8)], alignment: .leading, spacing: 8) {
        ForEach(days, id: \.day) { d in
          Section { ForEach(d.all) { p in Cell(p: p, on: chosen.contains(p), isOpening: opening == p.id, isFull: chosen.count >= room, look: { if p.isPicture { looks(p) } else { picks(p) } }, choose: { picks(p) }) } } header: {
            Txt(d.day, .small.weight(.semibold), T.text2).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12).accessibilityAddTraits(.isHeader)
          }
        }
      }.padding(.horizontal, 20).padding(.bottom, 20)
    }
  }
  private func foot(_ s: SentShelf) -> some View {
    HStack(spacing: 10) {
      VStack(alignment: .leading, spacing: 1) {
        Txt(Self.sum(s.all), .small, T.text2).lineLimit(1)
        if !old(s).isEmpty { Button { leaving = old(s) } label: { Txt(L("เก่า ", "Old: ") + Self.sum(old(s)) + L(" · ดูก่อนลบ", " · Look, then delete"), .small.weight(.medium), T.accentText).lineLimit(1).frame(minHeight: 32).contentShape(Rectangle()) }.buttonStyle(.plain).hand() }
      }
      Spacer(minLength: 8)
      Menu {
        ForEach(SentShelf.choices, id: \.self) { n in Button { keeps(n) } label: { if n == s.most { Label(Self.words(n), systemImage: "checkmark") } else { Text(Self.words(n)) } } }
      } label: {
        HStack(spacing: 6) { Txt(Self.words(s.most), .small.weight(.medium), T.text); Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2) }.padding(.horizontal, 14).frame(minHeight: 36).background(T.ink(0.08), in: .capsule).frame(minHeight: 44).contentShape(Rectangle())
      }.menuIndicator(.hidden).buttonStyle(.plain).hand().fixedSize().accessibilityLabel(L("เก็บเท่าไหร่: ", "How many are kept: ") + Self.words(s.most))
    }.padding(.horizontal, 20).padding(.vertical, 6).frame(minHeight: 60).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
  }
  /// Every one that would go, by its name. What is deleted is this list and nothing that became old meanwhile
  private func leavers(_ all: [SentPicture]) -> some View {
    VStack(spacing: 0) {
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(all) { p in
            HStack(spacing: 12) {
              Cell(p: p, isOpening: opening == p.id, look: { looks(p) }).frame(width: 52, height: 52)
              VStack(alignment: .leading, spacing: 1) { Txt(p.title, .body, T.text).lineLimit(1).truncationMode(.middle); Txt(Say.day(Date(timeIntervalSince1970: p.at)) + " · " + Say.size(Double(p.bytes)), .small, T.text2).lineLimit(1) }
              Spacer(minLength: 0)
            }.padding(.vertical, 6).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
          }
        }.padding(.horizontal, 20)
      }
      VStack(alignment: .leading, spacing: 10) {
        Txt(L("ลบจาก Mac แล้วเอากลับมาไม่ได้ รูปในแชทยังอยู่ แต่ oracle บน Mac นี้จะเปิดไฟล์เดิมไม่ได้แล้ว ของที่กระดานหรือข้อความที่ยังไม่ได้ส่งใช้อยู่ไม่อยู่ในรายการนี้", "They are deleted from the Mac for good. Pictures stay in their chats, but an oracle on this Mac can no longer open the file. What a canvas or a message not sent yet still uses is not in this list."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 10) {
          Button(L("ไม่ลบ", "Keep them")) { leaving = nil }.buttonStyle(Pill(height: 44))
          Spacer(minLength: 0)
          Button { clears(all) } label: { Txt(L("ลบ ", "Delete ") + Self.sum(all), .row.weight(.semibold), .white).lineLimit(1).padding(.horizontal, 18).frame(minHeight: 44).background(Color(light: "#CD2834", dark: "#CD2834"), in: .capsule).contentShape(Capsule()) }.buttonStyle(.plain).hand().disabled(isClearing).opacity(isClearing ? 0.5 : 1)
        }
      }.padding(20).overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }
    }
  }
  private static func sum(_ all: [SentPicture]) -> String { L("\(all.count) ไฟล์", all.count == 1 ? "1 file" : "\(all.count) files") + " · " + Say.size(Double(all.reduce(0) { $0 + $1.bytes })) }
  /// (nor one that lies in a field and was not sent yet)
  private func old(_ s: SentShelf) -> [SentPicture] { let again = w.sentAgain; return s.old.filter { !again.contains($0.name) } }
  private static func words(_ n: Int) -> String { n == 0 ? L("เก็บทั้งหมด", "Keep all") : L("เก็บ \(n) ไฟล์ล่าสุด", "Keep the last \(n)") }
  private func note(_ t: String, again: Bool) -> some View {
    VStack(spacing: 14) { Txt(t, .body, T.text2).multilineTextAlignment(.center); if again { Button(L("ลองอีกครั้ง", "Try again")) { Task { await reads() } }.buttonStyle(Pill(height: 40)) } }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private func reads() async { trouble = nil; do { shelf = try await reach.sentPictures() } catch { if shelf == nil { trouble = Self.why(error) } } }
  private func keeps(_ n: Int) { Task { do { let s = try await reach.keepsSent(n); shelf = s; chosen.removeAll { !s.all.contains($0) } } catch { trouble = Self.why(error) } } }
  private func picks(_ p: SentPicture) { if let i = chosen.firstIndex(of: p) { chosen.remove(at: i) } else if chosen.count < room { chosen.append(p) } }
  private func clears(_ all: [SentPicture]) {
    isClearing = true
    Task {
      do { let s = try await reach.clearsSent(all.map(\.name)); (shelf, leaving) = (s, nil); chosen.removeAll { !s.all.contains($0) } } catch { (trouble, leaving) = (Self.why(error), nil) }
      isClearing = false
    }
  }
  /// (a film is not fetched to be looked at: it may be 2 GB)
  private func looks(_ p: SentPicture) {
    guard p.isPicture else { return }
    opening = p.id
    Task {
      let u = await Boot.shared.store.shown(p.file(small: false))
      guard opening == p.id else { return }
      (opening, large) = (nil, u)
      if u == nil { trouble = Say.problem(PurrError.unreadable.message) }
    }
  }
  private static func why(_ e: Error) -> String { Say.problem((e as? PurrError)?.message ?? e.localizedDescription) }

  /// One of them: a click shows a picture large, the ring in its corner takes it along. A film or a file has a sign and its name, and a click takes it along
  private struct Cell: View {
    let p: SentPicture
    var on = false
    let isOpening: Bool
    var isFull = false
    let look: () -> Void
    /// nil: it is only shown
    var choose: (() -> Void)?
    @State private var image: PlatformImage?
    @State private var isGone = false
    var body: some View {
      let shape = RoundedRectangle(cornerRadius: 12, style: .continuous), size = Say.size(Double(p.bytes)), sign = p.isPicture ? "photo" : p.isFilm ? "film" : "doc"
      Button(action: look) {
        shape.fill(T.ink(0.06)).aspectRatio(1, contentMode: .fit)
          .overlay { if let image { Image(platform: image).resizable().interpolation(.high).scaledToFill() } else if isGone || !p.isPicture { VStack(spacing: 6) { Image(systemName: sign).font(.system(size: choose == nil ? 18 : 26)).foregroundStyle(T.text2); if choose != nil { Txt(p.title, .small, T.text2).lineLimit(1).truncationMode(.middle).padding(.horizontal, 8) } } } }
          .overlay(alignment: .bottomLeading) { if choose != nil { Txt(size, .small.weight(.medium), .white).lineLimit(1).padding(.horizontal, 7).background(.black.opacity(0.62), in: .capsule).padding(6) } }
          .overlay { if isOpening { Color.black.opacity(0.35); ProgressView().tint(.white) } }
          .clipShape(shape).overlay { shape.strokeBorder(on ? T.accent : T.ink(0.12), lineWidth: on ? 3 : 1) }.contentShape(shape)
      }.buttonStyle(.plain).hand().help(p.title).disabled(choose == nil && !p.isPicture).accessibilityLabel(p.isPicture ? L("ดูรูป \(p.title) \(size)", "Look at \(p.title), \(size)") : p.isFilm ? L("วิดีโอ \(p.title) \(size)", "Film \(p.title), \(size)") : L("ไฟล์ \(p.title) \(size)", "File \(p.title), \(size)"))
        .overlay(alignment: .topTrailing) {
          if let choose { Button(action: choose) {
            ZStack { Circle().fill(on ? T.accent : .black.opacity(0.45)); Circle().strokeBorder(.white, lineWidth: 1.5); if on { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white) } }.frame(width: 24, height: 24).padding(7).frame(width: 44, height: 44, alignment: .topTrailing).contentShape(Rectangle())
          }.buttonStyle(.plain).hand().disabled(!on && isFull).opacity(!on && isFull ? 0.4 : 1).accessibilityLabel(L("เลือก \(p.title)", "Choose \(p.title)")).accessibilityAddTraits(on ? .isSelected : []) }
        }
        .task(id: p.name) {
          guard image == nil, p.isPicture else { return }
          guard let u = await Boot.shared.store.shown(p.file(small: true)) else { if !Task.isCancelled { isGone = true }; return }
          image = await Pictures.prepare(u, max: 180)
        }
    }
  }
}
