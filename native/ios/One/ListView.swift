import OracleCore
import OracleKit
import SwiftUI

/// Whom one can talk to: what waits, then a tree of oracles and the computers they are on, or the chats of lately and every oracle by name. What
/// a line says is what a tap opens
struct ListView: View {
  @Bindable var nav: Nav
  /// of all oracles only those at work
  @State private var busy = false
  @FocusState private var searches: Bool
  var body: some View {
    let o = ListOrder(nav), working = o.all.filter { s in s.bodies.contains { $0.status == "working" && (nav.team == nil || $0.host == nav.team) } }
    List {
      Group {
        if let t = LineTrouble.now(nav.store), !nav.saysTrouble { TroubleCard(trouble: t).padding(.horizontal, 16).padding(.vertical, 8) }
        if let found = o.found {
          ForEach(found) { ChatRowView(nav: nav, row: $0) }
          if found.isEmpty { Nothing("magnifyingglass", L("ไม่พบ “\(nav.words)”", "Nothing for “\(nav.words)”"), L("ลองชื่อ oracle ชื่อเครื่อง หรือเรื่องที่คุย พิมพ์หลายคำต่อกันได้", "Try a name, a computer or a subject, or several of them together")).padding(.top, 40) }
        } else { all(o, working) }
        Color.clear.frame(height: 12).accessibilityHidden(true)
      }.readingWidth(640).listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
    .listStyle(.plain).environment(\.defaultMinListRowHeight, 0).scrollContentBackground(.hidden).background(T.side).mark(.list)
    .refreshable { await nav.store.refresh() }
    .scrollDismissesKeyboard(.immediately).scrollEdgeEffectStyle(.soft, for: .all)
    .safeAreaBar(edge: .top, spacing: 0) { HostChips(nav: nav) }
    .navigationTitle(nav.isSplit ? "" : L("แชท", "Chats")).toolbarTitleDisplayMode(.inlineLarge)
    // beside a chat it always stands there: iPadOS 26 hides one that may hide, and at some starts it never shows it
    .searchable(text: $nav.words, placement: nav.isSplit ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: L("ชื่อ เครื่อง หรือเรื่องที่คุย", "Name, computer, subject")).searchFocused($searches)
    .onChange(of: nav.palette) { if nav.palette { nav.palette = false; nav.listHidden = false; if !nav.isSplit { nav.isInChat = false }; searches = true } }
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        if Sister.desk.canOpen { Button("Oracle Desk", systemImage: Sister.deskSymbol) { Sister.desk.open() }.tint(T.text) }
        Button(nav.asTree ? L("แสดงเป็นรายชื่อ", "Show as a list") : L("แสดงเป็นต้นไม้ แยกตามเครื่อง", "Show as a tree, by computer"), systemImage: nav.asTree ? "list.bullet.indent" : "list.bullet") { withAnimation { nav.asTree.toggle() } }.tint(T.text)
        Button(nav.showsJobs ? L("ซ่อนงานแยก (worktree)", "Hide side jobs (worktrees)") : L("แสดงงานแยก (worktree)", "Show side jobs (worktrees)"), systemImage: "arrow.triangle.branch") { withAnimation { nav.showsJobs.toggle() } }.tint(nav.showsJobs ? T.accentText : T.text)
        Button(L("ตั้งค่า", "Settings"), systemImage: "gearshape") { nav.page = .settings }.tint(T.text).mark(.settings)
      }
      if !nav.isSplit {
        ToolbarSpacer(.flexible, placement: .bottomBar)
        DefaultToolbarItem(kind: .search, placement: .bottomBar)
      }
    }
  }

  @ViewBuilder private func all(_ o: ListOrder, _ working: [Soul]) -> some View {
    let only = busy && !working.isEmpty, souls = only ? working : o.all
    part(L("รอคุณตอบ", "Waiting for you"), o.needs, T.needs)
    if !nav.asTree { part(L("คุยล่าสุด", "Recent"), o.recent, T.text2) }
    if !o.all.isEmpty {
      heading(only ? L("กำลังทำ \(working.count)", "At work \(working.count)") : L("ทั้งหมด \(o.all.count)", "All \(o.all.count)"), T.text2) {
        // while nobody works there is nothing to choose
        if !working.isEmpty { Button { withAnimation { busy.toggle() } } label: { Txt(busy ? L("ดูทั้งหมด", "Show all") : L("กำลังทำ \(working.count)", "\(working.count) at work"), .label, T.accentText).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain) }
      }
      if nav.asTree { ForEach(Spot.order(souls, nav)) { TreeOracle(nav: nav, soul: $0) } } else { ForEach(souls) { SoulLine(nav: nav, soul: $0) } }
      ListFoot()
    } else if nav.store.isListed {
      Nothing("circle.hexagongrid", nav.team.map { L("ไม่มีใครอยู่ที่ \($0)", "Nobody is at \($0)") } ?? L("ยังไม่มี oracle", "No oracles yet"), L("oracle ที่เปิดอยู่ใน herdr จะขึ้นที่นี่เอง", "Oracles that are open in herdr show up here by themselves")).padding(.top, 40)
    // (without a line the card on top says why nobody is here: nothing is on its way)
    } else if !nav.store.isOff { ListWaits() }
  }
  @ViewBuilder private func part(_ title: String, _ rows: [ChatRow], _ ink: Color) -> some View {
    if !rows.isEmpty {
      heading(title, ink) { EmptyView() }
      ForEach(rows) { ChatRowView(nav: nav, row: $0) }
    }
  }
  private func heading<V: View>(_ title: String, _ ink: Color, @ViewBuilder _ side: () -> V) -> some View {
    HStack(spacing: 8) { Txt(title, .label.weight(.semibold), ink).lineLimit(1).accessibilityAddTraits(.isHeader); Spacer(minLength: 4); side() }.padding(.horizontal, 22).frame(minHeight: 44).padding(.top, 4)
  }
}

/// only the oracles of one computer. They run off the edge where they do not fit, and a finger brings the rest
private struct HostChips: View {
  let nav: Nav
  var body: some View {
    let hosts = PlaceHost.all()
    if hosts.count > 1 {
      ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { chip(nil); ForEach(hosts) { chip($0) } }.padding(.horizontal, 16) }.scrollBounceBehavior(.basedOnSize, axes: .horizontal).padding(.vertical, 2)
    }
  }
  private func chip(_ h: PlaceHost?) -> some View {
    let on = nav.team == h?.id, words = h?.words ?? L("ทุกเครื่อง", "Every computer")
    return Button { withAnimation { nav.team = on ? nil : h?.id } } label: {
      HStack(spacing: 6) {
        if h?.lost == true { Image(systemName: "wifi.slash").sign(12) }
        Txt(h?.id ?? L("ทั้งหมด", "All"), .label.weight(on ? .semibold : .medium), on ? T.onInk : h?.lost == true ? T.text2 : T.text)
        if h?.needs == true { Circle().fill(T.needsDot).frame(width: 7, height: 7) }
      }.foregroundStyle(on ? T.onInk : T.text2).padding(.horizontal, 14).frame(minHeight: 34).background(on ? T.text : T.ink(0.07), in: .capsule).frame(minHeight: 44).contentShape(Rectangle())
    }.buttonStyle(.plain).fixedSize().accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// which version this is, and which computers do not answer
private struct ListFoot: View {
  var body: some View {
    let lost = PlaceHost.all().filter(\.lost)
    VStack(alignment: .leading, spacing: 2) {
      if !lost.isEmpty { HStack(spacing: 8) { Image(systemName: "wifi.slash").sign(12).foregroundStyle(T.needs); Txt(L("\(lost.map(\.id).joined(separator: ", ")) ไม่ตอบ", "\(lost.map(\.id).joined(separator: ", ")): no answer"), .small, T.text2) }.accessibilityElement(children: .combine) }
      if let v = AppVersion.text { Txt(v, .small, T.text2) }
    }.padding(.horizontal, 22).padding(.top, 14).frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// the list is on its way
struct ListWaits: View {
  @State private var late = false
  var body: some View {
    VStack(spacing: 0) {
      ForEach(0..<6) { i in
        HStack(spacing: 14) {
          Circle().fill(T.ink(0.07)).frame(width: 44, height: 44)
          VStack(alignment: .leading, spacing: 10) { Capsule().fill(T.ink(0.08)).frame(width: [120, 90, 140, 100, 130, 80][i], height: 13); Capsule().fill(T.ink(0.05)).frame(width: [200, 170, 210, 150, 190, 200][i], height: 11) }
          Spacer(minLength: 0)
        }.padding(.horizontal, 22).frame(minHeight: 68)
      }
    }
    // a quick answer never blinks
    .opacity(late ? 1 : 0).task { try? await Task.sleep(for: .seconds(0.3)); withAnimation { late = true } }
    .accessibilityElement().accessibilityLabel(L("กำลังดูทุกเครื่อง", "Looking at every computer"))
  }
}
