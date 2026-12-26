# Oracle Open on iPhone, iPad and iPhone Duo

The touch version of [design-open.md](design-open.md): the same characters and colours, a step larger, made for a thumb. The code
is in `ios/Open`, what all looks share in [ios.md](ios.md). This page holds the decisions and why they were taken.

## The feel

1. A team of characters, not a list of files. Every oracle is a large soft square of its own colour, and what you say to it stands
   in that colour too.
2. Who does what is seen in one second. The badge on the corner of a face says it: a hand (waits for you), three dots (works), a
   cross (went wrong), a number (new). The strip of teams over the list adds them up.
3. Neutral surfaces. Colour comes from the faces, your own bubbles and the badges; the one dark button is the answer a card asks for.
4. What waits comes first on every page, and is answered where it is seen.
5. Nothing moves unless an oracle is busy.

## Numbers

| | |
|---|---|
| Type | empty pages 22 · names, titles and lines 17 · second lines and section names 15 · what an oracle is for 14 · small 13 · buttons 16 · code 14 mono · chat 17 with lines of 23, Thai 28, and a step smaller or larger from the settings. All of it grows with the reader's text size |
| Edges | list 8 and 12 inside its rows, chat 12, pages and forms 16; everything on a grid of 4 |
| Roundness | faces 34 % of their size · 12 code, files and small squares · 16 rows and fields · 20 cards and bubbles · 24 the text field of a chat · capsules for buttons and chips |
| Targets | 44 at least; buttons are 36 to look at in a row and 48 in a card |
| Ground | page `#F4F5F7` / `#15161A` · cards, fields and tiles `#FFFFFF` / `#22242A` · an oracle's bubble `#E9EBF0` / `#22242A` · chosen `#DDE0E5` / `#2E3138` |
| Colours | dark button `#1B1E24` / `#EFF1F4` · orange, waits, `#E0821A` / `#F79A2E`, as words `#8A4B00` / `#F9A64A` · blue, runs and signs, `#2459CC` · plum, new, `#4A285C` / `#6B3F84` · red words `#B41C38` / `#FF7A8B` |

A field is raised on a page and sunk on a card, so that it is seen as a field on both. A button that cannot be pressed yet is a quiet
grey with readable words, because they often say what is missing ("Pick at least 2").

## How much room there is

- **Phone, closed Duo, small iPad window.** Four tabs of the system: Chats, Waiting, Tasks, Settings, and the round search beside them.
  The bar never draws together, because its numbers are the news. Inside a chat it is gone and the text field has the foot.
- **Open Duo.** The same tabs, at the side or at the foot, wherever the system stands them, and the list (300) beside the chat. No rail:
  that would be a second bar next to the first.
- **From 700 points (iPad).** The tabs become a rail with the teams, the list stands beside it, then the chat. Search is the field over
  the list, tasks and settings are sheets.
- **From 1100.** The details, or what waits, as a third column. Below that they are a sheet.
- Whatever the width, it is one page that changes its shape. A fold, a turn or a dragged window never moves the cursor, the place one
  reads at, or half a message.
- **Half open** the Duo is a book. Pages with two parts have one on each side of the fold (waiting: requests, and who works; tasks: open,
  and done; search: chats, and things to do; settings; one task). They stand like that flat too, so nothing jumps while it folds.
- A chat in a window of its own is the same app with the list closed.
- A small window on an iPad has three buttons of its own in the corner. There the list keeps a bar with its name, elsewhere the first
  thing on a phone is the teams: the tab below already says where one is.

## The list

- Order: waits for you, pinned faces, oracles, teams, groups, what runs in terminals. A tap on a team shows that team only, a second
  tap everybody. Large teams nobody has written to come folded; a folded part still says who waits, works or is new.
- A row has three lines: who and when, what it is for, what it does or said last. Asleep is paler and says so, muted has a bell with a
  line through it. A chat nobody has written in yet is new, not asleep.
- A request may be allowed in its row only when the row shows all of it. A longer one says "Look first".
- An answered row keeps its place and says "Sending your answer", then "Allowed": otherwise the next request would slide under the
  finger. Nothing is called allowed before the computer has it, and an answer that got lost brings the request back.
- Topics stand under their oracle while one of them has news or work, or the oracle is open. In its chat they are always there.
- "New chat" lies across the foot, over the tabs, in words and within the thumb's reach. A round button would cover a row. Beside a chat
  it is a plus over the list, and on a phone on its side too: foot and tabs together would take a third of the height there. "New
  task" does the same.
- The tiles of the teams run out softly at both ends, like the topics over a chat, so that nothing lies under the clock of a Duo.

## The chat

- The bar holds the face, the name and one line: how it is, folder, model. Where there is little room the model goes first, then the
  folder, then the face, never the name.
- Beside "back" an orange chip with a hand says that others wait, and how many. A tap goes to the next of them. Back always leads to
  the list. Where the list stands beside the chat, there is no chip.
- Topics are chips under the title. The "+" for a new one stays at their end, however many there are.
- What was done on the way is one line ("Worked 29 s · 6 steps") that opens in place and stays under the finger. What failed is red in
  it; a command you refused is "not allowed" and no fault. The plan is one line over the text field with a ring.
- The text field is a card. One line at rest; with the cursor in it the words get the whole width, and "+", model and Send stand under them.
- Bars and text field stand on the page's own colour, and the messages run out softly under them. The system's pane is lighter than
  the page, and coloured bubbles would shine through it.
- What waits its turn is dashed all around and says when it goes. A file on its way has a ring, one that waits for a connection a clock.
- No connection: what would get lost cannot be pressed. Words can be sent and wait their turn.
- A chat nobody has written in shows who it is and two or three first sentences to tap. With a keyboard up the face gets smaller, so that
  all of it still fits.

## What waits

- A card with an orange line: who wants what, where, for how long, the words themselves, "Deny" left and "Allow" right, and "Allow
  every command in this chat" under them. The same card in the chat and under Waiting.
- More than seven lines are cut, with the number of the rest, and the button says "Read it all first" until the end was on the screen.
- "Deny" opens a field for the reason in the same place; it may stay empty. A choice that takes words does the same.
- What went wrong (a limit, no answer) has a card of the same build, with what helps now.
- Under Waiting stands also who works and since when. With nobody waiting the page says so, and that is a good page to see.

## Forms and pages

- One filled button at the foot of a form, over the keyboard. ⌘Return presses it, and never a request that lies behind.
- A new task goes to nobody by itself, because it may begin at once. When the chat one came from cannot take one, that button says
  "Choose who does it" and leads to the list; then it is "Give the task".
- "New chat" holds everything new: a tap on somebody opens that chat, "New topic" beside it starts another, group and task are on top.
- Details open half and are whole when pulled up. They never repeat a request.
- Tasks: failed ones say why and have "Try again"; the clock runs from when the work began.

## Very large text, listening, motion

- Lines get two more before they are cut, buttons go under each other as soon as their words do not fit, a name that is one long word
  gets smaller rather than break. The face or sign of a card goes over its words, the time of a topic under its name. Details open
  whole.
- The words of the bars do not grow, those at the foot of the rail only a little: hold them, and they are shown large.
- A row is one sentence: name, how it is, what was said, when. Every sign that stands alone has words. No state is told by colour alone.
- Three dots, a ring and a clock move while somebody works. With less motion asked for the dots and the ring stand still.

## Where everything is

| | |
|---|---|
| What waits first, chats, topics, groups, terminals | Chats, from top to bottom; allowed there or opened |
| Teams | tiles over the list; the rail on an iPad |
| Search | the round tab; the field over the list on an iPad; ⌘K. Finds names, topics, what was said, and things to do |
| Read, pin | swipe a row to the right, or hold it |
| Mute; hide a topic or a group (with "Undo") | swipe it to the left, or hold it |
| Rename a topic, look, sleep and wake, own window, folder path | hold a row, a pinned face or a chip; also in the details |
| Ask again | pull down the list, Waiting or Tasks |
| New chat, topic, group, task | "New chat" at the foot of the list; the plus over it beside a chat, and on a phone on its side |
| State, folder, model | under the name in the bar; all of it in the details |
| Topics of a chat | chips under the bar, with "+" for a new one |
| Older messages, day and "new" lines | in the chat |
| Steps, time; plan | the line over an answer; the line over the text field |
| Pictures, files | in the message; a tap shows a picture in full. Another file opens on the device it was sent from, elsewhere it says where it is |
| Reply, copy, select, ask again, steps | hold a message |
| Newest | round button at the lower right, with the number of new ones |
| Find in the chat | details; also in the bar of a group and where it is wide; ⌘F |
| Photos, camera, files | "+" in the text field; paste; drop them on the chat |
| Names after "@", reply, what waits its turn (change, take out), what could not be done | over the text field |
| Another model | the pill in the text field while one types; details |
| Stop | beside Send while it works. An answer made in a terminal has none: purrbot cannot stop it |
| Not sent: send again, remove | under the message |
| Allow, deny with a reason, allow for this chat, choose | the card in the chat, and the same under Waiting |
| All that waits | Waiting; on an iPad in the rail |
| Facts, model, awake, topics, tasks, members, look and name | the "i" of a chat, or a tap on its name |
| Tasks: running, failed, to do, done; stop, start, a new one | Tasks; on an iPad in the rail; an oracle's own also in its details |
| Computer, language, light or dark, text size, notifications and what they cannot do | Settings; on an iPad in the rail |
| No connection, device no longer known | top of the list, of Waiting and of Tasks; over the text field; in the settings |

## Not done

- Files other than pictures open only on the device they were sent from: purrbot hands out pictures.
- An answer that began before the app was opened has no clock: purrbot does not say since when somebody works.
- A Duo folded shut while the search is open keeps the words but loses the field's own X (the system's doing); another tab ends it.
- A Duo folded shut while a form is open keeps the words and the cursor, but the field may lie half under the foot until one types.
- The names after "@" in a group nobody has written in yet leave so little room over the keyboard that the face above them is cut off.
- In the details only the name of the model opens the choice, not the whole line.
- Escape and dropping a file from another app follow the system's own way and were never tried by hand; what a screen reader says was read
  from the tree of the app, not heard.
- On the first iOS 26.0 "New chat" is drawn by us, because the system's own foot cannot be taken away again there. It was never seen on
  a device: there is no simulator of it here.
