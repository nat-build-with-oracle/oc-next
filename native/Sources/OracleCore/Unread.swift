import Foundation

// What nobody has read yet: one rule for the dots of Oracle One and for the list in Oracle Desk (UnreadPage.swift). It needs only what every app and every device has already: how far each chat was read
// (SharedState.marks), and its last lines (lasts.json: Oracle One of the Mac writes them, a device hears them by its open line). So what is read in one of them is read in all, and nothing is asked for it.
//
// Where it begins. A mark is made when somebody reads a chat in an app, and most were never opened in one: on the evening this was made 53 sessions had finished, and 41 of them had no mark. The past of weeks would have
// stood there as unread. So the first app of a Mac that knows this rule writes down when it came, once (`began`), and whoever has no mark counts as read up to then. The list begins with those that had a dot in Oracle
// One already, and whatever is said later is new, also by somebody whom nobody has opened yet. A device never writes that time: it hears it from its Mac, and until it has (the app there is older) only a chat with a mark
// can be unread.
//
// herdr has a mark of its own, and it stays as it is. It calls whoever has finished "done" until their pane is looked at in herdr, and "idle" from then on. Nothing but the focus of that pane takes it away, and nobody's focus
// shall move because something was read in an app: so its sidebar goes on showing the dot until somebody goes there. The other way round it counts: whoever was looked at in the terminal is read, and in no list of ours.

extension SharedState {
  /// It stands among the marks and not in a field of its own: an older app that writes state.json drops a field it does not know, and keeps every mark
  static let start = "s:start"
  /// whoever has no mark was read up to here, ms
  var began: Double? { marks[Self.start].flatMap(Double.init) }
}
extension Files {
  /// On made-up computers nobody has read anything
  func begins(isDemo: Bool) {
    guard state.began == nil else { return }
    update { s in if s.began == nil { s.marks[SharedState.start] = isDemo ? "0" : "\(Int(Date.now.timeIntervalSince1970 * 1000))" } }
  }
}

extension SavedLast {
  /// The newest answer to the person came after this mark, or has grown since. (Agents talk to each other all day: news is only what answers the person)
  func answers(after mark: String) -> Bool {
    let ids = ids ?? [], read = ids.lastIndex { mark.hasPrefix($0) }
    guard let at = reply.flatMap({ r in ids.lastIndex(of: r) }) else { return false }
    return at > read ?? -1 || at == read && at == ids.count - 1
  }
  /// has it something for the person that nobody has read? mark: how far it was read; nil: never in an app
  func isNews(_ mark: String?, began: Double?) -> Bool {
    guard last.author != .me else { return false }
    if let mark { return mark != last.id && answers(after: mark) }
    // (An answer has no time of its own here. It is later than the words it answers; and when nothing was said behind it, the time of the last word is its own)
    guard let began, let reply, answers(after: "") else { return false }
    return hand ?? 0 > began || at ?? 0 > began && last.id.hasPrefix(reply)
  }
}

/// by session, for an app without chats: whose last lines are known at all, and which of them have something for the person that nobody has read
public struct News: Equatable, Sendable { public internal(set) var known: Set<String> = [], new: Set<String> = [] }
/// a chat that was read: its mark before, and the one it got
public struct ReadStep: Sendable { let id: ChatID, was: String?, now: String }

extension OracleStore {
  /// what this session said last to the person, as it is kept: one line, 160 letters at most
  public func line(_ session: String) -> LastLine? { _ = saidAnew; return lasts[session].map { l in l.answer.flatMap { $0.author == .me || $0.text.isEmpty ? nil : $0 } ?? l.last } }

  /// Looked at anew when a line or a mark may be another one. Only for an app that says who is being read (`isBeingRead`): Oracle One has its dots from the lists it makes anyway.
  /// Whoever stands open before the person's eyes is marked at once, and never counts as unread first
  public func seesNews() {
    guard let isBeingRead else { return }
    let marks = files.state.marks, began = files.state.began
    var now = News(known: Set(lasts.keys), new: Set(lasts.compactMap { id, l in l.isNews(marks["s:" + id], began: began) ? id : nil }))
    let seen = now.new.filter { isBeingRead($0, lasts[$0]!) }
    if !seen.isEmpty { now.new.subtract(seen); mark(seen) }
    if news != now { news = now }
  }
  /// Read up to the last line that is known, in every app and on every device. Gives back how each of them stood before
  @discardableResult public func markRead(_ sessions: some Sequence<String>) -> [ReadStep] { let all = mark(sessions); seesNews(); return all }
  /// taken back, as far as nobody has read on since
  public func markUnread(_ all: [ReadStep]) {
    // (one that had no mark does not go back to none: a device tells its Mac only of marks that there are. "" says the same: unread again)
    files.update { s in for x in all where s.marks[x.id] == x.now { s.marks[x.id] = x.was ?? "" } }
    seesNews()
  }
  @discardableResult private func mark(_ sessions: some Sequence<String>) -> [ReadStep] {
    let was = files.state.marks, all = sessions.compactMap { id in lasts[id].map { ReadStep(id: "s:" + id, was: was["s:" + id], now: $0.last.id) } }.filter { $0.was != $0.now }
    if !all.isEmpty { files.update { s in for x in all { s.marks[x.id] = x.now } } }
    return all
  }
}

extension SavedLast {
  /// Does the mark of a chat that somebody read on their own screen reach as far as this? (Oracle One notes a line up to 20 seconds after it was said: whoever has read and closed the chat by then has read it)
  public func isRead(_ mark: String) -> Bool { mark == last.id || !answers(after: mark) }
}
extension Transcript {
  /// the mark of the last line here: what `last` calls it, without making its words
  public static func mark(_ messages: [Message]) -> String? { messages.last { $0.author != .note }.map { $0.failure == nil ? $0.id + "·\($0.text.count)" : $0.id } }
}
