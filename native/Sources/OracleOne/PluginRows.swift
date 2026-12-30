import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// one permission: what it means in our words, the plugin's reason as a quotation, and a switch
struct PluginWant: View {
  let want: Want, reason: String, passes: Bool
  /// in a version that waits: it asks for something the other one does not; and whether the other one may do this. nil: there is no other one
  var isNew = false, may: Bool? = nil
  @Binding var on: Bool
  var body: some View {
    Toggle(isOn: $on) {
      HStack(alignment: .top, spacing: 14) {
        Image(systemName: want.symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 24, height: 18).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) { Txt(want.words(passes: passes), .body, T.text).fixedSize(horizontal: false, vertical: true); Txt("“\(reason)”", .small, T.text2).fixedSize(horizontal: false, vertical: true)
          if isNew { Txt(L("ใหม่ในรุ่นนี้", "New in this version"), .small.weight(.semibold), T.needs) }
          if let may { Txt(may ? L("รุ่นที่คุณใช้อยู่ทำได้แล้ว", "The version you use may do this") : L("รุ่นที่คุณใช้อยู่ทำไม่ได้", "The version you use may not do this"), .small.weight(.semibold), T.text2) }
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }.toggleStyle(.switch).controlSize(.small).tint(T.accent).hand().padding(.leading, 13).padding(.trailing, 14).padding(.vertical, 9).accessibilityLabel(want.words(passes: passes)).accessibilityHint(reason)
  }
}

/// a tool with everything an agent reads of it. was: how it was in the version before, when it was another one
struct PluginToolRow: View {
  let tool: PluginTool, was: PluginTool?, isNew: Bool, isGone: Bool
  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      Txt(tool.name, Role(12.5, .medium, line: 18, thai: 20, mono: true), isGone ? T.text3 : T.text).frame(width: 88, alignment: .leading).lineLimit(1).truncationMode(.middle)
      VStack(alignment: .leading, spacing: 2) {
        if isGone { Txt(L("ไม่มีแล้วในรุ่นนี้", "Not in this version any more"), .body, T.text2) } else {
          Txt("“\(tool.about)”", .body, T.text).fixedSize(horizontal: false, vertical: true)
          if !tool.fields.isEmpty { Txt(tool.fields, .small, T.text2).fixedSize(horizontal: false, vertical: true) }
          if isNew { Txt(L("ใหม่ในรุ่นนี้", "New in this version"), .small.weight(.semibold), T.needs) }
          if let was, was != tool { Txt(L("ก่อนหน้านี้: ", "Before: ") + "“\(was.about)”" + (was.fields == tool.fields ? "" : "\n" + was.fields), .small, T.needs).fixedSize(horizontal: false, vertical: true) }
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }.padding(.horizontal, 12).padding(.vertical, 9)
  }
}
