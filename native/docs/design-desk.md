# Oracle Desk: how many, where, and one more

The fifth app, for the Mac and the iPad. It answers three questions on one page: *how many computers are there, how many sessions on each, and what do
they do?* And it opens a new session on whichever computer. Here one reads what an oracle said and writes a word back; the whole chat is one more click away, in
Oracle One, and a button there leads back.

## The page

- **One number**: all sessions, on so many computers. Under it how many work, have finished, are free, and wait for you. *Done, unread* is a button (Not read yet, below).
- **At work**: every oracle that works at this moment or waits for you, and nobody else, large and once, in a ring that turns, with what it does and where. One that is in several places has them as
  small moons on its ring, in the colours of what goes on there, and those at work have a line each under its name: a click reads there. Everybody is as wide as everybody else.
  **The newest stands in front**: whoever begins to work, or to wait for you (in orange), comes in at the left and pushes the others on. One who stops stays for 20 seconds, because most of them go on at once, and
  one who goes on within two minutes has the place it had. Nothing moves while the pointer or a finger is on them. Six places at most, however wide the window is, fewer where it is narrow; the others are a round *+3*, and a click on it finds them
  all. When nobody is at work, nothing stands there.
- **On the first page they are large, on every other one a single line** with their number, who waits, and small faces: there one is about something else. The first page is the list as you have chosen to group it (the bar, ⌘1 to
  ⌘4). The button at the lower left only walks past the other ways, and there they are one line, so that one sees the list. The line stands at the same height on every page, so nothing jumps. A click on it unfolds or folds it, and
  each page remembers that by itself.
- **Somebody is found by name** (⌘K, the magnifier beside *New session*, on every page): a field, and under it those at work, then whoever said something within a day, the last first, then everybody else. A few
  letters are enough: of the name, of the repository, a worktree, the computer or the account; capitals, spaces, signs and the marks of tone in Thai do not matter, and two words may mean two things (*solis attic*).
  What fits the beginning of a name stands on top. ↑ ↓ and Return, or a click: that opens it as a click on its face does. The pages and apps are found, too, at the end of the list.
- **Who rests** stands nowhere on top any more. For the finder, and for *+ New app*, the last ones are those **you wrote to from one of the apps** within a day, the last one first; after them the others, the last to
  stop first. A message, an answer to a question and the first words of a new session count, from any device. What is typed in a terminal does not, nor what goes to many at once (`written.json` beside the pins, by
  place). The time is that of the last word, not of the file, which also changes when nobody says anything: on the Mac Oracle One leaves it in the shared folder, on an iPad the Mac tells it.
- **Pins** stand over the page and stay while it scrolls: *Pin* is in the menu of an oracle. They are the pins of Oracle One, the same on the Mac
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
  first sign of the bar does it for all: it says how the list is grouped, and a click on it offers *computers*, *teams*, *sessions* and *works* (⌘1 to ⌘4). The app remembers both.
- **By work** (⌘4, or `desk level works`): one row for each owner of repositories, across all computers, with the computers and the accounts it runs on. Under it stands whoever is at work there or waits for the person, each with the computer; *Show 16 more*,
  or a click on the row, unfolds it: everybody on it, apart by computer and team ("attic library"), each of which folds with a click. A worktree goes with its repository, and a guest in another work's team with its own work. What has no repository stands last. The `…` at its end gives a work a name of
  one's own, joins it to another (the same name is the same row) and takes them apart again. The names are kept in `works.json` beside the pins, the same on the Mac and on every device. Only sessions that are open now, in accounts the
  app reaches, are known.
- Rows do not move under the pointer. One that does not answer stands last, with the reason in plain words.
- **A computer that falls silent is not gone.** It may only be busy: for ten minutes it is shown as it was, dimmed, with how long it has been silent. Nobody there counts as working in
  that time. It is asked again by itself, less and less often, up to every thirty seconds. Each app has at most five things at once on its way to a computer, because sshd lets ten
  share a connection and refuses the rest.
- The foot says which version this is.

**Apps** have a page of their own behind the nine dots (`Apps.swift`): the living tiles of all that are on (`Plugins.swift`), their icons, and the shelf; an icon leads to the page of an app (`PackPage.swift`). Nothing of them comes to the first page or into the bar by itself: a tile stands between
those at work and the computers, and one app in the bar, when the person puts it there. How all of it looks: [design-lab.md](../../docs/design-lab.md). On every tile and page
stands *Plugin* and its id, drawn by us. A note that a button of one wrote stands at the foot of the page, word for word, with Undo. Oracle One runs them and has the yes ([design-one.md](design-one.md)).
At the first visit one sentence says what an app is. The page asks it every two seconds whether there is something new, and only while somebody can see the page. On an iPad and an iPhone the same stands there, by way of the Mac, and a sheet says where the yes is.

**What runs the oracles** stands below the apps (`Agents.swift`): a line for Claude Code, for Codex (also as omx) and for omp, with how many run now and on which computers. Each has a card: what works with it here, as large beside
it what does not and why, what one has to know of it, and on each computer under which names it is there. Where herdr has no hook or extension for it, the one line that helps is ready to be copied. Nothing of this is written by hand: it
comes from the table of the kinds (`OracleCore/Reach/AgentKind.swift`) and from the computers ([what was tried with each of them](../../docs/plan-other-agents.md)).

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
  by its own name (the lines under an oracle at work, a place in its menu) comes alone at once.
  - The time of an answer is that of its last words, not of the moment its turn began.
  - A place that was read only from some point on says so at that point, and one that cannot be read at the moment says that. What two transcripts share (a worktree may begin as a copy) stands there once.
  - The field says which place hears what one writes: always one.
- `−` makes it a round face at the side (see below), and so do a second click on the same person and a finger that draws the sidebar to the edge, from wherever on it (a row, a
  button and a text, too, and nothing of them is pressed then); that one leaves half a face in the
  middle of that edge, to have it back. `×` ends it.
- It belongs to a terminal, not to a conversation: after a `/clear` it goes on with the new one.

### Faces at the sides

No more than three: whoever was looked at longest ago gives up the place. Pins do not count.

Two can be open (`Two.swift`): one at each side, or side by side at the right with the page at their left. The left card has the button for it, and whoever is let go right beside the open one stands there. It stays so until one takes them apart. Any card can fill the window, to read in peace; the same button, or Esc, makes it as it was.

There may be as many as one likes, left and right (`Sides.swift`). Each is an oracle, in a ring in the colour of what it does. What it says meanwhile stands beside it for seven seconds, and a blue number stays.

- A click brings its card, at that side. Whoever is opened next leaves it where it was: it goes back to its place, and nobody else moves up meanwhile.
- A finger or the mouse carries it **anywhere**: let go it sticks to the nearer side, at that height. Pushed against the edge half of it goes behind, where it covers nothing. While it is carried a cross stands at the foot
  of the page: let go there it is gone.
- Whoever was drawn away last waits **in the middle of the edge**, the ones before above it, and whoever has a place of its own goes back there. A click, or a short pull towards the page, brings the card back.
- Two that would lie over each other make room. Where a side is full they close up.
- The **pins** can stand there, too, instead of in the bar over the page: the pin in the bar takes all of them to the sides, and the same one at the top of the page takes them back. `×` on such a card only puts it back; over the cross
  the pin goes as well, and can be had back for nine seconds.
- They are remembered from one start to the next, on that device alone: each screen has its own room. Which ones are pinned is the same everywhere. A face belongs to an oracle and not to a session: when that one ends it goes on with another of its
  places, and it goes when there is none for a minute.

It is read every two seconds while it works, every four while it rests, every eight while only the face is there, and not at all when nobody sees the window.
On a device the line that is open anyway tells when a chat has grown, and it is asked for only then; the open one at work keeps its two seconds, but not on a phone's line, nor behind its terminal, canvas or mission. `scripts/quiet.sh` counts it.
The other places are read only while all of them are looked at: one at work every two seconds, the rest every twelve, each by itself, so that a computer that takes long holds up nobody
(`Watch.swift`).

**Home.** The icon of the app stands first in the line of the pins, or beside the search where nobody is pinned, on every page (`Home.swift`, ⇧⌘H). It leads to the first page, to its top; a card that fills the window makes room. Whoever comes to the first page finds those at work unfolded. Behind them, after a thin line, stand up to three who stopped last, with how long ago.

**Whoever you talk to a lot** stands behind those at work by itself (`Talks.swift`); the line of the pins is the person's own: written to three times within a day from one of the apps, at most three of them, and gone after a day of silence. *Not one I talk to a lot* is in the menu. Where many are let sleep they have no tick, and whoever has been quiet for more than a day says for how long.

**Steps.** Over an answer stands in one line what it took, "7 steps" (`Steplines.swift`). A press unfolds them, and a press on one shows what it was asked and what came back. They are kept of the last thirty answers.

**A card goes to the other side** when it is swiped across the window (on a Mac: taken by its head), past the middle or with a push; the place lights up there. Out over its own edge it is put away, as before.

**The satellites of an oracle.** Hold somebody, with a finger or the left button (a third of a second), and round their face, where it is, come out what one can do with them and every place they are in, in the
colour of what goes on there (`Satellites.swift`). The page stays. Draw towards one and let go, or let go at once and press one; the direction is enough, from half of the way on. Above: *Sleep*, *Screen*, *Chat*,
*Task*, *Oracle One* (or *Pin*, where that app is not), *More*; below: the places and *Tell all*. At an edge they open towards the free side, in a corner the ring moves in a little (`MoonRing.swift`; no room at all: the list).
Drawn past the ring the face goes along, to a side of the window. *More* is the list that follows here.

**The menu of an oracle.** Right click or two fingers on a trackpad, on whomever and wherever: a face at work and each of the places under it, a pin, a tile, a
face at a side, the head of its card, a line of the finder (there also `⌘↩`, or `→` while nothing is typed). It is a small card at that spot (`OracleMenu.swift`, `OracleMenuView.swift`, `Holding.swift`).

- From the top: whose it is, what it does, where. In several places a chip for each, always in the same order, with what goes on there; a press goes there, and *Tell all 3* is the megaphone. From five on: four, and the way to the finder.
- Then ours: *Let it sleep* or *Wake* (at the right which place, where there are several), *Chat*, *Screen*, *Canvas* (only when something lies there, with how many questions), *Give it a task* (the field of Idea with its face in it: a worktree and a session, as when a card of the board is given), *Pin*; from the head of the
  card *To the other side* in the place of *Chat*. Every line is about one place: the one that was pressed, else the one at work that began last.
- Under a thin line its apps ([plan-plugins.md](../../docs/plan-plugins.md), *In the menu of an oracle*), up to four, then *More*, and *Add an app…*. An arrow means: it opens in this card.
- **Where it stands:** at a face beside it, at the height of its top. At a tile or a line so high that its first line lies beside the finger (38 away, 6 from a pointer), and it goes behind its lower edge before it moves up. Nothing on the page moves or is laid out anew: whoever
  was pressed gets a rim from the menu's own layer (`MenuLayer`), and under a finger the page is dimmed to a half.
- **A finger** that is still down slides to a line or a chip and lifts there; so do both buttons of a mouse. Lifted where it came down the menu stays. In the first 0.16 s nothing can be pressed.
- **Keys:** ↑ ↓ and Return, ← → along the places, → into an app and ← or Esc out of it, the first letter in the language of the app. Return with nothing chosen is *Chat*. With VoiceOver the places and *Menu* are actions of the session itself.
- **Reminders:** whoever the person wants to be reminded of has a grey bell at its ring; when it is time it stands first at work, also when it rests, with a blue one and *you asked for it*, and the title counts it, until one looks at it.

## Asleep

**An oracle at rest can sleep** (the moon): its Claude Code ends, its pane closes, and what was said stays on the disk of its computer. Awake again (the sun) it is the same conversation, with the flags it was
started with, in the same herdr session, in a workspace of its old name at its old place, and called as before; nobody's focus moves. An idle Claude Code holds about 0.45 GB, and one that sleeps nothing.

- **One press, and a yes**: a finger slips, so an alert asks first, every time, and says what would stop. The press is in the satellites or the menu of an oracle (hold it, or a right click), with the moon in the head of its card (of somebody in several places it says which one: *attic*), in the finder on the chosen line, and with *Let the free ones sleep (14, about 6 GB)* for a computer, a team or a work: in their
  menu (right click), on the card that comes up when they are held, and with the small moon in the line of a computer or a team: its number says how many are free, finished ones among them. There everybody stands by name, the free ones with a tick, and one press lets all of those sleep. *Undo* stands at the foot for ten seconds.
- **The question says so where something stops that does not come back by itself**: it is at work or runs something in the background, it asks the person something, or it carries a bot. Whoever is
  asked by a menu sees the question at the foot of the page. Nothing is ever said of files: they stay where they are.
- **The servers it leaves behind**: a program that it started and that waits on a port goes on without it, for days. The question names each with port and name (*4795 bun*) and a tick, and none is ticked by itself. The ticked ones are asked to end (TERM) when it sleeps, and never made to;
  whoever does not go is told of. The same stands under each name in *Who shall sleep?*, with a line at the foot that says whose run on, and in Oracle One over the field and where a worktree is closed. What counts as its own: same account, and the pane in its environment is that of the oracle, or it runs under it. What belongs to somebody else awake, or to nobody that one could tell, is not named, nor an app with a window,
  nor the tools that Claude Code runs for itself. The computer looks once more before it ends one: number, beginning, name and port have to be the same (`OracleCore/Reach/Servers.swift`). A device asks the Mac, which ends only what it has named itself in the last ten minutes.
- **Its pane is looked at until it is gone.** Where it cannot be closed the app says so: it sleeps all the same.
- **The empty shell beside it goes, too**, when it was the last agent of its space: else the space stays for a program that ended long ago. Empty is a shell with nothing under it, nothing else on its terminal, and a last row that is its prompt and nothing more. Its last lines are kept in the note of the one that
  sleeps: they often say how to take an ended program up again. A pane in which something runs stays, and the app says which program it is; so does one of which nobody can tell whether words are typed in it (`OracleCore/Reach/Beside.swift`).
- **Where they are**: never among those at work, and in no number. The last line of a computer, a team or a work says *3 asleep*, with small pale faces, and a press unfolds it. The finder has them behind everybody else, with a moon.
  A pin of one that sleeps stays, pale.
- **A press on the sun wakes one, and so does a word**: on its card one reads what was said, as always, and what one writes waits until its prompt is there (*waking …*) and goes in. What had been typed into its field before stands there again.
- When another process has taken up that conversation, or its transcript is gone, the card says so and nothing is changed. Whether files may be trusted, and whatever else Claude Code asks when it comes up, only the person answers.
- **Woken elsewhere** (`maw herdr wake`, `maw herdr resume`, a hand in a terminal) it counts as awake here with the next look. And one that is woken here has the names that maw goes by.
- `desk sleep` lets an agent sleep itself, when its turn is over; for somebody else the person is asked. `desk wake WHO ["WORDS"]` is free. `desk list` says who sleeps.

What is kept of one stands in `sleeping.json` beside the notes: account, session, folder, herdr session, workspace, name, flags, what was typed, and the last lines of an empty shell that went with it. A flag that may hold a key is left out, and only its name is kept. How it is done:
`OracleCore/Reach/Sleeping.swift`; the parts of this page: `OracleDesk/Sleep.swift`, `OracleKit/Resting.swift`. `scripts/sleep.sh` proves it on a herdr of its own, with a stand-in for Claude Code.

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

**Worktrees** is the third way to look at it (`SplitPage.swift`, `Splitter.swift`): one line is an issue, a worktree and somebody in it. When its pull request is there and nothing lies outside of it, the
worktree is put away by itself.

- **What git ignores counts** (`Ignored.swift`). `git status` is silent about a `.env` or a database, and `git worktree remove` deletes them. So they are asked for before Claude Code ends there, and once
  more right before the folder goes. If there is something, the folder stays, merged or not, and the row names it with its size. *Delete this worktree…* shows all of it, and only then there is a button
  that deletes. That yes is for what stood there: something written since is asked about anew. More than 60 things are not named, and then there is no button.
- **What does not count:** folders that build tools make again and git ignores as a whole, a file with the same content at the same place in the main checkout, and links. In doubt it counts: a `dist` that
  is a repository, a folder that cannot be read, a file git was told not to look at. When it could not be looked at in time, the folder stays.
- `scripts/ignored.sh` proves it with the real scripts, git and herdr.

## Canvas

One more place of ours in the bar (*กระดาน*, ⌘6). It is a surface of its own for every oracle, on which it lays what it made and wants to be seen, and one for the person. In the code it is `Slate`,
because `Canvas` is SwiftUI's.

- **A row** is what belongs together: one to six pictures, a few words or a small list, with a title and a line. The newest stands on top and is large, older ones get small below it. A row may
  **ask**: two to four drafts, *This one* under each, and *None of them…* with a word why. One question at a time on a canvas; it stands first, in an orange line.
- **Nobody says a place or a size.** `SlateLayout.lay` is a pure function of the rows and the width: all pictures of a line equally high, rows beside each other while they fit, a row that is too wide gets lower,
  a line that is nearly full is made full, and a row of many wide pictures stands in two lines before they get too small. So nothing can overlap, and an oracle cannot make a mess.
- **What the person does is told in the oracle's own chat**, as every message is: `[canvas k3f7b] I take B, “Leaves”`. The chat that put the row hears it, or the place of that oracle that spoke last. Nobody
  there: it is written down, and told as soon as the oracle is back. What was taken stays, the others step back; a press on one of those changes one's mind. A draft keeps its letter when another one is taken down.
- **Told once, and never lost** (`SlateTelling.swift`): a word is marked while it is sent, and goes only when it got there. If the app ends meanwhile, or the line breaks and nobody knows, the oracle's chat is read first: do the words
  stand there? Only when they do not, and the oracle is not at work, are they sent again. What stays unknown is said under the row, with *Tell it again* and *It heard*.
- **Near**: a press brings a picture over the page, also from the item on the usual page, as large as the window lets it be; a long page is as wide as one can read, and is scrolled; a small sign is not blown up. ← → go on, Esc and
  a press beside it lead back. The cursor is in the field at once. A press on the picture says *there*, and the word goes into the chat together with the picture and the ring; *Take B* takes along what stands in the field, and what
  one did not send is there again when one comes back. At an older version the word is about that one, and nobody can take it. An address stands there in full.
- **Where**: the page; a tile among those in *Apps*, with the newest row (`SlateItem`: wide, small or round), the first of them while it asks, and on the first page when the person puts it there; *Chat | Canvas | Screen* in the sidebar of whoever has one. The number in the bar is how many questions
  wait; a blue dot says that something is new, until it was on the screen for a second while somebody could see the window. The place in the bar leads to who asks, then to what is new. No sound, and nothing at the foot of the page.
- **One's own** (*Yours*): *+ Picture*, or a picture dropped there. No command writes on it or reads it. The same on an oracle's canvas puts a photo there, and that one gets it in its chat.
- Thirty things on a canvas, for thirty days, and twenty rows an hour: then what was put first falls off. Never what waits for the person,
  what they carried to the top, or a row whose word is still to be told.

**A canvas is a folder**: `~/.config/oc-next/canvas/pigment-oracle/k3f7/` with `sun.png …` and, if one likes, `row.json`; a line under a thing is `k3f7a.txt` beside it. The same file name again is another version, and the
last three stay behind it; the folder gone is the row taken down. Any shell can do it, and `desk canvas` writes this very folder: there is one way in and one code that reads it (`SlateFolder.swift`), with the look at
the computers that is taken anyway. Nothing behind a link, above the folder or out of a pipe is read. When a row is through, the command's own folder goes with it; what a shell has laid there stays, and is passed over. The folder has
only the last part of the repository's name: two oracles with one name, of two owners, share a canvas, but each hears what it asked itself.

**A picture** is PNG or JPEG by its first bytes, at most 20 MB and 64 million points (the command makes a PNG of HEIC, TIFF, GIF, WebP and the first page of a PDF, in the oracle's process). The app draws two copies of it anew,
960 and 2048 points long (of a long page the large one is 1280 wide), and shows only those: nothing else that stood in the file goes on. An address is never loaded; it stands in plain words, and a press opens the browser.

What lies there is in `canvases.json` beside the notes. What the oracle said and what the person did are kept apart, and of each the later word counts. A canvas at rest costs nothing: no clock, the dots of its ground are one small
picture that the system repeats, and a picture is read once, at the size it is drawn. Of the small ones that nobody shows any more some 96 MB stay in memory, on a device 48; a large one goes when it is closed. The look at the folders takes under a millisecond for an oracle with fifteen rows. `scripts/canvas.sh` proves all of it, with the way to a device.

**On an iPad and an iPhone** it is the same page and the same item, through the door. The line that is open anyway says whose canvases there are, which one asks and whether something is new, some 100 bytes
when that changes. The rows come when somebody looks, a small picture when it is on the screen, the large one when it is near; each comes once and stays on the device. What one does there is told as a
deed (`SlateDeed`: *takes this one*), not as a state, and the Mac makes the words for the oracle out of it: so nothing that was done here meanwhile is undone, and no clock has a say. Without a line the
deeds wait on the device's disk, in their order; a Mac's app from before canvases is told of none. Oracle One tells the oracle by itself, also when Oracle Desk is not open.

- **Near** is another one under a finger (`TouchNear.swift`): the pictures stand in a row, the next ones look in at the edges, and a swipe goes on by one. Two fingers together, a pull down or a press
  beside it lead back; two fingers apart hold it closer while they are down. Held at one place it sets the ring.
- **On a phone** whose canvas it is stands in the bar, *Take B* is at the thumb over the whole width, the field comes when one wants to say something, and the picture stays over the keyboard. A
  phone that lies has all of it at the right.
- **The camera** at the right foot puts a photo, a picture or a file onto the canvas one looks at.

## Rooms

Whoever sits together in one space of herdr sits together here, too (`Room.swift`, `RoomsPage.swift`): all their chats side by side, one field for all of them.

- **An app of ours**, as Tasks and Canvas are, and yet with the menu of a plugin: it stands in Apps, in the bar (⌘7) or in the Dock only when the person keeps it there. Put away, its page is gone and its line on the first page as
  well. It is built in and no plugin of its own, because a plugin draws in a box without a line to the chats.
- **Its page** has a card for each room: who sits there and what each is at. One in which somebody waits for the person has an orange rim; none of them changes its place for that. The moon lets everybody sleep who is free, and asks before; the sun wakes whoever sleeps. Below stands
  the bucket: those who were quiet for long, from every computer.
- **Making one** (*New room* on that page, `RoomMaker.swift`): who shall sit together is ticked, a name if one likes, one press. They are listed by their session of herdr, for no terminal can leave its
  session: with the first tick the others step back and say why. The terminals come into one space of herdr, side by side; what runs in them runs on, and the room opens.
- **Parting it** (its menu, or *Undo* right after): everybody goes home. herdr forgets a space with its last pane and the name of an agent with every move, so before anybody is moved it is written down
  where they came from (`homes.json`, `OracleCore/Reach/Gather.swift`): what that space was called, and the worktree it stood for. Where somebody else has kept the old space open they come back beside them.
  A room that was made in herdr can be parted as well; then each space is called after who comes into it.
- `scripts/den.sh` proves both with the real herdr, `scripts/rooms.sh` the page, and the way from an iPad.

## Leaderboard

Who works most (`RanksPage.swift`, `Reach/Turns.swift`): every oracle that had a turn on a day, by how many or by how long, with what it said last. Today, or one of the six days before. A press opens the chat where
it said that. It is an app of ours as Rooms is: in Apps, and in the bar (⌘7) or the Dock when the person keeps it there.

- **Out of the transcripts themselves**, on every computer: Claude Code writes down the end of each turn and how long it took, Codex as well. The day is that of the device one looks at. Its beginning is looked for by halves, so a
  transcript of a gigabyte costs no more than a small one: 80 of them, 8.6 GB, took 1.5 s.
- **What counts**: a turn stands on the day on which it ended, its time on the days on which it was spent. One that was stopped with Esc counts; one that goes on now counts with the time so far, and its face has a ring. The time holds
  what was waited for a yes, and every minute of a conversation once: Claude Code reckons some turns from an earlier prompt, and then they lie over others. All places of an oracle are one, so its hours may be more than the day has. Helpers inside a turn are not counted by themselves.
- **Only who is on the desk**, awake or asleep: a conversation that was closed for good is in no rank any more, also not in those of the days before.
- A computer that does not answer is named, so that nobody takes its oracles for idle. Today is read anew once a minute, and only while somebody sees the page; a day that is over once.
- It is not the badge of `Heat.swift`: that one says whom the *person* writes to most.

## Not read yet

Everybody who has finished and has something for you that you have not read, in one place (`UnreadPage.swift`, the rule in `OracleCore/Unread.swift`). A press on *16 done, unread* in the head brings it in the place of the list, on the
Mac, the iPad and the iPhone; a second press, Esc, the way home or any other page takes it away. The head stays as it is, and those at work are one line meanwhile.

- **A row** says who, which work, on which computer, when, and up to two lines of the last answer to you. The last to speak stands on top. A press opens the chat beside it, and it is read; its row stays, grey, until the next one is
  pressed. *Read* clears one: under the pointer on a Mac, a round check on an iPad, behind the row (drawn to the left) on a phone. *All read* clears all of them, and for twelve seconds the same button is *Undo*.
- **One truth.** It uses the marks of Oracle One, "read up to this line". Read here it is read in Oracle One and on every device, and the other way round. The number in the head, the ticks and the list are made of the same set.
  A chat counts as read while it stands open in a window in front, wherever on the page it was opened.
- **Only what answers you.** Agents talk to each other all day: whoever has only answered another agent is *ready*, as in Oracle One.
- **Where it begins**: with whatever has a dot in Oracle One. The first app of a Mac that knows this rule writes down when it came; whoever was never opened in an app counts as read up to that moment. A device hears it from its Mac.
- **herdr's own mark stays.** Its sidebar shows the dot until somebody goes to that pane, because nobody's focus moves for something that was read in an app. Whoever was looked at in the terminal is read, and stands in no list here.
- **It costs nothing**: the last lines are there already (`lasts.json`, or the open line of a device). No question goes to the Mac, no clock runs, and of a long list only the rows are laid out that one sees. On a Mac without Oracle One
  nobody knows the words: then herdr's word alone counts, and a row says to open the chat.
- `scripts/unread.sh` proves it, with Oracle One beside it and as a device.

## A large file

A picture goes to the Mac at once. What has more than 20 megabytes, a film from the iPad mostly, goes in pieces of eight, up to two gigabytes (`OracleCore/Reach/BigFile.swift`).

- **One sees how far it is**: a ring and a percentage on its tile, and how large it is.
- **A line that breaks costs one piece.** The Mac says how much it has, and the iPad goes on from there, by itself, also after the app was away. The same file is known again by its name, size and date.
- Nobody holds more than a piece of it in memory. A Mac with little room on its disk says so before the first piece is written; a piece that nobody has come back to is taken away after a day.
- For an oracle on another computer it is carried on from the Mac as soon as it is there, while the words are still being written.
- `scripts/big.sh` proves it over a line that is cut four times.

## Answers read aloud

A small loudspeaker stands over the field of a chat, at the left (`Aloud.swift`, `OracleKit/Mouth.swift`). Pressed, every new answer in that chat is read aloud when its turn is over. One answer alone is read out of its menu.

- **With the voice the person has named on the Mac**, when there is one: `"speaks": {"url": "http://…/v1/audio/speech", "voice": "…"}` in `voice.json`, anything that answers as OpenAI's does. A device asks through the Mac. Only then the words leave it, and only those that are said.
- **Else with the voices of the system**: nothing leaves the device, nothing is kept. A better one that the person has fetched in the settings is taken by itself.
- **The Thai with a Thai voice, the English in it with an English one.** Code, tables, addresses and paths are not read, and of a long answer only the beginning: the rest is in the chat.
- **Only the chat that is open, and only what is new.** What stood there before is not read, nor when one comes back to it.
- **One mouth, one ear**: whoever presses a microphone ends it at once. While it reads, the loudspeaker is the way to stop it.
- `scripts/aloud.sh` proves it without a sound: what would be said is written down.

## A chat for two

**One chat can be opened to one friend** (*Share with a friend…* in the menu of the head of its card, of a face or a tile; on a phone behind its `…`), for a Claude Code chat that is awake. The friend uses this app, too, and sees the words of
this chat from one message on: the person, the oracle and themselves, steps and pictures only as a number, and nothing else of any computer. `OracleShare` speaks with the friend, `ShareKeeper` knows both sides, and the views
(`ShareCard.swift`, `ShareStrip.swift`) know the protocol `Sharing` alone, so an iPad asks its Mac for the same things.

- **The card** has one field, the friend's name: without it there is no link, and the friend is not asked for it. *Sees the chat* shows the person's own last words and how many messages the friend gets after them, or it begins with the
  next words. *Writes*: yes, and I send it on, or only watches. *You are* is a guess from the computer; whoever changes it there has it kept. *Copy the link* copies a whole sentence with the link behind it; beside it the system's sheet,
  and a QR code for a friend in the same room. The first time, a line says that a friend can see one's internet address.
- **The strip under the head** is there in every tab. While the card is not open it stands on the page, over those at work, and where no page is to be seen in the card that is: the sign is never out of sight. A small eye stands at the
  tile and the face; it is orange only when the friend waits for the person.
  - *At the door*: six boxes, and no button. The sixth figure does it, also in Thai figures, pasted, or typed with the Thai keyboard still on (there the key with the 4 is a ภ). A wrong number says so, and the boxes are empty again.
    Whoever is in the middle of a sentence to the oracle keeps the cursor. When more than one has come with the link it says how many.
  - *Here*: by which way (straight, or through a server that cannot read it), whether they are writing, *Stop*, and a menu with *Pause* and *Let Ann send for an hour*, which asks first in one sentence.
  - While the oracle is at work a share that begins with the next words, or goes on after a pause, has not begun: the strip and the empty field say so.
  - *Away since*, *paused since*, *this Mac does not reach the server*, and the end: why, how many messages the friend saw, and that this cannot be taken back.
- **In the chat** a thin line says where the friend's eyes begin, and where they end for a pause. The empty field says *To Solis. Ann sees it, too*.
- **What the friend would like to say** stands over the field, the oldest first, with a line under web addresses, paths and commands (it marks what looks like one, and is no wall). *Send* is the person's press alone: no key does it, and in
  the first 0.6 s no press either. A long one has to be unfolded before it can be sent. *Edit* takes the words into one's own field, and then they are one's own. While Claude Code asks something, or during a pause, nothing goes in.
- **It ends** with *Stop*, with a `/clear`, after twelve hours, and when the app is closed: that takes 0.3 s longer, so that the friend hears of it. After two hours without the person it pauses by itself; whoever is at this Mac with the
  window in front is there. While a chat is shared the computers are looked at as if somebody saw the window. While none is, nothing of all this runs.

`scripts/shareviews.sh` proves it with the real server of `signal/` and two processes; `ShareTry --friend LINK` is a friend without a page, for any check.

**A friend's chat** lies over the whole window, also on a Mac without herdr and on an iPad that knows no Mac. Nobody is asked before the press. The six figures stay while the app is behind another one.
One's own words stand there at once, with what became of them; without a line they wait and go by themselves. Whoever has a Desk goes there and back while the chat waits. What comes is a stranger's:
never read as a transcript, nothing loads by itself, and only what is looked at is laid out. Nothing is kept. `scripts/shareroom.sh` proves it, with
`ShareTry --host` for the other side; `scripts/share.sh` proves what lies under both, from the link to the last word.

## Speaking instead of typing

Where the field of a chat is empty, its button is a microphone (`VoiceIn.swift`). Pressed, the field shows how loud it is and how long. Pressed again, or five seconds after the last word, what was said stands in the field.

- **Nothing is sent by it.** The words are there to be read and mended, and the arrow is back in its place. Beside it stays a small microphone, for those who want to say more.
- **Who turns it into words**: the Mac first, when `voice.json` in the folder of the apps names somebody who listens there (`{"url": "http://…/v1/audio/transcriptions", "name": "…", "words": {"ดีพลอย": "deploy"}}`; anything that answers as OpenAI's does). Where there is nobody, the device does it by itself, with the dictation of the system. Whoever did it is named beside the field for a moment.
- **English words said in Thai** are written as English (`Spelling` in `OracleCore/Hearing.swift`). The person's own stand in `voice.json`.
- **No sound is kept**: it is in memory while it is needed, on no disk, on the way or at the end. Longer than two minutes it does not listen.
- **There is one microphone.** The field, the voice orb and a recording for a chat end each other.
- `scripts/voicein.sh` proves it with a small stand-in who listens, and opens no microphone.

## Voice

An orb of dark glass that moves with the voice (`VoicePage.swift`; `Orb.swift` and `OrbEar.swift` in OracleKit). The first step is the orb alone: nothing is understood, and no oracle hears of it.

- **An app of ours**, as Rooms is: in Apps, and in the bar or the Dock only when the person keeps it there.
- **It listens between two presses**, and stops by itself when the page or the window is gone, or when nobody has spoken for a minute (below about -44 dB): then it says so. Of the sound two things are kept, for one moment: how loud it is, and how that spreads over 32 bands. The
  rays along the rim are the bands, low at the foot and high at the top.
- **It rests.** It moves while it listens and six seconds when one comes to it, then it draws no picture more. While it listens and nobody has spoken for six seconds it draws about twelve a second, until the next sound (why: [heat.md](../../docs/heat.md)). With less motion, in Low Power Mode, or with *Still* in the settings
  nothing flows or bends: only its light and its rays answer the voice.
- The look comes from the orb of [Flow OS](https://github.com/Soul-Brews-Studio/flow-os-wasm), its code does not: that one is GPL, this one was written anew for the graphics chip. Its program is compiled when the
  app runs, so no Metal tool chain is needed to build it.
- A run with `--demo` or `--do` hears a made-up voice and never asks for the microphone. `scripts/voice.sh` checks all this.

## Another model

Over the field of a chat stands, small, with which model it thinks and how hard: *Opus 5.6 · medium* (`MindLine.swift`). Claude Code writes both beside everything it says, so nobody is asked and nothing is read twice. [Oracle One](design-one.md#another-model) has the same menu, out of the kit.

- **Pressed, another one is chosen**: Opus, Fable, Sonnet or Haiku, and how hard, from low to max. It holds for this one alone. What new sessions begin with stays as it was.
- **Another model costs once.** Its next answer reads the whole conversation anew, so the app asks first. How hard it thinks changes without a question.
- **Not while it works**: the choices are grey until it is through.
- **How it is done** (`OracleCore/Reach/Minds.swift`): the list that `/model` brings up is walked through as a person would, looked at after every step, and left with Esc when anything is not as expected. `/model NAME` and `/effort LEVEL` would be shorter, but they change the choice for every new session of that account.
- What somebody has half written in that terminal is put aside and stands there again afterwards.
- It is done only when herdr takes words there again: for a moment after the list has gone it still calls the terminal blocked, and would refuse the next message.
- `scripts/minds.sh` proves it with the real Claude Code. Run it after each update of Claude Code: that list is its own, and may change.

## Asking one who sleeps

Somebody who sleeps need not wake for every question. With words in the field, *Search, let it sleep* stands beside *Wake* (`Recalled.swift`, `OracleCore/Reach/Recalling.swift`).

- **It looks where they were said**: in this conversation and in the earlier ones in the same folder, on the computer where they lie. No model reads them, so it takes no tokens, and about a second.
- **What fits best stands first**: a word that is seldom counts more than one that is everywhere, and of two that say the same the newer one comes first. The parts that were looked for are marked, a long answer unfolds.
- **Only what was said**: by the person and by the oracle. Not what a tool wrote, nor other agents.
- The words stay in the field. Whoever wants an answer made for them sends them, and it wakes.
- `scripts/recall.sh` proves it on conversations written for it, and that nobody woke and nothing was changed.

## Begun apart

A chat can send its next words away: they become an issue, a worktree and somebody in it, and the chat goes on with what it does (`Desk.splitsOff`, `SplitPage.swift`).

- **From the held send button** (`SendMoons`): *Worktree*, beside *Keep* and *Tell all*. What stands in the field begins at once, also when three are at it already.
- **From the empty field, held** (`FieldMoons`, on an iPad and an iPhone): *Worktree* switches the field, as the megaphone does. A blue rim, another hint, another sign on its button, a cross to think better of it. The next words
  begin one, then the field speaks to the chat again. The mode goes with the draft: whoever looks at somebody else meanwhile finds both again.
- Pictures go to whoever is in the worktree, and never into the issue: others may read that.
- **A sideways swipe** goes to the next worktree along the row over the chat; in the settings to the next tab, or nowhere.

## Two buttons at the foot

**+ Idea** (⇧⌘N) is in the middle of the foot on every page but *Tasks*, where the field stands on top anyway. A small field comes up over the page, takes the cursor, and stays for the next
idea; it says who will read it, and *See all* goes to *Tasks*. Not at the right: every row has a + of its own there, for a new session.

**The page one is on, and ›**, at the lower left for the thumb: a press goes on to the next one, Computers, Teams, Sessions, Projects, Tasks, and round; held it shows all of them, Canvas and the apps, too (`Turner`, `Idea.swift`). Both make way while a face is carried, and in a
small window while somebody is looked at.

## The megaphone

**Hold a computer, a team or a work** (or a right click): one message to everybody on it, for a work on whichever computer they are, in the place of the sidebar (`Horn.swift`). The same for one
oracle that is in several places: right click or hold its face and choose *Tell all 4*; the list has its places then, and it counts as a talk with it. All are ticked but those who ask something, because a question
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
| what runs it | Claude Code. Where `omx`, `codex` or `omp` is installed as well, a row asks for it, with what one has to know of it. They are looked for in the folders in which such programs lie; no shell of the person is asked |
| open | `herdr workspace create --no-focus` in that folder, then `herdr agent start --kind claude`. The shell needs a moment and a name may be taken: it is tried again for both. What does not start leaves nothing behind. Codex and omp are started by herdr, too; omx, which herdr does not know, is typed into the new terminal (`SleepingOthers.swift`) |
| a folder it was never in | it asks whether the files there may be trusted, and so does the app. A no closes the terminal again, and Esc is a no |
| something else it asks first | Codex about hooks, or an update: its question stands on the page with its choices, and the one that is pressed is taken in the terminal, when it still stands there. What is no such question is seen to at the terminal |
| nobody is signed in there | the app says so, and sends nothing |
| the first task | goes the way of every message (`herdr agent prompt`) |

Each of them starts with the settings of that account: the app adds no permission of its own. Before the terminal of an omx, a Codex or an omp is closed it ends by its own key: an omx that is cut off leaves a note in its folder, and then
starts nobody there any more.

## An AI works it

While the app is open on the Mac, any program of the same account can work it: the command `desk` (in `Oracle Desk.app/Contents/Resources`; put a link to it into
your `PATH`), or the same as tools, `claude mcp add desk -- desk mcp`.

| | |
|---|---|
| `desk list` | every computer, team and session, as JSON |
| `desk pin homekeeper@studio`, `desk unpin …` | also `homekeeper`, `homekeeper@studio/home`, or the id of a session. A name that means several is refused, with all of them |
| `desk show WHO` | its team opens and it is marked |
| `desk sleep [WHO]`, `desk wake WHO ["WORDS"]` | [asleep, and awake again](#asleep): itself when its turn is over, somebody else only when the person says yes; waking is free |
| `desk tell WHO "WORDS"` | [words for somebody who is awake](#words-for-somebody-who-is-awake) |
| `desk level computers`, `teams`, `sessions` | how far everything is unfolded |
| `desk new --on studio --oracle solis --first "…"` | the page for a new session, filled in. `--with omx`, `codex` or `omp`: what runs it, where that is installed |

Whatever an AI does is told at the foot of the window with its name, and can be taken back there. **It opens nothing**: the person presses *Open*, unless they allow more
in the settings. It never says that a folder may be trusted, and it closes nobody's session. All of it can be switched off.

### Words for somebody who is awake

`desk tell WHO "WORDS" [--wake] [--now] [--json]` takes the way of the app itself (`Reach.type`), so what a person has begun to write in that terminal is put aside and stands there again. The words
are marked as those of whoever ran the command. They are of any length that a command line takes, and no shell reads them. Somebody who is awake comes before one of the same name who sleeps.

| `did` | ends with | |
|---|---|---|
| `told`, `woken` | 0 | they have arrived; `woken` after `--wake` |
| `works` | 3 | it is at work, and `--now` was not said. Asked in the last look before the words go, not from what the app remembers |
| `asks` | 4 | it asks the person something: words would be the answer. No switch changes that |
| `asleep` | 5 | `--wake` was not said |
| `nobody`, `several` | 6, 7 | with `several` also `these`: all whom the name may mean |
| `failed` | 1 | nothing was sent, and `say` tells why, for example a draft that cannot be put aside |
| `unknown` | 8 | the line broke while they went: look before you send them again |
| `off`, `closed` | 9, 10 | switched off in the settings; Oracle Desk is not open |

2 is a command that was not understood. With `--json`: `{"did", "session", "who", "say"}`; `session` is the conversation in which the answer will be. The same as a tool: `desk_tell`. `scripts/tell.sh` proves it.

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

### What it can do with its canvas

| | |
|---|---|
| `desk canvas put sun.png leaves.png nine.png --title "Poster" --ask "Which one?"` | one row, the files side by side; `--name`, `--say`, `--link` |
| `desk canvas put --json FILE` | also a few words and lists |
| `desk canvas swap k3f7b new.png --say "Moved in from the edge"` | another version in the same place |
| `desk canvas say m2x9a "I hang it here"` | a line under a thing, also under a picture of the person |
| `desk canvas top k3f7`, `desk canvas off k3f7` | to the front; taken down. `off` also takes single things, or `--all` |
| `desk canvas list` | what lies there, what the person took, said, and where they pointed |

Whose canvas it is follows from the session that calls (`CLAUDE_CODE_SESSION_ID`), so an oracle may work in another one's folder, and else from the folder; it reaches no other one, and never the person's own. `put` says which chat will hear the answer. With a switch in the settings nothing new gets there.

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

It installs on an iPhone, too: narrower than 600 the bar has a line of its own.

It asks the Oracle One of a Mac, through the same door and with the same code as Oracle One on the iPad ([design-one.md](design-one.md)). What may be asked for
stays narrow: a folder that the Mac has told, a herdr session that runs there, and only terminals that were opened this way are answered or closed.

`scripts/apps.sh` proves the bar, Apps, the page of an app and the button for the thumb, with a stand-in for Oracle One that has apps in every state; `scripts/apps.sh pictures FOLDER` takes pictures of them.
`scripts/desk.sh` proves the app on made-up computers, and with a simulator's name the iPad app through a Mac's door.

## What it costs to look at it

A page like this lies open for hours. On 29 December 2026 it took a quarter of an iPad's battery in 34 minutes: the rings round those at work turned for ever, and while one
of them moves, the screen is put together anew in every frame, however still the rest is. The app itself had nothing to do. So:

- **A ring is one finished picture that turns** (`Rings.swift`): no gradient and no mask that would be drawn again each time, and it asks for 20 frames a second and no more.
- **In Low Power Mode and with Reduce Motion the rings stand still**, from the moment it is switched on (`scripts/rings.sh` on a Mac). Bright in front and fading behind them they say the same.
- **On a phone's line and in Low Power Mode news comes in bundles** (`Thrift.swift`): the device tells the Mac that it wants to hear something every four seconds, not every second, and
  asks half as often itself. The radio stays awake for seconds after every bit that comes.

- **Without its Mac a device does not know who works**, so 45 seconds after the line is lost every computer counts as silent and no ring turns; with the first news they turn again (`scripts/lost.sh`).

`scripts/ios.sh idle desk DEVICE …` tells what the app takes while nobody does anything, and what the system draws for it. With nine at work that was 10 to 12 % of a core, and is 3 to 5.

**No picture yet.** Where an oracle is only letters, the head of its card has *Ask for a picture*: a press writes to it, in the same chat, that it shall make its own (`/oracle-avatar`). What stood in the field stays there, and for an hour the button only says that it was asked.

**A hold on what was said** (a right click on the Mac) has *Copy* and *Forward…*. Forward opens the finder; the words go into the field of whoever is chosen, with the name of who said them, and nothing is sent before one sends it.

**One field for both.** Two who stand side by side have a field under them that goes to each (`Both.swift`). The words say so, as ⌘J of herdr does; whoever waits for an answer is left out, and a command wants a second press. Their own fields stay.

**A card is torn open.** Two fingers, or two hands, take a card and go apart: its edge goes along with them, point by point, over the page, which steps back. Let go, and it snaps open to the whole screen, or back; a short quick pull is enough. Together again, and it is as it was (`Tear.swift`). With one card open one of the hands may stand on the page beside it. On a Mac the trackpad does it. So that it keeps up with the hands, only the shell grows with each frame: the words are set anew once, when it snaps.

**Who may well sleep.** Under those at work a line says how many have been quiet for over three hours, and what that frees (`Smart.swift`). A press opens the list of all computers in three parts: *may well sleep* (ticked), *have a look first* (quiet for a while, pinned, or nobody knows since when) and *leave awake* (at work, waiting, with a bot, talked to a lot, or quiet for under half an hour), each with the hour of its last words. The app only proposes: who sleeps is what the person ticked. The × puts the line away for half a day. A tile of somebody at rest says how long it has been quiet.

**Whom one talks to most** has a rank (`Heat.swift`): 1st, 2nd and 3rd of the last day stand on the face, in the line of those at work and on a pin, the hotter the more, and under whoever rests how many messages it were. It counts what was written in one of the apps, to all places of an oracle together. The colour is its own, so that nobody takes it for a state or for something unread.

**The canvas has no end** (`SlateBoard.swift`): what lies on it is pushed about in every direction and brought near or far with two fingers, under the fingers. Let go near the width of the window and it snaps there; the pill with the percent goes back to it, and so does a double tap. The system's own scroll view does the moving. Where everything lies is still the app's choice (SlateLayout).

**Nobody who works is hidden.** Where one row of those at work is full there is another; who rests has what is left of the last row.

**A worktree from the satellites** (`Sprout.swift`): one field asks what it is about, the name comes out of the first words, and the new chat opens with them. The chat one held goes on.

**A step that looked at a picture, or made one, shows it** when one opens it, and not before. On a phone's line and in Low Power Mode it asks first: nothing large comes by itself.

**A message to many goes in waves** (`Horn.swift`). Eighty who begin to think in the same second are eighty requests on one or two accounts. More than five are told five at a time, 20 seconds apart, and the next five also wait for the ones before them, for up to two minutes, while ten or more of them are at work. Whoever has begun to ask something meanwhile is left out and says so. The card may be closed: a line on the page says how far it is, with *Stop* and *Send now*. A second message to many stands in line behind the first. Nobody outside knows where a provider's limit is: this keeps the bursts away, and promises nothing.

**The mission of an oracle** (`Mission.swift`, `MissionView.swift`) is a tab of its card: what it is after, the milestones on the way, and under the one it is at the steps and a small line from left to right. A question of it stands on top; a press answers in its chat, as words. The oracle writes it itself, in its own account, on whichever computer: `~/.config/oc-next/missions/solis-oracle.json`, called like its repository.

```json
{"title": "Run the house on the sun", "milestones": [
  {"title": "A reading every 5 minutes", "state": "done"},
  {"title": "Forecast the sun", "state": "now", "flow": [{"title": "Read", "state": "done"}, {"title": "Reckon", "state": "now"}],
   "steps": [{"title": "Hold it against the clouds", "state": "now", "say": "41 of 90 days are through"}]}],
 "ask": {"words": "Clouds tomorrow. Wash on Friday?", "choices": ["Yes, Friday", "No, tomorrow"]}}
```

A milestone and a step may have `detail` (what was done, how it was checked, what came out), `proof` (`{"title", "link"}` with https, or `{"title", "code"}`: lines of a program, a check, a log), and `afk`: true when its oracle can go on while the person is away, false when it needs them. A step may have `steps` of its own, one level deep. Every one of them opens with a press; whatever is said to be done and has nothing to hold it against says so, and one can ask for it there.

`began`, `ended` and `due` (and `at` of a proof) are times with their zone, `2026-12-30T22:41:00+07:00`. One without a zone, or later than the file itself, is left out. Beside them the app keeps its own: when a file said for the first time that something had begun or was through. Both stand there, and when they lie more than ten minutes apart it says so. By time, all of it is one line, the newest first; an opened step shows what was said in the chat at that time.

A new title with mostly new milestones is a new mission. The one before it is kept as a page (the last twelve), by the Mac's app, in `mission-pages.json`.

`state` is done, now, next or blocked. Up to 32 KB; what is too long is cut, and nothing in it is ever carried out. Whoever has none can be asked for one there, and the words say where and how. A ring that turns stands nowhere in it: a file does not know who is at work this moment.

**Pins by hand.** A face that is held and brought to the top becomes a pin where the mark stands; a pin brought along the line gets another place; without pins a dashed line comes up for them. Let go anywhere else nothing has happened, and a new pin can be taken back. The order goes to the Mac and to every device. Those behind who works stand in the order of their rank, also one that is there only because it stopped a moment ago.

**What a finger does on a card.** On its head, in every tab, it takes the card: one finger to the edge or across, two fingers open it. Under the head it goes from tab to tab, and behind the last one it takes the card, too. On a canvas one finger moves the canvas until its edge, and two zoom it. The empty field, held, brings three round buttons: the last picture of the screen, the state of the mission, a picture on the canvas (and Paste, when there is something to paste).

**Closed by mistake.** A line says who was closed, for twelve seconds, with a way back to the same side. Who was put away last has a bright ring at the edge until somebody is opened.

**Tokens** (`Tokens.swift`, `TokenCard.swift`). When the last words of an oracle are that its limit is reached, its chat has a card: which token it is on, what is left of the others (out of `~/.oracle/usage-cache`, as our status lines wrote it), the best one chosen, and one press. The name goes into the nearest `.envrc` by `maw token use`, its Claude Code ends as it does for sleep and comes up again with the same conversation, and it hears that it shall go on. When the name cannot be changed nothing has stopped. The others on the same token can come along. In the list of everybody's menu the same card starts somebody again on the token it has. Only names are read, shown and sent, never a key.

**Taken by hand.** A tap on a face at work opens it, a pull sideways takes it to a side or to the pins, a hold brings what one can do. A pin that is held and drawn off has a bin at the foot of the window; a card that is drawn down by its head has the same one and is closed there. Under the head a finger goes from tab to tab, out of a canvas as soon as nothing of it is out of sight on that side, and from the very edge of the card always.

**A row is drawn to the left** (`RowSwipe.swift`, with a finger): behind a computer, a team or a project lie Tell all, Sleep and New. The way alone does nothing, each is a press, and sleep asks first. **Who shall sleep** can be narrowed to computers, and under them to herdr sessions: whoever is not shown does not sleep, ticked or not. On the board the oracle whose cards one looks at is called into its own chat, and out of a card with its title in the field, not sent.

**Put away at the edge** a face is smaller, and all of it is in sight. On a device the ring round a face has the last picture of the screen, too: its chat opens with that in the field, and nothing is sent.
