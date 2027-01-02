import OracleGlance
import SwiftUI
import WidgetKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// The widget of an oracle's own app, on the Mac and on the iPad: a program inside that app (scripts/app.sh, ios/project.yml). Whose it is stands in its bundle, as in the app's.

private let solo = Bundle.main.object(forInfoDictionaryKey: "OracleSolo") as? String ?? ""
private let called = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Oracle"

struct Moment: TimelineEntry { let date: Date, glance: GlanceNote, isEmpty: Bool, face: URL? }

struct Reader: TimelineProvider {
  private var isThai: Bool { Locale.preferredLanguages.first?.hasPrefix("th") == true }
  private func now(_ sample: Bool) -> Moment {
    let f = GlanceNote.folder(solo), g = f.flatMap(GlanceNote.read), face = f.map(GlanceNote.face)
    return Moment(date: .now, glance: g ?? .sample(called, isThai: isThai), isEmpty: g == nil && !sample, face: face)
  }
  func placeholder(in c: Context) -> Moment { now(true) }
  func getSnapshot(in c: Context, completion: @escaping (Moment) -> Void) { completion(now(c.isPreview)) }
  // (the app says when there is something new; this is for the case that it could not)
  func getTimeline(in c: Context, completion: @escaping (Timeline<Moment>) -> Void) { completion(Timeline(entries: [now(false)], policy: .after(.now + 1800))) }
}

private struct Shown: View {
  let m: Moment
  @Environment(\.widgetFamily) private var family
  @Environment(\.widgetRenderingMode) private var mode
  private var face: Image? {
    guard let p = m.face?.path else { return nil }
    #if os(macOS)
    return NSImage(contentsOfFile: p).map { Image(nsImage: $0) }
    #else
    return UIImage(contentsOfFile: p).map { Image(uiImage: $0) }
    #endif
  }
  var body: some View {
    GlanceView(m.glance, size: family == .systemSmall ? .small : family == .systemLarge ? .large : .medium, face: face, isPlain: mode != .fullColor, isEmpty: m.isEmpty).containerBackground(.background, for: .widget)
  }
}

/// (its kind never changes: a widget that somebody has put somewhere is bound to it)
struct OracleState: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "oracle.state", provider: Reader()) { Shown(m: $0) }
      .configurationDisplayName(called).description("Who waits for you, who works, and what is open. ใครรอคุณ ใครทำอยู่ และงานที่เปิดไว้").supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
  }
}
@main struct OracleWidgets: WidgetBundle { var body: some Widget { OracleState() } }
