import Foundation

// Made-up chats for screenshots and for trying the apps with no server. Names are our oracles'; every word is invented.
// Shapes are exactly purrbot's, so the real reading, folding and list code runs on them.
enum DemoData {
  static let root = "/opt/Code/github.com"
  /// 44 lines: the one that matters comes last, where a shortened card does not show it
  static let longQuestion = ["จะเปลี่ยนวิธีเก็บงานค้างของทั้งทีม ก่อนเริ่มขอทวนให้ครบ"] + (1...22).map { "\($0). ใบที่ \($0) ย้ายจากกระดานเก่าไปกระดานใหม่ พร้อมชื่อคนรับงานและวันครบกำหนด" } + ["ใบที่ปิดไปแล้วจะถูกลบถาวร", "เริ่มจากงานไหนก่อนดี"]
  static let longCommand = (["set -e", "cd ~/backup"] + (1...40).map { "rsync -a ~/data/part\($0)/ ./part\($0)/" } + ["git add -A && git commit -m backup", "git push origin main"]).joined(separator: "\n")
  static func home(_ id: String) -> String { "\(root)/demo-co/\(id)-oracle" }

  static let contacts: [WireContact] = [
    WireContact(id: "solis", name: "Solis Oracle", emoji: "☀️", color: "#C9A227", cwd: home("solis"), session: "d-solis", blurb: "ดูไฟโซลาร์ของบ้าน"),
    WireContact(id: "petkeeper", name: "Petkeeper Oracle", emoji: "🐾", color: "#B5702A", cwd: home("petkeeper"), session: "d-petkeeper", blurb: "ตามแท็กสัตว์เลี้ยงผ่าน FindMy"),
    WireContact(id: "homekeeper", name: "Homekeeper Oracle", emoji: "🏠", color: "#2F6F6A", cwd: home("homekeeper"), session: "d-homekeeper", blurb: "ดูแลเครื่องในบ้าน"),
    WireContact(id: "pulse", name: "Pulse Oracle", emoji: "💓", color: "#B23A48", cwd: home("pulse"), session: "d-pulse", blurb: "ผู้ช่วยและผู้จัดการโปรเจกต์"),
    WireContact(id: "argus", name: "Argus Oracle", emoji: "👁️", color: "#3B5B7A", cwd: home("argus"), session: "d-argus", blurb: "เฝ้าการใช้งานและโควตา"),
    WireContact(id: "pigment", name: "Pigment Oracle", emoji: "🎨", color: "#C2452D", cwd: home("pigment"), session: "d-pigment", blurb: "ออกแบบภาพ ปก และสี"),
    WireContact(id: "viral", name: "Viral Oracle", emoji: "🔥", color: "#C2410C", cwd: home("viral"), session: "d-viral", blurb: "คลิปสั้นและเพจ"),
    WireContact(id: "odin", name: "Odin Oracle", emoji: "🪶", color: "#4A4E8C", cwd: home("odin"), session: "d-odin", blurb: "ที่ปรึกษา ผู้จำทุกเรื่อง"),
    WireContact(id: "affa", name: "Affa Oracle", emoji: "🛍️", color: "#3F6B45", cwd: home("affa"), session: nil, blurb: "หาของขายดีและค่าคอมสูง"),
  ]
  static let topics: [Topic] = [
    Topic(id: "solis~west", oracle: "solis", title: "แผงทิศตะวันตก", session: "d-solis-west", at: 0),
    Topic(id: "solis~bill", oracle: "solis", title: "ค่าไฟเดือนธันวา", session: "d-solis-bill", at: 0),
    Topic(id: "pulse~friday", oracle: "pulse", title: "สรุปทีมวันศุกร์", session: "d-pulse-friday", at: 0),
  ]
  /// many teams at once, to see what a list does with them: one very large, one empty, one with a very long name
  static let crowd: [WireTeam] = [("library", "ห้องสมุดของสะสมและหนังสือเก่าทั้งหมด", 40), ("sales", "ร้านดอกไม้", 15), ("lab", "Research lab", 8), ("drill", "ทีมซ้อมแผนฉุกเฉินประจำเดือน", 6), ("dev", "Dev", 2), ("empty", "ยังไม่มีใคร", 0), ("ops", "Operations", 7), ("book", "ทำหนังสือ", 3)].map { id, name, n in
    WireTeam(id: id, name: name, kind: "team", bots: (0..<n).map { i in WireBot(id: "\(id)-\(i)", name: "\(["scout", "ledger", "ที่ปรึกษา", "harbor", "บัญชี", "relay", "ปั้นคำ", "signal"][i % 8])-\(i + 1)", title: ["ตามราคาคู่แข่ง", "Checks invoices against orders", "ตอบคำถามลูกค้าเรื่องการจัดส่งและคืนสินค้า", "สรุปประชุม"][i % 4], team: id, chief: i == 0, cwd: home("\(id)-\(i)")) }, teams: nil)
  }
  static let teams: [WireTeam] = [
    WireTeam(id: "home", name: "ทีมบ้าน", kind: "team", bots: [
      WireBot(id: "home-homekeeper", name: "homekeeper-oracle", title: "ดูแลเครื่องในบ้าน", team: "home", chief: true, cwd: home("homekeeper"), mainSession: "d-homekeeper"),
      WireBot(id: "home-petkeeper", name: "petkeeper-oracle", title: "ตามแท็กสัตว์เลี้ยง", team: "home", cwd: home("petkeeper"), mainSession: "d-petkeeper"),
      WireBot(id: "home-garden", name: "garden-oracle", title: "รดน้ำและดูแลต้นไม้", team: "home", cwd: home("garden"), mainSession: "d-garden"),
      WireBot(id: "home-kitchen", name: "kitchen-oracle", title: "เมนู ของในตู้เย็น และรายการซื้อ", team: "home", cwd: home("kitchen"), mainSession: "d-kitchen"),
    ], teams: [WireTeamBrief(name: "home", brief: "ดูแลบ้านทั้งหลัง")]),
    WireTeam(id: "studio", name: "ทีมสื่อ", kind: "team", bots: [
      WireBot(id: "studio-pigment", name: "pigment-oracle", title: "ออกแบบภาพ ปก และสี", team: "studio", chief: true, cwd: home("pigment"), mainSession: "d-pigment"),
      WireBot(id: "studio-writer", name: "writer-oracle", title: "เขียนแคปชันและบทพูด", team: "studio", cwd: home("writer"), mainSession: "d-writer"),
      WireBot(id: "studio-sound", name: "sound-oracle", title: "ตัดเสียงและใส่เพลง", team: "studio", cwd: home("sound")),
      WireBot(id: "studio-subtitle", name: "subtitle-oracle", title: "ซับไทยและตรวจคำผิด", team: "studio", cwd: home("subtitle")),
    ], teams: [WireTeamBrief(name: "studio", brief: "คลิปและภาพประจำสัปดาห์")]),
  ]
  static let models: [WireModel] = [
    WireModel(value: "default", displayName: "ค่าเริ่มต้น", description: "Opus 5.6"),
    WireModel(value: "opus", displayName: "Opus 5.6", description: "เก่งที่สุด งานยาก"),
    WireModel(value: "sonnet", displayName: "Sonnet 5.6", description: "เร็ว งานทั่วไป"),
    WireModel(value: "haiku", displayName: "Haiku 5.5", description: "เร็วที่สุด งานสั้น"),
  ]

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
      me("s1", "ตอนนี้ทำอะไรค้างอยู่บ้าง"),
      thinks("s2", "ดูไฟล์งานกับ git ก่อน แล้วค่อยสรุปเป็นข้อ ๆ"),
      uses("s3", "Read", ["file_path": .string(home("solis") + "/ψ/active/tasks.md")]), got("s3", "- กราฟทิศตะวันตก ขาด 22 ธ.ค.\n- รายงานธันวา รอตัวเลขวันสุดท้าย\n- แจ้งเตือนอินเวอร์เตอร์ ยังไม่ได้ลอง"),
      uses("s4", "Bash", ["command": .string("git status --short")]), got("s4", " M scripts/fill_gap.py\n?? charts/west.png"),
      says("s5", "ค้างอยู่ 3 เรื่องครับ\n\n1. **กราฟแผงทิศตะวันตก** ยังขาดข้อมูลวันที่ 22 ธ.ค.\n2. **รายงานเดือนธันวา** ร่างเสร็จแล้ว รอตัวเลขวันสุดท้าย\n3. **แจ้งเตือนอินเวอร์เตอร์** เขียนแล้ว ยังไม่ได้ลองกับเครื่องจริง\n\nเริ่มจากข้อ 1 ดีไหมครับ"),
      me("s6", "ได้เลย ขอดูตัวเลขสัปดาห์นี้ก่อนนะ"),
      uses("s7", "Bash", ["command": .string("just week --json")]), got("s7", "{\"week\": 186.4, \"last\": 172.6}"),
      says("s8", "สัปดาห์นี้ผลิตได้ **186.4 kWh** มากกว่าสัปดาห์ก่อน 8%\n\n| วัน | ผลิต (kWh) | ใช้ (kWh) | เหลือขาย |\n|---|---:|---:|---:|\n| จันทร์ | 28.1 | 19.4 | 8.7 |\n| อังคาร | 29.6 | 18.2 | 11.4 |\n| พุธ | 17.3 | 20.8 | 0.0 |\n| พฤหัส | 30.2 | 19.9 | 10.3 |\n\nวันพุธตกเพราะเมฆมากทั้งบ่าย ไม่ใช่แผงเสีย ดูภาพเมฆได้ที่ [กรมอุตุนิยมวิทยา](https://www.tmd.go.th)", ago(64)),
      me("s9", "เขียนสคริปต์ดึงข้อมูลที่ขาดให้หน่อย อย่าแตะข้อมูลเดิม", ago(21)),
      plan("s10", [("หาช่วงที่ขาด", "completed"), ("เขียนสคริปต์", "completed"), ("รันและเทียบจำนวนแถว", "completed")]),
      uses("s11", "Grep", ["pattern": .string("inverter_id")]), got("s11", "scripts/pull.py:14\nscripts/pull.py:52"),
      uses("s12", "Write", ["file_path": .string(home("solis") + "/scripts/fill_gap.py")]), got("s12", "ok"),
      uses("s13", "Bash", ["command": .string("python3 scripts/fill_gap.py --day 2026-12-22")]), got("s13", "ValueError: day is empty in source", failed: true),
      uses("s14", "Bash", ["command": .string("python3 scripts/fill_gap.py --day 2026-12-22 --from backup")]), got("s14", "288 rows written"),
      says("s15", "เสร็จแล้วครับ สคริปต์เติมเฉพาะวันที่ขาด และไม่เขียนทับแถวเดิม\n\n```python\ndef fill(day: date, source: Source) -> int:\n    # ข้ามแถวที่มีอยู่แล้ว\n    have = {r.at for r in db.rows(day)}\n    new = [r for r in source.rows(day) if r.at not in have]\n    db.insert(new)\n    return len(new)\n```\n\nรันกับวันที่ 22 ธ.ค. ได้ครบ **288 แถว** กราฟทิศตะวันตกเต็มแล้ว ต่อไปผมลองแจ้งเตือนอินเวอร์เตอร์เลยไหมครับ", ago(19)),
    ]
    t["d-solis-west"] = [
      me("w1", "แผงทิศตะวันตกควรล้างเมื่อไหร่"),
      says("w2", "ล้างต้นเดือนมกราดีที่สุดครับ ฝุ่นหน้าแล้งทำให้ผลิตน้อยลงราว 6%", ago(1500)),
    ]
    t["d-solis-bill"] = [
      me("b1", "ค่าไฟเดือนนี้จะประมาณเท่าไหร่"),
      uses("b2", "Bash", ["command": .string("just bill --month 12")]), got("b2", "1284"),
      says("b3", "ประมาณ **1,280 บาท** ครับ ลดจากเดือนก่อน 210 บาท เพราะใช้แอร์ตอนกลางวันมากขึ้น", ago(95)),
    ]
    t["d-petkeeper"] = [
      me("p1", "เหมียวอยู่ไหนแล้ว"),
      says("p2", "อยู่หลังบ้านครับ แท็กส่งสัญญาณเมื่อ 3 นาทีก่อน", ago(180)),
      me("p3", "เพิ่มแจ้งเตือนถ้าออกนอกรั้วเกิน 10 นาที แล้วรันเทสต์ให้ผ่านก่อนส่ง", ago(2)),
      plan("p4", [("อ่านกฎแจ้งเตือนเดิม", "completed"), ("เพิ่มกฎออกนอกรั้ว", "completed"), ("รันเทสต์ทั้งหมด", "in_progress"), ("เปิด PR", "pending")]),
      uses("p5", "Read", ["file_path": .string(home("petkeeper") + "/src/alerts.ts")]), got("p5", "export const rules = […]"),
      uses("p6", "Edit", ["file_path": .string(home("petkeeper") + "/src/alerts.ts")]), got("p6", "ok"),
      says("p7", "เพิ่มกฎแล้ว กำลังรันเทสต์ทั้งชุด"),
      uses("p8", "Bash", ["command": .string("bun test")]),
    ]
    t["d-homekeeper"] = [
      me("h1", "เครื่องในห้องทำงานร้อนไหม"),
      says("h2", "ปกติครับ 47°C พัดลมหมุนช้า", ago(400)),
      me("h3", "อัปเดตกฎสำรองข้อมูล แล้วดันขึ้น GitHub ให้ที", ago(4)),
      uses("h4", "Edit", ["file_path": .string(home("homekeeper") + "/backup/rules.toml")]), got("h4", "ok"),
      uses("h5", "Bash", ["command": .string("git commit -am 'backup: keep 14 days'")]), got("h5", "1 file changed"),
      says("h6", "แก้กฎให้เก็บ 14 วันและ commit แล้วครับ เหลือดันขึ้น GitHub"),
      uses("h7", "Bash", ["command": .string("git push origin main")]),
    ]
    t["d-pulse"] = [
      me("u1", "ช่วยจัดคิวงานวันนี้ให้หน่อย", ago(9)),
      uses("u2", "Bash", ["command": .string("gh issue list --state open")]), got("u2", "7 open"),
      says("u3", "วันนี้มีงานเปิดอยู่ 7 ใบ ใช้เวลารวมราว 3 ชั่วโมง ผมขอให้คุณเลือกงานแรกครับ", ago(8)),
    ]
    t["d-pulse-friday"] = [me("f1", "สรุปงานของทีมสัปดาห์นี้เป็น 5 บรรทัด"), says("f2", "ปิดไป 12 งาน ค้าง 3 งาน งานที่ช้าที่สุดคือหน้าชำระเงิน", ago(2900))]
    t["d-argus"] = [
      me("a1", "โควตาเหลือเท่าไหร่"),
      says("a2", "เหลือ 11% ของสัปดาห์นี้ครับ", ago(700)),
      me("a3", "ทำรายงานการใช้งานทั้งเดือนให้หน่อย", ago(31)),
      WireMessage(role: "assistant", uuid: "a4", model: "<synthetic>", at: ms(ago(31)), blocks: [WireBlock(type: "text", text: "You've hit your weekly limit · resets Dec 28 at 2am (Asia/Bangkok)")]),
    ]
    t["d-pigment"] = [
      me("g1", "ปกบทความโซลาร์ ขอโทนอุ่น ๆ แบบรูปนี้", ago(52), image: picture),
      uses("g2", "Read", ["file_path": .string(home("pigment") + "/covers/brief.md")]), got("g2", "ok"),
      uses("g3", "Bash", ["command": .string("just cover --draft 3")]), got("g3", "3 drafts"),
      says("g4", "ทำไว้ 3 แบบครับ ผมชอบแบบที่ 2 ที่สุด พื้นสีส้มอ่อน ตัวหนังสืออ่านง่ายทั้งบนมือถือและคอม\n\n> แบบ 1 ดูสว่างไป แบบ 3 ตัวหนังสือเล็ก\n\nเลือกแบบไหนดีครับ", ago(46)),
    ]
    t["d-viral"] = [
      me("v1", "คลิปเมื่อวานเป็นยังไงบ้าง"),
      says("v2", "ยอดดู 18,200 ครั้งใน 24 ชั่วโมงแรก", ago(330)),
      me("v3", "เตรียมคลิปวันนี้เลย", ago(320)),
      says("v4", "ตัดเสร็จแล้วครับ ยาว 34 วินาที รอคุณดูก่อนลง", ago(140)),
    ]
    t["d-odin"] = [me("o1", "สัปดาห์ก่อนเราตกลงเรื่องสำรองข้อมูลว่ายังไง"), says("o2", "ตกลงว่าเก็บ 14 วันบนเครื่องบ้าน และทดสอบกู้คืนทุกวันอาทิตย์ครับ", ago(4400))]
    t["d-garden"] = [me("ga1", "วันนี้ต้องรดน้ำไหม"), says("ga2", "ไม่ต้องครับ เมื่อคืนฝนตก 12 มม. ดินยังชื้น", ago(600))]
    t["d-kitchen"] = [me("k1", "ของในตู้เย็นหมดอะไรบ้าง"), says("k2", "ไข่ นม และเต้าหู้ครับ ใส่รายการซื้อไว้แล้ว", ago(820))]
    t["d-writer"] = [me("wr1", "ขอแคปชันสั้น ๆ 3 แบบ"), says("wr2", "ได้ 3 แบบครับ แบบแรกสั้นสุด 42 ตัวอักษร", ago(1300))]
    // a long one: a hundred and fifty messages to scroll through
    t["d-viral"] = (1...75).flatMap { n in [me("vm\(n)", "คลิปที่ \(n) เป็นยังไงบ้าง"), says("va\(n)", "คลิปที่ \(n) ยอดดู \(n * 137) ครั้ง" + (n % 3 == 0 ? "\n\n- ช่วงที่คนออกมากที่สุดคือวินาทีที่ \(n % 20 + 3)\n- คนดูจบ \(30 + n % 40)%" : ""))] } + t["d-viral"]!
    for (id, _, _, _, last, minutes) in fleet { t[id] = [me(id + "1", "ทำต่อให้จบ"), says(id + "2", last, ago(minutes))] }
    return t
  }
  /// session, title, repo, state, last words, minutes ago
  static let fleet: [(String, String, String, String, String, Double)] = [
    ("d-fl1", "แก้หน้าแรกให้โหลดเร็วขึ้น", "demo-shop", "work", "ลดรูปหน้าแรกเหลือ 180 KB แล้ว", 1),
    ("d-fl2", "ย้ายฐานข้อมูลรอบที่ 2", "demo-store-api", "idle", "ย้ายครบ 41 ตาราง รอตรวจ", 26),
    ("d-fl3", "เขียนคู่มือพนักงานใหม่", "demo-handbook", "idle", "ร่างบทที่ 3 เสร็จแล้ว", 74),
    ("d-fl4", "เฝ้าราคาแผงโซลาร์", "demo-prices", "work", "กำลังอ่านร้านที่ 4 จาก 9", 3),
  ]
  static func rooms() -> [WireRoom] {
    func m(_ id: String, _ from: String, _ name: String, _ text: String, _ minutes: Double) -> WireRoomMessage { WireRoomMessage(id: id, at: ms(ago(minutes)), from: from, name: name, text: text) }
    return [
      WireRoom(id: "newyear", name: "แผนปีใหม่", workspace: "home", members: ["home-homekeeper", "home-kitchen", "home-garden"], createdAt: ms(ago(3000)), messages: [
        m("n1", "you", "you", "ปีใหม่มีแขก 12 คน ช่วยกันวางแผนหน่อย", 38),
        m("n2", "home-homekeeper", "homekeeper-oracle", "ที่นั่งในบ้านมี 8 ที่ ต้องจัดโต๊ะที่ลานเพิ่ม 4 ที่ครับ @kitchen ช่วยคิดเมนูที่ยกออกไปกินข้างนอกได้ง่าย", 37),
        m("n3", "home-kitchen", "kitchen-oracle", "เสนอ 3 อย่างค่ะ\n\n- หมูย่างจิ้มแจ่ว ทำล่วงหน้าได้\n- ส้มตำ ตำสดหน้างาน\n- ข้าวเหนียวมะม่วง\n\nงบวัตถุดิบราว **2,400 บาท**", 36),
        m("n4", "you", "you", "ดีเลย @garden ลานพร้อมไหม", 3),
      ]),
      WireRoom(id: "cover", name: "ปกสัปดาห์นี้", workspace: "studio", members: ["studio-pigment", "studio-writer"], createdAt: ms(ago(9000)), messages: [
        m("c1", "you", "you", "ขอปกกับแคปชันของคลิปวันศุกร์", 1600),
        m("c2", "studio-pigment", "pigment-oracle", "ปกเสร็จแล้ว ใช้พื้นส้มอ่อน", 1590),
        m("c3", "studio-writer", "writer-oracle", "แคปชันเสร็จแล้วค่ะ สั้น 42 ตัวอักษร", 1580),
      ]),
    ]
  }
  static func tasks() -> [WireTask] {
    [
      WireTask(id: "k1", title: "รันเทสต์กฎออกนอกรั้ว", detail: "รันทั้งชุดแล้วสรุปว่าอันไหนตก", workspace: "home", bot: "home-petkeeper", status: "doing", by: "you", sessionId: "job-k1", createdAt: ms(ago(6))),
      WireTask(id: "k2", title: "ตรวจว่าไฟล์สำรองเปิดได้จริง", detail: "กู้คืน 1 ไฟล์ลงโฟลเดอร์ชั่วคราวแล้วเทียบ", workspace: "home", bot: "home-homekeeper", status: "todo", by: "you", createdAt: ms(ago(80))),
      WireTask(id: "k3", title: "รายการซื้อของสำหรับ 12 คน", detail: "แยกตามร้าน", workspace: "home", bot: "home-kitchen", status: "done", by: "you", result: "แยกเป็น 2 ร้าน รวม **18 รายการ** ราว 2,400 บาท\n\n1. ตลาดสด: หมู ผัก มะม่วง\n2. ซูเปอร์: ข้าวเหนียว กะทิ น้ำแข็ง", sessionId: "d-kitchen", createdAt: ms(ago(150)), finishedAt: ms(ago(140))),
      WireTask(id: "k4", title: "แคปชันคลิปวันศุกร์", detail: "3 แบบ สั้น กลาง ยาว", workspace: "studio", bot: "studio-writer", status: "done", by: "pigment", result: "ได้ครบ 3 แบบ แบบสั้น 42 ตัวอักษร", sessionId: "d-writer", createdAt: ms(ago(1700)), finishedAt: ms(ago(1690))),
      WireTask(id: "k5", title: "ปรับสีปกให้ตรงแบรนด์", detail: "เทียบกับชุดสีล่าสุด", workspace: "studio", bot: "studio-pigment", status: "todo", by: "you", createdAt: ms(ago(200))),
      WireTask(id: "k6", title: "ดึงซับจากคลิปยาว", detail: "คลิป 48 นาที", workspace: "studio", bot: "studio-subtitle", status: "failed", by: "you", result: "ไฟล์เสียงเสียช่วงนาทีที่ 31", createdAt: ms(ago(420)), finishedAt: ms(ago(400))),
    ]
  }
}
