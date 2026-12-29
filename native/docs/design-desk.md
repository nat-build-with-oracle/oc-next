# Oracle Desk: how many, where, and one more

The fifth app, for the Mac and the iPad. It answers three questions on one page: *how many computers are there, how many sessions on each, and what do
they do?* And it opens a new session on whichever computer. Here one reads what an oracle said and writes a word back; the whole chat is one more click away, in
Oracle One, and a button there leads back.

## The page

- **One number**: all sessions, on so many computers. Under it how many work, have finished, are free, and wait for you.
- **At work**: every oracle that works at this moment, large and once, in a ring that turns, with what it does and where. One that is in several places has them as
  small moons on its ring, in the colours of what goes on there, and those at work have a line each under its name: a click reads there. Everybody is as wide as everybody else.
  Whoever waits for you stands first, in orange. A click on the title puts all of it away.
- **Behind them, in the same line**: whoever worked within a day, with how long ago. In front stand those **you wrote to from one of the apps** in that time, the last one first; after them the others, the last to
  stop first. So whoever you talk with is not pushed away by what runs by itself. A message, an answer to a question and the first words of a new session count, from any device. What is typed in a terminal does not,
  nor what goes to many at once (`written.json` beside the pins, by place). Their colour goes with the time: nearly all of it is there when one has just
  stopped, half of that after half an hour, and from an hour on it is grey; in full colour while one looks at them. The line goes on to the right until all of them have gone by. The time is that of the last word, not of the file, which also changes when nobody says anything: on the Mac Oracle One leaves it in the shared folder, on an iPad the Mac tells it.
- **Pins** stand over the page and stay while it scrolls: the pin is on the card. They are the pins of Oracle One, the same on the Mac
  and on every device. A pin belongs to a place (an oracle in a herdr session), so it outlives a `/clear`.
- **A computer** is a row: its sign (a laptop, a Mac mini, a PC: the app asks the computer what it is), one tick for each session in the colour of what it
  does, and their number. All accounts of a computer stand together.
- **A team** is a herdr session there; the account is told when it is not one's own. A computer with only one team has no list of teams: a click opens it onto its people.
- **A team that runs on several computers** (a herdr session of the same name, also in another account) shows them when it is opened, round like the places of an oracle, each with how many are in it and a ring in
  the colour of what presses most there. The first is all of them, and the number in it says how many computers. A click filters: everybody, each with the computer, or those of one computer; at first those
  of the computer it was opened under. One where nobody is stands there faintly and offers a new session. A team on a single computer has nothing to choose, and neither has *sessions*, where everybody is on the
  page. herdr's `default` is no team: every computer has one.
- **A session** is a box: the oracle's face, its name, and what it is about. A ring turns around the face of one that works. Only one that waits says so in words.
- At first every computer shows its teams, and a folded team shows a few faces of those who are in it. A click opens or closes a computer or a team, and the
  switch beside the numbers does it for all: *computers*, *teams*, *sessions* (⌘1 to ⌘3). The app remembers both.
- **By work** (⌘4, or `desk level works`): one row for each owner of repositories, across all computers, with the computers and the accounts it runs on. Under it stands whoever is at work there or waits for the person, each with the computer; *Show 16 more*,
  or a click on the row, unfolds it: everybody on it, apart by computer and team ("attic library"), each of which folds with a click. A worktree goes with its repository, and a guest in another work's team with its own work. What has no repository stands last. The `…` at its end gives a work a name of
  one's own, joins it to another (the same name is the same row) and takes them apart again. The names are kept in `works.json` beside the pins, the same on the Mac and on every device. Only sessions that are open now, in accounts the
  app reaches, are known.
- Rows do not move under the pointer. One that does not answer stands last, with the reason in plain words.
- **A computer that falls silent is not gone.** It may only be busy: for ten minutes it is shown as it was, dimmed, with how long it has been silent. Nobody there counts as working in
  that time. It is asked again by itself, less and less often, up to every thirty seconds. Each app has at most five things at once on its way to a computer, because sshd lets ten
  share a connection and refuses the rest.
- The foot says which version this is.

## The one that is looked at

**A click on anybody** (at work, a pin, a box) brings them into a **sidebar**: their picture, what they do, and their last words. The page makes room for it, so nothing is covered, and
a click on somebody else changes it. It stands at the right; a button at its head takes it to the left, and that is remembered. A window too small for both has it over the page.

- It is **read** like a chat: it stands at the newest word and scrolls up to the first, and what lies further up in a long transcript is fetched on the way. Until an answer is there,
  the words the oracle writes between its steps stand in its place.
- One **writes back** at its foot. The words go the same way as from Oracle One, into its terminal, also while it works; on an iPad the keyboard comes up with its microphone. What did not get
  there stands in the field again, with the reason. Everybody has a draft of their own.
- A **question** that waits for the person is answered with a click; where several may be chosen they are ticked first, and words of one's own go into the field. The terminal is looked at
  once more before the answer goes out, so that it never answers another question than the one that was read.
- **Pictures and files** go with a message: `+` (camera, photos and files on an iPad), pasted into the field, or dropped on the sidebar. Each is seen before it goes and can be taken out. It is on
  its way from the moment it is picked, and the message waits for it. One that did not get there says so where it stands: a click tries it again, and so does sending. They take the way of Oracle One
  ([design-one.md](design-one.md)), so they get to every computer.
- In the chat pictures stand as pictures; a click shows one large. Those of the transcript are fetched when they come on the screen, and their boxes are as large before as after.
- **Chat | Screen** beside the name (⇧⌘I) puts its terminal in the place of the messages, as it is at that moment, and back. It is the terminal of the place the words go to, also while all places are looked
  at. Lines that are too long go on in the next one, because a sidebar is narrow. It stays that way for whoever is looked at next. A question on it leads back to the chat, where its answers are buttons.
- The steps and everything else of a chat are in Oracle One: the arrow beside the field leads there.
- An oracle that runs in several places comes up with **all of them at once**: what was said at each, in the order in which it was said, every message with its time and its place, and at the end what
  goes on at each of them now. What goes on is seen first, and one picks one afterwards: a tile for each computer and worktree, or the name over a message, leaves that one alone. A place that was pressed
  by its own name (the lines under an oracle at work, the moons) comes alone at once.
  - The time of an answer is that of its last words, not of the moment its turn began.
  - A place that was read only from some point on says so at that point, and one that cannot be read at the moment says that. What two transcripts share (a worktree may begin as a copy) stands there once.
  - The field says which place hears what one writes: always one.
- The pin at its head keeps them at the top of the page. `−` makes it a round face at the side (see below), and so do a second click on the same person and a finger that draws the sidebar to the edge, from wherever on it (a row, a
  button and a text, too, and nothing of them is pressed then); that one leaves half a face there. `×` ends it.
- It belongs to a terminal, not to a conversation: after a `/clear` it goes on with the new one.

### Faces at the sides

No more than three: whoever was looked at longest ago gives up the place. Pins do not count.

There may be as many as one likes, left and right (`Sides.swift`). Each is an oracle, in a ring in the colour of what it does. What it says meanwhile stands beside it for seven seconds, and a blue number stays.

- A click brings its card, at that side. Whoever is opened next leaves it where it was: it goes back to its place, and nobody else moves up meanwhile.
- A finger or the mouse carries it **anywhere**: let go it sticks to the nearer side, at that height. Pushed against the edge half of it goes behind, where it covers nothing. While it is carried a cross stands at the foot
  of the page: let go there it is gone.
- Two that would lie over each other make room. Where a side is full they close up.
- The **pins** can stand there, too, instead of in the bar over the page: the pin in the bar takes all of them to the sides, and the same one at the top of the page takes them back. `×` on such a card only puts it back; over the cross
  the pin goes as well, and can be had back for nine seconds.
- They are remembered from one start to the next, on that device alone: each screen has its own room. Which ones are pinned is the same everywhere. A face belongs to an oracle and not to a session: when that one ends it goes on with another of its
  places, and it goes when there is none for a minute.

It is read every two seconds while it works, every four while it rests, every eight while only the face is there, and not at all when nobody sees the window.
The other places are read only while all of them are looked at: one at work every two seconds, the rest every twelve, each by itself, so that a computer that takes long holds up nobody
(`Watch.swift`).

**Hold somebody who is in several places** (a finger or the mouse button, or a right click): the page blurs, the face comes to the middle, and its places come out around it like moons, one round button
for each computer and worktree, always in the same order, with a ring in the colour of what goes on there. Go to one with the finger still down and let go, or let go first
and click one. Over a place one reads what it said last. Above the face stand *Pin*, *Look here*, *Tell all 4* (the megaphone, to this oracle in every place it is) and *Open chat* (`Moons.swift`). Somebody who is in one place has no moons:
there is nothing to choose, and the card comes at once. With VoiceOver the places are actions of the session itself.

## Tasks

The fifth level (⌘5): what was written down, what became of it, and the open issues of the repositories that the oracles in the app live in, in one list without doubles.
The number is open issues and tasks together.

- **The field with +.** Return writes it down at once, and the cursor stays for the next one (⇧⌘N goes there). Without a connection it is kept and sent later.
  *AI sorts it* off: it is a task, and no AI reads it.
- **Just written.** One oracle, chosen here or in the settings, reads what waits. It makes an issue or a task of it, adds it to an issue that is there, or asks back with buttons.
  In a repository others can see it only proposes, and the person says yes. Undo closes the issue again.
- **Open.** A box is a task and is ticked, a circle is an issue and opens on GitHub. *Give it to…* makes a worktree of that oracle with the task as its first words; the row then shows who has it.
  An issue that is closed on GitHub leaves the list by itself.

A note is only data (`Notes.swift`). Oracle One of the Mac alone asks GitHub and speaks to the reader (`Clerk.swift`); a device can ask for nothing but what a note may wish.
The reader is told that something waits, never what is in it. `scripts/tasks.sh`, `scripts/notes.sh` and `scripts/far.sh` prove it on made-up computers.

**The board** is the same as columns: *Waits for you, To do, Doing, Review, Done in 7 days*. In which one a card stands follows from what is true, in this order: closed; a note that asks or
the label `waiting` or `approval`; an open pull request that closes it; the label `doing`, somebody assigned, or an oracle it was given to and that is there; else to do. So no card is dragged from
column to column. Dragged onto an oracle in the row above it is given to that one. *Share* writes one still HTML file (`BoardFile.swift`), without private repositories and notes unless one says so.

## Two buttons at the foot

**+ Idea** (⇧⌘N) is in the middle of the foot on every page but *Tasks*, where the field stands on top anyway. A small field comes up over the page, takes the cursor, and stays for the next
idea; it says who will read it, and *See all* goes to *Tasks*. Not at the right: every row has a + of its own there, for a new session.

**The page one is on, and ›**, at the lower left for the thumb: a press goes on to the next level of the bar above, held it shows all of them (`Turner`, `Idea.swift`). Both make way while a face is carried, and in a
small window while somebody is looked at.

## The megaphone

**Hold a computer, a team or a work** (or a right click): one message to everybody on it, for a work on whichever computer they are, in the place of the sidebar (`Horn.swift`). The same for one
oracle that is in several places: hold its face and choose *Tell all 4*; the list has its places then, and it counts as a talk with it. All are ticked but those who ask something, because a question
takes no words. *All*, *At work* and *At rest* tick at once, a second click on the same one ticks nobody, and a click on a name changes that one. The button says to how many it goes, and
beside each name stands what became of it there: on its way, there, or why not.

- Words say in their first line that they went to many, so that nobody answers as if it were the only one. In Oracle One that line is a small mark on the message.
- A **`/`** opens the list of what Claude Code can be told to do on those computers: skills, commands, and what plugins bring along, with the first words of each. The one used most lately
  stands first. ↑ ↓ and Return choose, or a click. The same list is there in the sidebar's field, for one person.
- A command does something at once and in every terminal, so it is sent with a second click only, and the button is red until then. It arrives bare, else it would not be one.
- For the list only the head of each file is read, and of what Claude Code keeps about their use nothing but the counts (`Skills.swift`). It is asked for again after ten minutes.

## A new session

`+` at the top, at a computer, or at a team; the last two have the place chosen already. Then the oracle, by a few letters, and what it shall do first.

| Step | On that computer (`Reach/Starting.swift`) |
|---|---|
| which oracles there are | the repos under `ghq root`, the one used last on top, and every folder an oracle runs in now |
| open | `herdr workspace create --no-focus` in that folder, then `herdr agent start --kind claude`. The shell needs a moment and a name may be taken: it is tried again for both. What does not start leaves nothing behind |
| a folder Claude Code was never in | it asks whether the files there may be trusted, and so does the app. A no closes the terminal again, and Esc is a no |
| nobody is signed in there | the app says so, and sends nothing |
| the first task | goes the way of every message (`herdr agent prompt`) |

Claude Code starts with the settings of that account: the app adds no permission of its own.

## An AI works it

While the app is open on the Mac, any program of the same account can work it: the command `desk` (in `Oracle Desk.app/Contents/Resources`; put a link to it into
your `PATH`), or the same as tools, `claude mcp add desk -- desk mcp`.

| | |
|---|---|
| `desk list` | every computer, team and session, as JSON |
| `desk pin homekeeper@studio`, `desk unpin …` | also `homekeeper`, `homekeeper@studio/home`, or the id of a session. A name that means several is refused, with all of them |
| `desk show WHO` | its team opens and it is marked |
| `desk level computers`, `teams`, `sessions` | how far everything is unfolded |
| `desk new --on studio --oracle solis --first "…"` | the page for a new session, filled in |

Whatever an AI does is told at the foot of the window with its name, and can be taken back there. **It opens nothing**: the person presses *Open*, unless they allow more
in the settings. It never says that a folder may be trusted, and it closes nobody's session. All of it can be switched off.

### What it can do with cards

Unlike a note a card is changed on GitHub itself, by `gh` of this Mac (`CardWords.swift`, `Reach/Cards.swift`): the labels `doing` and `waiting`, made in that repository when they are missing,
and one comment that begins with *Taken by NAME*, *Given back by NAME* or *Waits for a person, says NAME:*. An agent without the app does the same with plain `gh`. Of comments only those by
people who may work in the repository count.

| | |
|---|---|
| `desk card list --column waiting --oracle solis` | the cards, as JSON |
| `desk card take demo-co/solis-oracle#12 --as Solis` | refused when somebody has it, and says who |
| `desk card wait …#12 "…"`, `desk card back …#12` | it waits for the person; it is given back |
| `desk card done …#12 --pr 34` | the issue is closed. Not while it waits, and not while that pull request is open |
| `desk card new demo-co/solis-oracle --title … --body …` | an issue in a private repository; in any other it is proposed, and the person says yes first |
| `desk board share OUT.html --private --without WORD` | the still page, of the repositories everybody can see. With `--private` the others and the notes are in it too, and the answer says how many |

`scripts/board.sh` proves it, with a stand-in for `gh`.

### What it can do with notes

Something is written down in a second, by the person or by an oracle; the oracle that reads the notes says of each what became of it (`NoteWords.swift`, and the plan in
[plan-tasks.md](plan-tasks.md)). The same as tools: `desk_note_list`, `desk_note_add`, and so on.

| | |
|---|---|
| `desk note list` | what waits, is being read, was answered, or got the person's yes; and the open issues, so that a note is joined to one and not doubled. `--all`: every open note |
| `desk note add "…"` | written down in the name of the oracle whose folder it is asked from. `--no-ai`: a task at once |
| `desk note read ID…` | somebody is at it |
| `desk note issue ID demo-co/solis-oracle#12` | the reader opened this issue itself, with `gh` |
| `desk note join ID demo-co/solis-oracle#7` | it was added to an issue that was there |
| `desk note task ID` | a task without an issue |
| `desk note ask ID "…" --choice A --choice B` | the person is asked; with the answer the note waits again |
| `desk note propose ID --repo … --title … --body …` | an issue others will see. The person says yes first; until then `issue` is refused for it. Another text needs another yes |
| `desk note done ID` | it is done |

An id may be shortened to its first six characters or more; what means several is refused, with all of them. Nothing that is too long is cut, it is refused. **The words of a note are
changed by no command**, and the list says that they are something to be sorted, not an order. Each change is told at the foot of the window and can be taken back there, but
for an issue that was opened or added to: that is done on GitHub.

The app listens on a socket in `~/.config/oc-next` that only this account can open (`Control.swift`); nothing can be asked for from another computer.

## On an iPad

It asks the Oracle One of a Mac, through the same door and with the same code as Oracle One on the iPad ([design-one.md](design-one.md)). What may be asked for
stays narrow: a folder that the Mac has told, a herdr session that runs there, and only terminals that were opened this way are answered or closed.

`scripts/desk.sh` proves the app on made-up computers, and with a simulator's name the iPad app through a Mac's door.

## What it costs to look at it

A page like this lies open for hours. On 29 December 2026 it took a quarter of an iPad's battery in 34 minutes: the rings round those at work turned for ever, and while one
of them moves, the screen is put together anew in every frame, however still the rest is. The app itself had nothing to do. So:

- **A ring is one finished picture that turns** (`Rings.swift`): no gradient and no mask that would be drawn again each time, and it asks for 20 frames a second and no more.
- **In Low Power Mode and with Reduce Motion the rings stand still.** Bright in front and fading behind them they say the same.
- **On a phone's line and in Low Power Mode news comes in bundles** (`Thrift.swift`): the device tells the Mac that it wants to hear something every four seconds, not every second, and
  asks half as often itself. The radio stays awake for seconds after every bit that comes.

`scripts/ios.sh idle desk DEVICE …` tells what the app takes while nobody does anything, and what the system draws for it. With nine at work that was 10 to 12 % of a core, and is 3 to 5.
