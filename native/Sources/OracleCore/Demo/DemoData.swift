import Foundation

// Made-up chats for screenshots and for trying the apps with no server. Names are our oracles'; every word is invented.
// Shapes are exactly purrbot's, so the real reading, folding and list code runs on them.
enum DemoData {
  /// the language of whoever looks around, set when a made-up purrbot starts. Everything below is worked out when it is asked for,
  /// so the next one can speak the other language
  nonisolated(unsafe) static var english = false
  /// a made-up sentence in both languages. Ids, names of oracles and commands are the same in both: scenes and scripts go by them
  static func T(_ th: String, _ en: String) -> String { english ? en : th }
  static let root = "/opt/Code/github.com"
  /// 44 lines: the one that matters comes last, where a shortened card does not show it
  static var longQuestion: [String] { [T("จะเปลี่ยนวิธีเก็บงานค้างของทั้งทีม ก่อนเริ่มขอทวนให้ครบ", "We are changing how the whole team keeps its open work. Before I start, let me go through all of it")] + (1...22).map { T("\($0). ใบที่ \($0) ย้ายจากกระดานเก่าไปกระดานใหม่ พร้อมชื่อคนรับงานและวันครบกำหนด", "\($0). Ticket \($0) moves from the old board to the new one, with its owner and due date") } + [T("ใบที่ปิดไปแล้วจะถูกลบถาวร", "Tickets that are already closed will be deleted for good"), T("เริ่มจากงานไหนก่อนดี", "Which job should come first?")] }
  static let longCommand = (["set -e", "cd ~/backup"] + (1...40).map { "rsync -a ~/data/part\($0)/ ./part\($0)/" } + ["git add -A && git commit -m backup", "git push origin main"]).joined(separator: "\n")
  static func home(_ id: String) -> String { "\(root)/demo-co/\(id)-oracle" }

  static var contacts: [WireContact] { [
    WireContact(id: "solis", name: "Solis Oracle", emoji: "☀️", color: "#C9A227", cwd: home("solis"), session: "d-solis", blurb: T("ดูไฟโซลาร์ของบ้าน", "Looks after the home's solar power")),
    WireContact(id: "petkeeper", name: "Petkeeper Oracle", emoji: "🐾", color: "#B5702A", cwd: home("petkeeper"), session: "d-petkeeper", blurb: T("ตามแท็กสัตว์เลี้ยงผ่าน FindMy", "Follows the pets' tags through FindMy")),
    WireContact(id: "homekeeper", name: "Homekeeper Oracle", emoji: "🏠", color: "#2F6F6A", cwd: home("homekeeper"), session: "d-homekeeper", blurb: T("ดูแลเครื่องในบ้าน", "Looks after the computers at home")),
    WireContact(id: "pulse", name: "Pulse Oracle", emoji: "💓", color: "#B23A48", cwd: home("pulse"), session: "d-pulse", blurb: T("ผู้ช่วยและผู้จัดการโปรเจกต์", "Assistant and project manager")),
    WireContact(id: "argus", name: "Argus Oracle", emoji: "👁️", color: "#3B5B7A", cwd: home("argus"), session: "d-argus", blurb: T("เฝ้าการใช้งานและโควตา", "Watches usage and quotas")),
    WireContact(id: "pigment", name: "Pigment Oracle", emoji: "🎨", color: "#C2452D", cwd: home("pigment"), session: "d-pigment", blurb: T("ออกแบบภาพ ปก และสี", "Designs pictures, covers and colours")),
    WireContact(id: "viral", name: "Viral Oracle", emoji: "🔥", color: "#C2410C", cwd: home("viral"), session: "d-viral", blurb: T("คลิปสั้นและเพจ", "Short clips and pages")),
    WireContact(id: "odin", name: "Odin Oracle", emoji: "🪶", color: "#4A4E8C", cwd: home("odin"), session: "d-odin", blurb: T("ที่ปรึกษา ผู้จำทุกเรื่อง", "The adviser who remembers everything")),
    WireContact(id: "affa", name: "Affa Oracle", emoji: "🛍️", color: "#3F6B45", cwd: home("affa"), session: nil, blurb: T("หาของขายดีและค่าคอมสูง", "Finds what sells well and pays well")),
  ] }
  static var topics: [Topic] { [
    Topic(id: "solis~west", oracle: "solis", title: T("แผงทิศตะวันตก", "West panels"), session: "d-solis-west", at: 0),
    Topic(id: "solis~bill", oracle: "solis", title: T("ค่าไฟเดือนธันวา", "December power bill"), session: "d-solis-bill", at: 0),
    Topic(id: "pulse~friday", oracle: "pulse", title: T("สรุปทีมวันศุกร์", "Friday team summary"), session: "d-pulse-friday", at: 0),
  ] }
  /// many teams at once, to see what a list does with them: one very large, one empty, one with a very long name
  static var crowd: [WireTeam] { [("library", T("ห้องสมุดของสะสมและหนังสือเก่าทั้งหมด", "The library of all our collections and old books"), 40), ("sales", T("ร้านดอกไม้", "Flower shop"), 15), ("lab", "Research lab", 8), ("drill", T("ทีมซ้อมแผนฉุกเฉินประจำเดือน", "Monthly emergency drill team"), 6), ("dev", "Dev", 2), ("empty", T("ยังไม่มีใคร", "Nobody yet"), 0), ("ops", "Operations", 7), ("book", T("ทำหนังสือ", "Book making"), 3)].map { id, name, n in
    WireTeam(id: id, name: name, kind: "team", bots: (0..<n).map { i in WireBot(id: "\(id)-\(i)", name: "\(["scout", "ledger", T("ที่ปรึกษา", "adviser"), "harbor", T("บัญชี", "accounts"), "relay", T("ปั้นคำ", "wording"), "signal"][i % 8])-\(i + 1)", title: [T("ตามราคาคู่แข่ง", "Follows competitors' prices"), "Checks invoices against orders", T("ตอบคำถามลูกค้าเรื่องการจัดส่งและคืนสินค้า", "Answers customers about delivery and returns"), T("สรุปประชุม", "Sums up meetings")][i % 4], team: id, chief: i == 0, cwd: home("\(id)-\(i)")) }, teams: nil)
  } }
  static var teams: [WireTeam] { [
    WireTeam(id: "home", name: T("ทีมบ้าน", "Home team"), kind: "team", bots: [
      WireBot(id: "home-homekeeper", name: "homekeeper-oracle", title: T("ดูแลเครื่องในบ้าน", "Looks after the computers at home"), team: "home", chief: true, cwd: home("homekeeper"), mainSession: "d-homekeeper"),
      WireBot(id: "home-petkeeper", name: "petkeeper-oracle", title: T("ตามแท็กสัตว์เลี้ยง", "Follows the pets' tags"), team: "home", cwd: home("petkeeper"), mainSession: "d-petkeeper"),
      WireBot(id: "home-garden", name: "garden-oracle", title: T("รดน้ำและดูแลต้นไม้", "Waters and looks after the plants"), team: "home", cwd: home("garden"), mainSession: "d-garden"),
      WireBot(id: "home-kitchen", name: "kitchen-oracle", title: T("เมนู ของในตู้เย็น และรายการซื้อ", "Menus, the fridge and the shopping list"), team: "home", cwd: home("kitchen"), mainSession: "d-kitchen"),
    ], teams: [WireTeamBrief(name: "home", brief: T("ดูแลบ้านทั้งหลัง", "Looks after the whole house"))]),
    WireTeam(id: "studio", name: T("ทีมสื่อ", "Media team"), kind: "team", bots: [
      WireBot(id: "studio-pigment", name: "pigment-oracle", title: T("ออกแบบภาพ ปก และสี", "Designs pictures, covers and colours"), team: "studio", chief: true, cwd: home("pigment"), mainSession: "d-pigment"),
      WireBot(id: "studio-writer", name: "writer-oracle", title: T("เขียนแคปชันและบทพูด", "Writes captions and scripts"), team: "studio", cwd: home("writer"), mainSession: "d-writer"),
      WireBot(id: "studio-sound", name: "sound-oracle", title: T("ตัดเสียงและใส่เพลง", "Cuts sound and adds music"), team: "studio", cwd: home("sound")),
      WireBot(id: "studio-subtitle", name: "subtitle-oracle", title: T("ซับไทยและตรวจคำผิด", "Subtitles and proofreading"), team: "studio", cwd: home("subtitle")),
    ], teams: [WireTeamBrief(name: "studio", brief: T("คลิปและภาพประจำสัปดาห์", "Clips and pictures of the week"))]),
  ] }
  static var models: [WireModel] { [
    WireModel(value: "default", displayName: T("ค่าเริ่มต้น", "Default"), description: "Opus 5.6"),
    WireModel(value: "opus", displayName: "Opus 5.6", description: T("เก่งที่สุด งานยาก", "The most capable, for hard work")),
    WireModel(value: "sonnet", displayName: "Sonnet 5.6", description: T("เร็ว งานทั่วไป", "Fast, for everyday work")),
    WireModel(value: "haiku", displayName: "Haiku 5.5", description: T("เร็วที่สุด งานสั้น", "The fastest, for short work")),
  ] }

  // ── small makers ──
  static func me(_ id: String, _ text: String, _ at: Date? = nil, image: URL? = nil) -> WireMessage {
    var blocks = [WireBlock(type: "text", text: text)]
    if let image { blocks.insert(WireBlock(type: "image", src: image.absoluteString), at: 0) }
    return WireMessage(role: "user", uuid: id, at: at.map(ms), blocks: blocks)
  }
  static func says(_ id: String, _ text: String, _ at: Date? = nil) -> WireMessage { WireMessage(role: "assistant", uuid: id, model: "claude-opus-5-6", at: at.map(ms), blocks: [WireBlock(type: "text", text: text)]) }
  static func thinks(_ id: String, _ text: String, _ at: Date? = nil) -> WireMessage { WireMessage(role: "assistant", uuid: id, model: "claude-opus-5-6", at: at.map(ms), blocks: [WireBlock(type: "thinking", text: text)]) }
  static func uses(_ id: String, _ tool: String, _ input: [String: JSON], _ at: Date? = nil) -> WireMessage {
    WireMessage(role: "assistant", uuid: id, model: "claude-opus-5-6", at: at.map(ms), blocks: [WireBlock(type: "tool_use", id: "t-" + id, name: tool, input: .object(input))])
  }
  static func got(_ id: String, _ text: String, failed: Bool = false) -> WireMessage { WireMessage(role: "user", uuid: "r-" + id, blocks: [WireBlock(type: "tool_result", text: text, toolUseId: "t-" + id, isError: failed)]) }
  static func plan(_ id: String, _ lines: [(String, String)]) -> WireMessage {
    uses(id, "TodoWrite", ["todos": .array(lines.map { .object(["content": .string($0.0), "status": .string($0.1)]) })])
  }
  static func ms(_ d: Date) -> Double { d.timeIntervalSince1970 * 1000 }
  static func ago(_ minutes: Double) -> Date { Date.now.addingTimeInterval(-minutes * 60) }

  // ── the chats ──
  static func transcripts(picture: URL?) -> [String: [WireMessage]] {
    var t: [String: [WireMessage]] = [:]
    t["d-solis"] = [
      me("s1", T("ตอนนี้ทำอะไรค้างอยู่บ้าง", "What do you still have open?")),
      thinks("s2", T("ดูไฟล์งานกับ git ก่อน แล้วค่อยสรุปเป็นข้อ ๆ", "First the task file and git, then a short list")),
      uses("s3", "Read", ["file_path": .string(home("solis") + "/ψ/active/tasks.md")]), got("s3", T("- กราฟทิศตะวันตก ขาด 22 ธ.ค.\n- รายงานธันวา รอตัวเลขวันสุดท้าย\n- แจ้งเตือนอินเวอร์เตอร์ ยังไม่ได้ลอง", "- West chart: Dec 22 is missing\n- December report: waiting for the last day's numbers\n- Inverter alert: not tried yet")),
      uses("s4", "Bash", ["command": .string("git status --short")]), got("s4", " M scripts/fill_gap.py\n?? charts/west.png"),
      says("s5", T("ค้างอยู่ 3 เรื่องครับ\n\n1. **กราฟแผงทิศตะวันตก** ยังขาดข้อมูลวันที่ 22 ธ.ค.\n2. **รายงานเดือนธันวา** ร่างเสร็จแล้ว รอตัวเลขวันสุดท้าย\n3. **แจ้งเตือนอินเวอร์เตอร์** เขียนแล้ว ยังไม่ได้ลองกับเครื่องจริง\n\nเริ่มจากข้อ 1 ดีไหมครับ", "Three things are open:\n\n1. **The chart of the west panels** still lacks the data of Dec 22\n2. **The December report** is drafted and waits for the last day's numbers\n3. **The inverter alert** is written but not tried on the real device yet\n\nShall I start with number 1?")),
      me("s6", T("ได้เลย ขอดูตัวเลขสัปดาห์นี้ก่อนนะ", "Go ahead. But show me this week's numbers first")),
      uses("s7", "Bash", ["command": .string("just week --json")]), got("s7", "{\"week\": 186.4, \"last\": 172.6}"),
      says("s8", T("สัปดาห์นี้ผลิตได้ **186.4 kWh** มากกว่าสัปดาห์ก่อน 8%\n\n| วัน | ผลิต (kWh) | ใช้ (kWh) | เหลือขาย |\n|---|---:|---:|---:|\n| จันทร์ | 28.1 | 19.4 | 8.7 |\n| อังคาร | 29.6 | 18.2 | 11.4 |\n| พุธ | 17.3 | 20.8 | 0.0 |\n| พฤหัส | 30.2 | 19.9 | 10.3 |\n\nวันพุธตกเพราะเมฆมากทั้งบ่าย ไม่ใช่แผงเสีย ดูภาพเมฆได้ที่ [กรมอุตุนิยมวิทยา](https://www.tmd.go.th)", "This week made **186.4 kWh**, 8% more than last week\n\n| Day | Made (kWh) | Used (kWh) | Left to sell |\n|---|---:|---:|---:|\n| Monday | 28.1 | 19.4 | 8.7 |\n| Tuesday | 29.6 | 18.2 | 11.4 |\n| Wednesday | 17.3 | 20.8 | 0.0 |\n| Thursday | 30.2 | 19.9 | 10.3 |\n\nWednesday was low because it was cloudy all afternoon, not because a panel is broken. The cloud pictures are at the [Thai Meteorological Department](https://www.tmd.go.th)"), ago(64)),
      me("s9", T("เขียนสคริปต์ดึงข้อมูลที่ขาดให้หน่อย อย่าแตะข้อมูลเดิม", "Write a script that fetches the missing data. Don't touch what is there"), ago(21)),
      plan("s10", [(T("หาช่วงที่ขาด", "Find the gap"), "completed"), (T("เขียนสคริปต์", "Write the script"), "completed"), (T("รันและเทียบจำนวนแถว", "Run it and compare the row counts"), "completed")]),
      uses("s11", "Grep", ["pattern": .string("inverter_id")]), got("s11", "scripts/pull.py:14\nscripts/pull.py:52"),
      uses("s12", "Write", ["file_path": .string(home("solis") + "/scripts/fill_gap.py")]), got("s12", "ok"),
      uses("s13", "Bash", ["command": .string("python3 scripts/fill_gap.py --day 2026-12-22")]), got("s13", "ValueError: day is empty in source", failed: true),
      uses("s14", "Bash", ["command": .string("python3 scripts/fill_gap.py --day 2026-12-22 --from backup")]), got("s14", "288 rows written"),
      says("s15", T("เสร็จแล้วครับ สคริปต์เติมเฉพาะวันที่ขาด และไม่เขียนทับแถวเดิม\n\n```python\ndef fill(day: date, source: Source) -> int:\n    # ข้ามแถวที่มีอยู่แล้ว\n    have = {r.at for r in db.rows(day)}\n    new = [r for r in source.rows(day) if r.at not in have]\n    db.insert(new)\n    return len(new)\n```\n\nรันกับวันที่ 22 ธ.ค. ได้ครบ **288 แถว** กราฟทิศตะวันตกเต็มแล้ว ต่อไปผมลองแจ้งเตือนอินเวอร์เตอร์เลยไหมครับ", "Done. The script fills only the missing day and never writes over a row that is there\n\n```python\ndef fill(day: date, source: Source) -> int:\n    # skip the rows we already have\n    have = {r.at for r in db.rows(day)}\n    new = [r for r in source.rows(day) if r.at not in have]\n    db.insert(new)\n    return len(new)\n```\n\nFor Dec 22 it wrote all **288 rows**, and the west chart is complete. Shall I try the inverter alert next?"), ago(19)),
    ]
    t["d-solis-west"] = [
      me("w1", T("แผงทิศตะวันตกควรล้างเมื่อไหร่", "When should the west panels be cleaned?")),
      says("w2", T("ล้างต้นเดือนมกราดีที่สุดครับ ฝุ่นหน้าแล้งทำให้ผลิตน้อยลงราว 6%", "Early January is best. Dust in the dry season costs about 6% of the output"), ago(1500)),
    ]
    t["d-solis-bill"] = [
      me("b1", T("ค่าไฟเดือนนี้จะประมาณเท่าไหร่", "Roughly how much will this month's power bill be?")),
      uses("b2", "Bash", ["command": .string("just bill --month 12")]), got("b2", "1284"),
      says("b3", T("ประมาณ **1,280 บาท** ครับ ลดจากเดือนก่อน 210 บาท เพราะใช้แอร์ตอนกลางวันมากขึ้น", "About **1,280 baht**, 210 baht less than last month, because the air conditioning ran more in the daytime"), ago(95)),
    ]
    t["d-petkeeper"] = [
      me("p1", T("เหมียวอยู่ไหนแล้ว", "Where is the cat?")),
      says("p2", T("อยู่หลังบ้านครับ แท็กส่งสัญญาณเมื่อ 3 นาทีก่อน", "Behind the house. The tag was heard 3 minutes ago"), ago(180)),
      me("p3", T("เพิ่มแจ้งเตือนถ้าออกนอกรั้วเกิน 10 นาที แล้วรันเทสต์ให้ผ่านก่อนส่ง", "Add an alert for more than 10 minutes outside the fence, and get the tests to pass before you send it"), ago(2)),
      plan("p4", [(T("อ่านกฎแจ้งเตือนเดิม", "Read the alert rules we have"), "completed"), (T("เพิ่มกฎออกนอกรั้ว", "Add the outside-the-fence rule"), "completed"), (T("รันเทสต์ทั้งหมด", "Run all the tests"), "in_progress"), (T("เปิด PR", "Open a PR"), "pending")]),
      uses("p5", "Read", ["file_path": .string(home("petkeeper") + "/src/alerts.ts")]), got("p5", "export const rules = […]"),
      uses("p6", "Edit", ["file_path": .string(home("petkeeper") + "/src/alerts.ts")]), got("p6", "ok"),
      says("p7", T("เพิ่มกฎแล้ว กำลังรันเทสต์ทั้งชุด", "The rule is in. Running all the tests now")),
      uses("p8", "Bash", ["command": .string("bun test")]),
    ]
    t["d-homekeeper"] = [
      me("h1", T("เครื่องในห้องทำงานร้อนไหม", "Is the computer in the study running hot?")),
      says("h2", T("ปกติครับ 47°C พัดลมหมุนช้า", "No, it is fine: 47°C, and the fan turns slowly"), ago(400)),
      me("h3", T("อัปเดตกฎสำรองข้อมูล แล้วดันขึ้น GitHub ให้ที", "Update the backup rules, then push them to GitHub"), ago(4)),
      uses("h4", "Edit", ["file_path": .string(home("homekeeper") + "/backup/rules.toml")]), got("h4", "ok"),
      uses("h5", "Bash", ["command": .string("git commit -am 'backup: keep 14 days'")]), got("h5", "1 file changed"),
      says("h6", T("แก้กฎให้เก็บ 14 วันและ commit แล้วครับ เหลือดันขึ้น GitHub", "The rules now keep 14 days, and that is committed. Only the push to GitHub is left")),
      uses("h7", "Bash", ["command": .string("git push origin main")]),
    ]
    t["d-pulse"] = [
      me("u1", T("ช่วยจัดคิวงานวันนี้ให้หน่อย", "Please put today's work in order for me"), ago(9)),
      uses("u2", "Bash", ["command": .string("gh issue list --state open")]), got("u2", "7 open"),
      says("u3", T("วันนี้มีงานเปิดอยู่ 7 ใบ ใช้เวลารวมราว 3 ชั่วโมง ผมขอให้คุณเลือกงานแรกครับ", "There are 7 open issues today, about 3 hours in all. Please pick the first one"), ago(8)),
    ]
    t["d-pulse-friday"] = [me("f1", T("สรุปงานของทีมสัปดาห์นี้เป็น 5 บรรทัด", "Sum up the team's week in 5 lines")), says("f2", T("ปิดไป 12 งาน ค้าง 3 งาน งานที่ช้าที่สุดคือหน้าชำระเงิน", "12 jobs closed, 3 open. The slowest one is the payment page"), ago(2900))]
    t["d-argus"] = [
      me("a1", T("โควตาเหลือเท่าไหร่", "How much quota is left?")),
      says("a2", T("เหลือ 11% ของสัปดาห์นี้ครับ", "11% of this week's is left"), ago(700)),
      me("a3", T("ทำรายงานการใช้งานทั้งเดือนให้หน่อย", "Make me a usage report for the whole month"), ago(31)),
      WireMessage(role: "assistant", uuid: "a4", model: "<synthetic>", at: ms(ago(31)), blocks: [WireBlock(type: "text", text: "You've hit your weekly limit · resets Dec 28 at 2am (Asia/Bangkok)")]),
    ]
    t["d-pigment"] = [
      me("g1", T("ปกบทความโซลาร์ ขอโทนอุ่น ๆ แบบรูปนี้", "A cover for the solar article, in warm tones like this picture"), ago(52), image: picture),
      uses("g2", "Read", ["file_path": .string(home("pigment") + "/covers/brief.md")]), got("g2", "ok"),
      uses("g3", "Bash", ["command": .string("just cover --draft 3")]), got("g3", "3 drafts"),
      says("g4", T("ทำไว้ 3 แบบครับ ผมชอบแบบที่ 2 ที่สุด พื้นสีส้มอ่อน ตัวหนังสืออ่านง่ายทั้งบนมือถือและคอม\n\n> แบบ 1 ดูสว่างไป แบบ 3 ตัวหนังสือเล็ก\n\nเลือกแบบไหนดีครับ", "Here are 3 drafts. I like number 2 best: a light orange ground, and words that read well on a phone and on a computer\n\n> Number 1 is too bright, and the words on number 3 are small\n\nWhich one do you want?"), ago(46)),
    ]
    t["d-viral"] = [
      me("v1", T("คลิปเมื่อวานเป็นยังไงบ้าง", "How did yesterday's clip do?")),
      says("v2", T("ยอดดู 18,200 ครั้งใน 24 ชั่วโมงแรก", "18,200 views in the first 24 hours"), ago(330)),
      me("v3", T("เตรียมคลิปวันนี้เลย", "Get today's clip ready"), ago(320)),
      says("v4", T("ตัดเสร็จแล้วครับ ยาว 34 วินาที รอคุณดูก่อนลง", "It is cut: 34 seconds. It waits for you to watch it before it goes out"), ago(140)),
    ]
    t["d-odin"] = [me("o1", T("สัปดาห์ก่อนเราตกลงเรื่องสำรองข้อมูลว่ายังไง", "What did we decide about backups last week?")), says("o2", T("ตกลงว่าเก็บ 14 วันบนเครื่องบ้าน และทดสอบกู้คืนทุกวันอาทิตย์ครับ", "To keep 14 days on the computer at home, and to test a restore every Sunday"), ago(4400))]
    t["d-garden"] = [me("ga1", T("วันนี้ต้องรดน้ำไหม", "Do the plants need water today?")), says("ga2", T("ไม่ต้องครับ เมื่อคืนฝนตก 12 มม. ดินยังชื้น", "No. It rained 12 mm last night and the soil is still damp"), ago(600))]
    t["d-kitchen"] = [me("k1", T("ของในตู้เย็นหมดอะไรบ้าง", "What has run out in the fridge?")), says("k2", T("ไข่ นม และเต้าหู้ครับ ใส่รายการซื้อไว้แล้ว", "Eggs, milk and tofu. They are on the shopping list"), ago(820))]
    t["d-writer"] = [me("wr1", T("ขอแคปชันสั้น ๆ 3 แบบ", "Give me 3 short captions")), says("wr2", T("ได้ 3 แบบครับ แบบแรกสั้นสุด 42 ตัวอักษร", "Here are 3. The first is the shortest, 42 characters"), ago(1300))]
    // a long one: a hundred and fifty messages to scroll through
    t["d-viral"] = (1...75).flatMap { n in [me("vm\(n)", T("คลิปที่ \(n) เป็นยังไงบ้าง", "How did clip \(n) do?")), says("va\(n)", T("คลิปที่ \(n) ยอดดู \(n * 137) ครั้ง", "Clip \(n) has \(n * 137) views") + (n % 3 == 0 ? T("\n\n- ช่วงที่คนออกมากที่สุดคือวินาทีที่ \(n % 20 + 3)\n- คนดูจบ \(30 + n % 40)%", "\n\n- Most people leave at second \(n % 20 + 3)\n- \(30 + n % 40)% watch to the end") : ""))] } + t["d-viral"]!
    for (id, _, _, _, last, minutes) in fleet { t[id] = [me(id + "1", T("ทำต่อให้จบ", "Carry on until it is done")), says(id + "2", last, ago(minutes))] }
    return t
  }
  /// session, title, repo, state, last words, minutes ago
  static var fleet: [(String, String, String, String, String, Double)] { [
    ("d-fl1", T("แก้หน้าแรกให้โหลดเร็วขึ้น", "Make the home page load faster"), "demo-shop", "work", T("ลดรูปหน้าแรกเหลือ 180 KB แล้ว", "The home page's pictures are down to 180 KB"), 1),
    ("d-fl2", T("ย้ายฐานข้อมูลรอบที่ 2", "Move the database, round 2"), "demo-store-api", "idle", T("ย้ายครบ 41 ตาราง รอตรวจ", "All 41 tables moved, waiting for a check"), 26),
    ("d-fl3", T("เขียนคู่มือพนักงานใหม่", "Write the handbook for new staff"), "demo-handbook", "idle", T("ร่างบทที่ 3 เสร็จแล้ว", "The draft of chapter 3 is done"), 74),
    ("d-fl4", T("เฝ้าราคาแผงโซลาร์", "Watch solar panel prices"), "demo-prices", "work", T("กำลังอ่านร้านที่ 4 จาก 9", "Reading shop 4 of 9"), 3),
  ] }
  static func rooms() -> [WireRoom] {
    func m(_ id: String, _ from: String, _ name: String, _ text: String, _ minutes: Double) -> WireRoomMessage { WireRoomMessage(id: id, at: ms(ago(minutes)), from: from, name: name, text: text) }
    return [
      WireRoom(id: "newyear", name: T("แผนปีใหม่", "New Year plan"), workspace: "home", members: ["home-homekeeper", "home-kitchen", "home-garden"], createdAt: ms(ago(3000)), messages: [
        m("n1", "you", "you", T("ปีใหม่มีแขก 12 คน ช่วยกันวางแผนหน่อย", "12 guests are coming for New Year. Help me plan it"), 38),
        m("n2", "home-homekeeper", "homekeeper-oracle", T("ที่นั่งในบ้านมี 8 ที่ ต้องจัดโต๊ะที่ลานเพิ่ม 4 ที่ครับ @kitchen ช่วยคิดเมนูที่ยกออกไปกินข้างนอกได้ง่าย", "There are 8 seats in the house, so we need a table for 4 more in the yard. @kitchen please think of dishes that are easy to carry outside"), 37),
        m("n3", "home-kitchen", "kitchen-oracle", T("เสนอ 3 อย่างค่ะ\n\n- หมูย่างจิ้มแจ่ว ทำล่วงหน้าได้\n- ส้มตำ ตำสดหน้างาน\n- ข้าวเหนียวมะม่วง\n\nงบวัตถุดิบราว **2,400 บาท**", "I suggest 3 dishes\n\n- Grilled pork with a spicy dip, made ahead\n- Papaya salad, pounded on the spot\n- Mango with sticky rice\n\nThe ingredients cost about **2,400 baht**"), 36),
        m("n4", "you", "you", T("ดีเลย @garden ลานพร้อมไหม", "Lovely. @garden is the yard ready?"), 3),
      ]),
      WireRoom(id: "cover", name: T("ปกสัปดาห์นี้", "This week's cover"), workspace: "studio", members: ["studio-pigment", "studio-writer"], createdAt: ms(ago(9000)), messages: [
        m("c1", "you", "you", T("ขอปกกับแคปชันของคลิปวันศุกร์", "I need a cover and a caption for Friday's clip"), 1600),
        m("c2", "studio-pigment", "pigment-oracle", T("ปกเสร็จแล้ว ใช้พื้นส้มอ่อน", "The cover is done, on a light orange ground"), 1590),
        m("c3", "studio-writer", "writer-oracle", T("แคปชันเสร็จแล้วค่ะ สั้น 42 ตัวอักษร", "The caption is done: short, 42 characters"), 1580),
      ]),
    ]
  }
  static func tasks() -> [WireTask] {
    [
      WireTask(id: "k1", title: T("รันเทสต์กฎออกนอกรั้ว", "Test the outside-the-fence rule"), detail: T("รันทั้งชุดแล้วสรุปว่าอันไหนตก", "Run all the tests and say which ones fail"), workspace: "home", bot: "home-petkeeper", status: "doing", by: "you", sessionId: "job-k1", createdAt: ms(ago(6))),
      WireTask(id: "k2", title: T("ตรวจว่าไฟล์สำรองเปิดได้จริง", "Check that the backups really open"), detail: T("กู้คืน 1 ไฟล์ลงโฟลเดอร์ชั่วคราวแล้วเทียบ", "Restore 1 file into a temporary folder and compare it"), workspace: "home", bot: "home-homekeeper", status: "todo", by: "you", createdAt: ms(ago(80))),
      WireTask(id: "k3", title: T("รายการซื้อของสำหรับ 12 คน", "Shopping list for 12 people"), detail: T("แยกตามร้าน", "Sorted by shop"), workspace: "home", bot: "home-kitchen", status: "done", by: "you", result: T("แยกเป็น 2 ร้าน รวม **18 รายการ** ราว 2,400 บาท\n\n1. ตลาดสด: หมู ผัก มะม่วง\n2. ซูเปอร์: ข้าวเหนียว กะทิ น้ำแข็ง", "Two shops, **18 items** in all, about 2,400 baht\n\n1. Market: pork, vegetables, mangoes\n2. Supermarket: sticky rice, coconut milk, ice"), sessionId: "d-kitchen", createdAt: ms(ago(150)), finishedAt: ms(ago(140))),
      WireTask(id: "k4", title: T("แคปชันคลิปวันศุกร์", "Caption for Friday's clip"), detail: T("3 แบบ สั้น กลาง ยาว", "3 versions: short, medium, long"), workspace: "studio", bot: "studio-writer", status: "done", by: "pigment", result: T("ได้ครบ 3 แบบ แบบสั้น 42 ตัวอักษร", "All 3 are done. The short one has 42 characters"), sessionId: "d-writer", createdAt: ms(ago(1700)), finishedAt: ms(ago(1690))),
      WireTask(id: "k5", title: T("ปรับสีปกให้ตรงแบรนด์", "Match the cover's colours to the brand"), detail: T("เทียบกับชุดสีล่าสุด", "Compare with the newest palette"), workspace: "studio", bot: "studio-pigment", status: "todo", by: "you", createdAt: ms(ago(200))),
      WireTask(id: "k6", title: T("ดึงซับจากคลิปยาว", "Get the subtitles out of the long clip"), detail: T("คลิป 48 นาที", "A clip of 48 minutes"), workspace: "studio", bot: "studio-subtitle", status: "failed", by: "you", result: T("ไฟล์เสียงเสียช่วงนาทีที่ 31", "The sound is broken around minute 31"), createdAt: ms(ago(420)), finishedAt: ms(ago(400))),
    ]
  }
}
