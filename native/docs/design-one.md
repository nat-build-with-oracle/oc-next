# Oracle One: one oracle, many places

The fourth app. It answers the question none of the other three could: *the same oracle runs on several computers, in several accounts and
several herdr sessions. Which one am I talking to?*

Its first version (27 Dec 2026) told the place six times over: a rail of computers, chips in every row, tabs over the chat, the header, the
text field, a side panel. It was hard to use. What was measured on a fleet of 77 chats, and what became of it:

| Measured | Now |
|---|---|
| of 11 oracles in many places, 5 rows spoke for one chat and opened another | **a line is one chat; what it says is what a click opens** |
| 75 of 77 rows told a time within the last hour: the file's time, which moves when nobody says anything | the order is the one the person talked in, and rows do not move by themselves |
| 59 % of the bubbles on the person's side were written by other agents | what an agent wrote is one quiet line; a click opens it |
| 7 tabs had the very words of another tab; in a window of 760 points 2½ of 7 could be seen | no tabs: a tree, and one page with all chats of the oracle, computer by computer |
| a row was 80 points high: 7 of 53 oracles on the screen | 58 for a chat, 36 for a name |

## Words

| Word | Meaning | Example |
|---|---|---|
| **chat** | an oracle in one place: one herdr pane | Solis, attic |
| **place** | the computer; the account when it is not one's own; the herdr session where it tells something | `attic`, `garden ada` |
| **side job** | a chat in a worktree, called by its folder | `move db` |

(In the code: an oracle is a `Soul`, a chat of it a `Body`.) Two chats of one oracle do not know what the other was told. So nothing is ever
sent to "the oracle": the text field names the place.

## The window

- **Search**, the only one. ⌘K brings the cursor there. Every word has to fit somewhere: `river attic` is River on attic.
- **Computers**, one word each: only who is there.
- **Waiting for you**, only when somebody does. Then **Recent**: the last eight chats the person wrote in (or opened), and always the open one.
  Then **All**, by name. An oracle in one place opens there; one in many shows its chats first.
- **As a tree** (the two small buttons over the list): every oracle once, the computers it is on as its branches, each with its herdr session. The
  marks are herdr's: ◐ works, ✓ has finished, ○ free. A branch is open where something went on in the last two days.
- **Side jobs** (the button with the fork) are not told at first, only how many there are (`+2`). Switched on they hang under their computer, as herdr
  draws a repo and its worktrees; in the other layout they get lines of their own.
- A mark in the list means something: a ring works, an orange dot waits, a blue dot is an answer nobody read. Free is no news and has no mark.
- **The chat's head**: name, place, what it does. The place is a button when there are more chats. *Chat | Screen* (⇧⌘I) puts the terminal in
  the place of the messages, with the text field still under it.
- **To Oracle Desk**: a button over the list and *‹ Desk* in every chat, whoever opened it, bring it to the front as it was left, and *Show in Oracle Desk* in a chat's menu brings it with the card of that oracle
  (`oracle-desk://chat/…`, `Sister.swift`). There the arrow beside the field leads back to the chat. Without Oracle Desk on that device neither is there.
- **Details** (⌘I): terminal, place, transcript and the oracle's other chats beside the chat, wherever 440 points are left for it. In a narrower
  window it lies over the chat, and only when it is called.
- The version stands at the foot of the list (`just calver`).

## One oracle, everywhere

Over the places of an oracle in the tree stands **All** (and on the page of its chats a button): everything that was said to it, wherever it is, by the clock (`Everywhere.swift`).

- Every message has its time and its place; a click on the place goes to that chat. A question at one of them is answered there and then, and at the end stands what is done at each of them now.
- **The field writes to all of them.** They stand over it, and a click takes one out, until one goes elsewhere. What went to all stands there once, with all of its places, and their answers under it. It carries the mark
  `[⌘J from Oracle One → all Solis]`, so none of them answers as if it were the only one. It counts as a talk with that oracle, unlike words for a whole session.
- Of a chat with more further up nothing is known before its first line. The others end there, too, and scrolling up brings more of it: nothing is missing without a word.
- All of them are read while the page is looked at: one at work every two seconds, the others every nine, each by itself.

## A worktree for one piece of work

The **+** beside *All*, and *New worktree…* in the menu of every chat, give an oracle a folder and a branch of its own, and a new session in it (`Worktrees.swift`, `Branching.swift`).

- **One says** on which of its computers, what it shall do there, and what it is called. The name may stay empty: it comes from the first words, and where they have no letter
  that a branch can have, one is made up ("quiet fern 3f1c").
- **What is made:** `wt/<name>-<oracle>-<day>` beside the others of the repo, from what the oracle's own folder stands on, and a branch of the same name. It is locked, so that nothing
  that tidies up takes it away. Its space opens in the same herdr session without coming to the front.
- **Claude Code is started by the shell there**, not by herdr: what a person's shell sets for a repo (direnv, an alias) counts in the worktree, too, since it lies inside the repo.
- **Closing** (*Close this worktree…*) first tells what is there only: files without a commit, commits that no other branch and no remote has, what git ignores and is nowhere
  else (each with its size), and what it does right now. Then there are two ways. *Let it finish by itself* sends `/herdr-done`, where that skill is there: it saves, reports and clears its folder away. That way is
  offered only when everything git ignores is named above it. *Close it now* ends the terminal, and nothing
  else: **the app never deletes a folder in which somebody worked.** Only one it has just made, in which Claude Code was not even trusted to start, goes again, and it stays
  if there is anything in it, also something that git ignores.
- In the tree the side jobs of a place come out under it with a press on its **+2**. Where an oracle has side jobs only, all of them show. A repo may lie anywhere:
  `/srv/garden/wt/fix-gate` is a work of *garden*.

## To several at once

The keys of the terminal (`herdr-ask`, `herdr-wtcast`), press by press:

| Keys | To |
|---|---|
| ⌘J | this chat; the bar with the choices opens |
| ⌘J ⌘J | the same oracle on every computer |
| ⌘J ⌘J ⌘J | its whole herdr session, on every computer that has one of that name (and `~/.config/herdr/peers-also.tsv`, as in the terminal) |
| ⌘L | this oracle here with its side jobs |
| ⌘L ⌘L | and on the other computers |

The bar names everybody; a click takes one out. Return sends to all of them at once, also to those at work, and the bar closes: the next message goes
to the open chat alone again. The words carry the terminal's own mark, `[⌘J from studio home w1:p1 → session] …`, so an oracle knows who wrote and to
whom. A command (`/rrr`) has to arrive bare to be one: it goes without the mark, and is asked for once more first, because `/clear` in twenty chats
cannot be taken back. *See the answers* is one page with what everybody said to it, as it comes in.

Words for several do not bring twenty chats to the top of *Recent*.

## Another model

Over the field of an open chat, at the right, stands with which model it thinks and how hard: *Opus 5.6 · medium* (`MindLine.swift`, on the Mac, an iPad and an iPhone). The menu, the question before another
model and all words are those of [Oracle Desk](design-desk.md#another-model): both apps have them from the kit (`OracleKit/MindMenu.swift`).

- **Only for a Claude Code that is awake**, once it has said something. Not on the page of all its places, nor while words go to several: they are not for this one alone.
- **Nothing is asked for it.** It is read from the messages that the open chat has anyway. A device gets it with them, and has the Mac change it (`POST /one/think`).
- **It has no ground and no frame.** The chat runs behind the field, so it fades out before it comes to these words. The fade lies under everything else at the field.
- **Why it did not work** stands beside it for eight seconds, as long as it needs to be. The field does not move for it.

`scripts/minds.sh` proves it with the real Claude Code, for both apps and for a device.

## Whose words

Agents write to each other through the same line (`herdr agent prompt`), and a transcript has no word for it. `Writers.swift` tells them by how
they begin: `[garden: Homekeeper Oracle, w4:p1] …`, `PANE w1:p3 (tests) rc=0 …`, a skill's own text. `[⌘J from …] …` was typed by the person in
another terminal and is theirs.

A row tells what the oracle answered *the person*, and is unread only for that.

## Names and pictures

**A picture of one's own:** `~/.config/oc-next/avatars`, called like the oracle's repository (`solis-oracle.png`; also jpg or webp, up to 5 MB). The person puts one there on the Mac,
**and an oracle in the account it lives in, on whichever computer**: so each can change its own. Whoever did it last is right. An account speaks only for the oracles that are in it.
It comes before any other look and is there within seconds, in Oracle One and Oracle Desk, on the Mac and on every device. Taken away, the oracle has its former look again.

**A name of one's own** goes the same way: one line in `solis-oracle.name` beside the pictures, up to forty letters in any language ("แม่น้ำ Oracle" is shown as แม่น้ำ). The newest counts, an account speaks only for
who is in it, and letters that would hide or turn what stands beside them are left out.

What the person called their oracles in Oracle Chat (`~/.config/oracle-chat`, on any of the computers): name, colour, picture. Asked for once an
hour, kept in `~/.config/oc-next/faces`. Without one: two letters on a colour.

## Reach

`Sources/OracleCore/Reach` answers the same protocol (`PurrAPI`) as one purrbot does, so the store, the chats, the cards and the search are
the ones of the other apps.

| What | How |
|---|---|
| who is where | one script for each account, every 4 s: `herdr session list`, `herdr --session S agent list`, size and time of each transcript |
| other computers | the same script behind `ssh` (key only, one connection kept open): the ones `herdr machine list` knows, and the ones added in the settings. A place may have a port, `oracle@attic.example:2230`: a [box](../../box/README.md) on that computer, called by its own name |
| reading | the last 4 MB of the JSONL transcript, without the bytes of pictures; four times as much with every *Load more*. When the person said nothing in that part, their last words are looked for up to 100 MB further up |
| Codex | keeps its conversations under `~/.codex/sessions`, in the folder of the day on which each began, which its id tells. The same script finds them, and `Reading.swift` tells every line the way Claude Code would have written it. An agent that writes down nothing we can read shows its terminal in the place of the messages |
| writing | `herdr agent prompt`, after a look that the pane still holds that conversation |
| questions | the menu is read off the pane's screen; the answer goes in as keys |
| Stop | Esc in that pane |
| asleep, wake, let sleep | its Claude Code ends and its pane closes; `claude --resume` in a pane like the one it had (`Sleeping.swift`, [Oracle Desk](design-desk.md#asleep)). In the details, in the menu of a chat, and over the text field; a message to one that sleeps wakes it. A purrbot (`https://computer:4748`) is not needed: when one is set, those it knows and nobody else are woken through it |

Nothing is installed on the other computers. The list of places stands in `~/.config/oc-next/places.json` on this Mac only.

Not there yet: topics, groups and tasks (they belong to one purrbot). New sessions are opened with [Oracle Desk](design-desk.md).

## A question on a terminal

A pane that waits for an answer shows a menu; the card in the chat shows the same, and what one picks goes in as keys (`Reading.menu`, `Reach.choose`). **Nobody says what they did not choose**: the
cursor goes to the choice first, the screen is read again, and Return is pressed only when the pane shows that choice under the same question. The menu itself is read by rules that were taken
off screens of a real Claude Code (`scripts/real/screens`): a description that begins with "2. " or speaks of "esc to cancel" is a description.

**And nobody answers for somebody else.** A Mac and an iPad may answer at the same moment, or two people. So the question travels with the answer, and each key is pressed only while that question stands
there as it was seen, one after the other: whoever presses one is alone with that chat until its screen shows what the key did (`Scripts.alone`, in the account where the pane is). One of them is heard,
the other one is told that nothing was sent. `scripts/both.sh` proves it: two apps, one of them through the door as an iPad comes in, and the real Claude Code.

| Claude Code shows | The card |
|---|---|
| one answer, or a command that needs a yes | the choices; a click or its number answers |
| a question without numbers: may it trust this folder, may it run without asking | its choices as buttons. It is known by the keys that are named under it ("enter to confirm"), and a list one can scroll in is none. The cursor goes to the choice first, and Return is pressed only when it stands there |
| a question that says no by itself when nobody answers | the same, and the time that is left. The time is told apart from the question: it is another one every second, and an answer is for the question |
| several answers, boxes to tick | the same boxes. Nothing goes out before *Send*: the boxes are ticked over there, words of one's own are written into theirs, and the screen is read once more before all of it is sent |
| two or more questions at once | one after the other, with the names of all of them and what is answered; at the end the answers, to send or to drop |

herdr calls a pane *done* while boxes stand in it: it knows only the other kind. So the end of the transcript says it, too: a question of the oracle
that has no answer yet makes the chat wait for you. And words are refused for a terminal that shows boxes: they would go into the question.

All of this is read off a screen that the next version of Claude Code may draw in another way. `scripts/asks.sh` shows whether it still holds: it lets the
Claude Code installed here ask every kind of question in a herdr tab of its own, with a small stand-in for the model behind it, and answers them with
Oracle One. No account, nothing leaves the computer, about two minutes.

## Pictures and files

Picked, taken with the camera, pasted or dropped, on the Mac, an iPad or an iPhone:

| | |
|---|---|
| in the text field | it goes to the Mac at once, which keeps one copy in `~/.cache/oc-next/sent`: a picture no longer than 2048 points, without the place where it was taken |
| with the message | the Mac carries it to the account of the oracle, once, however many chats there get it (`Reach.place`) |
| in the terminal | its path stands on a line of its own, and Claude Code takes that as the picture itself: the oracle sees it at once, and asks nobody whether it may read a file. Any other file is named, "(attached: path)" |
| in the chat | pictures are shown out of the transcript, by where in the file they stand (`shot:`). So those that somebody pasted into the terminal are there, too |
| in a step | opened, a step shows the pictures that the oracle looked at (out of the transcript: they are there when the file is gone), or else those whose whole path it names, a file it wrote or a command made (`disk:`, as the file is now). Nothing is looked for or loaded while it is closed, and its box is as high before as after |

Claude Code reads a picture before it takes a Return, and one that comes too early is lost. So the script looks into the transcript until the picture is
there, and presses Return again while it still stands in the field (`Scripts.prompt`).

The copies on the Mac are the history of what was sent (`SentShelf.swift`). In Oracle Desk **+ > Sent before** shows them by day, each with its size, and the sum: a click shows a picture large, the ring in
its corner puts it into the message, and the copy that is there is used again. A film or another file has a sign and its name: it may be 2 GB, and is neither read nor fetched for this. Nothing is deleted by itself. All that are older than the last 200 (or 100, 500, none) are offered to be deleted, in a list with their
names, number and size, and only that list goes. Never in it: what is of the last day, and those that a waiting message, a draft, a canvas or a mission still names. Pieces of a large file on their way (`.part-…`) are neither shown nor deleted here,
and copies that were carried to other accounts stay there. `scripts/sent.sh` proves it.

## Plugins

An agent can write a small program that has a tile and a page in Oracle Desk, and tools for other agents ([plan-plugins.md](../../docs/plan-plugins.md)). For the person it is an *app*. Oracle One of
the Mac runs them, because it stays in the menu bar. What the person sees of it ([design-lab.md](../../docs/design-lab.md), "The card"):

- **A line over the chat**: a new one is there, or a new version, or one was switched off, and why. It says who *says* it made it, never who did. One line at a time, what was done before what is asked; each stays
  until the person puts it away, and no other takes its place.
- **The card** (`PluginCard.swift`, `PluginCardView.swift`): everything about one app, before the yes and after it. It grows out of what was pressed, also in Oracle Desk, and goes back there. Every
  permission is off at first (of ours on, and the button says what it does without), and the picture shows at once what each changes. The button says what it does: *Activate, allow 1 of 2*. A new version has the old words of a tool beside the new ones.
- **Settings, Apps** (`PluginSettings.swift`): on or off, the last mistake, a press brings the card, and whether agents may put one in at all.

The yes is a press here and nothing else: neither the socket nor the door nor a command nor a step of a stage has a word for it. A run with steps can press the button, in a folder of its own with a seal of its own;
in the folder of the real apps it does not begin (`RealFolder`, `PluginHome`), and what it copies it only prints: the clipboard is the person's.

## On an iPad and an iPhone

An iPad has no ssh, and should not have the keys to every computer. The Mac is at every place already, so the iPad asks the Mac: Oracle One has a
**door** (`Sources/OracleCore/Door`), and the app on the iPad comes in through it (`FarReach`, the same protocol as `Reach`). Nothing else has to
run on any computer. While the Mac has nobody at the door, the iPad says which of three things it is: Oracle One is not open there (Tailscale answers
502 in its place), Tailscale is off on this iPad, or the Mac does not answer at all.

```
iPad ── https, Tailscale ── Mac: Oracle One ── ssh ── every computer
```

**Who may come in.** The door is closed until somebody opens it (Settings > iPad). It listens on 127.0.0.1 alone (4750); `tailscale serve` puts
https before it (4749), for the person's own network. A device gets a key once, by scanning a code, and never sends it: it asks the Mac for the word of
this start of the app, sees by a proof that the Mac has the key, too, and puts a seal over every request (`DoorSeal`). So whoever stands on that port while
Oracle One is closed learns nothing. *Forget all devices* makes a new key. A request out of a web page is refused, and who only holds a place without a seal
loses it after ten seconds.

**What can be asked for** is what the app itself does, and no more. There is no command among it, no path of the device's own, and of files only what goes into a message:

| Asked | Answer |
|---|---|
| `POST /one/live` | one line that stays open. First everything the list needs, then only what has changed, looked at once a second; a sign of life every ten |
| `GET /one/talk` | the end of a transcript; of one that is known already only what came after |
| `GET /one/screen`, `/one/menu`, `/one/face` | a terminal's screen, the question on it, an oracle's picture |
| `POST /one/say`, `/choose`, `/allow`, `/esc`, `/wake`, `/sleep`, `/stirs` | what a tap or Return does. A choice names the question it is for: another one that stands there by then is not answered. `sleep` is refused with what would stop (409), until the device says `anyway`; `stirs` tells that of many |
| `POST /one/file` | a picture or a file on its way into a message, up to 20 MB. The Mac gives it a name, and only that name can be sent with `say` |
| `GET /one/shot` | a picture out of a transcript |
| `GET /one/disk` | a picture from the disk of a chat's computer: only one whose path stands in that chat's own transcript, and only what begins like a PNG, JPEG, GIF or WebP |
| `POST /one/done` | what was read, pinned or written on the device, its notes, and what one did on a canvas |
| `POST /one/plugins` | what stands in the apps that are on the device's screen, a press on one of their buttons, and *Let it rest*. A number in `live` says when it is worth asking, to a device that shows them |
| `GET /one/canvas`, `/one/canvas/picture` | what lies on a [canvas](design-desk.md#canvas), and one of our two copies of a picture that lies on one now. By itself the open line only says whose canvases there are, and which one asks |
| `POST /one/canvas/put` | a picture that `file` took, onto a canvas |
| `GET /one/folders`, `/one/ways`, `POST /one/open`, `/settle`, `/trust`, `/take`, `/discard` | a new session, step by step ([Oracle Desk](design-desk.md)). Only in a folder that `folders` told and in a herdr session that runs there; the last four only for a terminal that was opened this way. `ways` tells with what one can begin there (`{"ways":["claude","omx","codex","omp"],"told":["claude"]}`; `told`: which of them tell herdr themselves how they are), and `open` takes one of them as `way`: nothing said, and an older Mac that does not know `ways`, is Claude Code. `take` chooses one line of what it asks before it takes words (`{"pane": …, "words": "Trust all and continue"}`), and only one that stands there |
| `POST /one/branch`, `GET /one/unsaved`, `POST /one/close` | a worktree of the oracle a chat belongs to: a new one, what is in one only, and the end of its session. The device names a chat and a word or two; of the word only letters, digits and dashes are left, and the Mac makes the path. An oracle's own chat is not closed |

What was read, what is pinned and whom one talked with last is the same on both: read it on the iPad, and it is read on the Mac. So is to whom one wrote from the apps, which orders
the line of faces in [Oracle Desk](design-desk.md). Before iOS puts
the app to sleep it hangs up: a line that stays open for nobody would have the Mac look around once a second all night.

**Notes** (`Notes.swift`) and who reads them go both ways like that, the open issues only to the device. What is written without a line waits on the device's disk (`unsent.json`), also when the
app is ended, and goes out when a Mac answers that knows notes. Of two versions the later one counts, and no time is later than the Mac's own clock. A device can write, answer, move and give
away a note and wish for something; its title, its issue and what is asked stay as the Mac has them. What a wish sets off is decided on the Mac alone (`Reach/Clerk.swift`): it runs `gh` for the open issues
and to close one, and tells the reader how many notes wait, never what is in them. `scripts/notes.sh` proves that part with a stand-in for `gh`.

**The look** (`ios/One`) is that of the Mac for a finger: 340 points of list, rows of 44 and more, the details beside the chat from 1100 points on. Whom one
can talk to and to whom a message goes are the Mac's own files (`Souls`, `Spots`, `SendTo`), and how a chat looks are the parts of
Oracle Maus (`ios/Maus`), not copies of them. The megaphone at the text field does what ⌘J does; with a keyboard ⌘J and ⌘L work as on the Mac. In a window of its own (iPadOS 26) the name of the
oracle stays at the top down to 375 points: first the switch between chat and terminal becomes one button, then a line of the menu.

`scripts/far.sh` proves the door on made-up computers, and with a simulator's name the app behind it.
