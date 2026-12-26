# Oracle Grok on iPhone, iPad and iPhone Duo

The touch version of [design-grok.md](design-grok.md): the same colours, a step larger, made for a thumb. The code is in
`ios/Grok`, what all looks share in [ios.md](ios.md). This page holds the decisions and why they were taken.

## The feel

1. Almost white or almost black, flat, no boxes. A chat is a page to read: large words, much air, one place to type.
2. It opens where one left off, in the last chat. The list is one swipe from the left edge, or the button at the top left,
   which carries the number of chats that wait or are new.
3. Colour is news. Faces have their own; amber waits for you, red went wrong, blue is the one button of a place. All the rest
   is grey: one's own bubble, the dot of work, code, the cursor, the signs of a menu.
4. Glass only where iOS brings it (bars, search, menus). Nothing of our own floats but the way to the newest message.

## Numbers

| | |
|---|---|
| Type | question 28 · title 22 · names and lines 17 · second lines 15 · small and section words 13 · code 14 mono · chat 17.5 with lines of 26, Thai 31, and a step smaller or larger from the settings. All of it grows with the reader's text size |
| Edges | page 20, list 16 (in line with the large title); everything on a grid of 4 |
| Roundness | 12 code and files · 16 selected rows · 22 bubbles and fields · 27 text field · capsules for buttons |
| Targets | 44 at least; buttons are 36 to look at in a row, 50 under a request; Send and Stop 38 in 44 |
| Ground | page `#FAFAFA` / `#070707` · list beside a chat `#F1F2F4` / `#111111` · sheet in the dark `#121212` · bubble `#E8E9EB` / `#262626` · field `#E7E8EA` / `#2D2D2D` |
| Colours | blue `#0068D9` / `#3295F6` · red `#B3261E` / `#FF766F` · amber by day in three strengths: words `#924600`, signs `#B36B00`, grounds `#FFAD33`; at night one, `#FF9F0A` |

Amber has three strengths because one that can be read as words on white is brown as a button, and one that is bright as a
button cannot be read as words.

## How much room there is

- **Under 640 points** (phones, a closed Duo, a narrow iPad window): one column. Search and New chat lie at the bottom, what
  waits, tasks and settings at the top right.
- **From 640** (an open Duo, an upright iPad): list and chat, one thin line between them. The search stands under the title,
  and New chat beside the bell: here one writes while the list is there, and the keyboard lies over its foot. Settings and tasks stand
  at that foot. Under 800 points the list gives way (290 instead of 330), so that the chat is as
  wide as on a phone; not with very large words, where a name would break in its middle.
- **From 1100**: the details, or what waits, as a third column in the tone of the list. Below that they are a sheet.
- Words keep to 720 points in the middle, whatever the window. A half-open Duo has the list on one side of the fold and the chat on the
  other.
- A phone on its side with the keyboard up shows the title, the last lines and what one writes, nothing else.
- A chat in a window of its own is the same app with the list closed; the button that opens it is there.

## The list

- Order: who needs you, pinned, chats, teams, groups, what runs in terminals. Teams and terminals fold; a folded part tells how
  many work and how many are new.
- One line says how an oracle is, and never by colour alone: an amber ring with amber words and buttons (waits), a breathing dot
  with what it does and a clock (works), red words with a sign (failed), a semibold name with a number (new), a paler face (asleep), a
  pencil (a draft), a paper plane with a number (goes out later).
- A request can be allowed in its row only when the row shows all of it, to the last word. A longer one says "Read and answer".
- Topics stand under their oracle. The ones with news and the last few of today are always there, the rest is one line that opens.
- Swipe right: read or unread. Swipe left: pin and mute, and hide for a topic or a group. A long press has everything. Hiding can be
  undone for eight seconds.
- Rows move before one's eyes only once the app has been open for two seconds: what happened meanwhile arrives at once, and the whole
  list would fly about.

## The chat

- An answer stands on the page, without a bubble, as wide as one likes to read; lists, tables and code as wide as it. Only one's
  own words are a bubble, at the right.
- What was done on the way is one quiet line ("4 steps, 1 failed"). It opens in place and stays under the finger. While an oracle
  works the same line says what it does now, with its clock and where it is in its plan. A command that was refused is no failure:
  "1 not allowed", in the same grey.
- Copy, reply and ask again lie under the newest answer; older ones have them on a long press, with "Select text".
- One place under the title says the one thing one should know: somebody else waits (amber, a tap goes there), or, once there, the way
  back. After the answer the app goes back by itself.
- One text field: "+" inside at the left, Send or Stop inside at the right, both while there are words and it works. Over it, only
  when there is something to say: no connection, what waits its turn, names after an "@". Under it nothing. What one writes while a request is open waits
  there until it is answered; only a group and an oracle in a terminal take it at once.
- Find takes the place of the text field, so its arrows lie under the thumb. It says how far back it looked, and goes further.
- A message that waits for a connection or a file shows a clock or an arc, never a failure. "Sending" shows only when it takes a while.
- Words fade flat into the page before the title and before the text field. The system's blur would lie over the last lines.

## What waits

- A request is words, not a box: an amber hand, who wants what, where and since when, the whole command, Deny and Allow.
  "Every command in this chat" is a quiet line under them.
- What does not fit there (more than about eight lines) has to be read to its end first; then Allow wakes up.
- Deny asks why, in the same place; the reason may stay empty. A choice that takes words opens a field in its own line.
- The details never repeat a request, they lead to it.
- Whoever asks is called by the oracle's name, also in a topic or a session of the terminal, which have names of their own.

## Sheets

- One sheet at a time, one way out at its top left, at most one blue button at its foot, always over the keyboard. On a wide screen a
  sheet is 600 points wide and takes the height there is: the system's own hid half of the settings under its lower edge. The bar at
  its side shows for a moment when there is more below.
- Lines with thin rules between them, no cards. In the dark a sheet is a little lighter than the page.
- In the settings a choice stands beside its name where the sheet is wide, and under it on a phone.
- A task begun in the chat of somebody who cannot take one is nobody's until one picks ("Choose who does it"), and its button sleeps.
  The button says whether the work also starts: "Give the task and start".
- New chat, ⌘K and "Who does it" are one thing: a list with its search at the bottom, where the text field of a chat is. The
  keyboard comes by itself only with a real one.

## Very large text, listening, motion

- At the accessibility sizes one-line words get two more lines, a name and its value go under each other, hints wrap. Buttons stand under
  each other whenever their words do not fit on one line, at any size.
- A row is one sentence: name, how it is, what was said, how many are new, when. Every sign that stands alone has words.
- Two things move: the dot while somebody works and what one just sent, which rises from the text field. With less motion
  asked for both stand still.

## Where everything is

| | |
|---|---|
| What waits first, chats, teams, topics, groups, terminals | the list; a tap on "Needs you" rows answers there |
| Search | bottom of the list, under its title beside a chat, ⌘K; finds names, folders, work, said words and things to do |
| Pin, move a pin, read, mute, rename, hide, look, sleep and wake, own window | long press on a row; pin, read, mute and hide also by swipe |
| Fetch everything anew | pull the list down |
| New chat, topic, group | pencil: bottom right of the list, beside a chat at its top; a new topic also in the menu under the name and in the details |
| Everything that waits | bell in the list, amber when somebody does |
| Tasks: running, failed, to do, done; stop, start, a new one | checklist in the list, beside a chat at its foot; an oracle's own also in its details |
| Settings: computer, language, light or dark, text size, notifications | gear in the list |
| Folder, branch, model, find, topics | menu under the name of a chat |
| Facts, model, awake, topics, tasks, members, look and name | the round "i" at the top right of a chat |
| Older messages, day and "New" lines, steps, plan, time | the chat itself |
| Pictures and files | in the message; a tap shows them in full. purrbot hands out pictures only, so another file opens on the device it was sent from |
| Copy, reply, select, ask again, mark as unread | long press on a message; the first three also under the newest answer |
| To the newest | round button over Send when one has scrolled up; amber when a question waits down there |
| Photos, camera, files | "+" in the text field, or drop them on the chat |
| Names after "@", reply, what waits its turn (change it, take it out), Stop | the text field and the lines over it |
| Not arrived: send again, remove | under the message |
| No connection, device no longer known | top of the list, and over the text field |

## Not done

- Files other than pictures open only on the device they were sent from: purrbot hands out pictures.
- An answer that began before the app was opened has no clock: purrbot does not say since when somebody works.
- The made-up chats are new at every start, so there the list shows for half a second before a chat slides in over it. With a computer
  it knows, the app begins in the last chat.
- On an open Duo a sheet can end just where a part of it ends. Then only the bar at its side tells that it goes on.
- Beside a chat the keyboard still lies over settings and tasks while one writes.
- In a group, or with an oracle in a terminal, a message goes out at once although a request is open. The request stays at the end of the
  page, so on a phone one's own words and the answer stand above it, out of sight until one scrolls up.
- Pins are moved by the menu of a row, not by dragging: held, a row already opens that menu.
