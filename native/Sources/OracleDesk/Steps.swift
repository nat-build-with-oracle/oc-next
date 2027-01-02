#if os(macOS)
import AppKit
#endif
import CoreGraphics
import Foundation
import OracleCore
import OracleKit

/// what a check or a picture asks for with `--do`, the same on the Mac and on an iPad:
///   pin=ORACLE  unpin=ORACLE  spots=ORACLE (prints where it is)  watch=ORACLE[/N]  beside=ORACLE[/N] (opens it beside)  two (prints who is open, and where)  stand=open|small|away  side=left|right  faces (prints those at the sides)  pins=aside|bar  reply=WORDS  screen[=off]  rested (prints who rests)  settled (waits for every computer)  pick=N (an answer to its question)  call=COMPUTER[/TEAM]|work:OWNER|oracle:NAME (the megaphone)  shout=WORDS (through it)  slash=/WO (prints the skills)  hush=COMPUTER (a made-up one falls silent)  crowd=N (so many oracles)  hold=ORACLE[/N][/finger|/card] (its menu)  lines (prints it)  over=ID  take[=ID]  talk (prints the card)  level=computers|teams|sessions|works|tasks|canvas  every (all places of whoever is looked at)  unfold=NAME (a computer, or COMPUTER/TEAM)  new[=COMPUTER[/TEAM]]  computer=NAME  crew=NAME  oracle=NAME  first=WORDS  go
///   doze=WHO (lets it sleep, a second time after its question), rouse=WHO[/WORDS] (wakes it; with words: by writing to it), naps (prints who sleeps), many=COMPUTER[/TEAM] (the sheet), ticks=WHO, sleeps (its button), dozes=WHO (a press on the line of who sleeps: a key), wakes=SECONDS, taken=WHY (a made-up one that cannot be woken), servers[=PORT,PORT] (ticks them in the question that stands there, and says what it names), clings (a made-up one that does not end), asleep (waits until nobody is on the way to sleep), undo
///   tasks (prints what there is to do)  jot=WORDS (writes a note; `note` only prints)  turn (the next level, as the button for the left thumb)  idea=on|off|WORDS (the small field over a page, and words in it)  sorts=on|off (does an AI read it)  reader=ORACLE|  answer=WORDS (to the first question)  approve  keep  (the first proposal)  finish=WORDS, undone=WORDS, unmake=WORDS, visit=WORDS (the line or note with these words)
///   filter=all|tasks|issues  shows=WORDS (its own words)  give=WORDS/ORACLE (waits until it has it, or something asks)  trusts=yes|no  stuck=WORDS/trust|asks|half (a made-up terminal that asks: no made-up computer does)  doubt=WORDS (GitHub is silent)  work=on|off (the line of those at work)
///   board=on|off  whose=ORACLE|  card=WORDS| (its details)  drop=WORDS/ORACLE (a card let go over an oracle)  share[=off]  privates=on|off  still=PATH (the page as a file)  cards (prints the board)
///   canvas=ORACLE| (its page; without a name: one's own)  easel (whoever is looked at: canvas in the sidebar)  item=small|wide|round (on the usual page)  near=THING| (over the page)  takes=THING  none=WORDS  says=THING/WORDS[/X,Y]  puts=PATH (a picture of the person's)  downs=ROW  drawn=NAME:PATH (a made-up picture as a file)  looked=off|on (nobody sees the window)  slates (prints all canvases)
///   breaks=before|after|picture| (the line of made-up computers, while words are sent)  slow=SECONDS (so long that takes)  twin (a second oracle of the same name)  sent (prints what got into their chats)  hears=ROW[/SESSION] (which chat the choice goes into)  again=ROW[/no] (what nobody knows of is told once more)
///   invite=ORACLE[/N] (the card that asks a friend in)  inviting=next|last|watches|writes|as:NAME (its choices, and the friend)  invited (its button: prints the link)  figures=FILE (waits for them there, and types them: on a phone nobody types from outside)  shares (prints who is asked in, and how far it is)  strip=pause|on|asks|hour|enough|stop|away (what its menu and its buttons do)  quits (as ⌘Q)
///   yes, no (to the question about the folder)  leave  desk (prints what there is)
extension Desk {
  private var heldFor: Int {
    #if os(macOS)
    Hand.held
    #else
    0
    #endif
  }
  func step(_ name: String, _ v: String) async -> Bool {
    let p = v.split(separator: "/").map(String.init), m = machines.first { $0.id == p.first }, c = p.count > 1 ? m?.crews.first { $0.session == p[1] } : nil
    switch name {
    case "kittens" where v == "bin": KittenGround.shown?.throwsOne()
    case "kittens" where !v.isEmpty: let p = v.split(separator: ",").compactMap { Double($0) }; if p.count == 2 { KittenGround.shown?.put(MascotSpot(p[0], p[1])) }
    case "kittens": print("KITTENS " + (KittenGround.shown?.told ?? "none"))
    case "pin", "unpin": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { pin(s, name == "pin") } else { print("STAGE nobody called \(v)") }
    case "spots": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { print("SPOTS " + spots(of: s).map { "\($0.words) (\($0.about))" }.joined(separator: " | ")) } else { print("STAGE nobody called \(v)") }
    case "watch.close": corner.stand = .small
    case "watch", "beside":
      let who = p.first ?? "", n = p.count > 1 ? Int(p[1]) ?? 1 : 1
      if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == who.lowercased() }) { let all = spots(of: s); let to = p.count > 1 && all.indices.contains(n - 1) ? all[n - 1].session : s; if name == "watch" { read(to, beside: false) } else { beside(to) } } else { print("STAGE nobody called \(who)") }
      for _ in 0..<80 where !corner.isRead { try? await Task.sleep(for: .milliseconds(100)) }
    case "reply": corner.draft = v; sends(corner)
    // its terminal in the place of the messages, and back: screen, screen=off
    case "screen": corner.isScreen = v != "off"
    // the ones that rest, in the order in which they stand behind those at work
    // until every computer has answered, or has not: what stands on the page moves until then, and on a busy Mac that takes longer
    case "settled": for _ in 0..<150 where reach.board.isAsking { try? await Task.sleep(for: .milliseconds(100)) }; try? await Task.sleep(for: .milliseconds(500))
    #if os(macOS)
    // what this Mac lacks, as the page says it; and the button for the made-up computers
    case "missing": print("MISSING " + (Missing(machines)?.rawValue ?? "nothing"))
    case "play": Missing.play(); try? await Task.sleep(for: .seconds(1))
    #endif
    // the line of those at work, as it stands, and what each does; and the finder with these words in it (seek=), with the first eight it finds
    case "line": print("LINE " + line(still: false).map { "\(names[$0.first.id] ?? "?") \(Mood($0.first))" }.joined(separator: ", "))
    // tear=POINTS (so far apart are the hands now), snap=POINTS A SECOND (they let go)
    // box (prints what waits for whoever is looked at), byitself=on|off (it goes when that one is free)
    case "box": print("BOX " + (corner.session.map { box($0).map { "\($0.text)\($0.kept?.whenFree == true ? " auto" : "")\($0.kept?.why.map { " WHY " + $0 } ?? "")" }.joined(separator: " | ") } ?? "nobody"))
    case "byitself": if let s = corner.session { goByThemselves(box(s), v != "off") }
    // docked=ID (that app in the Dock, or out of it again)
    case "docked": keepInDock(v, places.docked?.contains(v) != true); print("DOCKED " + dockApps.map(\.id).joined(separator: ", "))
    // so long the main thread works on each frame while a card grows from its bar to the whole screen, in N frames
    #if os(macOS)
    case "strain":
      if let w = active, let was = tears(w), let t = tear, let view = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil })?.contentView {
        let n = Int(v) ?? 40, before = Self.worked(); var took: [Double] = [], wides = Set<Int>()
        for i in 1...n { let a = Self.worked(); tears(by: t.span * CGFloat(i) / CGFloat(n) * 0.98, since: was); try? await Task.sleep(for: .milliseconds(4)); view.needsLayout = true; view.layoutSubtreeIfNeeded(); view.needsDisplay = true; view.displayIfNeeded(); CATransaction.flush(); try? await Task.sleep(for: .milliseconds(8)); wides.insert(Int(Self.widest(view, w.isScreen))); took.append(Self.worked() - a) }
        took.sort(); print(String(format: "STRAIN %d frames, %.0f ms in all, middle %.1f ms, 9 of 10 under %.1f ms, longest %.1f ms, %d over 8 ms", n, Self.worked() - before, took[n / 2], took[n * 9 / 10], took[n - 1], took.filter { $0 > 8 }.count) + ", the scrolling part had \(wides.count) widths"); letsGo(0)
      } else { print("STRAIN nobody") }
    #endif
    case "tear": if let w = active, let was = tear?.p ?? tears(w) { tears(by: CGFloat(Double(v) ?? 0), since: tear?.from ?? was); print("TEAR \(String(format: "%.2f", tear?.p ?? -1)) of \(Int(tear?.base ?? 0))..\(Int(tear?.full ?? 0)) PAGE \(ground(width).isFull ? "none" : "there")") }
    case "snap": letsGo(CGFloat(Double(v) ?? 0)); for _ in 0..<60 where tear != nil { try? await Task.sleep(for: .milliseconds(50)) }; print("SNAPPED \(filled == nil ? "back" : "open")\(tear == nil ? "" : ", still in the hands")")
    #if os(macOS)
    // board=ZOOM,RIGHT,DOWN (the endless canvas, as two fingers would leave it)
    case "board": let q = v.split(separator: ",").compactMap { Double($0) }; if q.count == 3 { BoardStage.moves(q[0], q[1], q[2]) } else { pad.isBoard = v != "off" }; try? await Task.sleep(for: .milliseconds(450)); print("BOARD \(BoardStage.words)")
    #endif
    // sprout=WORDS (in the card of a new worktree, and Start); sprouted (prints how far it is)
    // split=WORDS: a piece of work on the page for them; splits: what stands there
    // speed=on|off (the line with fps, CPU, memory and network), speed (prints it); swipe=places|tabs|off
    case "speedline": Speed.shared.saves = false; if v.isEmpty { print("SPEEDLINE " + (Speed.shared.now.map { Speed.words($0).joined(separator: " | ") } ?? "off")) } else { Speed.shared.isOn = v == "on" }
    case "swipe": swipe = Swipe(rawValue: v) ?? swipe; print("SWIPE \(swipe)")
    // what stands in the field of the open chat goes into a worktree of its own, as from the held send button
    case "splitoff": if !v.isEmpty { corner.draft = v }; splitsOff(corner)
    // aside=WORDS: the field is switched to a new worktree, as from the arc over it, the words stand there; goes: where its words would go; push: its button
    case "aside": corner.isApart = v != "off"; if v != "off", !v.isEmpty { corner.draft = v }
    case "goes": print("GOES \(corner.session.map { goesApart(corner, $0) ? "worktree" : goesToAll(corner, $0) ? "all" : "chat" } ?? "none") \(corner.draft.isEmpty ? "empty" : corner.draft)")
    case "push": sends(corner)
    case "where": print("TAB \(corner.isHome ? "home" : corner.isMission ? "mission" : corner.isCanvas ? "canvas" : corner.isScreen ? "screen" : "chat")")
    case "split": pad.isSplit = true; if !v.isEmpty { pad.splitWords = v; split() }
    // (until everything that was begun has its issue and its worktree, or says why not)
    case "begun": for _ in 0..<800 where splits.contains(where: { [.issuing, .making].contains($0.split.step) && $0.split.why == nil }) { try? await Task.sleep(for: .milliseconds(50)) }
    // (until gh has told of a pull request, or why there is none: when that is, is the computer's affair)
    case "reviewed": for _ in 0..<800 where !splits.contains(where: { $0.split.pr != nil || $0.split.why != nil }) { try? await Task.sleep(for: .milliseconds(50)) }
    // speak (the field of the open chat listens, without a microphone), spoke (the end of it: what OC_NEXT_HEARS says stands in the field), hear=FILE.wav (what voice.json makes of a sound)
    case "speak": corner.voice.pretends()
    case "spoke":
      corner.voice.ends(reach) { [self] t in corner.draft = corner.draft.isEmpty ? t : corner.draft + " " + t }
      for _ in 0..<600 where corner.voice.step != .rests { try? await Task.sleep(for: .milliseconds(50)) }
      print("SPOKE \(corner.draft.isEmpty ? "-" : corner.draft) | \(corner.voice.trouble ?? "")")
    case "hear": do { let h = try await reach.hear(Data(contentsOf: URL(filePath: v))); print("HEAR \(h.by): \(h.text)") } catch { print("HEAR no: \((error as? PurrError)?.message ?? "\(error)")") }
    // recall=WHO/WORDS (the chat of one who sleeps, and what was said there about them. WORDS alone: in the open one)
    case "recall":
      let q = v.split(separator: "/", maxSplits: 1).map(String.init)
      if q.count > 1, let s = machines.flatMap(\.asleep).first(where: { names[$0.id]?.lowercased() == q[0].lowercased() }) {
        read(s)
        for _ in 0..<80 where !corner.isRead { try? await Task.sleep(for: .milliseconds(100)) }
      }
      if let words = q.last { corner.draft = words }
      corner.recalls(reach)
      for _ in 0..<1000 where corner.isRecalling { try? await Task.sleep(for: .milliseconds(50)) }
      print("RECALL \(corner.recall.map { "\($0.found.count) of \($0.talks) | \($0.words.joined(separator: " ")) | \($0.found.first.map { ($0.isPerson ? "you: " : "it: ") + Transcript.oneLine($0.text, 90) } ?? "-")" } ?? "none") | \(corner.recallTrouble ?? "")")
      for f in corner.recall?.found ?? [] { print("FOUND \(f.isPerson ? "you" : "it") \(f.isHere ? "here" : "earlier") \(Recalling.part(f.text, corner.recall?.words ?? [], 120).text)") }
    // aloud (as a press on the loudspeaker), voiced (what would have been read so far, and whether something is being read)
    case "aloud": if let s = corner.session { corner.turnsAloud(s, keeps: false) }; print("ALOUD \(corner.isAloud)")
    case "voiced": let m = Mouth.shared; for t in m.said { print("SAID \(t)") }; print("SAYS \(m.said.count) \(m.reads == nil ? "quiet" : "reads")")
    // mind (with which model the open one thinks), think=FAMILY[/EFFORT] (another one)
    case "mind": print("MIND \(corner.mind.map { "\($0.name) \($0.effort ?? "-")" } ?? "none")")
    case "think":
      let q = v.split(separator: "/").map(String.init)
      corner.thinks(reach, q.first ?? "", q.count > 1 ? q[1] : nil)
      for _ in 0..<900 where corner.isThinking { try? await Task.sleep(for: .milliseconds(50)) }
      print("THOUGHT \(corner.mind.map { "\($0.name) \($0.effort ?? "-")" } ?? "none") | \(corner.mindTrouble ?? "")")
    // arrived (until everything in the field of the open chat is on the Mac, or says why not), bags (how far each of them is)
    case "arrived":
      for _ in 0..<1800 where corner.bags.contains(where: { !$0.isUp && $0.trouble == nil }) { try? await Task.sleep(for: .milliseconds(50)) }
      fallthrough
    case "bags": print("BAGS " + corner.bags.map { b in "\(b.name) \(b.isUp ? "there" : b.trouble ?? b.part.map { "\(Int($0 * 100)) %" } ?? "on its way")" }.joined(separator: ", "))
    // roomplan (the sheet that makes a room), with=WHO,WHO/FOLDER (ticks them; the one in that folder), called=NAME, roommake (its button, until it is there or says why not), roompart=NAME, circles (who can sit with whom)
    case "roomplan": planRoom()
    case "with":
      for w in v.split(separator: ",").map({ $0.split(separator: "/").map(String.init) }) {
        // (as a person can: only those who sit in the session of the first one that was ticked)
        let all = machines.flatMap(\.sessions).filter { !$0.isAsleep }, here = plan?.picked.first.flatMap { k in all.first { $0.session == k }?.place }
        guard let s = all.first(where: { (names[$0.id] ?? $0.soul) == w[0] && (w.count < 2 || $0.cwd.hasSuffix("/" + w[1])) && (here == nil || $0.place == here) }) else { print("STAGE nobody \(w)"); continue }
        plan?.picked.append(s.session)
      }
    case "called": plan?.name = v
    case "roommake":
      guard let p = plan else { print("STAGE no plan"); return true }
      make(p)
      for _ in 0..<600 where plan != nil && p.isGoing { try? await Task.sleep(for: .milliseconds(50)) }
      print("MADE \(p.trouble ?? told.map { "\($0.who) \($0.what)" } ?? "?")")
    case "roompart":
      guard let r = rooms.first(where: { $0.name == v }) else { print("STAGE no room \(v)"); return true }
      part(r); for _ in 0..<600 where parting != nil { try? await Task.sleep(for: .milliseconds(50)) }
      print("PARTED \(told.map { "\($0.who) \($0.what)" } ?? "?")")
    case "circles": for c in circles { print("CIRCLE \(c.id): " + c.all.map { names[$0.id] ?? $0.soul }.joined(separator: ", ")) }
    case "splits": for x in splits { print("SPLIT \(x.note.issue ?? "-") \(x.split.step) round \(x.split.round) pr \(x.split.pr ?? 0) \(x.split.isOut == true ? "out" : "away") \(x.split.folder ?? "-") \(x.split.why ?? "")"); for t in x.split.stays?.things ?? [] { print("LEFT \(x.split.folder ?? "-") \(Say.thing(t))") } }; print("SPLITS \(splits.count)")
    #if os(macOS)
    // ignored=FOLDER,MAIN: what the real script finds in a worktree of this account that git ignores
    case "ignored": let q = v.split(separator: ",", maxSplits: 1).map(String.init); for l in await ignoredHere(q[0], of: q.count > 1 ? q[1] : "") { print(l) }
    #endif
    case "sprout": if let sprout { sprout.words = v; print("SPROUT \(sprout.folder ?? "a name of its own")"); sprout.make() } else { print("STAGE no worktree is asked for") }
    case "sprouted": for _ in 0..<100 where sprout?.isBusy == true { try? await Task.sleep(for: .milliseconds(50)) }; print("SPROUTED \(sprout.map { "\($0.step)" } ?? "gone, open: \(corner.session.map { names[$0.id] ?? $0.soul } ?? "none") \(corner.session?.worktree ?? "")")")
    case "both": both.draft = v; tellBoth()
    // room=NAME: goes in, room=: out again. roomsay=WORDS: to all who hear it. roomout=NAME: this one does not. rooms: who sits where
    case "room": if v.isEmpty { leaveRoom() } else if let r = rooms.first(where: { $0.name.localizedCaseInsensitiveContains(v) }) { enter(r) } else { print("STAGE no room \(v)") }
    // roomsleep: the whole of it, as with the button and the yes after it. roomwake: together again
    case "roomsleep": if let t = seats { let all = t.all.compactMap(\.session).filter { !$0.isAsleep }; ask(many: all, t.name, only: Set(free(all).map(\.id))); if let m = many { for _ in 0..<60 where !m.isRead { try? await Task.sleep(for: .milliseconds(100)) }; go(m) } }
    case "roomwake": if let t = seats { await Resting.shared.wake(room: t.all.compactMap(\.session).filter(\.isAsleep).map(\.id), reach) } else if let r = rooms.first(where: { $0.isAsleep }) { await Resting.shared.wake(room: r.asleep.map(\.id), reach) }
    // shape=large, columns or grid; roomturn: on by one. Each says how they sit, in a place of 1000 x 700
    case "shape", "roomturn":
      if let t = seats {
        if name == "roomturn" { t.turns() } else if let s = RoomShape(rawValue: v) { t.shape = s }
        let p = t.shape.seats(t.all.count, in: CGSize(width: 1000, height: 700))
        print("SHAPE \(t.shape.rawValue): " + zip(t.seated, p.all).map { w, r in "\(w.session.map { names[$0.id] ?? $0.soul } ?? "?") \(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))x\(Int(r.height))" }.joined(separator: " | ") + " needs \(Int(p.needs.width))x\(Int(p.needs.height))")
      } else { print("STAGE no room is open") }
    case "roomsay": seats?.both.draft = v; tellRoom()
    // roombag=FILE: into the field of the room. roomspeak: its microphone is on
    case "roombag": seats?.both.attach([URL(fileURLWithPath: v)], reach)
    // roomalone=NAME: with this one alone, in full screen. standing: what fills the window, and whether a room waits
    case "roomalone": if let w = seats?.all.first(where: { $0.session.flatMap { names[$0.id] }?.localizedCaseInsensitiveContains(v) == true }) { alone(w) } else { print("STAGE nobody called \(v) sits here") }
    case "standing": print("STANDING " + (filled.map { "full \(called($0))" } ?? "no one full") + " | open " + opened.map(called).joined(separator: ", ") + " | room \(seats?.name ?? "none")" + (roomBehind.map { ", \($0.name) waits" } ?? ""))
    case "roomspeak": seats?.both.voice.pretends()
    case "roomout": if let s = seats?.all.compactMap(\.session).first(where: { names[$0.id]?.localizedCaseInsensitiveContains(v) == true }) { seats?.out.formSymmetricDifference([s.session]) } else { print("STAGE nobody here is called \(v)") }
    case "rooms":
      for r in rooms { print("ROOM \(r.name) on \(r.host): " + r.all.map { "\(names[$0.id] ?? $0.soul) \($0.isAsleep ? "asleep" : "\(Mood($0))")" }.joined(separator: ", ")) }
      if rooms.isEmpty { print("ROOM none") }
      if let t = seats { print("SEATS \(t.name): " + t.all.map { w in "\(called(w))\(w.session?.isAsleep == true ? " asleep" : "")\(w.isRead ? " read \(w.lines.count)" : " unread")\(w.asks == nil ? "" : " asks")" }.joined(separator: ", ") + " | hear it: " + t.hears.map(called).joined(separator: ", ") + (t.both.isAsked ? " | asked" : "")) }
    case "invite", "inviting", "invited", "figures", "shares", "strip", "quits": await shareStep(name, v)
    // ranks: who stands where, as the page has it. ranksby=turns|time, ranksback=DAYS
    case "ranks":
      for _ in 0..<100 where ranks.shown == nil && ranks.trouble == nil { try? await Task.sleep(for: .milliseconds(50)) }
      print("RANKS \(Ranks.words(ranks.back)) by \(ranks.by)" + (ranks.shown.map { $0.silent.isEmpty ? "" : " silent \($0.silent.joined(separator: ", "))" } ?? " unread"))
      for r in ranked { print("RANK \(r.rank) \(r.soul.name) \(r.turns) turns \(Int(r.ms / 60_000)) min\(r.isLive ? " live" : "") on \(r.hosts): \(r.say.prefix(60))") }
    // unread (what stands in the list of UnreadPage.swift, and how much of it is laid out is for `tree`), unread=on|off (opens it, closes it); front=off (another app is in front), and =on again
    case "unread":
      if !v.isEmpty { if (pile != nil) != (v == "on") { turnsPile() }; return true }
      let all = piled
      print("UNREAD \(unread.count) \(pile == nil ? "closed" : "open")\(pile?.taken == nil ? "" : " undo") of \(machines.flatMap(\.sessions).count) sessions, \(files.state.marks.count) marks\(files.state.marks["s:start"].map { " from \($0)" } ?? "")")
      for r in all { print("  \(r.isRead ? "READ" : "ROW") \(names[r.id] ?? "?") | \(r.session.about(me)) | \(at(r.session)) | \(Self.ago(r.said)) | \(r.line?.text ?? "-")") }
    case "front": Boot.shared.store.isFront = v != "off"
    case "ranksby": if let b = Ranks.By(rawValue: v) { ranks.by = b } else { print("STAGE no such order \(v)") }
    case "ranksback": ranks.back = max(0, min(Ranks.most - 1, Int(v) ?? 0))
    case "pass": passesOn(v); print("PASS to " + found(seek!).prefix(8).map(\.name).joined(separator: ", "))
    case "takes1": if let k = seek, let f = found(k).first { take(f); print("PASSED to \(f.name): \(lands(f)?.draft ?? "nobody")") }
    case "seek": seeks(v); print("FOUND " + found(v).prefix(8).map(\.name).joined(separator: ", ") + " | \(found(v).count)")
    case "rested": print("RESTED " + recent(besides: busy).map { names[$0.first.id] ?? "?" }.joined(separator: ", "))
    // a picture or a file into the field of whoever is looked at: bag=PATH
    case "bag" where v.hasPrefix("sent:"): if let p = try? await reach.sentPictures().all.first(where: { $0.title == v.dropFirst(5) }) { corner.attach(p, reach) } else { print("STAGE not sent: \(v)") }
    case "bag": corner.attach([URL(fileURLWithPath: v)], reach)
    // the pictures that were sent before, to choose from. history=100: older than the last so many counts as old
    case "history": if let n = Int(v) { do { _ = try await reach.keepsSent(n) } catch { print("STAGE \(error)") } }; corner.showsSent = v != "off"
    case "pick": if let n = Int(v) { corner.answer(n, nil, reach) }
    case "side": if let to = Watch.Side(rawValue: v) { if hornEdge != to { shift(corner.isBeside ? corner : nil) } } else { print("STAGE no side \(v)") }
    // as if a finger had drawn the card to its edge
    case "tuck": if let w = v.isEmpty ? corner : opened.first(where: { $0.edge.rawValue == v }) { tuck(w) } else { print("STAGE nobody at \(v)") }
    // says=WORDS: whoever is small says this beside the face
    case "says.small": for w in faces { w.says(v) }
    case "stand": if let to = Watch.Stand(rawValue: v) { let w = corner; goes(w) { w.stand = to } } else { print("STAGE no stand \(v)") }
    // every face at a side: whose, where, and whether it is there on account of a pin. pins=aside|bar
    case "faces": print("FACES " + faces.map { w in "\(w.session.flatMap { names[$0.id] } ?? "?") \(w.side) \(w.stand) \(String(format: "%.2f", w.high))\(w.isPin ? " pin" : "")" }.sorted().joined(separator: " | ") + (opened.isEmpty ? "" : " OPEN " + opened.reversed().map { $0.session.flatMap { names[$0.id] } ?? "?" }.joined(separator: ", ")))
    // from the left to the right: who, what stands in the field, how it is read, and who has the cursor (*) and was opened last (last); the room of the page, and where the next one opens
    case "together": joined = Watch.Side(rawValue: v)
    case "two":
      let g = ground(width), all: [(Watch.Side, String)] = cards.map { w in
        (w.edge, "\(w.session.flatMap { names[$0.id] } ?? "?")@\(w.session.map(at) ?? "?")\(w.focus.hasCursor ? "*" : "")\(w === corner ? " last" : "")\(w.isMission ? " mission" : w.isCanvas ? " canvas" : w.isScreen ? " screen" : " chat")\(w.draft.isEmpty ? "" : " “\(w.draft)”")\(w.scroller.atBottom ? "" : " up")")
      } + (horn.map { [(hornEdge, "MEGAPHONE \(called($0))\($0.focus.hasCursor ? "*" : "")")] } ?? [])
      print("TWO " + all.sorted { a, _ in a.0 == .left }.map { "\($0.0) \($0.1)" }.joined(separator: " | ") + " PAGE \(g.isFull ? "none" : "\(Int(g.left))..\(Int(width - g.right))")\(g.hasFoot ? " foot" : "") NEXT \(side)")
    case "pins": pinsAside = v == "aside"
    case "dock": docks = v != "off"; dockAway = v == "away"; dockLow = v == "low"
    // as a finger that draws it down so far and lets go; then how it stands
    case "sink": sinks(Double(v) ?? 0); letsSink(Double(v) ?? 0, 0); print("DOCK \(dock(width) == nil ? "none" : dockLow ? "low" : dockAway ? "away" : "up")")
    // the menu of somebody, out of the middle of the page, as if a mouse had pressed there; hold=NAME/N its Nth place, hold=NAME/N/finger under a finger, /card out of its card
    case "hold":
      let who = p.first ?? "", all = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == who.lowercased() }).map { s in ((p.count > 1 ? Int(p[1]) : nil).flatMap { n in let all = spots(of: s); return all.indices.contains(n - 1) ? all[n - 1].session : nil }) ?? s }
      if let s = all { openMenu(s, from: p.last == "card" ? .card : .row, box: CGRect(x: 280, y: 370, width: 200, height: 52), at: CGPoint(x: 380, y: 396), isFinger: p.last == "finger", look: p.last == "ring" ? .ring : .list); if p.last != "finger" { _ = menu.lift() }; try? await Task.sleep(for: .milliseconds(200)) } else { print("STAGE nobody called \(who)") }
    // what stands in it (lines), a line under the pointer (over=ID), and that one pressed (take, or take=ID)
    case "lines":
      if let o = menu.open, o.look == .ring, let ring = menu.ring {
        // (whose, how many circles' worth of places, every satellite with where it is; what the finger means)
        let all = ring.moons.map { "\($0.id.hasPrefix("spot:") ? "spot" : $0.id) \(Int($0.at.x)),\(Int($0.at.y))" }
        print("RING \(names[o.session.id] ?? "?")@\(at(o.session)) | \(o.spots.count) places | " + all.joined(separator: ", ") + " | far \(Int(ring.r)) moved \(Int(hypot(ring.c.x - o.middle.x, ring.c.y - o.middle.y)))" + (menu.over.map { " OVER \($0)" } ?? "") + (menu.stays ? " stays" : ""))
      } else {
        print("MENU " + (menu.open.map { o in "\(names[o.session.id] ?? "?")@\(at(o.session)) | " + (o.spots.count > 1 ? placeIDs(o).count.description + " places | " : "") + (o.rows + menuApps(o)).map { r in r.name + (r.value.map { " (\($0))" } ?? "") }.joined(separator: ", ") + (menu.over.map { " OVER \($0)" } ?? "") + (menu.app.map { " APP \($0)" } ?? "") } ?? "closed"))
      }
    case "holdtime": print("HOLD \(heldFor) ms")
    case "over": menu.hover(v)
    case "take": if let id = v.isEmpty ? menu.over : v { chooses(id) }
    case "call": if v == "everybody" { callEverybody() } else if v.hasPrefix("oracle:") { let who = v.dropFirst(7).lowercased(); if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == who }) { callAll(s) } else { print("STAGE nobody called \(who)") } } else if v.hasPrefix("work:") { if let w = works.first(where: { $0.id == v }) { call(w) } else { print("STAGE no work \(v)") } } else if let m { call(m, c) } else { print("STAGE no computer \(v)") }
    case "shout", "slash":
      guard let h = horn else { print("STAGE nobody is called"); return true }
      h.draft = v
      if name == "slash" { await learnSkills(sessions(of: h).map(\.account)); print("SLASH " + skills(sessions(of: h).map(\.account), Slash.asked(v) ?? "").map { "/\($0.name)" }.joined(separator: " ")); return true }
      h.send(self)
      for _ in 0..<200 where h.isGoing { try? await Task.sleep(for: .milliseconds(100)) }
      print("HORN \(called(h)) \(h.isAsked ? "asks once more" : "") to \(h.picked.count) of \(sessions(of: h).count): " + sessions(of: h).map { s in "\(names[s.id] ?? "?") \(h.ways[s.id].map { "\($0)" } ?? "-")" }.joined(separator: ", "))
    // shouts=WORDS (the same, and does not wait for it); waves (how far it is)
    case "shouts": if let h = horn { h.draft = v; h.send(self) } else { print("STAGE nobody is called") }
    case "waves": print("WAVES " + ((sounding ?? horn).map { h in "\(h.ways.values.count { $0 == .there }) there, \(h.ways.values.count { $0 == .waits }) wait, \(h.isPatient ? "patient" : "")" } ?? "none"))
    // so many oracles there are from the next look on
    case "crowd": DemoShell.count = Int(v)
    case "hush": DemoShell.hushed = v.isEmpty ? nil : v; AccountState.grace = 0.1
    // seconds between two looks, as if the window were in front (or, with 60, behind another one)
    case "paces": (reach as? Reach)?.every = Double(v) ?? 4
    // all places of whoever is looked at: how long it took to read them, and to put them together
    case "every":
      let w = corner, places = w.session.map { spots(of: $0).map(\.session) } ?? [], from = Date.now
      w.turn(all: true)
      for _ in 0..<600 where w.unread(places) > 0 || !w.isRead { try? await Task.sleep(for: .milliseconds(100)) }
      let read = Date.now.timeIntervalSince(from), began = Date.now, all = w.join(), took = Date.now.timeIntervalSince(began) * 1000
      print("EVERY \(all.count) messages of \(Set(all.map(\.from.id)).count) of \(places.count) places, \(zip(all, all.dropFirst()).allSatisfy { $0.at <= $1.at } ? "by the clock" : "MIXED"), read in \(String(format: "%.1f", read)) s, joined in \(String(format: "%.1f", took)) ms, unread \(w.unread(places)), silent \(places.count { w.trouble(at: $0) != nil })")
    // diary=FILE (a report as MetricKit writes it, into a folder of its own; prints what was read)
    case "diary": let d = Diary.shared; d.folder = FileManager.default.temporaryDirectory.appending(path: "diary-\(getpid())"); d.open(); if let x = try? Data(contentsOf: URL(fileURLWithPath: v)) { d.take(x) }; for e in d.entries { print("DIARY \(e.kind.rawValue) \(e.build) \(e.words)") }; if let n = d.day { print("DAY cpu \(Int(n.cpu)) gpu \(Int(n.gpu)) open \(Int(n.open)) killed \(n.killed)") }
    case "meter": PageMeter.shared.settle(); for (p, r) in PageMeter.shared.all { print("METER \(p) \(String(format: "%.1f", r.percent)) % cpu \(String(format: "%.2f", r.cpu)) s wall \(Int(r.wall)) s \(r.times)x") }
    case "talk":
      let w = corner, last = w.talk.last { !$0.text.isEmpty }
      print("WATCH " + (w.session.map { "\(names[$0.id] ?? "?")@\(at($0)) \(w.stand) \(w.talk.count) messages, last: \(Transcript.oneLine(last?.text ?? "-", 70))" } ?? "nobody") + (w.isAll ? " ALL" : "") + " SIDE \(w.side) SCROLL \(w.scroller.numbers) shown \(min(w.shown, w.lines.count)) of \(w.lines.count)\(w.hasOlder ? " and more" : "")" + (w.problem.map { " PROBLEM \($0)" } ?? "") + (w.asks.map { " ASKS \($0.options.map(\.label).joined(separator: " / "))" } ?? "") + (menu.isOpen ? " MENU" : ""))
    case "level": if let p = Page(v), p == .apps || pack(v)?.page != nil { show(p) } else { print("STAGE no level \(v)") }
    // what there is (packs), one back from the shelf or put on it (place=ID, away=ID), its tile on the first page or off it (first.on=ID, first.off=ID), one app in the bar or out of it
    // (bar.on=ID, bar.off=ID), which sign of the bar is lit (lit), who signs them (signs), and how large its tile is (tile=ID/wide)
    case "packs":
      let all = packs, bar = bar
      print("PACKS \(all.map { "\($0.id)\($0.isPlaced ? "" : " away")\($0.badge > 0 ? " \($0.badge)" : "")\($0.waits ? " waits" : "")" }.joined(separator: ", ")) | bar \(([bar.list].compactMap(\.self) + bar.others).map(\.id).joined(separator: " ")) + \(bar.asks)\(bar.ways.count == 4 ? "" : " | ways " + bar.ways.map(\.id).joined(separator: " "))\(places.first?.isEmpty ?? true ? "" : " | first " + places.first!.joined(separator: " ")) | page \(page.id)")
    // orb=on|off (listens, as after a press: to a made-up voice), orb=silent|speaks (that voice), orb (prints its state, and how many pictures it drew in one second), orb=/PATH.png (it alone: a window that draws itself for a picture leaves it out)
    case "orb": if v.isEmpty { let was = OrbCount.pictures; try? await Task.sleep(for: .seconds(1)); print("ORB \(ear.state) \(OrbCount.pictures - was) pictures") } else if v.hasPrefix("/") { print("ORB \(OrbCount.save(v) ? "saved" : "not saved")") } else if v == "silent" || v == "speaks" { ear.isSilent = v == "silent" } else if v == "on" { await ear.begins() } else { ear.ends() }
    case "lit": print("LIT \(bar.lit(page) ?? "dots")\(isFirst ? " first" : "")")
    // who signs each icon: a face, a file, or nobody we know. Ours are not signed
    case "signs": print("SIGNS " + packs.map { p in "\(p.id) " + (corner(p).map { c in switch c { case .face: "face"; case .symbol(let s): s } } ?? "-") }.joined(separator: ", "))
    case "place": place(v, true)
    case "away": place(v, false)
    case "first.on", "first.off": putFirst(v, name == "first.on")
    // beside "New session" or away from there, its tile opened from there, and what stands there
    case "by.on", "by.off": putBeside(v, name == "by.on")
    case "by": if v.isEmpty { print("BESIDE \(beside.map(\.id).joined(separator: " ")) open \(opensBeside ?? "-")") } else { opensBeside = v }
    case "bar.on", "bar.off": keepInBar(v, name == "bar.on")
    // its weight in the ring: weigh=ID/25, 0 for not there, nothing after the stroke for what its plugin.json says; and who stands there
    case "weigh": let p = v.split(separator: "/", omittingEmptySubsequences: false).map(String.init); if p.count == 2 { weigh(p[0], Int(p[1])) } else { print("STAGE no weight \(v)") }
    case "ringed": print("RINGED " + ringed(packs.filter { $0.plugin?.state == .on && $0.isPlaced }).map { "\($0.id) \(weight($0) ?? 0)" }.joined(separator: ", "))
    // the card about one, out of the middle of this window; and a file, let go over it
    case "pack.card": shelf.open(v, at: nil)
    #if os(macOS)
    case "pack.drop": await PackTake.take(URL(fileURLWithPath: v), self)
    #endif
    case "tile": let p = v.split(separator: "/").map(String.init); if p.count == 2, let s = PackSize(rawValue: p[1]) { size(p[0], s) } else { print("STAGE no size \(v)") }
    case "unfold": if let m { if !isOpen(m) { turn(m) }; if let c, !isOpen(c) { turn(c.id) } } else { print("STAGE no computer \(v)") }
    case "new": start(m, c)
    case "computer": opener?.pick(machine: v)
    case "crew": if let t = opener?.at?.crews.first(where: { $0.session == v }) { opener?.pick(crew: t.id) } else { print("STAGE no team \(v)") }
    case "oracle":
      for _ in 0..<60 where opener?.to.map({ opener?.folders[$0.account] == nil }) ?? false { try? await Task.sleep(for: .milliseconds(100)) }
      opener?.search = v
      if let f = opener?.found.first { opener?.folder = f } else { print("STAGE no oracle \(v)") }
    // with what it begins; and what is answered to something it asks first
    case "runs": if opener?.ways.contains(where: { $0.id == v }) == true { opener?.pick(way: v) } else { print("STAGE \(v) is not there") }
    case "says":
      guard case .asks(let r, _)? = opener?.step else { print("STAGE nothing asks"); return true }
      opener?.take(r, v)
      for _ in 0..<600 where opener?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
    case "first": opener?.words = v
    case "go":
      if opener?.canOpen != true { print("STAGE cannot open") }
      opener?.open()
      for _ in 0..<600 where opener?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
    case "yes", "no":
      guard case .trust(let r)? = opener?.step else { print("STAGE nothing asks"); return true }
      if name == "yes" { opener?.trust(r) } else { opener?.drop(r) }
      for _ in 0..<600 where opener?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
    case "leave": opener?.leave()
    case "doze":
      guard let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == p.first?.lowercased() && (p.count < 2 || at($0).lowercased() == p[1].lowercased()) }) else { print("STAGE nobody called \(v)"); return true }
      // (as a person does it: the press, and a yes where nothing stops with it. Else the question stands, and a second doze is the yes. doubts=WHO: only the press)
      let from = Date.now, second = asksSleep.map { $0.s.id == s.id && !$0.why.isEmpty } ?? false
      if !second { letSleep(s) }
      for _ in 0..<40 where asksSleep?.isReady == false { try? await Task.sleep(for: .milliseconds(50)) }
      if let why = (try? await reach.stirs([s.id]))?[s.id], !why.isEmpty, let a = asksSleep, a.why.isEmpty { a.why = why }
      for _ in 0..<400 where asksSleep != nil && Resting.shared.serves[s.id] == nil { try? await Task.sleep(for: .milliseconds(50)) }
      if !second, Resting.shared.hasServers(s.id) { print("SERVES \(names[s.id] ?? "?") \(serving(Resting.shared.serves[s.id]))") }
      if let a = asksSleep, !second, !a.why.isEmpty { print("DOZE \(names[s.id] ?? "?") asks: \(Resting.question(a.why)) in 0.0 s"); return true }
      if let a = asksSleep { sleeps(a) }
      try? await Task.sleep(for: .milliseconds(50))
      for _ in 0..<1400 where Resting.shared.going.contains(s.id) { try? await Task.sleep(for: .milliseconds(50)) }
      let took = Date.now.timeIntervalSince(from)
      try? await Task.sleep(for: .milliseconds(150))
      print("DOZE \(names[s.id] ?? "?") " + (asksSleep.map { "asks: \(Resting.question($0.why))" } ?? Resting.shared.trouble[s.id].map { "trouble: \($0)" } ?? "sleeps") + " in \(String(format: "%.1f", took)) s")
    // so many times the person wrote to somebody just now, an hour apart: talks=NAME/3; and who stands among the pins by itself
    case "talks": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == p.first?.lowercased() }), let n = p.count > 1 ? Int(p[1]) : 1 { files.pretends(s.spot, n, daysAgo: p.count > 2 ? Double(p[2]) ?? 0 : 0) } else { print("STAGE nobody called \(v)") }
    case "behind": print("BEHIND " + behind(line(still: false)).map { names[$0.first.id] ?? "?" }.joined(separator: ", "))
    case "spent": actsSpent = true
    case "lastaway": print("LAST \(lastAway?.session.flatMap { names[$0.id] } ?? "nobody")")
    case "pinned": print("PINNED " + pins.map { names[$0.session.id] ?? "?" }.joined(separator: ", "))
    case "oftens": print("OFTEN " + oftens.map { names[$0.session.id] ?? "?" }.joined(separator: ", "))
    case "home": goesHome()
    case "doubts": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { letSleep(s) } else { print("STAGE nobody called \(v)") }
    case "rouse":
      let q = v.split(separator: "/", maxSplits: 1).map(String.init)
      guard let s = machines.flatMap(\.asleep).first(where: { names[$0.id]?.lowercased() == q.first?.lowercased() }) else { print("STAGE nobody called \(v) sleeps"); return true }
      if q.count > 1 { read(s); corner.draft = q[1]; corner.send(reach); return true }
      let began = Date.now, name = names[s.id] ?? "?"
      wake(s)
      try? await Task.sleep(for: .milliseconds(100))
      for _ in 0..<1200 where Resting.shared.rousing.contains(s.id) { try? await Task.sleep(for: .milliseconds(50)) }
      print("ROUSE \(name) " + (Resting.shared.trouble[s.id].map { "trouble: \($0)" } ?? (Resting.shared.stands[s.id] != nil ? "stands" : "awake")) + " in \(String(format: "%.1f", Date.now.timeIntervalSince(began))) s")
    case "trustit": if let id = Resting.shared.stands.keys.first { await Resting.shared.trust(id, v != "no", reach) }
    case "naps": print("NAPS " + machines.flatMap(\.asleep).map { "\(names[$0.id] ?? "?")@\(at($0))/\($0.hsession)\($0.isWaking ? " waking" : "")" }.joined(separator: ", ") + " | awake \(machines.flatMap(\.sessions).count)" + (told.map { " TOLD \($0.who) \($0.what)" } ?? ""))
    // the bucket: who is in it, and how many of them said something
    case "bucket":
      askSmart()
      if let m = many { for _ in 0..<160 where !m.isRead || m.goers.contains(where: { m.heard[$0.id] == nil }) { try? await Task.sleep(for: .milliseconds(50)) }; print("BUCKET \(m.goers.map { names[$0.id] ?? "?" }.joined(separator: ", ")) | heard \(m.goers.count { m.heard[$0.id]?.said.isEmpty == false }) of \(m.goers.count) | asks \(m.goers.filter { m.heard[$0.id]?.isOpen == true }.map { names[$0.id] ?? "?" }.joined(separator: ", "))") }
    case "smart":
      askSmart(); many?.isFull = false
      for _ in 0..<100 where many?.isRead == false { try? await Task.sleep(for: .milliseconds(50)) }
      if let many { let a = Advisor(self); print("SMART " + Advice.allCases.map { k in "\(k): " + many.all.filter { a.advice($0, many.stirs[$0.id] ?? []) == k }.map { (many.picked.contains($0.id) ? "+" : "-") + (names[$0.id] ?? "?") }.joined(separator: " ") }.joined(separator: " | ")) }
    case "many":
      guard let m else { print("STAGE no computer \(v)"); return true }
      ask(many: c?.sessions ?? m.sessions, c?.session ?? m.id)
      for _ in 0..<100 where many?.isRead == false { try? await Task.sleep(for: .milliseconds(50)) }
      print("MANY " + (many.map { m in m.all.map { "\(m.picked.contains($0.id) ? "+" : "-")\(names[$0.id] ?? "?")\((m.stirs[$0.id] ?? []).map { " " + $0.rawValue }.joined())" }.joined(separator: ", ") } ?? "none"))
    case "ticks": if let many, let s = many.all.first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { many.picked.formSymmetricDifference([s.id]) } else { print("STAGE nobody called \(v)") }
    case "sleeps": if let many { go(many) }
    case "dozes": if !turned.contains("asleep:" + v) { turn("asleep:" + v) }
    case "wakes": DemoShell.wakes = Double(v) ?? 1.5
    case "clings": DemoShell.clings = true
    // (until nobody is on their way to sleep any more: how long that takes is the computer's affair)
    case "asleep": for _ in 0..<1200 where !Resting.shared.going.isEmpty { try? await Task.sleep(for: .milliseconds(50)) }
    case "servers":
      let ports = Set(v.split(separator: ",").compactMap { Int($0) })
      if let a = asksSleep {
        for _ in 0..<400 where Resting.shared.serves[a.s.id] == nil { try? await Task.sleep(for: .milliseconds(50)) }
        for x in Resting.shared.serves[a.s.id]?.all ?? [] where !ports.isDisjoint(with: x.ports) { Resting.shared.tick(a.s.id, x) }
        print("SERVERS \(names[a.s.id] ?? "?") \(serving(Resting.shared.serves[a.s.id]))")
      } else if let many {
        for s in many.all { for x in many.serves[s.id]?.all ?? [] where !ports.isDisjoint(with: x.ports) { many.tick(s.id, x) } }
        print("SERVERS " + many.goers.filter { many.servers($0) != nil }.map { "\(names[$0.id] ?? "?") \(serving(many.servers($0)))" }.joined(separator: " | "))
      } else { print("STAGE nobody is asked about") }
    case "taken": DemoShell.trouble = v.isEmpty ? nil : v
    case "undo": told?.undo?(); told = nil
    case "tasks", "jot", "idea", "turn", "sorts", "reader", "answer", "approve", "keep", "finish", "undone", "unmake", "visit", "filter", "shows", "give", "trusts", "stuck", "doubt", "work", "board", "whose", "card", "drop", "share", "privates", "still", "cards": await taskStep(name, v)
    case "mission", "ownhome", "ownasks", "ownpack", "ownmap", "handed", "ownapp", "canvas", "breaks", "slow", "twin", "sent", "hears", "again", "looked", "easel", "item", "near", "takes", "none", "says", "puts", "downs", "drawn", "slates": await slateStep(name, v)
    case "title", "apart": if let w = works.first(where: { $0.owner == p.first }), name == "apart" || p.count > 1 { self.name(w, name == "apart" ? nil : p[1]) } else { print("STAGE no work \(v)") }
    case "works": for w in works { print("WORK \(w.owner.isEmpty ? "-" : w.owner) \(w.all.count) on \(w.hosts.joined(separator: ",")) as \(w.users.joined(separator: ",")): " + w.all.map { "\(names[$0.id] ?? "?")@\(at($0.session))" }.joined(separator: " ")) }
    case "desk":
      let all = machines
      print("DESK \(all.flatMap(\.sessions).count) sessions on \(all.count) computers, " + Mood.allCases.map { m in "\(m) \(all.flatMap(\.sessions).count(m))" }.joined(separator: " ") + (opener.map { " STEP \($0.step)".prefix(300) } ?? "") + (fresh.map { " FRESH \($0)" } ?? "") + (pins.isEmpty ? "" : " PINS " + pins.map { "\(names[$0.id] ?? "?")@\($0.machine.id)" }.joined(separator: " ")))
      for m in all {
        print("  \(m.id)\(m.isHere ? " (here)" : "") \(m.isLost ? "lost: \(m.troubles.first?.why ?? "")" : m.isAsking ? "asking" : m.isQuiet ? "\(m.sessions.count) silent" : "\(m.sessions.count)")\(isOpen(m) ? " open" : "")")
        for c in m.crews { print("    \(c.session) \(c.user) \(c.sessions.count)\(isOpen(c) ? " open" : ""): " + c.sessions.map { "\(names[$0.id] ?? "?")/\(Mood($0))" }.joined(separator: " ")) }
      }
    default:
      #if os(macOS)
      return await guestStep(name, v)
      #else
      return false
      #endif
    }
    return true
  }
  private func shareStep(_ name: String, _ v: String) async {
    let p = v.split(separator: "/").map(String.init)
    switch name {
    case "invite":
      guard let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == p.first?.lowercased() }) else { print("STAGE nobody called \(v)"); return }
      let all = spots(of: s), n = p.count > 1 ? Int(p[1]) ?? 1 : 1
      invites(p.count > 1 && all.indices.contains(n - 1) ? all[n - 1].session : s)
      for _ in 0..<100 where inviting.map({ $0.start == nil && $0.trouble == nil }) ?? false { try? await Task.sleep(for: .milliseconds(50)) }
      print("INVITE \(inviting.map { i in "\(i.name)@\(at(i.s)) as \(i.host): " + (i.start.map { "\($0.text) +\($0.more)" } ?? i.trouble ?? "-") } ?? "none")")
    // (a menu of the system cannot be opened unseen)
    case "inviting": switch v { case "next", "last": inviting?.isNext = v == "next"; case "watches", "writes": inviting?.writes = v == "writes"; case _ where v.hasPrefix("as:"): inviting?.friend = String(v.dropFirst(3)); default: print("STAGE no choice \(v)") }
    case "invited": if let i = inviting, let sh = await i.link() { print("LINK \(sh.link)"); inviting = nil; read(i.s) } else { print("STAGE no link") }
    case "figures":
      for _ in 0..<600 where !FileManager.default.fileExists(atPath: v) { try? await Task.sleep(for: .milliseconds(100)) }
      if let sh = shares.first, let said = try? String(contentsOfFile: v, encoding: .utf8) { print("FIGURES \(await does(.types, sh, said))") }
    case "strip":
      guard let sh = shares.first else { print("STAGE nothing is shared"); return }
      switch v {
      case "pause": await does(.rests, sh)
      case "on": await does(.goesOn, sh)
      case "asks": asksHour = sh.id
      case "hour": asksHour = nil; await does(.frees, sh, "3600")
      case "enough": await does(.frees, sh, "0")
      case "stop": await does(.stops, sh)
      case "away": await does(.forgets, sh)
      default: print("STAGE no deed \(v)")
      }
    #if os(macOS)
    case "quits": NSApp.terminate(nil)
    #endif
    default:
      for sh in shares {
        var said = ["SHARE \(sh.friend) \(session(of: sh).map { "\(names[$0.id] ?? $0.soul)@\(at($0))" } ?? "?") \(sh.stand)"]
        if sh.isDirect == true { said.append("direct") }; if sh.isCutOff == true { said.append("cut") }; if sh.types == true { said.append("types") }; if let n = sh.came { said.append("came \(n)") }; if sh.isFull == true { said.append("full") }; if sh.free != nil { said.append("free") }
        if sh.left != nil { said.append("left") }; if sh.rested != nil { said.append("rested") }; if let n = sh.seen { said.append("seen \(n)") }; if let w = sh.why { said.append("why \(w)") }; if let e = sh.eyes { said.append("eyes \(e.map { $0.sees ? "on" : "off" }.joined(separator: ","))") }
        print(said.joined(separator: " ") + sh.words.map { " | \($0.isGoing == true ? "GOES " : "")\(Transcript.oneLine($0.text, 60))\($0.trouble.map { " TROUBLE \($0)" } ?? "")" }.joined())
      }
      print("SHARES \(shares.count) apart \(sharesApart.count) eyes \(eyes.values.map { "\($0)" }.sorted().joined(separator: ","))\(isShared ? " every \(Int((reach as? Reach)?.every ?? 0))" : "")")
    }
  }
  private func slateStep(_ name: String, _ v: String) async {
    let p = v.split(separator: "/", omittingEmptySubsequences: false).map(String.init), all = files.slates.values.filter(\.isShown).sorted { $0.key < $1.key }
    let hit = all.lazy.flatMap { r in r.things.map { (r, $0) } }.first { $0.1.id == p[0] }
    func missing() { print("STAGE nothing lies there called \(v)") }
    switch name {
    case "canvas": if v.isEmpty { openCanvas("") } else if let of = painters.first(where: { painter($0).name.lowercased() == v.lowercased() }) { openCanvas(of) } else { missing() }
    case "item": size(Level.canvas.rawValue, PackSize(rawValue: v) ?? .wide)
    case "breaks": DemoShell.breaks = v.isEmpty ? nil : v
    case "slow": DemoShell.slow = Double(v) ?? 0
    case "twin": DemoShell.hasTwin = true
    case "sent": print("SENT \(DemoShell.sent.count)"); for s in DemoShell.sent { print("  SENT \(s)") }
    case "hears": if var r = all.first(where: { $0.id == p[0] }) { if p.count > 1 { r.chat = p[1] }; print("HEARS \(hears(r)?.session.suffix(4) ?? "-")") } else { missing() }
    case "again": if let r = all.first(where: { $0.id == p[0] }) { does(r.of).again(r, p.last != "no") } else { missing() }
    case "looked": isSeen = v != "off"
    case "mission": corner.isMission = v != "off"
    case "handed": takesHanded(from: URL(fileURLWithPath: v))
    case "ownasks": (corner.isHome, corner.homePart, corner.homeAsk) = (true, "notes", v)
    case "ownhome": corner.isHome = v != "off"; if !v.isEmpty, v != "off" { corner.homePart = v }
    case "ownmap": (corner.isHome, corner.homePart, corner.mapAsk) = (true, "map", v.isEmpty ? nil : v)
    case "ownpack": (corner.isHome, corner.homePart, corner.homeApp) = (true, "apps", v.isEmpty ? nil : v)
      if let s = corner.session { print("OWNPACKS \(ownApps(s).map(\.id).joined(separator: " ")) | \(otherApps(s).map(\.id).joined(separator: " "))") }
    case "ownapp": if let s = corner.session { corner.goesToApp(soul(s)) }
    case "easel": corner.isCanvas = v != "off"
    case "near": if v.isEmpty { slate.near = nil } else if let hit { slate.near = SlatePad.Near(of: hit.0.of, target: SlateTarget(row: hit.0.id, thing: hit.1.id, from: CGRect(x: 100, y: 300, width: 150, height: 200))) } else { missing() }
    case "takes": if let hit { take(hit.1, of: hit.0) } else { missing() }
    case "none": if let r = rows(of: easel).first(where: \.waits) { refuse(r, v) } else { missing() }
    case "says": if let hit, p.count > 1 { say(hit.0, SlateSay(thing: hit.1, words: p[1], at: p.count > 2 ? p[2].split(separator: ",").compactMap { Double($0) } : nil)) } else { missing() }
    case "downs": if let r = all.first(where: { $0.id == v }) { takeDown(r) } else { missing() }
    case "puts": put([URL(fileURLWithPath: v)], on: easel)
    #if os(macOS)
    case "drawn": let q = v.split(separator: ":", maxSplits: 1).map(String.init); if q.count == 2, let d = DemoPictures.png(q[0], thai: Prefs.shared.lang == .th) { try? d.write(to: URL(fileURLWithPath: q[1])) } else { missing() }
    #endif
    default:
      print("SLATES \(painters.map { painter($0).name }.joined(separator: ", ")) FOR ME \(slatesForMe) EASEL \(easel.isEmpty ? "-" : easel)")
      for r in all {
        var said = "  \(r.of.isEmpty ? "-" : r.of) \(r.id) \(r.title ?? r.ask ?? "-")"
        if r.waits { said += " WAITS" }; if r.isNew { said += " NEW" }; if r.isMine == true { said += " MINE" }
        if let t = r.mine?.took { said += " TOOK \(t)" }; if let n = r.mine?.none { said += " NONE \(n)" }; if let o = r.mine?.owed { said += " OWED \(o.count)" + (o.contains { $0.stuck == true } ? " STUCK" : "") }
        for t in r.things { said += " | \(t.id) " + (t.isPicture ? "\(Int(t.w ?? 0))x\(Int(t.h ?? 0))" : t.list == nil ? "words" : "list"); if let w = t.was { said += " v\(w.count + 1)" }; if let l = t.say { said += " “\(l)”" } }
        print(said)
      }
    }
  }
  private func taskStep(_ name: String, _ v: String) async {
    let p = v.split(separator: "/").map(String.init), key = (p.first ?? "").lowercased()
    func fits(_ words: String?) -> Bool { !key.isEmpty && words?.lowercased().contains(key) == true }
    let job = jobs.first { fits($0.title) || fits($0.name) }, note = files.notes.values.sorted { $0.id < $1.id }.first { fits($0.text) || fits($0.title) }
    func missing() { print("STAGE nothing with \(v)") }
    switch name {
    case "jot": if !jot(v) { print("STAGE not taken") }
    case "turn": walk()
    case "idea": pad.hasIdea = v != "off"; if pad.hasIdea, !v.isEmpty, v != "on" { pad.draft = v; jotDraft() }
    case "work": showsWork = v != "off"
    case "sorts": pad.sorts = v != "off"
    case "reader": files.reads(v.isEmpty ? nil : oracles.first { $0.name.lowercased() == v.lowercased() }?.id ?? v)
    case "answer": if let n = justWritten.first(where: { $0.state == .asking }) { answer(n, v) } else { print("STAGE nothing asks") }
    case "approve", "keep": if let n = justWritten.first(where: { $0.state == .proposed }) { if name == "keep" { keep(n) } else { approve(n) } } else { print("STAGE nothing is proposed") }
    case "finish": if let n = job?.note, job?.isIssue == false { leave(n, as: .done) } else { missing() }
    case "undone": if let note { putBack(note) } else { missing() }
    case "unmake": if let n = job?.origins.first(where: { $0.reads }) { unmake(n) } else { missing() }
    case "visit": if let job { visit(job) } else { missing() }
    case "filter": pad.only = ["tasks": .tasks, "issues": .issues][v] ?? .all
    case "shows": if let job { pad.open(job.id) } else { missing() }
    case "doubt": var b = files.issues; b.trouble = v.isEmpty ? nil : v; files.issue(b)
    case "board": pad.isBoard = v != "off"
    case "whose": pad.whose = v.isEmpty ? nil : board.owner(called: v)?.id
    case "card": if v.isEmpty { pad.look(nil) } else if let c = board.cards.first(where: { fits($0.job.title) || fits($0.job.name) }) { pad.look(c.id) } else { missing() }
    case "drop":
      let b = board
      guard let c = b.cards.first(where: { fits($0.job.title) || fits($0.job.name) }), let o = b.owner(called: p.last ?? "") else { return missing() }
      print("DROP \(drop(Desk.carried + c.id, on: o))")
      await settled(c.id)
    case "share": pad.shares = v != "off"
    case "privates": pad.privates = v != "off"
    case "still": let f = BoardFile.page(self, privates: pad.privates); try? Data(f.html.utf8).write(to: URL(fileURLWithPath: v)); print("FILE \(f.cards) cards, \(f.privates) private")
    case "cards":
      let b = board
      print("BOARD " + Column.allCases.map { c in "\(c) \(b.cards.count { $0.column == c })" }.joined(separator: " ") + " OWNERS " + b.owners.map { "\($0.name) \($0.open)" }.joined(separator: ", "))
      for c in b.cards { print("  \(c.column) \(c.job.name ?? "NOTE") \(b.of[c.owner]?.name ?? "?") \(Transcript.oneLine(c.job.title, 60))" + (c.who.map { " BY \($0)" } ?? "")) }
    case "give":
      guard let job, let s = oracles.first(where: { $0.name.lowercased() == p.last?.lowercased() }), let h = homes(s).first else { return missing() }
      give(job, to: h)
      await settled(job.id)
    case "stuck":
      guard Boot.shared.store.isDemo, let job, let h = oracles.first.flatMap({ homes($0).first }), let at = try? JSONEncoder().encode(h.account),
        let r = try? JSONDecoder().decode(NewPane.self, from: Data(#"{"account":\#(String(decoding: at, as: UTF8.self)),"session":"home","workspace":"w0","pane":"w0:p1","name":"work","made":"fence-solis-29dec-tue2026"}"#.utf8)) else { return missing() }
      let g = Giving(job, to: h, self)
      g.step = p.last == "trust" ? .trust(r) : p.last == "asks" ? .asks(r, "Choose a colour\n❯ 1. Dark\n  2. Light") : .half(r, h, L("ต่อไม่ติด", "No connection."))
      pad.givings[job.id] = g
    case "trusts":
      guard let g = pad.givings.values.first(where: { if case .trust = $0.step { true } else { false } }), case .trust(let r) = g.step else { print("STAGE nothing asks"); return }
      if v == "no" { g.drop(r) } else { g.trust(r) }
      await settled(g.job.id)
    default:
      let n = openCount
      print("TASKS \(n.issues) issues \(n.tasks) tasks \(n.repos) repos, new \(justWritten.count), for me \(notesForMe), done \(doneToday.count), reader \(files.reader ?? "-"), sorts \(pad.sorts)" + pad.givings.values.map { " GIVING \($0.step)" }.joined())
      for n in justWritten { print("  NEW \(n.state) \(n.text)" + (n.answer.map { " ANSWER \($0)" } ?? "") + (n.wish.map { " WISH \($0)" } ?? "")) }
      for j in jobs { print("  \(j.isIssue ? "ISSUE \(j.name!)" : "TASK") \(j.title)" + (j.origins.isEmpty ? "" : " FROM \(j.origins.count)") + (j.given.map { _ in " GIVEN \(holder(j).map { "\(names[$0.id] ?? "?")@\(at($0)) \($0.worktree ?? "-") \(Mood($0))" } ?? "gone")" } ?? "") + (j.notes.compactMap(\.wish).first.map { " WISH \($0)" } ?? "") + (pad.gone[j.id] == nil ? "" : " GONE")) }
    }
  }
  /// "4795 bun, +5173 node": a plus where it shall end, too
  private func serving(_ s: Resting.Serves?) -> String { (s?.all ?? []).map { (s!.ends.contains($0.id) ? "+" : "") + $0.ports.map(String.init).joined(separator: "/") + " " + $0.name }.joined(separator: ", ") }
  private func settled(_ id: String) async { for _ in 0..<600 where pad.givings[id]?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) } }
}

#if os(macOS)
private extension Desk {
  /// so long the main thread has worked until now, in milliseconds
  static func widest(_ v: NSView, _ isScreen: Bool) -> CGFloat { ([v is NSScrollView ? v.frame.width : 0] + v.subviews.map { widest($0, isScreen) }).max() ?? 0 }
  static func worked() -> Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1_000_000 }
}
#endif
