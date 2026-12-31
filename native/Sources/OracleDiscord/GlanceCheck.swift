import Foundation

/// part of `OracleDiscord rules`: a terminal is read right, from what one looked like (Claude Code 2.1.358)
enum GlanceCheck {
  static func run() -> Int32 {
    var failed: Int32 = 0
    func check(_ what: String, _ ok: Bool, _ more: Any? = nil) { print("\(ok ? "ok   " : "FAIL ") \(what)\(ok ? "" : "   \(more ?? "")")"); if !ok { failed += 1 } }
    let now = 1_800_000_000.0, id = "00000000-0000-4000-8000-000000000001"
    func seen(_ status: String, field: String?, foot: String, last: String = #"{"type":"assistant","message":{"model":"some-model"}}"#, said: Double = 1_799_999_000) -> Glance? {
      Glance.read(Data(("@@AGENT {\"result\":{\"agent\":{\"agent_session\":{\"value\":\"\(id)\"},\"agent_status\":\"\(status)\"}}}\n@@SAID \(Int(said))\n@@LAST \(last)\n@@FIELD\n" + (field.map { "80\n\($0)\n" } ?? "") + "@@FOOT\n\(foot)\n").utf8), now: now)
    }
    let foot = "⏵⏵ bypass permissions on (shift+tab to cycle)"
    check("a free one, since its last word", seen("idle", field: "", foot: foot)?.doing(now) == .free(since: 1_799_999_000), seen("idle", field: "", foot: foot) as Any)
    check("one that is through", seen("done", field: "", foot: foot)?.doing(now) == .free(since: 1_799_999_000))
    check("at work", seen("working", field: "", foot: foot + " · esc to interrupt")?.doing(now) == .works)
    check("at work, also when herdr does not know it yet", seen("idle", field: "", foot: foot + " · esc to interrupt")?.doing(now) == .works)
    check("its turn is over, and something runs on in the background: free", seen("working", field: "", foot: foot + " · 1 shell · ↓ to manage")?.doing(now) == .free(since: 1_799_999_000))
    check("it works, and something runs in the background as well", seen("working", field: "", foot: foot + " · 1 shell · esc to interrupt · ↓ to manage")?.doing(now) == .works)
    let narrow = "@@AGENT {\"result\":{\"agent\":{\"agent_status\":\"idle\"}}}\n@@SAID 5\n@@TURN\n@@FIELD\n54\n\n@@FOOT\n⏵⏵ bypass permissions on · 1 shell · esc to inter…"
    check("a turn that has just begun, in a narrow terminal: that is cut off, herdr does not know yet, and the row over the field tells", Glance.read(Data(narrow.utf8), now: now)?.doing(now) == .works && Glance.read(Data(narrow.replacing("@@TURN\n", with: "").utf8), now: now)?.doing(now) == .free(since: 5))
    check("half-written words", seen("idle", field: "please do not", foot: foot)?.doing(now) == .typing)
    check("a question", seen("blocked", field: nil, foot: "Esc to cancel · Tab to amend")?.doing(now) == .asks)
    check("a question that herdr takes for the end", seen("done", field: nil, foot: "Enter to select · ↑/↓ to navigate · Esc to cancel")?.doing(now) == .asks)
    check("no field and no question: nothing goes in", seen("idle", field: nil, foot: "Loading")?.doing(now) == .works)
    check("somebody else in that pane", Glance.read(Data("@@GONE\n".utf8), now: now) == nil)
    let hit = #"{"type":"assistant","message":{"model":"<synthetic>","content":[{"type":"text","text":"You've hit your session limit · resets 6pm (Asia/Bangkok)"}]}}"#
    if case .limit(let t, true) = seen("idle", field: "", foot: foot, last: hit, said: now - 60)?.doing(now) { check("at its limit, until six", Calendar.current.component(.hour, from: Date(timeIntervalSince1970: t)) == 18 && t > now && t <= now + 86_400, t) } else { check("at its limit, until six", false) }
    check("the same limit a day later is over", seen("idle", field: "", foot: foot, last: hit, said: now - 90_000)?.doing(now) == .free(since: now - 90_000), seen("idle", field: "", foot: foot, last: hit, said: now - 90_000) as Any)
    let six = Calendar.current.date(bySettingHour: 18, minute: 0, second: 2, of: Date(timeIntervalSince1970: now))!.timeIntervalSince1970
    let again = Glance.limit("You've hit your session limit · resets 6pm", said: six, now: six + 30)
    check("said a moment after its own hour: one more try in a minute, and not tomorrow", again?.until == six + 60, again as Any)
    // (the file was touched a minute ago, by something nobody said; the line itself is a day old)
    let stamp = Date(timeIntervalSince1970: now - 90_000).formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)), old = hit.replacingOccurrences(of: #"{"type""#, with: "{\"timestamp\":\"\(stamp)\",\"type\"", options: [], range: hit.startIndex..<hit.index(hit.startIndex, offsetBy: 10))
    check("a limit counts from the time in its own line", seen("idle", field: "", foot: foot, last: old, said: now - 60)?.doing(now) == .free(since: now - 60), old)
    let letter = "[Discord #K3F7Q2] A message from a direct message. …\nMali: how are the roses\n  and the tulips"
    check("our own letter in a field, as it is, folded up, and folded with its end left over", Glance.isOurs("[Discord #K3F7Q2] A message from\na direct message. …", letter) && Glance.isOurs("[Pasted text #1 +5 lines]", letter) && Glance.isOurs("[Pasted text #2 +1 lines][Pasted text #3 +1 line]d the\ntulips", letter))
    check("and not when somebody has written to it", !Glance.isOurs("[Pasted text #1 +5 lines] and this", letter) && !Glance.isOurs("please do not", letter) && !Glance.isOurs("", letter))
    let week = Glance.limit("You've hit your weekly limit · resets Jan 20 at 6pm", said: now, now: now).map { Calendar.current.dateComponents([.month, .day, .hour], from: Date(timeIntervalSince1970: $0.until)) }
    check("a limit of the week, with its day", week?.month == 1 && week?.day == 20 && week?.hour == 18, week as Any)
    check("nobody is signed in there", seen("idle", field: "", foot: "Not logged in · Run /login")?.doing(now) == .signedOut)
    let login = #"{"type":"assistant","message":{"model":"<synthetic>","content":[{"type":"text","text":"Please run /login · API Error: 401"}]}}"#
    check("it said so a moment ago, and an hour ago", seen("idle", field: "", foot: foot, last: login, said: now - 60)?.doing(now) == .signedOut && seen("idle", field: "", foot: foot, last: login, said: now - 3600)?.doing(now) == .free(since: now - 3600))
    check("one that says no time: half an hour", Glance.limit("You've hit your limit", said: now, now: now).map { $0.until == now + 1800 && !$0.isTold } == true)
    check("a word about limits is no limit", Glance.limit("the speed limit is 50", said: now, now: now) == nil)
    check("which pieces are in a conversation", Glance.heard(Data("@@HEARD K3F7Q2\n@@READ\n".utf8)) == ["K3F7Q2"] && Glance.heard(Data("@@READ\n".utf8)) == [] && Glance.heard(Data()) == nil)
    return failed + BufferCheck.run()
  }
}
