import Foundation
import OracleCore
import OracleKit

/// made-up canvases for made-up computers, so that there is something to see: only in a folder that is thrown away
enum DemoSlates {
  private static let names = ["posterA", "posterB", "posterC", "gate", "colours", "sun", "shopOld", "shopNew", "gauge", "map", "level", "camera", "cat"]
  @MainActor static func seed(_ f: Files) {
    #if os(iOS)
    // (a phone draws them beside its own work, and they come a moment later)
    guard Boot.shared.store.isDemo else { return }
    let th = Prefs.shared.lang == .th, to = SlatePictures.folder(f)
    Task { await Task.detached { for n in names { _ = DemoPictures.take(n, thai: th, into: to) } }.value; fill(f) }
    #else
    fill(f)
    #endif
  }
  @MainActor private static func fill(_ f: Files) {
    let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path, th = Prefs.shared.lang == .th
    // (a check that brings its own has the folder there already)
    guard Boot.shared.store.isDemo, f.folder.resolvingSymlinksInPath().path.hasPrefix(tmp), f.slates.isEmpty, !FileManager.default.fileExists(atPath: f.folder.appending(path: "canvas").path) else { return }
    let now = Note.now, minute = 60_000.0, hour = 60 * minute, day = 24 * hour
    func shot(_ name: String, _ title: String? = nil, link: String? = nil, say: String? = nil) -> SlateThing? {
      DemoPictures.take(name, thai: th, into: SlatePictures.folder(f)).map { v in var t = SlateThing(id: ""); (t.sum, t.w, t.h, t.file, t.title, t.link, t.say) = (v.sum, v.w, v.h, name + ".png", title, link, say); return t }
    }
    func row(_ id: String, _ of: String, _ ago: Double, _ title: String?, _ things: [SlateThing?], _ change: (inout SlateRow) -> Void = { _ in }) -> SlateRow {
      var r = SlateRow(id: id, of: of + "-oracle", things: things.compactMap { $0 }.enumerated().map { var t = $1; t.id = id + SlateRow.letter($0); return t }, at: now - ago)
      (r.title, r.mine) = (title, SlateMine())
      r.mine!.seen = now
      change(&r)
      return r
    }
    func words(_ s: String) -> SlateThing { var t = SlateThing(id: ""); t.words = s; return t }
    func list(_ l: [(String, Bool)]) -> SlateThing { var t = SlateThing(id: ""); t.list = l.map { SlateLine(words: $0.0, done: $0.1 ? true : nil) }; return t }
    f.slate([
      row("k3f7", "pigment", 4 * minute, L("โปสเตอร์วันเปิดสวน", "Poster for the open garden"), [shot("posterA", L("ตะวัน", "The sun")), shot("posterB", L("ใบไม้", "Leaves")), shot("posterC", L("ตัวเลข", "The nine"))]) { $0.ask = L("เอาอันไหน", "Which one?"); $0.say = L("คำเดียวกัน สามแบบ", "Same words, three looks") },
      row("m2x9", "pigment", hour, L("ประตูสวน", "The gate"), [shot("gate")]) { $0.isMine = true },
      row("c8t4", "pigment", 2 * hour, L("สีของสวน", "Colours"), [shot("colours", link: "https://pages.garden.example/colours")]),
      row("w5n2", "pigment", 2.4 * hour, L("จดไว้ก่อน", "To remember"), [words(L("ไม่ใส่รูปถ่ายในโปสเตอร์ พิมพ์ออกมาแล้วสีจะเทา", "No photo on the poster: it comes out grey in print."))]),
      row("s7h3", "pigment", day, L("แดดสัปดาห์นี้", "Sun this week"), [shot("sun", L("ปกรายงานของ Solis", "Cover for the report of Solis"))]),
      row("p6d8", "pigment", 2 * day, L("หน้าร้านบนมือถือ", "The shop on a phone"), [shot("shopOld", L("ก่อน", "before")), shot("shopNew", L("หลัง", "after"))]),
      row("g4r6", "river", 0.4 * minute, L("ไม้วัดที่ท่าน้ำ", "The gauge at the pier"), [shot("gauge", say: L("อ่านได้ 1.96 ม. ตรงกับเซนเซอร์", "It reads 1.96 m, as the sensor says"))]) { $0.isMine = true },
      row("t9b5", "river", 12 * minute, L("น้ำตอนนี้", "The water"), [shot("map", L("สะพานไม้ขึ้นเร็วสุด 26 ซม. ใน 12 ชม.", "Fastest at the wooden bridge: 26 cm in 12 h"))]) { $0.mine = nil },
      row("e2k7", "river", 3 * hour, L("สะพานไม้", "The bridge"), [shot("level")]),
      row("h5v8", "river", 5 * hour, L("ดูทุกเช้า", "Each morning"), [list([(L("อ่าน 3 สถานี", "Read 3 stations"), true), (L("เช็ดเลนส์กล้อง", "Wipe the lens"), false), (L("จดระดับสูงสุด", "Note the highest"), true)])]),
      row("y3m6", "river", day, L("กล้องริมน้ำ", "The camera"), [shot("camera")]),
      row("d7q2", "petkeeper", 9 * hour, L("แมวไปไหนมา", "Where the cat was"), [shot("cat", L("คืนนี้ไป 1.2 กม. กลับตีห้า", "1.2 km last night, back at five"))]),
    ].filter { !$0.things.isEmpty })
  }
}

#if os(macOS)
/// `desk canvas lay WIDTH…` for the check: rows come in as words, and what the rule makes of them goes out as numbers. No window, no app
enum SlateCheck {
  static func lay(_ widths: [Double]) {
    var rows: [SlateLayout.Row] = []
    while let l = readLine() {
      let p = l.split(separator: " ").map(String.init)
      guard p.count > 2 else { continue }
      rows.append(SlateLayout.Row(p.dropFirst(2).compactMap { $0.hasPrefix("b") ? Double($0.dropFirst()).map { .box(width: $0) } : Double($0).map { .picture(aspect: $0) } }, asks: p[0] == "asks", took: Int(p[1])))
    }
    for w in widths {
      for (i, l) in SlateLayout.lay(rows, width: w).lines.enumerated() {
        for p in l.pieces { print("\(Int(w)) \(i) \(String(format: "%.2f", l.height)) \(p.row) \(p.from) \(String(format: "%.2f %.2f", p.x, p.width)) " + p.sizes.map { String(format: "%.2f", $0) }.joined(separator: " ")) }
      }
    }
  }
}
#endif
