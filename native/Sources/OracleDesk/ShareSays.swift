import Foundation
import OracleCore
import OracleKit

// Every sentence that a friend reads, in one place: a stranger to this app has only these to go by. h: who shares, c: the oracle, y: the friend, as whoever shares calls them

@MainActor enum ShareSays {
  // ── invited ──
  static func invites(_ h: String?, _ c: String?) -> String { if let h, let c { L("\(h) ชวนคุณเข้าแชทกับ \(c)", "\(h) invites you to a chat with \(c)") } else { L("เพื่อนชวนคุณเข้าแชท", "A friend invites you to a chat") } }
  static func what(_ h: String?, _ c: String?) -> String {
    if let h, let c { L("\(c) เป็น AI ที่ทำงานอยู่บนคอมของ \(h) คุณจะเห็นทั้งสองคุยกันสด ๆ", "\(c) is an AI that works on \(h)'s computer. You see the two of them talk, live") }
    else { L("คุณจะเห็นเพื่อนคุยกับ AI ของเขาสด ๆ", "You see your friend talk with their AI, live") }
  }
  static var asks: String { L("ขอเข้าแชท", "Ask to come in") }
  static func name(_ y: String) -> String { L("คุณเข้าไปในชื่อ \(y)", "You go in as \(y)") }
  /// nobody vouches for the name in a link, and a line from device to device shows each the other's address
  static var careful: String { L("เข้าเฉพาะเมื่อรู้ว่าใครส่งลิงก์นี้มา เขาจะเห็นที่อยู่อินเทอร์เน็ตของคุณ", "Go in only when you know who sent this link. They will see your internet address") }

  /// in the finder: nothing has happened yet
  static var opensPage: String { L("เปิดคำเชิญ ยังไม่มีใครรู้จนกว่าคุณจะกดขอเข้า", "Open the invitation. Nobody is told before you ask to come in") }

  // ── at the door ──
  static func tell(_ h: String?) -> String { h.map { L("บอกเลขนี้กับ \($0)", "Tell \($0) this number") } ?? L("บอกเลขนี้กับเพื่อนที่ชวน", "Tell your friend this number") }
  static func sendNumber(_ h: String?) -> String { h.map { L("ส่งเลขให้ \($0)…", "Send it to \($0)…") } ?? L("ส่งเลขให้เพื่อน…", "Send it to your friend…") }
  static var copyNumber: String { L("คัดลอกเลข", "Copy the number") }
  static var copied: String { L("คัดลอกแล้ว", "Copied") }
  /// what goes to the other one, through whatever they write to each other
  static func number(_ n: String) -> String { L("เลขเข้าแชทของฉันคือ \(n)", "My number for the chat is \(n)") }
  static func waitsFor(_ h: String?) -> String { h.map { L("รอ \($0) พิมพ์เลขนี้", "Waits for \($0) to type it") } ?? L("รอเพื่อนพิมพ์เลขนี้", "Waits for your friend to type it") }
  static func stillWaits(_ h: String?) -> String { h.map { L("\($0) ยังไม่ได้พิมพ์เลข ลองส่งไปอีกครั้ง", "\($0) has not typed it yet. Send it once more") } ?? L("เพื่อนยังไม่ได้พิมพ์เลข ลองส่งไปอีกครั้ง", "Your friend has not typed it yet. Send it once more") }
  static var stays: String { L("ออกไปแอปอื่นแล้วกลับมาได้ เลขไม่เปลี่ยน", "You can go to another app and come back. The number stays") }
  static func looksFor(_ h: String?) -> String { h.map { L("กำลังหา Mac ของ \($0)", "Looking for \($0)'s Mac") } ?? L("กำลังหา Mac ของเพื่อน", "Looking for your friend's Mac") }
  static func asleep(_ h: String?) -> String { h.map { L("ยังไม่มีใครตอบจาก Mac ของ \($0)", "\($0)'s Mac does not answer") } ?? L("ยังไม่มีใครตอบจาก Mac ของเพื่อน", "Your friend's Mac does not answer") }
  static func asleepMore(_ until: Date?) -> String {
    let by = until.map(when)
    return L("Mac อาจหลับอยู่ พอตื่นเลขจะขึ้นตรงนี้เอง ลิงก์ใช้ได้" + (by.map { "ถึง\($0)" } ?? "หนึ่งวัน") + " แต่ถ้าเพื่อนปิดแอปไปแล้ว ต้องขอลิงก์ใหม่", "It may be asleep: the number comes up here by itself when it wakes. The link is good " + (by.map { "until \($0)" } ?? "for a day") + ", but if the app there was closed, you need a new one")
  }
  static func wakeWord() -> String { L("ฉันอยู่หน้าประตูแล้ว เปิด Mac ให้หน่อย", "I am at the door. Please wake your Mac") }
  static func sendWord(_ h: String?) -> String { h.map { L("ทักไปบอก \($0)…", "Send \($0) a word…") } ?? L("ทักไปบอกเพื่อน…", "Send your friend a word…") }
  static var copyWord: String { L("คัดลอกข้อความนี้ไปบอก", "Copy these words to send") }
  static var noNet: String { L("ยังต่อเน็ตไม่ได้", "No internet yet") }
  static var noNetMore: String { L("พอมีเน็ตแล้วจะเคาะให้เอง", "It knocks by itself when there is") }
  static var full: String { L("หน้าประตูคนเต็ม", "Too many stand at the door") }
  static func fullMore(_ h: String?) -> String { h.map { L("มีคนอื่นใช้ลิงก์นี้ด้วย บอก \($0) ไว้ก็ดี จะลองใหม่ให้เองในอีกครู่", "Others came with the same link: \($0) should know. It tries again by itself in a moment") } ?? L("มีคนอื่นใช้ลิงก์นี้ด้วย จะลองใหม่ให้เองในอีกครู่", "Others came with the same link. It tries again by itself in a moment") }
  /// under a number that is there already
  static func doorAway(_ h: String?, _ d: Date) -> String { let t = Say.hour(d); return h.map { L("Mac ของ \($0) หายไปตอน \(t) เลขนี้ยังใช้ได้เมื่อกลับมา", "\($0)'s Mac has been away since \(t). The number is still good when it is back") } ?? L("Mac ของเพื่อนหายไปตอน \(t) เลขนี้ยังใช้ได้เมื่อกลับมา", "Your friend's Mac has been away since \(t). The number is still good when it is back") }
  static var doorNoNet: String { L("เน็ตหลุด กำลังต่อให้ใหม่ เลขนี้ยังใช้ได้", "The line is gone and comes back by itself. The number is still good") }

  // ── inside ──
  static func whose(_ h: String) -> String { L("AI ของ \(h)", "\(h)'s AI") }
  static func way(_ direct: Bool) -> String { direct ? L("ต่อตรง", "direct") : L("ผ่านตัวกลาง อ่านไม่ได้", "through a server that cannot read it") }
  static var comesBack: String { L("กำลังต่อให้ใหม่", "coming back") }
  static var from: String { L("คุณเห็นแชทตั้งแต่ตรงนี้ลงไป", "You see the chat from here on") }
  static func isAI(_ h: String, _ c: String) -> String { L("\(c) เป็น AI ที่ทำงานบนคอมของ \(h)", "\(c) is an AI that works on \(h)'s computer") }
  /// where the friend's words go
  static func goes(_ h: String, _ c: String, writes: Bool, free: Bool) -> String {
    !writes ? watches(h) : free ? freeNow(h, c) : L("ข้อความของคุณไปหา \(h) ก่อน แล้ว \(h) ส่งต่อให้", "What you write goes to \(h) first, and \(h) sends it on")
  }
  static func watches(_ h: String) -> String { L("\(h) ให้คุณดูอย่างเดียว", "\(h) lets you watch, without writing") }
  static func freeNow(_ h: String, _ c: String) -> String { L("ตอนนี้ข้อความของคุณไปถึง \(c) เลย \(h) ไม่ต้องกดส่ง", "Your words go straight to \(c) now. \(h) need not send them") }
  static var nothingYet: String { L("ยังไม่มีใครพูดอะไร", "Nobody has said anything yet") }
  static var older: String { L("กำลังเปิดข้อความเก่า", "Loading what came before") }
  static func steps(_ n: Int) -> String { let s = many(n); return L("ทำไป \(s) ขั้น", n == 1 ? "1 step" : "\(s) steps") }
  static func files(_ n: Int) -> String { let s = many(n); return L("แนบรูปหรือไฟล์ \(s) อย่าง", n == 1 ? "1 picture or file" : "\(s) pictures or files") }
  static func gap(_ h: String, _ minutes: Int?) -> String { minutes.map { let t = Say.took(Double(min(max($0, 1), 6000)) * 60); return L("\(h) พักไป \(t)", "\(h) paused for \(t)") } ?? L("\(h) พักไปครู่หนึ่ง", "\(h) paused for a while") }
  static func other(_ c: String) -> String { L("\(c) ทำเรื่องอื่นด้วย ไม่ได้แสดงที่นี่", "\(c) did something else, too, that is not shown here") }
  static func works(_ c: String) -> String { L("\(c) กำลังทำงาน", "\(c) is at work") }
  static func asking(_ h: String, _ c: String) -> String { L("\(c) กำลังถาม \(h) อยู่", "\(c) is asking \(h) something") }
  static var waitsToo: String { L("ข้อความของคุณรอก่อน", "Your words wait") }
  static func sleeps(_ c: String) -> String { L("\(c) หลับอยู่", "\(c) is asleep") }
  static func rests(_ h: String) -> String { L("\(h) พักไว้ก่อน ระหว่างนี้ไม่มีอะไรใหม่มาที่นี่", "\(h) has paused. Nothing new comes here meanwhile") }
  static var readOn: String { L("อ่านต่อ", "Read on") }
  static var newest: String { L("ไปข้อความล่าสุด", "To the newest words") }

  // ── what the friend writes ──
  static func field(_ h: String, _ c: String, free: Bool) -> String { free ? L("เขียนถึง \(c)", "Write to \(c)") : L("เขียนถึง \(h) กับ \(c)", "Write to \(h) and \(c)") }
  static var send: String { L("ส่ง", "Send") }
  static var going: String { L("กำลังส่ง", "On its way") }
  static var goesLater: String { L("ส่งให้เองเมื่อต่อได้", "Goes by itself when the line is back") }
  static func waits(_ h: String) -> String { L("รอ \(h) กดส่ง", "Waits for \(h)") }
  static func sent(_ h: String, _ c: String) -> String { L("\(h) ส่งให้ \(c) แล้ว", "\(h) sent it to \(c)") }
  static func not(_ h: String) -> String { L("\(h) ไม่ได้ส่งข้อความนี้", "\(h) did not send this one") }
  static var again: String { L("แก้แล้วเสนอใหม่", "Change it and offer it again") }
  static var away: String { L("เอาออก", "Take it away") }
  static func tooLong(_ n: Int) -> String { let s = n.formatted(.number.locale(Locale(identifier: "en_US"))); return L("ยาวเกินไป \(s) ตัวอักษร", "Too long by \(s) letters") }
  static func enough(_ h: String) -> String { L("มีหลายข้อความรอ \(h) อยู่แล้ว รอให้กดส่งก่อน", "Several already wait for \(h)") }
  static var wordsOnly: String { L("ที่นี่ส่งได้แต่ข้อความ", "Only words can be sent here") }

  // ── when a line is gone ──
  static var lineGone: String { L("เน็ตหลุด กำลังต่อให้ใหม่ พิมพ์ต่อได้เลย", "The line is gone. It comes back by itself, keep writing") }
  static func macGone(_ h: String, _ d: Date) -> String { let t = Say.hour(d); return L("Mac ของ \(h) หายไปตอน \(t) กลับมาเมื่อไหร่จะต่อให้เอง", "\(h)'s Mac has been away since \(t). It goes on by itself when it is back") }

  // ── over ──
  static func over(_ why: ShareVisit.Over, _ h: String?, lost: Date? = nil) -> (title: String, more: String) {
    let who = h ?? L("เพื่อน", "Your friend")
    // (nobody has pressed anything: that Mac did not come back)
    if let lost, why == .stopped { let t = Say.hour(lost); return (L("Mac ของ \(who) หายไปนานเกินไป", "\(who)'s Mac has not come back"), L("หายไปตั้งแต่ \(t) แชทนี้จึงจบ อยากคุยต่อขอลิงก์ใหม่ได้เลย ไม่มีอะไรของแชทนี้เก็บไว้ในเครื่องคุณ", "It was gone since \(t), so this chat is over. To go on, ask \(h ?? "your friend") for a new link. Nothing of it is kept on this device")) }
    return switch why {
    case .used: (L("คำเชิญนี้ปิดไปแล้ว", "This invitation is closed"), L("มีคนใช้ไปแล้ว หรือหมดเวลา ขอลิงก์ใหม่จาก\(h.map { " \($0) " } ?? "เพื่อน")ได้เลย", "Somebody has used it, or its time is over. Ask \(h ?? "your friend") for a new link"))
    case .stopped: (L("\(who) ปิดแชทนี้แล้ว", "\(who) has closed this chat"), thanks)
    case .moved: (L("\(who) เริ่มแชทใหม่ แชทนี้จบแล้ว", "\(who) began a new chat. This one is over"), thanks)
    case .time: (L("แชทนี้เปิดมาครบเวลาแล้ว", "This chat was open for as long as it may be"), L("ถ้ายังคุยกันไม่จบ ขอลิงก์ใหม่จาก \(who) ได้เลย ไม่มีอะไรของแชทนี้เก็บไว้ในเครื่องคุณ", "Not done yet? Ask \(h ?? "your friend") for a new link. Nothing of it is kept on this device"))
    case .swapped: (L("หยุดไว้ก่อน เลขเปลี่ยนเอง", "Stopped: the number changed by itself"), L("อาจมีคนแทรกอยู่ระหว่างคุณกับ\(h.map { " \($0)" } ?? "เพื่อน") อย่าบอกเลขใคร แล้วขอลิงก์ใหม่ด้วยทางอื่นที่ไม่ใช่ทางเดิม", "Somebody may stand between you and \(h ?? "your friend"). Tell nobody the number, and ask for a new link by another way than this one came"))
    case .left: (L("คุณออกจากแชทแล้ว", "You have left the chat"), thanks)
    }
  }
  static var thanks: String { L("ขอบคุณที่แวะมา ไม่มีอะไรของแชทนี้เก็บไว้ในเครื่องคุณ", "Thank you for coming. Nothing of it is kept on this device") }
  static var done: String { L("เสร็จแล้ว", "Done") }
  static var close: String { L("ปิด", "Close") }
  static var ownAI: String { L("อยากมี AI แบบนี้ของตัวเอง", "An AI like this of your own") }
  static var copyDraft: String { L("คัดลอกที่พิมพ์ค้างไว้", "Copy what you were writing") }
  static let home = URL(string: "https://desk.buildwithoracle.com")!

  // ── a link that is none ──
  static func odd(_ o: Visits.Odd) -> (title: String, more: String) {
    switch o {
    case .cut: (L("ลิงก์นี้มาไม่ครบ", "This link is not complete"), L("คัดลอกจากข้อความของเพื่อนมาให้ครบทั้งเส้น หรือให้ส่งมาอีกครั้ง", "Copy all of it out of your friend's message, or ask for it once more"))
    case .newer: (L("คำเชิญนี้ต้องใช้แอปรุ่นใหม่กว่า", "This invitation needs a newer app"), L("อัปเดต Oracle Desk แล้วเปิดลิงก์เดิมอีกครั้ง", "Update Oracle Desk, then open the same link once more"))
    case .nothing: (L("ที่คัดลอกไว้ไม่ใช่ลิงก์คำเชิญ", "What you copied is no invitation"), L("คัดลอกลิงก์ที่เพื่อนส่งมา แล้วลองอีกครั้ง", "Copy the link that your friend sent, then try again"))
    }
  }

  // ── from one to the other, and out ──
  static func otherMore(_ h: String?) -> String { L("ถ้าไป คุณจะออกจากแชทของ\(h.map { " \($0)" } ?? "เพื่อน") และจะกลับมาต้องขอลิงก์ใหม่", "If you go there you leave \(h ?? "your friend")'s chat, and to come back you need a new link") }
  static func stay(_ h: String?) -> String { L("อยู่ในแชทของ\(h.map { " \($0) " } ?? "เพื่อน")ต่อ", "Stay in \(h ?? "your friend")'s chat") }
  static var go: String { L("ไปแชทใหม่", "Go to the new one") }
  static var leave: String { L("ออก", "Leave") }
  static func leaves(_ h: String) -> String { L("ออกจากแชทของ \(h) ไหม", "Leave \(h)'s chat?") }
  static var leavesMore: String { L("จะกลับเข้ามาต้องขอลิงก์ใหม่", "To come back you need a new link") }
  static var stayHere: String { L("อยู่ต่อ", "Stay") }
  static var own: String { L("ไปดู Desk ของฉัน", "To my own Desk") }
  static func back(_ h: String?, _ c: String?) -> String { if let h, let c { L("แชทของ \(h) กับ \(c)", "\(h)'s chat with \(c)") } else { L("แชทของเพื่อน", "Your friend's chat") } }

  // ── for the ear: what changed on the page ──
  static func hears(_ s: ShareVisit.Stand, _ h: String?, _ c: String?) -> String? {
    switch s {
    case .door(let n?): tell(h) + ", " + n.map(String.init).joined(separator: " ")
    case .inside: L("เข้ามาในแชทแล้ว", "You are in the chat")
    case .over(let why): over(why, h).title
    default: nil
    }
  }

  // ── numbers and times, out of a stranger's hand ──
  static func many(_ n: Int) -> String { n > 999 ? "999+" : "\(max(1, n))" }
  /// "พรุ่งนี้ 22:15": so it stands behind "ถึง"
  static func when(_ d: Date) -> String {
    let c = Calendar.current
    return c.isDateInToday(d) ? L(" ", "") + Say.hour(d) : c.isDateInTomorrow(d) ? L("พรุ่งนี้ ", "tomorrow ") + Say.hour(d) : L("วันที่ ", "") + Say.day(d)
  }
}
