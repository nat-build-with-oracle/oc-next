import Foundation
import OracleCore
import OracleKit

/// bots that nobody has, for pictures: `--demo`, or any `--scene`. Other days of theirs by a step: state=usual|fresh|calm|hard|off, and at=token|people|done|new for a page of registration that is half filled in
@MainActor @Observable final class MadeUp: PostOffice {
  /// (the steps of a picture come in by way of the pages)
  @ObservationIgnored static weak var shown: MadeUp?
  var bots: [BotNow] = []
  var lanes: [Lane] = []
  var left: [Mail] = []
  var answered = 0
  var trouble: String?
  var rules: [String: Rule] = [:]
  let command = "/demo/discord"
  private static let faces = ["fern": ("🌿", "#2F6B4A"), "otter": ("🦦", "#7A5136"), "moth": ("🌙", "#4B4A86"), "wren": ("🐦", "#8A4A5C"), "heron": ("🪶", "#2C6C7C")]
  var homes: [(name: String, folder: String)] { [("Wren", "/demo/wren"), ("Heron", "/demo/heron")].filter { h in !bots.contains { $0.bot.folder == h.1 } } }
  init() { _ = state("usual"); Self.shown = self }

  private func bot(_ id: String, _ t: String) -> Bot { Bot(id: id, title: t, folder: "/demo/\(id)") }
  private func now(_ b: Bot, _ line: Gateway.Line, _ d: Doing, _ waits: Int = 0) -> BotNow { BotNow(bot: b, name: name(b).capitalized, face: face(b), line: line, doing: d, waits: waits) }
  private func name(_ b: Bot) -> String { String(b.id.prefix { $0 != "-" }) }
  private func face(_ b: Bot) -> Face? { Self.faces[name(b)].map { Face(emoji: $0.0, color: $0.1) } }
  private func at(_ h: Int, _ m: Int) -> Double { Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: .now)!.timeIntervalSince1970 }
  private func mail(_ b: Bot, _ n: Int, _ who: String, _ t: String, _ a: Double, _ s: Stand = .waits) -> Mail { Mail(bot: b.id, id: "\(n)", chat: "1", text: t, who: who, room: "garden", stand: s, isQuiet: s == .heard, at: a, moved: a) }
  private func lane(_ b: Bot, _ d: Doing, _ w: Why?, _ waits: [Mail], open: [Mail] = [], together: Bool = true) -> Lane { Lane(bot: b, name: name(b).capitalized, face: face(b), goesTogether: together, doing: d, why: w, waits: waits, open: open, isHeld: w == .held) }

  func state(_ s: String) -> Bool {
    let fern = bot("fern", "Garden Helper"), otter = bot("otter", "River Guide"), moth = bot("moth", "Night Watch"), wren = bot("wren", "Song Box"), heron = bot("heron", "Lake Post")
    let roses = L("กุหลาบเป็นยังไงบ้าง", "How are the roses?"), tulips = L("แล้วทิวลิปล่ะ", "And the tulips?"), rain = L("พรุ่งนี้ฝนจะตกนะ", "It will rain tomorrow"), stars = L("ช่วยดูแผนที่ดาวให้หน่อย", "Can you look at the star map?"), river = L("แม่น้ำลึกแค่ไหน", "How deep is the river?"), song = L("เมื่อเช้านกตัวไหนร้อง", "Which bird sang this morning?")
    (bots, lanes, left, answered, trouble, rules) = ([], [], [], 24, nil, ["moth": Rule(wakes: true)])
    switch s {
    case "usual":
      lanes = [
        lane(fern, .works, .works, [mail(fern, 1, "Mali", roses, at(18, 2)), mail(fern, 2, "Mali", tulips, at(18, 2)), mail(fern, 3, "Ton", rain, at(18, 4))]),
        lane(moth, .asleep, .asleep, [mail(moth, 4, "Ton", stars, at(17, 40))]),
        lane(otter, .asks, .asks, [mail(otter, 5, "Mali", river, at(17, 58))]),
      ]
      bots = [now(fern, .live, .works, 3), now(otter, .live, .asks, 1), now(moth, .live, .asleep, 1), now(wren, .refused("4004 Authentication failed."), .free(since: 0))]
    case "calm": bots = [now(fern, .live, .free(since: 0)), now(otter, .live, .works), now(moth, .live, .asleep)]
    case "fresh", "off": (answered, rules, trouble) = (0, [:], s == "off" ? "off" : nil)
    case "hard":
      let hour = Date.now.timeIntervalSince1970 - 3600, six = at(18, 0)
      lanes = [
        lane(fern, .typing, .typing, [mail(fern, 1, "Mali", roses, at(18, 2))]),
        lane(otter, .limit(until: at(21, 0), isTold: true), .limit(until: at(21, 0), isTold: true), [mail(otter, 2, "Mali", river, at(17, 58)), mail(otter, 3, "Ton", rain, at(18, 4))]),
        lane(heron, .limit(until: at(18, 30), isTold: false), .limit(until: at(18, 30), isTold: false), [mail(heron, 4, "Ton", L("เช้านี้ที่ทะเลสาบเงียบไหม", "Is the lake quiet this morning?"), six)]),
        lane(wren, .signedOut, .signedOut, [mail(wren, 5, "Mali", song, six)]),
        lane(moth, .asleep, .wakeFailed(until: nil), [mail(moth, 6, "Ton", stars, at(17, 40))]),
        // (the same oracles once more: there are only so many made-up names)
        lane(bot("fern-2", "Garden Night"), .free(since: 0), .before, [mail(fern, 8, "Mali", tulips, at(18, 9))], open: [mail(fern, 7, "Ton", roses, hour, .given)]),
        lane(bot("otter-2", "River Night"), .works, .held, [mail(otter, 9, "Mali", rain, six)]),
      ]
      left = [mail(otter, 10, "Mali", river, at(16, 20), .heard), mail(moth, 11, "Ton", stars, at(9, 5), .givenUp)]
      bots = [now(fern, .live, .typing, 1), now(otter, .deaf, .limit(until: at(21, 0), isTold: true), 2), now(moth, .refused("4014 Disallowed intent(s)."), .asleep, 1), now(wren, .refused("4004 Authentication failed."), .signedOut, 1), now(heron, .refused("4013 Invalid intent(s)."), .limit(until: at(18, 30), isTold: false), 1)]
    default: return false
    }
    return true
  }
  /// how far somebody is with the page of registration
  func fill(_ s: String, _ p: Pages) -> Bool {
    var d = Draft()
    (d.name, d.folder, d.others) = ("Heron", "/demo/heron", 0)
    if s != "new" { d.token = "a-token-of-nobody" }
    switch s {
    case "token": break
    case "people": d.isAlone = true
    case "done": (d.token, d.isDone) = ("", true)
    case "new": d = Draft(bot: bot("wren", "Song Box"))
    default: return false
    }
    p.page = .register; p.draft = d
    return true
  }

  func act(_ d: Deed) async -> String? {
    switch d {
    case .hold(let id, let on): if let i = lanes.firstIndex(where: { $0.id == id }) { lanes[i].isHeld = on; lanes[i].why = on ? .held : .works }
    case .rule(let id, let r): rules[id] = r
    case .takeOut(let b, let id):
      left.removeAll { $0.bot == b && $0.id == id }
      for i in lanes.indices { lanes[i].waits.removeAll { $0.bot == b && $0.id == id } }
      lanes.removeAll { $0.waits.isEmpty && $0.open.isEmpty }
    case .again(let b, let id): left.removeAll { $0.bot == b && $0.id == id }
    default: break
    }
    return nil
  }
  func others(in folder: String) async -> Int { 0 }
}
