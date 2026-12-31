import Foundation
import OracleKit

/// four bots that nobody has, for pictures: `--demo`, or any `--scene`
@MainActor @Observable final class MadeUp: PostOffice {
  var bots: [BotNow] = []
  var lanes: [Lane] = []
  var left: [Mail] = []
  var answered = 24
  var trouble: String?
  var rules: [String: Rule] = ["moth": Rule(wakes: true)]
  var homes: [(name: String, folder: String)] { [("Wren", "/demo/wren"), ("Heron", "/demo/heron")] }
  init() {
    func b(_ id: String, _ t: String) -> Bot { Bot(id: id, title: t, folder: "/demo/\(id)") }
    let fern = b("fern", "Garden Helper"), otter = b("otter", "River Guide"), moth = b("moth", "Night Watch"), wren = b("wren", "Song Box")
    func at(_ h: Int, _ m: Int) -> Double { Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: .now)!.timeIntervalSince1970 }
    func mail(_ b: Bot, _ n: Int, _ who: String, _ t: String, _ a: Double) -> Mail { Mail(bot: b.id, id: "\(n)", chat: "1", text: t, who: who, room: "garden", at: a, moved: a) }
    lanes = [
      Lane(bot: fern, name: "Fern", doing: .works, why: .works, waits: [mail(fern, 1, "Mali", L("กุหลาบเป็นยังไงบ้าง", "How are the roses?"), at(18, 2)), mail(fern, 2, "Mali", L("แล้วทิวลิปล่ะ", "And the tulips?"), at(18, 2)), mail(fern, 3, "Ton", L("พรุ่งนี้ฝนจะตกนะ", "It will rain tomorrow"), at(18, 4))], open: [], isHeld: false),
      Lane(bot: moth, name: "Moth", doing: .asleep, why: .asleep, waits: [mail(moth, 4, "Ton", L("ช่วยดูแผนที่ดาวให้หน่อย", "Can you look at the star map?"), at(17, 40))], open: [], isHeld: false),
      Lane(bot: otter, name: "Otter", doing: .asks, why: .asks, waits: [mail(otter, 5, "Mali", L("แม่น้ำลึกแค่ไหน", "How deep is the river?"), at(17, 58))], open: [], isHeld: false),
    ]
    bots = [BotNow(bot: fern, name: "Fern", line: .live, doing: .works, waits: 3), BotNow(bot: otter, name: "Otter", line: .live, doing: .asks, waits: 1), BotNow(bot: moth, name: "Moth", line: .live, doing: .asleep, waits: 1), BotNow(bot: wren, name: "Wren", line: .refused("4004"), doing: .free(since: 0), waits: 0)]
  }
  func act(_ d: Deed) async -> String? {
    switch d {
    case .hold(let id, let on): if let i = lanes.firstIndex(where: { $0.id == id }) { lanes[i].isHeld = on; lanes[i].why = on ? .held : .works }
    case .rule(let id, let r): rules[id] = r
    default: break
    }
    return nil
  }
  func others(in folder: String) async -> Int { 0 }
}
