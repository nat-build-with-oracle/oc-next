# Oracle Maus on iPhone, iPad and iPhone Duo

The touch version of [design-maus.md](design-maus.md): the same paper, ink and faces, a step larger, made for one thumb. The
code is in `ios/Maus`, what all looks share in [ios.md](ios.md). This page holds the decisions and why they were taken.

## The feel

1. A calm messenger on warm paper. The list is a page of faces, the chat a quiet white one. No line under a heading, no box
   that does not hold something.
2. What one presses is a capsule or a circle. What holds content is a soft rounded card.
3. Colour belongs to the oracles: their face, your bubble in their chat, the one filled button. Amber waits for you, red went
   wrong, blue is new or a link. Everything else is ink. A group belongs to nobody alone, so its colour is ink too.
4. Glass only for what floats over the page: the bars, the name, the text field, the way to the newest message.

## The sign: a ring round the face

One ring tells how an oracle is. **Open and turning**: it works. **Closed, in its own colour**: the answer is there and nobody has
read it. **Amber, with a hand**: it waits for you. **Gone**: read. A sleeping face is paler, one that failed has a red "!", and
the words beside or below say each of these too. A glance at the pinned faces is enough, and nothing blinks: the system turns
the ring while the app itself rests (0.0 to 0.3 % of a core), and with less motion asked for it stands still. Held, a face grows its
menu out of itself.

## Numbers

| | |
|---|---|
| Type | titles 28 · headings 22 · names and reading 17 · second lines 15 · small 13 · code 14 mono. All of it grows with the reader's text size, messages also with the app's own |
| Roundness | 12 inside a card · 16 small rows, tiles, pictures · 20 cards, bubbles, rows · 26 the text field · capsules for what one presses or types into |
| Room | 16 from the edge in the list and on pages, 12 beside the messages, everything on a grid of 4; 44 for every finger |
| Ground | list and pages `#F2F1EE` / `#0E0E0E` · chat `#FFFFFF` / `#171717` · answer `#EEEDE9` / `#212121` · card on paper `#FFFFFF` / `#1F1F1F` |
| Colours | amber `#8F5300` / `#FF9F0A` · red `#B91F2A` / `#FF6E7D` · green `#006F3D` / `#38D591` · blue `#0B63C1` / `#7FC0FF` for words, `#126FD4` / `#1084FE` for switches |
| Swipes | read `#126FD4` · pin `#A86400` · mute `#6E5FA8` · hide `#6B6B6D`, the same at night: iOS writes white on them |

At night a page over the dimmed chat is a step lighter than the list (`#181818`, its cards `#272727`): else it would have no edge.
A yellow oracle keeps its yellow and gets dark letters; darkened until white reads on it, it would turn to mud. With "Increase
Contrast" the second lines come nearer to the first (`#3A3A3B` / `#D6D6D6`).

## How much room there is

- **Under 640 points** (phones, a closed Duo, a small window): one column, the list first. Search and New chat lie at the bottom.
- **From 640** (an open Duo, an upright iPad): list and chat. The list has no title there, the chat's name says enough. The list is 330 wide,
  300 on an open Duo, so that the chat keeps the width of a phone.
- **From 1100**: details, or what waits, as a third column on the same paper. Below that they are a sheet.
- Messages keep to 720 points, rows and pages to 640. A half-open Duo has the list on one side of the fold and the chat on the
  other, and nothing in it.
- A chat in a window of its own (iPad) is the whole app with its list closed: iPadOS opens an app again in its last window, and from
  there one has to find the others. Such a window can outlive its chat; then it says so and has a button to all of them.
- The bar of a chat gives up its buttons before its name: topics and find with room, one button on a phone, none where it is
  tighter still (both are in the details). The name stays whole as long as it can: first the folder under it is cut, then it
  goes, last the face. The model stays, it is what changes.

## The list

- One card on top, the one that has waited longest, to be answered there. "2 more are waiting" opens the page with all of them. A
  request can be allowed there only when the card shows it to its last letter; a longer one opens its chat.
- Pinned oracles are faces in a grid, three a row, four where there is room or where it comes out even. They keep the order one gave
  them, a place one knows by heart; "Move to the front" puts one first. Their topics stand under them as small rows.
- Sections fold instead of a menu of teams: your oracles, each team, groups, what runs on the computer. A folded one is one line with its
  faces and its number. With more than four teams all of them start folded.
- What is new is told in two lines, what was read in one. Topics: the three newest, then one line for the rest.
- The numbers in the bar stand beside their signs. The system's badge is always red, and red means "went wrong" here.
- Hiding a topic or a group asks nothing. A line takes it back for twelve seconds.
- Nothing is said twice: the card of the open chat, or of the column beside it, is not on top of the list as well, and a broken
  line is told once, over the text field where list and chat stand side by side.

## The chat

- Answers have a quiet card bubble, as on the Mac: two voices, two sides. Tables and code scroll inside it.
- What was done for an answer is one line over it ("Worked 29 s, 6 steps"). It opens to a time line right under the finger. Only a
  plan that is being worked on has a card; a finished one goes into that line.
- What was not allowed is no fault and did not happen either. So there is no green check and no red: a hand in quiet ink, "4 steps · 1 not
  allowed" in the line, "Not allowed: git push origin main" in the time line, and opened it says what the oracle was told. "Failed" is
  only what went wrong by itself.
- The name says how long an oracle has been working, the row under the last message says at what.
- Under a group's name stands who is in it. A group that nobody named is called by its members already, so there it says how many they are and of
  which team.
- Everything that belongs to the next message is in the one shape of the text field: trouble, what waits its turn, the message one
  answers, files. Find takes the field's place, so that its arrows lie under the thumb.
- "Copy" takes an answer as it reads, with its code, its tables and where its links go; "Copy as Markdown" as it was written.
- Where the list is not in sight its hand stands beside the way back, with the number of the others that wait. It opens the
  same page over the chat: one answers and is still where one was.
- A new topic is a calm page with three ways to begin near the thumb. The keyboard comes when one asks for it.

## What waits

- The same card everywhere: who, what, where, since when, the whole command, Deny and Allow. Allow alone is filled. In the chat it
  has two quiet lines more: "Deny with a reason" and "Allow every command in this chat".
- What does not fit has to be read to its end first; then Allow is there. A long question is opened in its place, and its choices
  come only then.
- For half a second a new card does not hear a tap: it may have slid under a finger that was on its way to something else.
- The one who asks is the oracle: over a topic's request stands its name, the topic below it. In a group the card wears the face and
  the colour of the one who asks.
- Without a connection everything can still be read. What needs the line turns grey, keeps its words, and the card says why.

## Pages

- One sheet at a time, one x at its top left, at most one black button at its foot, always over the keyboard. A form goes back
  to the page it was opened from.
- A new task is for the oracle of the chat one came from. When that one cannot take tasks it is for nobody until one has chosen, and the row
  says so.
- With very large text two buttons go under each other, a name and its value too, the tiles of the details become lines, and the pins stand two
  by two.
- A row is one sentence for VoiceOver: name, how many are new, how it is, what was said, when. What a swipe or a hold does is among its actions.

## Where everything is

| | |
|---|---|
| What waits first | card on top of the list; the hand in the bar has all of them |
| Chats, teams, groups, terminals | the list, in sections that fold |
| Topics | under their oracle in the list; the button at the top right of its chat; its details |
| Search | field at the bottom of the list (on an iPad at its top): names, said words, things to do; ⌘K |
| Pin, move to the front, mute, read, rename, picture and colour, sleep and wake, hide, own window | hold a face or a row; swipe right for read, left for pin, mute and hide |
| Ask again | pull the list down |
| New chat, topic, group | round pencil at the bottom right; topics also from the row, the topics button and the details |
| Tasks: running, failed, to do, done; stop, start, a new one | checklist in the list's bar; an oracle's own also in its details, a new one from its row |
| Settings: computer, language, light or dark, text size, notifications | gear in the list's bar |
| Name, state, folder, model | the pill on top of the chat; a tap opens the details |
| Facts, model, memory, topics, tasks, members, look and name | details |
| Older messages, day and "New" lines, steps, plan, time | the chat, by scrolling up |
| Files and pictures | in the message, a tap shows them in full |
| Copy, reply, select, ask again | hold a message |
| To the newest | round arrow over Send, once one has scrolled up |
| Find in the chat | the topics button, the details, a magnifier where there is room and in groups; ⌘F |
| Photos, camera, files | "+" in the text field, paste, or drop them on the chat |
| Names after "@" | "@" beside the "+" in groups, or typed |
| What waits its turn (change it, take it back), reply, trouble | lines over the words in the text field |
| Stop | beside Send while there are words, in its place while there are none |
| Not arrived: send again, remove | under the message |
| No connection, device no longer known | card on top of the list, line over the text field |

## Not done

- Pins are moved by a menu, not by dragging: held, a face already opens its menu.
- The palette's own page (⌘K) and the search of the list find the same things. A phone needs only the search, so only a keyboard or the menu
  bar of an iPad opens the page.
- Files other than pictures open only on the device they were sent from: purrbot hands out pictures. Elsewhere the file says that it is
  on your computer.
