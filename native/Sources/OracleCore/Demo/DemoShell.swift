import Foundation

/// Made-up computers for Reach: four accounts, herdr sessions in them, and oracles that live in more than one. It answers the same scripts as
/// a real computer does, so everything above it is the real thing. Nobody here exists.
public final class DemoShell: Shell, @unchecked Sendable {
  private struct Agent { var sid: String; var at: String; var session: String; var pane: String; var name: String?; var title: String; var status: String; var cwd: String; var kind = "claude" }
  private let lock = NSLock()
  private var agents: [Agent] = []
  private var talks: [String: [String]] = [:]
  private var stamp = 1
  /// what Claude Code shows for a question with several answers, and what its keys do there
  private struct Boxes {
    var all: [String], on: Set<Int> = [], own = "", cursor = 1, said: [String]? = nil
    private var last: Int { all.count + 2 }
    mutating func press(_ keys: [String]) {
      for k in keys {
        switch k {
        case "Down": cursor = min(last, cursor + 1)
        case "Up": cursor = max(1, cursor - 1)
        case "Space" where cursor <= all.count: on.formSymmetricDifference([cursor])
        case "ctrl+u" where cursor == all.count + 1: own = ""
        case "Enter" where cursor == last: said = on.sorted().map { all[$0 - 1] } + (own.isEmpty ? [] : [own])
        case "esc": said = []
        default: break
        }
      }
    }
    /// words, and no Return after them
    mutating func write(_ s: String) { if cursor == all.count + 1 { own += s } }
    func screen(_ T: (String, String) -> String) -> String {
      func row(_ n: Int, _ s: String, _ on: Bool) -> String { "  \(cursor == n ? "❯" : " ") \(n). [\(on ? "✔" : " ")] \(s)" }
      let rows = all.enumerated().flatMap { [row($0 + 1, $1, on.contains($0 + 1)), "           " + T("หยิบได้ทันที", "at hand")] }
      return ([String(repeating: "─", count: 60), "  Ask · Bag", "", "  " + T("จะเอาอะไรไปบ้าง", "What do you take along?"), ""] + rows + [row(all.count + 1, own.isEmpty ? "Type something else" : own, !own.isEmpty), "  \(cursor == last ? "❯" : " ")    Submit", "", "  ↑/↓ to navigate · space to toggle · esc to cancel"]).joined(separator: "\n") + "\n"
    }
  }
  private var boxes: [String: Boxes] = [:]
  /// a command Claude Code is not sure of: it asks, and says no by itself when nobody has answered by then
  private var clocks: [String: Date] = [:]
  /// it asks whether it may trust a folder: two choices without a number
  private var trusts: Set<String> = []
  /// where the cursor stands in a question with one answer
  private var cursors: [String: Int] = [:]
  private func choices(_ sid: String) -> [String] { trusts.contains(sid) ? ["No, exit", "Yes, I trust this repository"] : clocks[sid] != nil ? ["Yes", "No"] : [T("เฉพาะที่แก้วันนี้", "Only today's changes"), T("ทั้งหมด", "Everything"), T("ยังไม่ส่ง", "Nothing yet")] }
  private func rows(_ sid: String) -> String { choices(sid).enumerated().map { " \($0 + 1 == cursors[sid] ?? 1 ? "❯" : " ") \($0 + 1). \($1)" }.joined(separator: "\n") }
  private func risky(_ end: Date, _ sid: String) -> String {
    let left = max(0, Int(end.timeIntervalSinceNow.rounded())), bar = String(repeating: "╌", count: 60)
    let command = (1...6).map { " │ tar -czf old-\($0).tgz records/2019-\($0) && rm -r records/2019-\($0) &&" }.joined(separator: "\n") + "\n │ echo packed"
    return "\(String(repeating: "─", count: 60))\n Bash command\n \(T("เก็บบันทึกเก่า แล้วลบต้นฉบับ", "Pack the old records, then remove them"))\n\(bar)\n\(command)\n\(bar)\n ⚠ Claude Code will automatically block this request in \(left / 60):\(String(format: "%02d", left % 60)), to avoid holding up an\n unattended session\n\n Do you want to proceed?\n\(rows(sid))\n\n Esc to cancel\n"
  }
  private func T(_ th: String, _ en: String) -> String { DemoData.T(th, en) }
  private static func sid(_ n: Int) -> String { String(format: "00000000-0000-4000-8000-%012d", n) }

  /// crowd: as many sessions as somebody has who needs Oracle Desk
  public init(english: Bool, crowd: Bool = false) {
    DemoData.english = english
    let r = "/home/kim/Code/github.com/demo-co"
    // account, herdr session, pane, title, status, folder, minutes ago, what was said (me / oracle, in turn)
    func add(_ n: Int, _ at: String, _ session: String, _ pane: String, _ title: String, _ status: String, _ cwd: String, _ ago: Double, _ said: [String], tool: (String, String)? = nil, did: [(String, String, String)] = []) {
      var said = said
      #if os(iOS)
      // (what a terminal reported looks, in a chat somebody only looks at, as if the person had typed it)
      if let i = said.firstIndex(where: { $0.hasPrefix("PANE ") }) { said.removeSubrange(i...(i + 1)) }
      #endif
      agents.append(Agent(sid: Self.sid(n), at: at, session: session, pane: pane, name: nil, title: title, status: status, cwd: cwd))
      var lines: [String] = []
      for (i, s) in said.enumerated() {
        let t = Date.now.addingTimeInterval(-60 * (ago + Double(said.count - i - 1) * 3))
        if i % 2 == 1, i == said.count - 1, let tool { lines += Self.step("\(n)-\(i)", tool.0, tool.1, t.addingTimeInterval(-50), done: status != "working") }
        if i == said.count - 1 { for (k, d) in did.enumerated() { lines += Self.step("\(n)-\(i)-\(k)", d.0, d.1, t.addingTimeInterval(Double(k - did.count) * 9), done: true, got: d.2) } }
        if !s.isEmpty { lines.append(Self.line(i % 2 == 0 ? "user" : "assistant", "\(n)-\(i)", s, t)) }
      }
      talks[Self.sid(n)] = lines
    }
    add(1, "", "home", "w1:p1", T("สรุปไฟโซลาร์รายสัปดาห์", "Weekly solar report"), "idle", "\(r)/solis-oracle", 4, [
      T("สัปดาห์นี้ผลิตไฟได้เท่าไหร่", "How much did we make this week?"),
      T("สัปดาห์นี้ผลิตได้ **186.4 kWh** มากกว่าสัปดาห์ก่อน 8%\n\n| วัน | ผลิต | ใช้ |\n|---|--:|--:|\n| จันทร์ | 28.1 | 19.4 |\n| อังคาร | 29.6 | 18.2 |\n| พุธ | 17.3 | 20.8 |\n\nวันพุธตกเพราะเมฆมากทั้งบ่าย", "We made **186.4 kWh** this week, 8% more than last week.\n\n| Day | Made | Used |\n|---|--:|--:|\n| Monday | 28.1 | 19.4 |\n| Tuesday | 29.6 | 18.2 |\n| Wednesday | 17.3 | 20.8 |\n\nWednesday was low because it was cloudy all afternoon."),
      T("เติมวันที่ขาดให้ด้วย", "Fill in the missing days too"),
      T("เสร็จแล้วครับ เติมเฉพาะวันที่ขาด ไม่เขียนทับของเดิม\n\n```python\nhave = {r.at for r in db.rows(day)}\nnew = [r for r in source.rows(day) if r.at not in have]\ndb.insert(new)\n```\n\nได้ครบ **288 แถว** แล้ว", "Done. Only the missing days were filled in, nothing was overwritten.\n\n```python\nhave = {r.at for r in db.rows(day)}\nnew = [r for r in source.rows(day) if r.at not in have]\ndb.insert(new)\n```\n\nAll **288 rows** are there now."),
      T("[garden: Homekeeper Oracle, w4:p1] ขอตัวเลขไฟของเมื่อวานด้วย จะเอาไปใส่รายงานเช้า", "[garden: Homekeeper Oracle, w4:p1] I need yesterday's numbers for the morning report."),
      T("ส่งให้ Homekeeper แล้ว: ผลิต 29.6 kWh ใช้ 18.2 kWh", "Sent to Homekeeper: 29.6 kWh made, 18.2 kWh used."),
      T("PANE w1:p3 (เทสต์รอบกลางคืน) rc=0 in 42s\n48 ผ่าน, 0 ไม่ผ่าน", "PANE w1:p3 (nightly tests) rc=0 in 42s\n48 passed, 0 failed"),
      T("เทสต์ผ่านครบ 48 ข้อ", "All 48 tests pass."),
    ])
    add(2, "kim@attic.example", "river", "w2:p1", T("คาดการณ์แดดพรุ่งนี้", "Sun forecast for tomorrow"), "working", "\(r)/solis-oracle", 1, [T("ทำพยากรณ์แดดของพรุ่งนี้หน่อย", "Make the sun forecast for tomorrow"), ""], tool: ("Bash", "bun run forecast --tomorrow"))
    add(3, "ada@garden.example", "home", "w1:p1", T("ย้ายฐานข้อมูล", "Moving the database"), "done", "\(r)/solis-oracle/wt/move-db", 190, [T("ย้ายฐานข้อมูลไปเครื่องใหม่", "Move the database to the new computer"), T("ย้ายเสร็จแล้ว ตรวจจำนวนแถวตรงกันทั้งสองฝั่ง", "It is moved. The number of rows is the same on both sides.")], did: [
      ("Read", "\(r)/solis-oracle/db/schema.sql", "create table rows (at text primary key, made real, used real);"), ("Bash", "pg_dump solis > solis.sql && wc -l solis.sql", "17520 solis.sql"),
      ("Bash", "scp solis.sql garden: && ssh garden 'psql solis < solis.sql'", "COPY 17520"), ("Edit", "\(r)/solis-oracle/config.toml", "The file has been updated."),
      ("Bash", "for h in attic garden; do ssh $h \"psql solis -c 'select count(*) from rows'\"; done", (1...14).map { "attic \($0 * 1251)  garden \($0 * 1251)" }.joined(separator: "\n")),
    ])
    add(4, "kim@attic.example", "river", "w1:p1", T("ระดับน้ำสถานีเหนือ", "Water level, north station"), "idle", "\(r)/river-oracle", 12, [T("น้ำขึ้นไหม", "Is the water rising?"), T("ขึ้น 4 ซม. ในหนึ่งชั่วโมง ยังต่ำกว่าระดับเตือน 60 ซม.", "Up 4 cm in one hour. Still 60 cm below the warning line.")])
    add(5, "", "home", "w3:p1", T("กล้องริมน้ำ", "The river camera"), "idle", "\(r)/river-oracle", 55, [T("กล้องใช้ได้หรือยัง", "Does the camera work?"), T("ใช้ได้แล้ว ส่งภาพทุก 5 นาที", "Yes, it sends a picture every 5 minutes.")])
    add(6, "ada@garden.example", "studio", "w4:p1", T("ส่งงานขึ้น GitHub", "Pushing the work"), "blocked", "\(r)/homekeeper-oracle", 2, [T("ส่งงานที่เสร็จแล้วขึ้นไปเลย", "Push what is finished"), T("พร้อมแล้ว ขอถามก่อนส่ง", "It is ready. One question before I push.")])
    add(7, "kim@attic.example", "studio", "w5:p1", T("แบบโปสเตอร์", "Poster drafts"), "idle", "\(r)/pigment-oracle", 41, [T("ขอดูสามแบบ", "Show me three drafts"), T("ทำไว้ 3 แบบ ผมชอบแบบที่ 2", "Here are 3 drafts. I like number 2.")])
    add(8, "", "home", "w6:p1", T("ปลอกคอของแมว", "The cat's collar"), "working", "\(r)/petkeeper-oracle", 1, [T("เช็กปลอกคอหน่อย", "Check the collar"), ""], tool: ("Read", "/home/kim/collar.log"))
    // it looked at one of them, and wrote another with a command
    if let u = DemoPurr.paint(FileManager.default.temporaryDirectory.appending(path: "oc-next-poster-\(ProcessInfo.processInfo.processIdentifier).png")), let d = try? Data(contentsOf: u) {
      try? FileManager.default.removeItem(at: u)
      let from = 50_000_000, s = d.base64EncodedString(), t = Date.now.addingTimeInterval(-60 * 41.5)
      shots[from] = s
      files["kim@attic.example/home/kim/posters/two.png"] = d
      // (nobody ever spoke of this one)
      files["kim@attic.example/home/kim/posters/private.png"] = d
      let shot: [[String: Any]] = [["type": "image", "source": ["type": "base64", "media_type": "image/png", "data": "", "shot": "\(from)-\(s.count)"]]]
      talks[Self.sid(7)]?.insert(contentsOf: Self.step("7-r", "Read", "/home/kim/posters/sketch.png", t, done: true, got: shot) + Self.step("7-w", "Bash", "render --draft 2 --out /home/kim/posters/two.png", t, done: true) + Self.step("7-x", "Bash", "render --draft 9 --out /home/kim/posters/gone.png", t, done: true), at: 1)
      // (for a check: one at work looks at a picture at this moment. "goes": and has begun something else)
      if let looks = ProcessInfo.processInfo.environment["OC_NEXT_LOOKS"] { talks[Self.sid(2)]?.append(contentsOf: Self.step("2-r", "Read", "/home/kim/posters/sketch.png", .now, done: true, got: shot) + (looks == "goes" ? Self.step("2-n", "Bash", "bun run forecast --again", .now, done: false) : [])) }
    }
    // the same conversation, open a second time
    agents.append(Agent(sid: Self.sid(7), at: "kim@attic.example", session: "studio", pane: "w5:p2", name: nil, title: T("แบบโปสเตอร์", "Poster drafts"), status: "idle", cwd: "\(r)/pigment-oracle"))
    if crowd { self.crowd(r) }
  }
  /// what those who have finished were asked, and what they answered: bills, photos and timber, five of each
  private static func handed(_ n: Int) -> (asked: String, told: String) {
    func T(_ th: String, _ en: String) -> String { DemoData.T(th, en) }
    let bills = [
      (T("บิลเดือนนี้ครบไหม", "Are this month's bills complete?"), T("ครบ 6 ใบ ยอดตรงกันหมด ค่าน้ำแพงขึ้น 90 บาท เพราะก๊อกหลังบ้านรั่วอยู่สองวัน", "All 6 are there, and the sums are right. Water cost 90 baht more: the tap behind the house dripped for two days.")),
      (T("ค่าเน็ตทำไมแพง", "Why does the internet cost so much?"), T("หมดโปรไปเมื่อวันที่ 12 โทรขอโปรเดิมได้ เบอร์อยู่ท้ายบิล", "The offer ended on the 12th. One call brings it back, the number is on the bill.")),
      (T("ใบไหนยังไม่จ่าย", "Which one is still open?"), T("เหลือค่าไฟใบเดียว 1,240 บาท ครบกำหนดวันศุกร์นี้", "Only the electricity: 1,240 baht, due this Friday.")),
      (T("สรุปทั้งเดือนให้หน่อย", "What was it for the whole month?"), T("เดือนนี้จ่ายไป 8,430 บาท น้อยกว่าเดือนก่อน 610 บาท", "8,430 baht this month, 610 less than the last.")),
      (T("เก็บใบเสร็จให้ด้วย", "File the receipts, too"), T("เก็บครบแล้ว อยู่ในโฟลเดอร์ ธ.ค. มีหนึ่งใบถ่ายไม่ชัด ช่วยถ่ายใหม่ให้ที", "All of them are filed under December. One photo is blurred, please take it again.")),
    ], photos = [
      (T("เลือกรูปไว้ทำอัลบั้มหน่อย", "Choose some for an album"), T("เลือกไว้ 60 จาก 412 รูป มีอีก 5 รูปที่ยังไม่แน่ใจ วางแยกไว้ให้เลือก", "60 of 412 are chosen. Five I am not sure about: they lie apart for you.")),
      (T("มีรูปคุณยายไหม", "Is grandmother in any of them?"), T("มี 14 รูป ชัดที่สุดคือตอนตัดเค้ก ตั้งเป็นรูปแรกของอัลบั้มแล้ว", "In 14. The best is when she cuts the cake: it opens the album now.")),
      (T("ลบรูปซ้ำได้เลย", "You may delete the doubles"), T("เจอรูปซ้ำ 38 คู่ ย้ายไปถังขยะแล้ว ยังไม่ได้ลบจริง", "38 pairs were the same. The copies are in the trash, nothing is gone for good.")),
      (T("ส่งให้น้าได้หรือยัง", "Can I send them to my aunt?"), T("ทำลิงก์ไว้แล้ว เปิดดูได้โดยไม่ต้องมีบัญชี ส่งต่อได้เลย", "The link is ready. It opens without an account, so you can pass it on.")),
      (T("เรียงตามเวลาให้ด้วย", "Put them in order"), T("เรียงครบแล้ว กล้องตัวหนึ่งตั้งเวลาผิดไปหนึ่งชั่วโมง แก้ให้ตรงกันแล้ว", "They stand by the clock now. One camera was an hour off, and is set right.")),
    ], timber = [
      (T("ไม้สนขึ้นอีกไหม", "Did pine go up again?"), T("สัปดาห์นี้ลงมา 4% อยู่ที่ 310 บาทต่อแผ่น ถ้ารอถึงสัปดาห์หน้าอาจได้ถูกกว่านี้อีกนิด", "It fell by 4%, to 310 baht a board. Next week it may be a little cheaper still.")),
      (T("ร้านไหนถูกสุด", "Which shop is the cheapest?"), T("ร้านริมคลองถูกสุด แต่ค่าส่ง 400 บาท ถ้าซื้อไม่ถึง 10 แผ่น ร้านใกล้บ้านคุ้มกว่า", "The one by the canal, but delivery is 400 baht. Under 10 boards the one near you costs less.")),
      (T("สั่งไว้เลยไหม", "Is it ordered?"), T("ยังไม่ได้สั่ง รอคุณเลือกก่อนว่าจะเอาหนา 18 หรือ 20 มิล", "Not yet. You choose first: 18 or 20 millimetres?")),
      (T("ทำตารางราคาให้หน่อย", "Make a table of the prices"), T("ทำตารางย้อนหลัง 8 สัปดาห์แล้ว ไม้อัดนิ่งมาตลอด มีแต่ไม้สนที่ขึ้นลง", "It goes back eight weeks. Plywood hardly moved, only pine goes up and down.")),
      (T("เหลือไม้เก่าเท่าไหร่", "How much old timber is left?"), T("เหลือ 7 แผ่น พอทำชั้นวางของหนึ่งชั้น ไม่ต้องซื้อเพิ่ม", "Seven boards. That is enough for one shelf, no need to buy more.")),
    ]
    let some = [0: bills, 3: photos][n % 6] ?? timber
    return some[n / 6 % some.count]
  }
  /// As an Oracle One on this made-up Mac would have noted them (lasts.json): Oracle Desk reads no chat for what it shows of all of them
  func lasts() -> [String: SavedLast] {
    lock.withLock { talks }.compactMapValues { lines in
      let all = Transcript.messages(lines.compactMap { Reading.message(Data($0.utf8))?.lean })
      guard let l = Transcript.last(all) else { return nil }
      var now = SavedLast(modified: 0, last: l, ids: all.filter { $0.author == .oracle }.map(\.id))
      now.hears(all, was: nil)
      return now
    }
  }
  private static let others = ["kettle", "lantern", "harbor", "ledger", "orchard", "compass", "beacon", "almanac", "mosaic", "tide", "ember", "atlas"]
  private func crowd(_ r: String) {
    let does = [(T("ตรวจบิลเดือนนี้", "Checking this month's bills"), "done"), (T("แผนที่เส้นทางเดินป่า", "Map of the forest path"), "idle"), (T("แปลคู่มือเตาอบ", "Translating the oven's manual"), "working"), (T("จัดรูปงานวันเกิด", "Sorting the birthday photos"), "done"), (T("ราคาไม้ของสัปดาห์", "Timber prices of the week"), "done"), (T("ตารางรดน้ำสวน", "Watering plan for the garden"), "idle")]
    var n = 20
    for (at, session, many) in [("", "home", 3), ("", "workshop", 7), ("kim@attic.example", "river", 5), ("kim@attic.example", "library", 11), ("ada@garden.example", "home", 2), ("ada@garden.example", "studio", 1)] {
      for _ in 0..<many {
        let d = does[n % does.count]
        agents.append(Agent(sid: Self.sid(n), at: at, session: session, pane: "w\(n):p1", name: nil, title: d.0, status: d.1, cwd: "\([9, 10].contains(n % 12) ? r.replacingOccurrences(of: "demo-co", with: "harbour-works") : r)/\(Self.others[n % Self.others.count])-oracle"))
        let at = Date.now.addingTimeInterval(-600 * Double(n)), said = d.1 == "done" ? Self.handed(n) : nil
        talks[Self.sid(n)] = said.map { [Self.line("user", "\(n)-0", $0.asked, at - 180), Self.line("assistant", "\(n)-1", $0.told, at)] } ?? [Self.line("assistant", "\(n)-0", d.0, at)]
        n += 1
      }
    }
    // (for pictures of the bucket: whoever has been quiet for long has said something that one can decide by)
    if ProcessInfo.processInfo.environment["OC_NEXT_BUCKET"] != nil {
      let ends = [
        (T("ตรวจบิลเดือนนี้ให้ครบ", "Check all of this month's bills"), T("ครบแล้วครับ 42 ใบ ตรงทุกใบ\n\n- เหลือใบเดียวที่ร้านยังไม่ส่งมา\n- จดไว้ใน `missing.md` แล้ว\n\nพรุ่งนี้เริ่มจากใบนั้นได้เลย", "All 42 are checked and right.\n\n- one is missing: the shop has not sent it\n- it is noted in `missing.md`\n\nTomorrow I begin with that one.")),
        (T("ทำตารางรดน้ำสวนให้หน่อย", "Make a watering plan for the garden"), T("ตั้งเวลาแล้วครับ ทุกเช้า 6:30 และเย็น 17:30\n\nแปลงผักรด 8 นาที แปลงกุหลาบ 5 นาที ถ้าฝนตกเกิน 4 มม. จะข้ามเอง", "It is set: every morning at 6:30 and every evening at 17:30.\n\nThe vegetables get 8 minutes, the roses 5. After more than 4 mm of rain it leaves one out.")),
        (T("ราคาไม้สัปดาห์นี้เป็นยังไง", "How are timber prices this week"), T("ไม้สนขึ้น 3% ไม้ยางเท่าเดิม ร้านริมคลองยังถูกที่สุด\n\nอยากให้สั่งเลยไหมครับ", "Pine is up 3%, rubber wood as before. The shop at the canal is still the cheapest.\n\nShall I order it?")),
        (T("จัดรูปงานวันเกิด", "Sort the birthday photos"), T("คัดเหลือ 60 รูปแล้วครับ ที่ยังไม่แน่ใจมี 5 รูป วางไว้ในโฟลเดอร์ `choose`", "Down to 60 pictures. I am not sure about five of them: they lie in the folder `choose`.")),
        (T("ทำแผนที่เส้นทางเดินป่า", "Draw a map of the forest path"), T("เสร็จแล้วครับ มี 3 เส้นทาง\n\n1. ริมน้ำ 4 กม.\n2. ขึ้นเขา 9 กม.\n3. รอบทะเลสาบ 6 กม.\n\nไฟล์อยู่ที่ `maps/forest.pdf`", "Done, with three ways:\n\n1. by the river, 4 km\n2. up the hill, 9 km\n3. round the lake, 6 km\n\nThe file is `maps/forest.pdf`.")),
      ]
      for (i, k) in agents.indices.dropFirst(8).enumerated() where agents[k].status != "working" {
        guard let at = talks[agents[k].sid]?.last.flatMap({ try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }).flatMap({ $0["timestamp"] as? String }).flatMap({ try? Date($0, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) }) else { continue }
        let e = ends[i % ends.count]
        talks[agents[k].sid] = [Self.line("user", "b\(i)-0", e.0, at.addingTimeInterval(-60)), Self.line("assistant", "b\(i)-1", e.1, at)]
      }
    }
    // (for a check, and for pictures: four of the workshop sit in one space of herdr, and each has said how far it is)
    guard ProcessInfo.processInfo.environment["OC_NEXT_ROOM"] != nil else { return }
    let says = [
      T("ส่งงานครบแล้วครับ\n\n- บิลเดือนนี้ตรวจแล้ว 42 ใบ ตรงทุกใบ\n- เหลือใบเดียวที่ร้านยังไม่ส่งมา\n\nพรุ่งนี้เริ่มจากใบนั้นได้เลย", "All handed in.\n\n- 42 bills of this month checked, all of them right\n- one is missing: the shop has not sent it\n\nTomorrow I begin with that one."),
      T("แผนที่เส้นทางเสร็จแล้วครับ มี 3 เส้นทาง\n\n1. ริมน้ำ 4 กม.\n2. ขึ้นเขา 9 กม.\n3. รอบทะเลสาบ 6 กม.\n\nอยากให้พิมพ์ออกมาไหมครับ", "The map is done, with three ways:\n\n1. by the river, 4 km\n2. up the hill, 9 km\n3. round the lake, 6 km\n\nShall I print it?"),
      T("แปลคู่มือไปแล้ว 18 จาก 24 หน้า กำลังทำหน้าเรื่องความปลอดภัย", "18 of 24 pages are translated. I am at the ones about safety."),
      T("คัดรูปวันเกิดเหลือ 60 รูปแล้วครับ\n\nที่ยังไม่แน่ใจมี 5 รูป วางไว้ให้เลือกแล้ว", "The birthday pictures are down to 60.\n\nI am not sure about five of them. They lie there for you to choose."),
    ]
    spaces["w70"] = "evening-table"
    for (i, k) in agents.indices.filter({ agents[$0].at.isEmpty && agents[$0].session == "workshop" }).prefix(4).enumerated() {
      (agents[k].pane, agents[k].status) = ("w70:p\(i + 1)", ["done", "done", "working", "idle"][i])
      talks[agents[k].sid] = [Self.line("user", "r\(i)-0", T("สรุปงานวันนี้หน่อย", "How far are you today?"), Date.now.addingTimeInterval(-900)), Self.line("assistant", "r\(i)-1", says[i], Date.now.addingTimeInterval(-840 + 30 * Double(i)))]
    }
    // (and two more for the page of the rooms: OC_NEXT_ROOM=3)
    guard ProcessInfo.processInfo.environment["OC_NEXT_ROOM"] == "3" else { return }
    for (space, name, session, many) in [("w71", "harvest", "library", 7), ("w72", "night-watch", "river", 3)] {
      spaces[space] = name
      for (i, k) in agents.indices.filter({ agents[$0].at == "kim@attic.example" && agents[$0].session == session && agents[$0].pane.hasSuffix(":p1") && agents[$0].sid >= Self.sid(20) }).prefix(many).enumerated() { agents[k].pane = "\(space):p\(i + 1)" }
    }
  }

  // ── a new session ──
  /// One that was opened here: its pane, and whether it still asks about its folder. way: with what. Codex asks about its hooks, too, when it has been answered
  private struct Room { var at: String; var session: String; var pane: String; var name: String?; var cwd: String; var asks: Bool; var way = AgentKind.way(nil); var hooks = false }
  private var rooms: [Room] = []
  /// what a space of herdr is called
  private var spaces: [String: String] = [:]
  /// herdr sessions with nobody in them
  private static let empty = ["ada@garden.example": ["spare"]]
  private func folders() -> String {
    let r = "/home/kim/Code/github.com/demo-co", now = Date.now.timeIntervalSince1970
    let used = ["solis", "river", "homekeeper", "petkeeper", "pigment"].enumerated().map { "\(Int(now) - 3600 * ($0 + 1))\t\(r)/\($1)-oracle" }
    return (used + (Self.others + ["night-watch"]).map { "0\t\(r)/\($0)-oracle" } + ["0\t\(r)/recipes", "0\t\(r)/weather-station"]).joined(separator: "\n") + "\n"
  }
  /// what git ignores in a worktree there (Ignored.swift): the one of the database, and one about a ledger, have something
  private static let mark = String(repeating: "7", count: 40)
  private static func ignores(_ folder: String) -> String {
    func hex(_ s: String) -> String { s.utf8.map { String(format: "%02x", $0) }.joined() }
    let all: [(String, Int, Int)] = folder.hasSuffix("move-db") ? [(".env", 1, 212)] : folder.contains("ledger") ? [("records/2026", 14, 48_300_000), ("ledger.db", 1, 4_200_000), (".env", 1, 212)] : []
    return "@@MARK \(mark)\n@@IGNORED \(all.count) \(all.reduce(0) { $0 + $1.1 }) \(all.reduce(0) { $0 + $1.2 })\n" + all.map { "@@HAS \($0.2) \($0.1) 1 \(hex($0.0))\n" }.joined()
  }
  /// the scripts of Starting.swift. nil: it is none of them
  private func start(_ script: String, _ at: String) throws -> Data? {
    if script == Scripts.folders { return Data(folders().utf8) }
    // (on one of them there is more than Claude Code)
    if script == Scripts.ways { return Data((at.contains("garden") ? "claude\n@@ASKED\n@@TOLD claude\n" : "claude\nomx\ncodex\nomp\n@@ASKED\n@@TOLD claude\n@@TOLD codex\n" + (at.contains("attic") ? "" : "@@TOLD omp\n")).utf8) }
    if script == Scripts.skills { return Data(["900\trecap\t" + T("เล่าว่าวันนี้ทำอะไรไปแล้ว", "Tells what was done today"), "0\trelease-notes\t" + T("เขียนว่ารุ่นนี้มีอะไรใหม่", "Writes what is new in this version"), "40\therdr-done\t" + T("ปิดงานนี้: ตรวจ เขียนรายงาน แล้วเก็บกวาด", "Ends this work: checks, reports and clears up"), "300\treview\t" + T("อ่านโค้ดที่แก้แล้วหาจุดผิด", "Reads the changes and looks for mistakes"), "100\ttests\t" + T("รันเทสต์ทั้งหมดแล้วสรุปผล", "Runs all tests and tells the result"), "0\tweather\t" + T("ดูอากาศพรุ่งนี้", "Looks up tomorrow's weather")].joined(separator: "\n").utf8) }
    if script.contains("workspace create"), let d = script.firstMatch(of: /D=\$\(printf %s '([A-Za-z0-9+\/=]*)'/), let n = script.firstMatch(of: /N='([^']*)'/), let s = script.firstMatch(of: /--session (\S+) "\$@"/) {
      let cwd = String(decoding: Data(base64Encoded: String(d.1)) ?? Data(), as: UTF8.self), pane = "w\(90 + rooms.count):p1"
      guard folders().contains(cwd + "\n") else { throw PurrError(status: 6, message: "there is no such folder") }
      let way = AgentKind.ways.first { script.contains("# with \($0.id)\n") } ?? AgentKind.way(nil)
      let r = Room(at: at, session: String(s.1), pane: pane, name: String(n.1), cwd: cwd, asks: cwd.contains("night-watch"), way: way, hooks: way.kind == .codex && cwd.contains("night-watch"))
      rooms.append(r)
      if !r.asks { move(r) }
      return Data("@@PANE \(pane.split(separator: ":")[0]) \(pane) \(n.1)\n".utf8)
    }
    if let d = script.firstMatch(of: /D=\$\(printf %s '([A-Za-z0-9+\/=]*)'/), let s = script.firstMatch(of: /--session (\S+) "\$@"/), script.contains("worktree create") || script.contains("@@UNSAVED") {
      let cwd = String(decoding: Data(base64Encoded: String(d.1)) ?? Data(), as: UTF8.self)
      if script.contains("@@UNSAVED") { return Data(("@@UNSAVED \(cwd.hasSuffix("move-db") ? "2 1" : "0 0") 0 \((cwd as NSString).lastPathComponent)\n" + Self.ignores(cwd)).utf8) }
      guard let n = script.firstMatch(of: /N='([^']*)'; A='([^']*)'/) else { return nil }
      let home = cwd.range(of: "/wt/").map { String(cwd[..<$0.lowerBound]) } ?? cwd, r = Room(at: at, session: String(s.1), pane: "w\(90 + rooms.count):p1", name: nil, cwd: "\(home)/wt/\(n.1)", asks: false)
      guard !agents.contains(where: { $0.at == at && $0.cwd == r.cwd }) else { throw PurrError(status: 8, message: "there is one of that name already") }
      rooms.append(r)
      move(r)
      return Data("@@PANE \(r.pane.split(separator: ":")[0]) \(r.pane) \(n.2)\n".utf8)
    }
    // (the folder of one whose terminal is closed)
    if script.contains("@@TIDY"), let n = script.firstMatch(of: /N='([^']*)'/) { if agents.contains(where: { $0.at == at && $0.cwd.hasSuffix("/wt/\(n.1)") }) { throw PurrError(status: 5, message: "somebody is in it") }; let i = Self.ignores(String(n.1)); if !i.contains("IGNORED 0"), !script.contains("A='\(Self.mark)'") { return Data(i.utf8) }; return Data("@@TIDY\n".utf8) }
    if let m = script.firstMatch(of: /agent rename (\S+) (\S+) </), let i = agents.firstIndex(where: { $0.at == at && $0.pane == m.1 && $0.cwd.contains("/wt/") }) { agents[i].name = String(m.2); return Data() }
    guard let i = rooms.firstIndex(where: { $0.at == at && script.contains("--session \($0.session) ") && (script.contains(" \($0.pane) ") || script.contains("\nP='\($0.pane)'\n")) }), !script.contains("agent prompt"), !script.contains("agent get \(rooms[i].pane) </dev/null)") else { return nil }
    // (a look at one of the others brings along what could end it, too)
    if rooms[i].way.kind.holds, script.contains("printf '\\n\(Scripts.gone)") { return Data(Self.face(rooms[i].way.kind, rooms[i].cwd, rooms[i].asks, rooms[i].hooks).utf8) }
    if script.contains("pane close") { rooms.remove(at: i); return Data() }
    if script.contains("send-keys") {
      if rooms[i].asks { rooms[i].asks = false; if rooms[i].hooks { return Data() } } else { rooms[i].hooks = false }
      move(rooms[i]); return Data()
    }
    if rooms[i].way.kind.holds { return Data(Self.face(rooms[i].way.kind, rooms[i].cwd, rooms[i].asks, rooms[i].hooks).utf8) }
    return Data((rooms[i].asks ? "\(String(repeating: "─", count: 60))\n Trust this folder?\n \(rooms[i].cwd)\n\n ❯ No, exit\n   Yes, I trust this folder\n\n enter to confirm · esc to cancel\n" : "❯ \n").utf8)
  }
  /// its program runs in it now
  private func move(_ r: Room) {
    agents.append(Agent(sid: Self.sid(200 + agents.count), at: r.at, session: r.session, pane: r.pane, name: r.name, title: r.name ?? "Claude Code", status: "idle", cwd: r.cwd, kind: r.way.kind.id))
  }
  /// how the other agents stand there, as their real screens do (scripts/real/screens)
  private static func face(_ k: AgentKind, _ cwd: String, _ asks: Bool, _ hooks: Bool) -> String {
    let rule = String(repeating: "─", count: 60)
    if asks { return "  Folder access\n  \(cwd)\n\n  Trust this folder? Codex can read, edit, and run files here.\n\n› 1. Trust and continue\n  2. Back to Agent Command Center\n\n  enter continue · esc back · ⌃c quit\n" }
    if hooks { return "  Hooks need review\n  1 hook is new or changed.\n  Hooks can run outside the sandbox after you trust them.\n\n› 1. Review hooks\n  2. Trust all and continue\n  3. Continue without trusting (hooks won't run)\n\n  enter confirm · esc skip\n" }
    return k.field == .corner ? "\n π > ◒ stub > ~/\((cwd as NSString).lastPathComponent)\n╰─ \n" : "\(rule)\n› \n\(rule)\n  ? for shortcuts\n"
  }
  // ── to sleep and awake again (Sleeping.swift) ──
  private var dozing: [Agent] = []
  /// so many seconds one takes to wake; and somebody else has its conversation meanwhile, or it is gone
  public nonisolated(unsafe) static var wakes = 1.5, trouble: String?
  private static let field = "\(String(repeating: "─", count: 80))\n❯ \n\(String(repeating: "─", count: 80))\n  ⏵⏵ bypass permissions on\n"
  /// Pigment carries a bot
  private func argv(_ a: Agent) -> [String] { ["claude", "--dangerously-skip-permissions"] + (a.cwd.contains("pigment") ? ["--channels=plugin:discord@demo"] : []) + ["--resume", a.sid] }
  /// a server that does not go when it is asked to
  public nonisolated(unsafe) static var clings = false
  private var ended: Set<String> = []
  /// so many spaces were opened for rooms that are made and parted
  private var fresh = 0
  /// River has left two behind
  private func serves(_ script: String) -> Data? {
    if script.contains(#"\@\@SERVES"#) {
      guard let a = agents.first(where: { $0.cwd.contains("river-oracle") && script.contains($0.sid) }) else { return Data() }
      return Data([("4801", "4795 0", "bun"), ("4802", "5173 1", "node")].filter { !ended.contains($0.0) }.map { p, on, name in let w = on.split(separator: " "); return "@@SERVES \(a.sid) \(p) Thu_Dec_31_09:12:44_2026 \(name) \(w[0]) \(w[1])\n" }.joined().utf8)
    }
    guard script.contains(#"\@\@STAYS"#) else { return nil }
    let all = script.matches(of: /(\d+) 'Thu/).map { String($0.1) }
    if !Self.clings { ended.formUnion(all) }
    return Data(all.map { (Self.clings ? "@@STAYS " : "@@GONE ") + $0 + "\n" }.joined().utf8)
  }
  /// where everybody of a space lies: two beside each other, the next two under them
  private func lies(_ w: String) -> String {
    let all = agents.filter { $0.pane.hasPrefix(w + ":") }.map(\.pane)
    return Self.text(["result": ["layout": ["panes": all.enumerated().map { i, p in ["pane_id": p, "rect": ["x": i % 2 * 100, "y": i / 2 * 30, "width": all.count == 1 ? 200 : 100, "height": all.count < 3 ? 60 : 30]] as [String: Any] }]]])
  }
  private func rest(_ script: String, _ at: String) throws -> Data? {
    if let d = serves(script) { return d }
    func mine() throws -> Int {
      guard let s = script.firstMatch(of: /'"([0-9a-f-]{36})"'/), let p = script.firstMatch(of: /agent get (\S+) </), let i = agents.firstIndex(where: { $0.sid == s.1 && $0.pane == p.1 && $0.at == at }) else { throw PurrError(status: 9, message: "it is not in that pane any more") }
      return i
    }
    if script.contains("@@PROC") {
      let a = agents[try mine()], w = String(a.pane.prefix { $0 != ":" })
      let isAsking = boxes[a.sid] != nil || clocks[a.sid] != nil || trusts.contains(a.sid)
      return Data(["@@AGENT " + Self.text(["result": ["agent": ["agent_status": isAsking ? "blocked" : a.status, "workspace_id": w]]]), "@@PROC " + Self.text(["result": ["process_info": ["foreground_processes": [["argv": argv(a), "argv0": "claude", "cwd": a.cwd, "pid": 4711] as [String: Any]]]]]),
        "@@SPACE " + Self.text(["result": ["workspace": ["label": spaces[w] ?? (a.cwd as NSString).lastPathComponent.replacingOccurrences(of: "-oracle", with: ""), "number": 2] as [String: Any]]]), "@@LAYOUT " + lies(w), "@@TALK", "@@SCREEN", Self.field].joined(separator: "\n").utf8)
    }
    if script.contains(Scripts.homes) {
      func hex(_ s: String) -> String { s.utf8.map { String(format: "%02x", $0) }.joined() }
      let now = Int(Date.now.timeIntervalSince1970), inbox = [("handoff/2027-01-02_the-roof-gate.md", 1200), ("2027-01-01_09-12_river_water-and-sun.md", 90_000), ("2026-12-20_10-00_pigment_new-colours.md", 1_100_000)]
      if script.contains("' read ") { return Data("@@TEXT 0 \(hex("# The roof gate\n\nIt opens at **six**, and the meter starts with it.\n\n- [x] asked River\n- [ ] look at the cable"))\n@@HOMED 1 0\n".utf8) }
      let notes = [("memory/learnings/2026-12-28_two-models.md", "Two models say more about tomorrow's sun than one."), ("memory/learnings/2026-12-20_quiet-bot.md", "The bot hears nothing when two of them share one token."), ("inbox/roof-gate.md", "The roof gate opens at six.")]
      if script.contains("' marks ") { return Data((notes.map { "@@MARK \(now - 400_000) \($0.1.utf8.count) \(hex($0.0))" } + ["@@HOMED 1 3"]).joined(separator: "\n").utf8) }
      if script.contains("' texts ") { return Data((notes.filter { script.contains(hex($0.0)) }.map { "@@NOTE \(hex($0.0)) \(hex($0.1))" } + ["@@HOMED 1 0"]).joined(separator: "\n").utf8) }
      if script.contains("' seek ") { return Data("@@HIT \(now - 400_000) \(hex("memory/learnings/2026-12-28_two-models.md")) \(hex("…two models say more about tomorrow's sun than one…"))\n@@HOMED 1 42\n".utf8) }
      return Data((inbox.map { "@@IN \(now - $0.1) \(hex("inbox/" + $0.0))" } + ["@@LAB \(now - 7200) \(hex("lab/sun-from-pictures"))", "@@HOMED 1 \(inbox.count)"]).joined(separator: "\n").utf8)
    }
    if script.contains(Scripts.recalls), let m = script.firstMatch(of: /' ([0-9a-f-]{36}) \d+ ([0-9a-f ]+)\n$/) {
      let words = m.2.split(separator: " ").map { h in String(decoding: stride(from: 0, to: h.count, by: 2).compactMap { i in UInt8(h.dropFirst(i).prefix(2), radix: 16) }, as: UTF8.self) }
      guard let all = talks[String(m.1)] else { return Data("@@NONE\n".utf8) }
      let found = all.reversed().compactMap { l -> String? in
        guard let w = Reading.message(Data(l.utf8)), let t = w.blocks.first(where: { $0.type == "text" })?.text, words.contains(where: { t.localizedCaseInsensitiveContains($0) }) else { return nil }
        return "@@RECALL " + Self.text(["id": w.uuid ?? t, "role": w.role, "when": Self.iso(Date(timeIntervalSince1970: (w.at ?? 0) / 1000)), "text": t, "here": 1])
      }
      return Data((found.prefix(8) + ["@@RECALLED 3 \(all.count)"]).joined(separator: "\n").utf8)
    }
    if script.contains("@@MIND"), let f = script.firstMatch(of: /\n\s*F='([A-Za-z]+)'; E='([a-z]*)'; P=(\S+)\n/) {
      guard let a = agents.first(where: { script.contains("\"\($0.sid)\"") && $0.pane == f.3 && $0.at == at }) else { throw PurrError(status: 9, message: "it is not in that pane any more") }
      if a.status == "working" { throw PurrError(status: 8, message: PurrError.atWork) }
      return Data("@@MIND \(f.2.isEmpty ? "medium" : f.2)|  ⎿  Set model to \(["Opus": "Opus 5.6", "Fable": "Fable 5.2", "Sonnet": "Sonnet 5.6", "Haiku": "Haiku 5.5"][String(f.1)] ?? String(f.1)) for this session only\n".utf8)
    }
    if script.contains("@@HOME") {
      return Data(script.matches(of: /\nat (\d+) (\S+) ([0-9a-f-]{36})/).compactMap { m in
        guard let a = agents.first(where: { $0.at == at && $0.pane == m.2 && $0.sid == m.3 }) else { return nil }
        let w = String(a.pane.prefix { $0 != ":" }), isTree = a.cwd.contains("/wt/")
        var told: [String: Any] = ["workspace_id": w, "label": spaces[w] ?? (a.cwd as NSString).lastPathComponent.replacingOccurrences(of: "-oracle", with: "")]
        if isTree { told["worktree"] = ["checkout_path": a.cwd, "repo_root": a.cwd.components(separatedBy: "/wt/")[0]] }
        return "@@HOME \(m.1) " + Self.text(["result": ["workspace": told]]) + "\n"
      }.joined().utf8)
    }
    if script.contains("@@AWAY") {
      var out = ""
      for m in script.matches(of: /\naway (\S+) \S+ "\$\(printf %s '([A-Za-z0-9+\/=]*)'/) {
        guard let k = agents.firstIndex(where: { $0.at == at && $0.pane == m.1 }) else { continue }
        fresh += 1; let w = "w\(500 + fresh)"
        spaces[w] = Data(base64Encoded: String(m.2)).map { String(decoding: $0, as: UTF8.self) }
        agents[k].pane = "\(w):p1"; out += "@@AWAY \(m.1) \(w):p1\n"
      }
      return Data(out.utf8)
    }
    if script.contains("@@SITS"), let p = script.firstMatch(of: /P=\(([^)]*)\)/) {
      fresh += 1
      let all = p.1.split(separator: " ").map(String.init), w = "w\(400 + agents.count + fresh)", made = script.firstMatch(of: /\nL="\$\(printf %s '([A-Za-z0-9+\/=]*)'/).flatMap { Data(base64Encoded: String($0.1)) }.map { String(decoding: $0, as: UTF8.self) }
      // (they come into the space of the first, which was opened under the old name; or into a new one)
      spaces[w] = made ?? all.first.flatMap { spaces[String($0.prefix { $0 != ":" })] }
      for (i, x) in all.enumerated() { if let k = agents.firstIndex(where: { $0.at == at && $0.pane == x }) { agents[k].pane = "\(w):p\(i + 1)" } }
      return Data("@@SITS \(all.indices.map { "\(w):p\($0 + 1)" }.joined(separator: " "))\n".utf8)
    }
    if script.contains("@@SLEPT") { dozing.append(agents.remove(at: try mine())); return Data("@@SLEPT\n120\n\(dozing.last!.sid == Self.sid(5) ? T("แล้วเลนส์ล่ะ", "And the lens?") : "")\n".utf8) }
    if script.contains("@@AWAKE"), let s = script.firstMatch(of: /S='([0-9a-f-]{36})'/) {
      if agents.contains(where: { $0.sid == s.1 }) { return Data("@@AWAKE\n".utf8) }
      if let t = Self.trouble { throw PurrError(status: 9, message: t) }
      guard let i = dozing.firstIndex(where: { $0.sid == s.1 }) else { throw PurrError(status: 4, message: PurrError.lost) }
      var a = dozing.remove(at: i)
      (a.pane, a.status) = ("w\(300 + agents.count):p1", "idle")
      if let l = script.firstMatch(of: /L="\$\(printf %s '([A-Za-z0-9+\/=]*)'/), let d = Data(base64Encoded: String(l.1)) { spaces["w\(300 + agents.count)"] = String(decoding: d, as: UTF8.self) }
      agents.append(a)
      let name = script.firstMatch(of: /N='([^']*)'/).map { String($0.1) } ?? "x"
      return Data("@@PANE \(a.pane.split(separator: ":")[0]) \(a.pane) \(name)\n".utf8)
    }
    // (the screen of one that has just come up)
    if !script.contains("agent get"), !script.contains("agent prompt"), script.contains("pane read"), let p = script.firstMatch(of: /pane read (w3\d\d:p1) --source/), agents.contains(where: { $0.at == at && $0.pane == p.1 }) { return Data(Self.field.utf8) }
    if script.contains("/keep\""), script.contains("\"longrun\"") { return Data() }
    return nil
  }
  /// what the terminal of this one shows
  private func drawn(_ i: Int, _ sid: String) -> String {
    if let b = boxes[sid] { return b.screen(T) }
    if let end = clocks[sid] { return risky(end, sid) }
    if trusts.contains(sid) {
      let rows = choices(sid).enumerated().map { " \($0 + 1 == cursors[sid] ?? 1 ? "❯" : " ") \($1)" }.joined(separator: "\n")
      return "\(String(repeating: "─", count: 60))\n Trust this repository?\n\n \(agents[i].cwd)-new\n\n Files here can run code without asking.\n\n\(rows)\n\n enter to confirm · esc to cancel\n"
    }
    return agents[i].status == "blocked" ? "\(String(repeating: "─", count: 40))\n \(T("จะส่งอะไรขึ้นไปก่อน", "What goes up first?"))\n\n\(rows(sid))\n\n Enter to select · Esc to cancel\n" : "\(agents[i].title)\n\n> \n"
  }
  /// the words that a script brings along (and not the lines by which it knows a question again)
  private static func brought(_ script: String) -> Data? {
    let m = script.firstMatch(of: /T=\$\(printf %s '([A-Za-z0-9+\/=]*)'/)?.1 ?? script.firstMatch(of: /send-text \S+ "\$\(printf %s '([A-Za-z0-9+\/=]*)'/)?.1
    return m.flatMap { Data(base64Encoded: String($0)) }
  }
  /// a made-up computer that answered until now, and does not any more
  public nonisolated(unsafe) static var hushed: String?
  /// so long the other computers take for every answer (OC_NEXT_LATE, in seconds)
  private static let late = Duration.seconds(ProcessInfo.processInfo.environment["OC_NEXT_LATE"].flatMap(Double.init) ?? 0.04)
  /// and so long this one does (OC_NEXT_HERE, in seconds): the pointer is on the page before anybody is
  private static let here = Duration.seconds(ProcessInfo.processInfo.environment["OC_NEXT_HERE"].flatMap(Double.init) ?? 0.005)
  /// a line that breaks while words are sent. before: they did not get there; after: they did, and nobody hears of it; picture: the picture did not arrive. slow: so many seconds it takes
  public nonisolated(unsafe) static var breaks: String?, slow = 0.0
  /// Petkeeper is another Pigment, of somebody else
  public nonisolated(unsafe) static var hasTwin = false
  /// so many oracles there are, and not as many as usual: for a measurement
  public nonisolated(unsafe) static var count: Int?
  private var these: [Agent] {
    guard let n = Self.count else { return agents }
    func soul(_ a: Agent) -> String { a.cwd.split(separator: "/").first { $0.hasSuffix("-oracle") }.map(String.init) ?? a.cwd }
    var seen: [String] = []
    for a in agents where !seen.contains(soul(a)) { seen.append(soul(a)) }
    let kept = Set(seen.prefix(n)), at = [("", "home"), ("kim@attic.example", "library"), ("ada@garden.example", "studio")]
    return agents.filter { kept.contains(soul($0)) } + (min(n, seen.count)..<n).map { i in Agent(sid: Self.sid(500 + i), at: at[i % 3].0, session: at[i % 3].1, pane: "w\(300 + i):p1", name: nil, title: T("งานที่ \(i)", "Work number \(i)"), status: ["idle", "done", "working"][i % 3], cwd: "/home/kim/Code/github.com/demo-co/north\(i)-oracle") }
  }
  /// what got into a chat, and whose
  public nonisolated(unsafe) static var sent: [String] = []
  /// so many pictures were fetched from the disk of a computer
  public nonisolated(unsafe) static var fetched = 0
  /// for scripts/looks.sh: each look at a computer is a line in this file, when and at which
  public static func countsLooks(_ file: String) {
    FileManager.default.createFile(atPath: file, contents: nil)
    guard let h = FileHandle(forWritingAtPath: file) else { return }
    counted = { a in try? h.write(contentsOf: Data("\(Date.now.timeIntervalSince1970) \(a.isHere ? "here" : a.target)\n".utf8)) }
  }
  private nonisolated(unsafe) static var counted: (@Sendable (Account) -> Void)?
  public static let places: Places = { var p = Places(); p.accounts = ["kim@attic.example", "ada@garden.example", "kim@barn.example"]; p.asksHerdr = false; return p }()

  private static func text(_ o: Any) -> String { (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .withoutEscapingSlashes])).map { String(decoding: $0, as: UTF8.self) } ?? "" }
  private static func iso(_ d: Date) -> String { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f.string(from: d) }
  private static func line(_ role: String, _ id: String, _ s: String, _ at: Date) -> String {
    text(["type": role, "uuid": id, "timestamp": iso(at), "effort": "medium", "message": ["role": role, "model": "claude-opus-5-6", "content": role == "user" ? s as Any : [["type": "text", "text": s]]]])
  }
  private static func step(_ id: String, _ tool: String, _ what: String, _ at: Date, done: Bool, got: Any = "ok") -> [String] {
    let use = text(["type": "assistant", "uuid": id + "t", "timestamp": iso(at), "effort": "medium", "message": ["role": "assistant", "model": "claude-opus-5-6", "content": [["type": "tool_use", "id": id + "u", "name": tool, "input": tool == "Bash" ? ["command": what] : ["file_path": what]]]]])
    let back = text(["type": "user", "uuid": id + "r", "timestamp": iso(at), "message": ["role": "user", "content": [["type": "tool_result", "tool_use_id": id + "u", "content": got]]]])
    return done ? [use, back] : [use]
  }

  /// files that came to an account, by their path there; and pictures in the transcripts, by where they would stand
  private var files: [String: Data] = [:], shots: [Int: String] = [:]
  /// a message with pictures, as Claude Code writes it down
  private func pictured(_ words: String, _ paths: [String], in at: String) -> String {
    let marks = paths.indices.map { "[Image #\($0 + 1)]" }.joined(separator: " ")
    let all = paths.compactMap { p -> [String: Any]? in
      guard let d = files[at + p] ?? (at.isEmpty ? try? Data(contentsOf: URL(fileURLWithPath: p)) : nil) else { return nil }
      let from = (shots.count + 1) * 50_000_000, s = d.base64EncodedString()
      shots[from] = s
      return ["type": "image", "source": ["type": "base64", "media_type": Transcript.mediaType(p), "data": "", "shot": "\(from)-\(s.count)"]]
    }
    return Self.text(["type": "user", "uuid": UUID().uuidString, "timestamp": Self.iso(.now), "message": ["role": "user", "content": [["type": "text", "text": words.isEmpty ? marks : marks + " " + words]] + all]])
  }

  public func run(_ script: String, in account: Account, wait: Double, feed: Data?) async throws -> Data {
    guard script.contains("agent prompt") else { return try await really(script, in: account, wait: wait, feed: feed) }
    if Self.slow > 0 { try? await Task.sleep(for: .seconds(Self.slow)) }
    if Self.breaks == "before" { throw PurrError(status: 504, message: "no answer") }
    if Self.breaks == "picture" { throw PurrError(status: 9, message: PurrError.noPicture) }
    let d = try await really(script, in: account, wait: wait, feed: feed)
    if let b = script.firstMatch(of: /printf %s '([A-Za-z0-9+\/=]*)'/), let w = Data(base64Encoded: String(b.1)), let s = script.firstMatch(of: /'"([0-9a-f-]{36})"'/) { Self.sent.append("\(s.1.suffix(4)) \(String(decoding: w, as: UTF8.self).split(separator: "\n").first ?? "")") }
    if Self.breaks == "after" { throw PurrError(status: 504, message: "no answer") }
    return d
  }
  nonisolated(unsafe) static var tokens: [String: String] = [:]
  private static let missionAt = Date.now.timeIntervalSince1970 - 180
  /// what Solis is after
  var mission: Data {
    var hours = 9.0
    func ago(_ h: Double) -> String { Date(timeIntervalSinceNow: -h * 3600).formatted(.iso8601) }
    func i(_ t: String, _ s: String, _ say: String? = nil) -> [String: Any] {
      hours *= 0.8
      let when: [String: String] = s == "done" ? ["began": ago(hours), "ended": ago(hours * 0.85)] : s == "now" ? ["began": ago(hours * 0.5)] : ["asked": ago(hours)]
      return (["title": t, "state": s] as [String: Any]).merging(say.map { ["say": $0] } ?? [:]) { a, _ in a }.merging(when) { a, _ in a }
    }
    let now: [String: Any] = i(T("พยากรณ์แดดล่วงหน้า", "Forecast the sun"), "now").merging(["flow": [i(T("อ่าน", "Read"), "done"), i(T("คำนวณ", "Reckon"), "now"), i(T("ตรวจ", "Check"), "next"), i(T("ส่ง", "Send"), "next")],
      "steps": [i(T("อ่านแดดย้อนหลัง 90 วัน", "Read 90 days of sun"), "done").merging(["detail": T("อ่านครบ 90 วันจากสถานีบนหลังคา ขาดไป 2 วันตอนไฟดับ ไม่ได้เดาเติม", "All 90 days are read from the station on the roof. Two are missing, the power was out: nothing was made up for them."), "proof": [["title": "commit 4f1c2a9", "link": "https://github.com/demo-co/solis-oracle/commit/4f1c2a9"], ["title": T("ผลตรวจ", "What the check said"), "code": "$ bun run check-days\n88 days ok, 2 missing\n0 made up"]]]) { a, _ in a }, i(T("เทียบกับเมฆของสถานี", "Hold it against the clouds"), "now", T("ผ่านแล้ว 41 จาก 90 วัน", "41 of 90 days are through")).merging(["afk": true, "steps": [i(T("ดึงเมฆจากสถานี", "Fetch the clouds"), "done"), i(T("จับคู่ทีละวัน", "Pair them day by day"), "now")]]) { a, _ in a }, i(T("ส่งตัวเลขให้ Homekeeper", "Give the numbers to Homekeeper"), "next").merging(["afk": false]) { a, _ in a }]]) { a, _ in a }
    let j: [String: Any] = ["title": T("บ้านใช้ไฟจากแดดให้มากที่สุด", "Run the house on the sun"), "milestones": [i(T("เก็บข้อมูลทุก 5 นาที", "A reading every 5 minutes"), "done"), i(T("รายงานรายสัปดาห์", "A report every week"), "done"), now, i(T("เปิดเครื่องซักผ้าตอนแดดแรง", "Wash when the sun is out"), "next")],
      "ask": ["words": T("พรุ่งนี้มีเมฆ เลื่อนซักผ้าไปวันศุกร์ไหม", "Clouds tomorrow. Wash on Friday?"), "choices": [T("เลื่อนเลย", "Yes, Friday"), T("ไม่ต้อง", "No, tomorrow")]]]
    return (try? JSONSerialization.data(withJSONObject: j)) ?? Data()
  }
  /// Turns of a day, always the same for the same one: the first of them have the most. One at work has a turn that is not over
  private func turned(_ script: String) -> String? {
    guard script.contains(Scripts.hasTurns), let m = script.firstMatch(of: /' (\d+) (\d+) ([0-9a-f -]*)\n$/), let from = Int(m.1), let to = Int(m.2) else { return nil }
    let isToday = to > Int(Date.now.timeIntervalSince1970), day = isToday ? 0 : from / 86_400 % 5 + 1
    let rows = m.3.split(separator: " ").compactMap { id -> String? in
      guard let a = agents.first(where: { $0.sid == id }), let n = Int(id.suffix(12)), (n + day) % 4 != 0 else { return nil }
      let k = (n * 7 + day * 5) % 23, turns = 1 + k, ms = Double(turns) * Double(2 + (n * 5 + day) % 9) * 60_000
      let said = talks[a.sid]?.last { $0.contains(#""type":"assistant""#) && $0.contains(#""type":"text""#) }.flatMap { try? JSONDecoder().decode(WireLine.self, from: Data($0.utf8)) }?.said
      var row: [String: Any] = ["id": a.sid, "turns": turns, "ms": ms, "longest": ms / Double(turns) * 2, "at": Double((isToday ? Int(Date.now.timeIntervalSince1970) : to) - n * 60) * 1000]
      if let said { row["say"] = said }
      if isToday, a.status == "working" { row["open"] = (Date.now.timeIntervalSince1970 - Double(n % 7 + 1) * 60) * 1000 }
      return (try? JSONSerialization.data(withJSONObject: row)).map { "@@TURNS " + String(decoding: $0, as: UTF8.self) }
    }
    return (rows + ["@@TURNED"]).joined(separator: "\n")
  }
  private struct WireLine: Decodable {
    struct Part: Decodable { var type: String?, text: String? }
    struct Said: Decodable { var content: [Part]? }
    var message: Said?
    var said: String? { message?.content?.compactMap(\.text).joined(separator: "\n") }
  }
  private func really(_ script: String, in account: Account, wait: Double, feed: Data?) async throws -> Data {
    if script == Scripts.machines { return Data("[]".utf8) }
    // two oracles of this account gave themselves a picture, one of them lives somewhere else
    if script == Scripts.ownPicture("river-oracle.png"), account.target.contains("attic"), let u = DemoPurr.paint(FileManager.default.temporaryDirectory.appending(path: "oc-next-own-\(ProcessInfo.processInfo.processIdentifier).png")) {
      defer { try? FileManager.default.removeItem(at: u) }
      return Data(((try? Data(contentsOf: u)) ?? Data()).base64EncodedString().utf8)
    }
    if script == Scripts.mission("solis-oracle.json"), account.target.contains("attic") { return mission }
    // (which token somebody has: "red" is used up, whoever was given another one has that)
    if script.contains(Scripts.hasTokens) {
      let now = Int(Date.now.timeIntervalSince1970), id = agents.compactMap { a in script.range(of: Data(a.cwd.utf8).base64EncodedString()).map { ($0.lowerBound, a.cwd) } }.min { $0.0 < $1.0 }?.1 ?? ""   // (the others stand behind it)
      let mine = Self.tokens[id] ?? "red", others = agents.filter { $0.cwd != id && script.contains($0.sid) && (Self.tokens[$0.cwd] ?? "red") == mine }.prefix(3)
      return Data((["@@TOKENS"] + ["blue", "green", "red", "sand"].map { "@@NAME \($0)" } + ["@@NOW \(mine)"] + others.map { "@@SAME \($0.sid)" }
        + ["@@SHARE red 100 \(now + 39600) 0 - \(now - 60)", "@@SHARE blue 1 \(now + 520000) 0 - \(now - 120)", "@@SHARE green 87 \(now + 86000) 4 - \(now - 240)", "@@SHARE sand 49 \(now + 520000) 100 \(now + 600) \(now - 60)"]).joined(separator: "\n").utf8)
    }
    if script.contains("maw token use"), let m = script.firstMatch(of: /maw token use '([A-Za-z0-9._-]+)'/), let a = agents.first(where: { a in script.contains(Data(a.cwd.utf8).base64EncodedString()) }) {
      let was = Self.tokens[a.cwd] ?? "red"
      Self.tokens[a.cwd] = String(m.1)
      return Data("@@WAS \(was)\n".utf8)
    }
    if script == Scripts.kind { return Data((account.isHere ? "MacBook Air" : account.target.contains("attic") ? "Mac mini" : "chassis 3").utf8) }
    try? await Task.sleep(for: account.isHere ? Self.here : Self.late)
    if let h = Self.hushed, account.target.contains(h) { throw PurrError(status: 503, message: "Connection timed out during banner exchange") }
    if account.target.contains("barn") { throw PurrError(status: 503, message: "ssh: connect to host barn port 22: Operation timed out") }
    if script.contains("@@SLEPT") { try? await Task.sleep(for: .seconds(0.8)) }
    if script.contains("workspace create") || script.contains("worktree create") { try? await Task.sleep(for: .seconds(script.contains("@@AWAKE") ? Self.wakes : 1)) }
    return try lock.withLock {
      if Scripts.isLook(script) { Self.counted?(account); return Data(look(account).utf8) }
      if let t = turned(script) { return Data(t.utf8) }
      if let d = try rest(script, account.target) { return d }
      if let d = try start(script, account.target) { return d }
      // the last line of every other script names what it is about
      if let m = script.firstMatch(of: /' ([0-9a-f-]{36}) (\S+) \d+ \d\n$/) {
        let all = talks[String(m.1)] ?? [], tag = "\(all.joined().utf8.count)-\(all.count)"
        return Data((["@@AT \(tag)"] + (tag == m.2 ? [] : all)).joined(separator: "\n").utf8)
      }
      if let feed, let m = script.firstMatch(of: /f="\$d\/([^"]+)"/) {
        let to = "/home/\(account.target.split(separator: "@").first ?? "kim")/.cache/oc-next/sent/\(m.1)"
        guard script.contains("-eq \(feed.count) ]") else { throw PurrError(status: 7, message: "the file did not arrive whole") }
        files[account.target + to] = feed
        return Data((to + "\n").utf8)
      }
      if let m = script.firstMatch(of: /' [0-9a-f-]{36} (\d+) (\d+)\n$/) {
        guard let s = Int(m.1).flatMap({ shots[$0] }), s.count == Int(m.2) else { throw PurrError(status: 4, message: "no picture there") }
        return Data(s.utf8)
      }
      if script.contains("MIME::Base64"), let b = script.firstMatch(of: /' ([0-9a-f-]{36}) ([A-Za-z0-9+\/=]+)\n$/), let f = Data(base64Encoded: String(b.2)) {
        let path = String(decoding: f, as: UTF8.self)
        guard talks[String(b.1)]?.contains(where: { $0.contains(path) }) == true, let d = files[account.target + path] else { throw PurrError(status: 4, message: "no picture there") }
        Self.fetched += 1
        return Data(d.base64EncodedString().utf8)
      }
      guard let s = script.firstMatch(of: /'"([0-9a-f-]{36})"'/), let i = agents.firstIndex(where: { $0.sid == s.1 && $0.at == account.target }) else { throw PurrError(status: 9, message: "it is not in that pane any more") }
      let sid = agents[i].sid
      if script.contains(" pane close ") { agents.remove(at: i); return Data() }
      if script.contains("pane read"), !script.contains("agent prompt"), !script.contains("send-text"), !script.contains("send-keys") { return Data(drawn(i, sid).utf8) }
      // (Scripts.alone: a key goes in only while the question it was chosen for stands there)
      if let m = script.firstMatch(of: /M=\$\(printf %s '([A-Za-z0-9+\/=]*)'/), let d = Data(base64Encoded: String(m.1)) {
        let now = drawn(i, sid)
        guard String(decoding: d, as: UTF8.self).components(separatedBy: "\n").allSatisfy({ now.contains($0) }) else { throw PurrError(status: 9, message: PurrError.another.message) }
      }
      if boxes[sid] != nil {
        if script.contains("send-text") || script.contains("agent prompt"), let d = Self.brought(script) {
          // (words sent as a message are refused there, as the script itself does it on a real computer)
          if script.contains("agent prompt") { throw PurrError(status: 8, message: "agent_blocked") }
          boxes[sid]!.write(String(decoding: d, as: UTF8.self))
        } else if let k = script.firstMatch(of: /send-keys \S+ (.*?) <\/dev\/null/) { boxes[sid]!.press(k.1.split(separator: " ").map(String.init)) }
        if let done = boxes[sid]!.said {
          boxes[sid] = nil
          talks[sid, default: []].append(Self.text(["type": "user", "uuid": UUID().uuidString, "timestamp": Self.iso(.now), "message": ["role": "user", "content": [["type": "tool_result", "tool_use_id": "boxes-\(sid)", "content": "ok"]]]]))
          agents[i].status = "working"
          answer(sid, done.isEmpty ? T("ได้ครับ ไม่เอาอะไรเลย", "All right, nothing then.") : T("ได้เลย เตรียม \(done.joined(separator: ", ")) แล้วครับ", "All right, packed: \(done.joined(separator: ", ")).") )
        }
        return Data()
      }
      // words into its field, and no Return
      if script.contains("send-text"), !script.contains("send-keys") { return Data() }
      if script.contains("send-keys"), !script.contains("agent prompt") {
        let keys = script.firstMatch(of: /send-keys \S+ (.*?) <\/dev\/null/)?.1.split(separator: " ").map(String.init) ?? [], all = choices(sid)
        for k in keys where ["Down", "Up"].contains(k) { cursors[sid] = min(all.count, max(1, (cursors[sid] ?? 1) + (k == "Down" ? 1 : -1))) }
        // (as the real one: while it counts it does not hear a Return right behind an arrow)
        guard keys.contains("esc") || (keys.contains("Enter") && (clocks[sid] == nil || keys.count == 1)) else { return Data() }
        let n = cursors[sid] ?? 1
        (clocks[sid], cursors[sid]) = (nil, nil)
        trusts.remove(sid)
        agents[i].status = "working"
        answer(sid, T("ได้เลย ทำตามที่เลือกแล้วครับ", "All right, done as you chose.") + (keys.contains("Enter") ? " (\(all[n - 1]))" : ""))
        return Data()
      }
      // (Scripts.free: only to one that is free)
      if script.contains("stop '\(PurrError.atWork)'"), agents[i].status == "working" { throw PurrError(status: 8, message: PurrError.atWork) }
      if let b = script.firstMatch(of: /printf %s '([A-Za-z0-9+\/=]*)'/), let d = Data(base64Encoded: String(b.1)) {
        let said = String(decoding: d, as: UTF8.self)
        // paths of pictures on lines of their own are taken as the pictures
        let lines = said.components(separatedBy: "\n"), paths = lines.filter { $0.hasPrefix("/") && SentFile.isPicture($0) }
        if !paths.isEmpty {
          talks[sid, default: []].append(pictured(lines.filter { !paths.contains($0) }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), paths, in: agents[i].at))
          agents[i].status = "working"
          #if os(iOS)
          answer(sid, T("เห็น \(paths.count) รูปแล้วครับ ", "I see \(paths.count == 1 ? "1 picture" : "\(paths.count) pictures"). ") + Self.madeUp)
          #else
          answer(sid, T("เห็น \(paths.count) รูปแล้วครับ ผมอยู่ที่ \(agents[i].at.isEmpty ? "เครื่องนี้" : agents[i].at)", "I see \(paths.count == 1 ? "1 picture" : "\(paths.count) pictures"). I am at \(agents[i].at.isEmpty ? "this computer" : agents[i].at)."))
          #endif
          return Data()
        }
        talks[sid, default: []].append(Self.line("user", UUID().uuidString, said, .now))
        // Claude Code's question with boxes: herdr calls the pane "done" while it stands there
        if said.contains("several things") || said.contains("หลายอย่าง") {
          boxes[sid] = Boxes(all: [T("ร่ม", "Umbrella"), T("รองเท้าบูต", "Boots"), T("แผนที่", "Map")])
          talks[sid]!.append(Self.text(["type": "assistant", "uuid": UUID().uuidString, "timestamp": Self.iso(.now), "message": ["role": "assistant", "content": [["type": "tool_use", "id": "boxes-\(sid)", "name": "AskUserQuestion", "input": ["questions": []]]]]]))
          agents[i].status = "done"
          return Data()
        }
        if said.contains("new folder") || said.contains("โฟลเดอร์ใหม่") {
          trusts.insert(sid)
          agents[i].status = "blocked"
          return Data()
        }
        if said.contains("old records") || said.contains("บันทึกเก่า") {
          clocks[sid] = .now + 120
          agents[i].status = "blocked"
          return Data()
        }
        agents[i].status = "working"
        // "kim@attic.example": attic
        #if os(iOS)
        let own = T("รับทราบครับ ", "Got it. ") + Self.madeUp
        #else
        let at = agents[i].at.split(separator: "@").last?.split(separator: ".").first.map(String.init)
        let own = T("รับทราบครับ ผมอยู่ที่ \(at ?? "เครื่องนี้") ใน \(agents[i].session)", "Got it. I am at \(agents[i].at.isEmpty ? "this computer" : agents[i].at), in \(agents[i].session).")
        #endif
        answer(sid, said.contains("แดดแรง") || said.lowercased().contains("sunny")
          ? T("แดดแรงครับ ช่วง 11 โมงถึงบ่าย 2 แรงที่สุด น่าจะผลิตไฟได้ราว 31 kWh", "Sunny, most of all from 11 to 2. About 31 kWh, I think.")
          : ProcessInfo.processInfo.environment["OC_NEXT_SAYS"] ?? own, isSeen: !said.contains("read it later"))
      }
      return Data()
    }
  }
  #if os(iOS)
  /// said by the made-up ones of a phone or an iPad themselves (on a Mac the checks ask who answered, and from where)
  private static var madeUp: String { DemoData.T("นี่เป็นคำตอบตัวอย่าง เมื่อต่อกับ Mac ของคุณ เอเจนต์ของคุณจะเป็นคนตอบตรงนี้", "This answer is made up. With your Mac, your own agent answers here.") }
  #endif
  /// isSeen: its pane stands open in herdr, and so it is "idle" when it has finished; else "done" until somebody goes there
  private func answer(_ sid: String, _ words: String, isSeen: Bool = true) {
    Task {
      try? await Task.sleep(for: .seconds(1.6))
      lock.withLock {
        talks[sid, default: []].append(Self.line("assistant", UUID().uuidString, words, .now))
        for i in agents.indices where agents[i].sid == sid { agents[i].status = isSeen ? "idle" : "done" }
      }
    }
  }
  private func look(_ a: Account) -> String {
    let user = a.isHere ? "kim" : a.target.components(separatedBy: "@")[0], host = a.isHere ? "studio" : a.target.components(separatedBy: "@")[1].components(separatedBy: ".")[0]
    var out = ["@@WHO \(user) \(host)"]
    for (s, all) in Dictionary(grouping: these.filter { $0.at == a.target }, by: \.session).sorted(by: { $0.key < $1.key }) {
      out += ["@@IN \(s)", Self.text(["result": ["agents": all.map { ["pane_id": $0.pane, "agent": $0.kind, "agent_status": $0.status, "cwd": Self.hasTwin ? $0.cwd.replacing("demo-co/petkeeper-oracle", with: "zeta-co/pigment-oracle") : $0.cwd, "terminal_title_stripped": $0.title, "agent_session": ["kind": "id", "value": $0.sid]] as [String: Any] }.enumerated().map { i, a in all[i].pane.hasPrefix("w70:") ? a.merging(["name": all[i].name ?? all[i].pane]) { $1 } : a }]])]
      let many = Dictionary(grouping: all) { String($0.pane.prefix { $0 != ":" }) }.filter { $0.value.count > 1 }.keys.sorted()
      if !many.isEmpty { out.append("@@SPACES " + Self.text(["result": ["workspaces": many.map { ["workspace_id": $0, "label": spaces[$0] ?? ""] }]])) }
    }
    out += (Self.empty[a.target] ?? []).flatMap { ["@@IN \($0)", #"{"result":{"agents":[]}}"#] }
    out.append("@@FILES")
    if a.target.contains("attic") { out += ["@@OWN 900 \(Int(Self.missionAt)) solis-oracle.json", "@@OWN 900 1798000000 nobody-oracle.json", "@@OWN 4711 1798000000 river-oracle.png", "@@OWN 4712 1798000000 petkeeper-oracle.png", "@@OWN 12 1798000000 ../passwd"] }
    if ProcessInfo.processInfo.arguments.contains("--nicknames"), a.target.contains("attic") { out += ["@@CALLED 1798000000 river-oracle.name แม่น้ำ \u{202E}Oracle", "@@CALLED 1798000000 petkeeper-oracle.name Not here", "@@CALLED 1798000001 ../solis-oracle.name Nobody"] }
    let when = ISO8601DateFormatter()
    when.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    for g in Set(agents.filter { $0.at == a.target }.map(\.sid)) {
      let t = talks[g]?.last.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }.flatMap { $0["timestamp"] as? String }.flatMap { when.date(from: $0) } ?? .now
      out.append("\(g) \(talks[g]?.joined().utf8.count ?? 0) \(Int(t.timeIntervalSince1970))")
    }
    return out.joined(separator: "\n") + "\n"
  }
}

extension Files {
  public func seed(_ made: DemoShell) { if lasts().isEmpty { save(made.lasts()) } }
}
