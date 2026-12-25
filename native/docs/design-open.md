# Oracle Chat, "open" variant: design spec

Style source: OpenBot (read only, look and behaviour only). Numbers are points. No code, art, names or copy from it.
Faces are each oracle's picture, or its emoji on its colour. Thai is the default language.
Items marked `*` appear only if the shared core can do them; otherwise leave them out, do not show them disabled.

## 1. The feel in five lines

1. A team of characters, not a list of files: big coloured faces at the top, a rail of teams at the far left.
2. Quiet neutral surfaces, almost no lines or shadows; colour comes only from the faces, your own bubbles and status badges.
3. Everything is soft and round: capsule search and buttons, 20 pt bubbles, 14 to 16 pt cards.
4. You always see who is working, who waits for you and what they said last, without opening the chat.
5. Easy because an answer is one click, work is folded into one short line, and nothing moves unless an oracle is busy.

## 2. Window

```
|<-72->|<---- 280 (240..400) ---->|<------------ chat, min 424 ------------>|<-- 320 -->|
| o o o                           | (face) Name / topic tabs       (i) (..) | Details   |  header 38
| RAIL | pinned faces 3..4 a row  |                                         | (closed   |
| [All]| Needs you                |        lane max 760, centred            |  until    |
| [T1] | v Team A  3              |                          [ your bubble ]|  asked)   |
| [T2] |   row 66                 |  [ oracle bubble ]                      |           |
| [+]  | v Groups                 |  Worked 29 s, 6 steps >                 |           |
| [Fl] | v Fleet 25               |                                         |           |
| [Tk] |                          |  [+ |  composer                  (^)]  |           |
| [St] | (Search...........)  (+) |                                         |           |
```

- Default size 1200 x 820. Minimum 640 x 480.
- Rail: fixed 72. List: min 240, ideal 280, max 400; drag the divider. Chat: min 424. Details: 280 / 320 / 400.
- Collapse order as the window narrows: (1) Details closes (below 1100) and then opens as an overlay over the chat;
  (2) list becomes compact 88 pt, faces only with badges and tooltips (below 816); (3) rail hides (below 680) and teams move into a menu at the top of the list.
- Title bar: hidden title, full-size content, no toolbar band. Traffic lights at x 12, y 13 from the top left, over the rail; rail content starts at y 42.
- Each column has its own 38 pt header strip. Empty header space drags the window.
- Materials: all columns are flat solid colour (tokens below). No sidebar vibrancy by default. Popovers, menus and the palette use `.regularMaterial` with a 1 pt line.
- Dividers: 1 pt `line` between rail and list (below the 38 pt header only) and between list and chat. No line under the chat header.
- Radii: rows 8, rail tiles 12, composer, plan and file cards 14, action cards (section 8) 16, bubbles 20, dialogs 24, pills and round buttons capsule.
- Several windows: a chat can open in its own window (min 420 x 480) with no rail and no list, traffic lights in the chat header (leading inset 78).

## 3. Colour tokens

The values are our own and stand in one place: `Sources/OracleOpen/Theme.swift`. What each one is for:

| Token | Use |
|---|---|
| page | chat background |
| side | rail and list, same as page |
| raised | composer, search pill, cards, menus |
| hover | row and button hover |
| selected | current row, open tab |
| line | dividers |
| strongLine | composer and attachment borders |
| text | main |
| text2 | previews in unread rows, code |
| text3 | about line, times, step lines |
| accent | focus ring, group unread dot, group face |
| countChip / its text | section count capsules |
| accentText | link text |
| oracleBubble | oracle answers |
| codeBlock | code, commands, inline code |
| primaryButton / its text | send, Allow, Create |
| needsYou / its text | waiting badges, shield |
| danger / its text | failed, Deny confirm |
| success | done, answered badge |
| unread badge / its text | count on a face |

**Per-oracle colour** (`c` = the oracle's colour):

- Own bubble (in that oracle's chat) = `c` at 100%. Text = #FFFFFF or #000000, whichever has the higher WCAG contrast against `c`.
  Links, code background and reply quote inside it use that text colour (code background: text colour at 14%).
- If `c` has less than 1.3:1 contrast against `page`, add a 1 pt `strongLine` border to the bubble.
- Picture-only oracle with no colour: own bubble uses `primaryButton` colours.
- Oracle bubble stays neutral. `c` also colours: face background, working dots, live cursor, the tint of a drop target (`c` at 14%).
- In a group, your bubble uses one fixed colour (`group`) with white text.
- Never colour text, rows or whole panes with `c`.

## 4. Type, spacing, radii

System font (SF Pro; Thai falls back to the system Thai face). Code: SF Mono. Do not add letter spacing to Thai.
Line height is a fixed line box; in SwiftUI set `lineSpacing` = target minus font natural height.

| Role | Size / weight | Line EN | Line TH |
|---|---|---|---|
| chat body | 15 regular | 22 | 25 |
| composer text | 15 regular | 20 | 24 |
| row name | 14 semibold | 18 | 20 |
| row about | 12 regular, text3 | 16 | 18 |
| row preview | 13 regular | 17 | 20 |
| row time, meta, badges | 12 regular, monospaced digits (badge: bold) | 16 | 18 |
| pinned face name | 13 medium | 16 | 18 |
| section header | 13 regular, text3 | 16 | 18 |
| header title / subtitle | 13 semibold / 11 regular | 16 / 14 | 18 / 16 |
| card title | 14 semibold | 20 | 22 |
| code | 13 mono | 19 | 19 (Thai comments 22) |
| buttons | 13 medium | 16 | 18 |
| empty-state title | 18 semibold | 24 | 28 |

- Settings text size: chat body 14 / 15 / 16 / 18. Line heights scale with it. The list does not change.
- Fixed-height rows must fit the Thai line box; test every row with a name that has stacked marks, such as "ที่ปรึกษา".
- Spacing scale: 2, 4, 6, 8, 12, 16, 24, 32. Radii: 4, 6, 8, 12, 14, 20, 24, capsule.
- Control heights: 24, 28, 32, 36, 40. Icons: SF Symbols at 12, 14, 16, 20, regular weight.

## 5. The list

**Face.** Picture or emoji (font = 55% of face size) on `c`, rounded square with corner radius 34% of its size, no ring, no border.
Sizes: 72 profile (empty chat, Details), 56 pinned, 44 row, 32 group message, 26 header, 16 marker.

**Oracle row**: height 66, inner padding 8 horizontal, radius 8, 2 pt between rows, 4 pt side inset in the column.

```
[44 face]  8  Name ................. 14:05      line 1
              About (one line)                  line 2
              Last message, or live state       line 3
```

- All three lines are single lines and truncate at the tail. Muted chat: `bell.slash` 12 after the name.
- On a selected row, lines 2 and 3 and the time use `text2` (text3 on `selected` is too faint in light).
- Draft waiting: line 3 starts with "ฉบับร่าง:" in needsYou text colour.
- Time: today "14:05", this week weekday, older date. No time known: leave it empty.

**Badge on the face**, bottom trailing, offset 5 out and 3 down, 2 pt ring in `side` colour. Show one, in this priority:

| State | Badge | Line 3 |
|---|---|---|
| needs you | 22 circle needsYou, white `hand.raised.fill` 12 | "รอคุณอนุมัติ" in needsYou text |
| failed | 22 circle danger, white `xmark` 11 bold | error in one line, danger text |
| working | 30 x 16 capsule in `raised`, three 6 pt dots in `c` | step + " · 1:12" running clock, text3 |
| unread | 18 min capsule, unread colours, count, "99+" | preview in `text`, medium |
| answered, not yet opened | 16 circle success, `checkmark` 9 | preview |
| asleep | no badge, face at 55% opacity | "หลับอยู่ · พิมพ์เพื่อปลุก" only if there is no preview |

**Pinned faces** (pinned oracles): grid at the top of the scroll, tiles 72 wide, at least 84 tall, face 56, gap 8, centred,
3 per row at 280, 4 per row from 336. Under the face: name (13), then about (11, text3, one line). Same badges.
Hover: `hover` fill radius 8. Selected: `selected`. Pressed: scale 0.96.

**Order, top to bottom**

1. "รอคุณอยู่" (Needs you): only when non-empty; header with an orange count capsule (16 tall); rows as above; 1 pt line and 8 pt below. An oracle here is not repeated lower down.
2. Pinned faces.
3. Oracles. With "All" selected in the rail: one folder per team, then a folder "ออราเคิล" for oracles with no team.
   With one team selected: that team's oracles as plain rows, no folder.
4. "กลุ่ม" (Groups).
5. "Fleet" (collapsed by default, count = sessions running). The Fleet tile in the rail replaces the list with these rows only, expanded.

**Section header**: 32 tall, 7 pt padding: `folder` 13 + name + chevron (rotates -90 when closed) + count capsule in accent (18 tall, unread chats inside).
`...` button at the trailing edge on hover. The header sticks to the top while its rows scroll. A closed folder still shows the count and an orange dot if any child needs you.
(Chevron always visible: better than the reference, which shows it on hover only.)

**Group row**: same 66 pt anatomy. Face = 44 rounded square of accent at 18% with `number` 20 in accent. Line 2 "4 ออราเคิล · about". Line 3 "Name: last message". Unread = 7 pt accent dot before the name.

**Topics** nest under their oracle: rows 28 tall, leading inset 60, 13 regular, a 1 pt `line` guide at x 30, own unread dot and working dots.
Shown for the selected oracle and for any oracle with an unread or busy topic; at most 4, then "อีก 3 หัวข้อ".

**Fleet row**: 44 tall, face 28, name 13 semibold, line 2 folder or current step 12; busy dots as above. Click opens it as a chat.

**Hover on a row**: `hover` fill, instant; the time is replaced by one 22 pt `ellipsis` button.
**Context menu**: open in new window; new topic; pin / unpin; mute; mark read; move to team*; new task for this oracle; keep awake; sleep; details.
**Keyboard**: up / down moves, Return opens.

**Empty states**: no oracles: three 44 faces overlapping by 12, "ยังไม่มีออราเคิล", button "เพิ่มออราเคิล"*. Empty team: "ทีมนี้ยังว่าง" + "เพิ่มออราเคิล"*. No search result: "ไม่พบ" + the query.
**Loading**: 6 placeholder rows (face square + 2 bars), no spinner.

**Footer** (fixed, 8 pt padding, rows fade out over 18 pt above it): search capsule 32 tall in `raised`, `magnifyingglass` 14, "ค้นหา หรือพิมพ์ @"; a 32 circle `+` button (menu: new topic, new group, new task).
Typing filters the list by name and about; "@name" + Return opens that oracle with a new topic.
When offline, a 28 tall strip appears above the footer: "ออฟไลน์ กำลังเชื่อมต่อใหม่…".

## 6. The chat

**Header**: 38 tall, transparent, padding 8 / 12. Leading: face 26 + name (13 semibold) over subtitle (11 text3: "หัวข้อหลัก", or the state).
The pair is one capsule button that opens Details. Trailing 28 pt buttons: search in chat, new topic, details.
**Topic tabs** (only when the oracle has more than one topic): 30 tall row under the header, capsule tabs 26 tall, 12 medium, selected = `selected`,
each with working dots or unread dot, then `+`. Overflow scrolls sideways. Close x appears on hover.

**Lane**: max width 760, centred, side padding 12; top 8, bottom 24. (Better than the reference, which stretches bubbles to both edges of a wide window.)

**Bubbles.** Both sides use them.
- Padding 12 horizontal, 8 vertical. Radius 20. Max width = 80% of the lane (never over 720).
- Yours: trailing, per-oracle colour. Oracle's: leading, `oracleBubble`. No face beside bubbles in a 1:1 chat.
- Grouping (same sender, consecutive): 2 pt apart, the touching corners on the sender's side become 6. Otherwise 12 apart.
- Markdown inside: headings 18 / 16 / 15 semibold; lists indent 18; tables with 1 pt `strongLine`, radius 12, cells 8 x 12, header text3, scroll sideways.
  Code block radius 8, padding 10, `codeBlock`, top row with language and a copy button, scroll sideways, no wrap. A bubble holding a table or code may use 100% of the lane.
  Images max 420 wide, radius 12, click to zoom.

**Day line**: centred 11 text3 ("วันนี้", "เมื่อวาน", date), 24 tall, no rules. Only between messages that have times.
**Message time**: on hover only, 12 text3 beside the action buttons. Old messages without time show nothing.
**Hover actions**: 24 pt buttons under the bubble: copy, reply, (yours while waiting: edit, delete). The row reserves its height so nothing jumps.

**Folded steps** (above the answer they belong to): one line, `brain` 12 + "ทำงาน 29 วิ · 6 ขั้น" + chevron, 13 medium text3, no box; hover turns it `text`.
Failed steps add "· 1 ผิดพลาด" in danger text. Open: indented 24, each step a 22 tall line: 12 pt icon by kind, short title, duration at trailing edge.
Click a step to show its input / output in a `codeBlock` box, max 240 tall, scrollable. Thinking is one step called "คิด". State is kept per message.

**Working line** (bottom of the list, while busy): face 24 + current step 13 text3 with a slow shimmer + clock + text button "หยุด".
It appears after 750 ms and stays 500 ms after the last step, so quick turns do not flash. When a card is waiting: "รอคุณอนุมัติ", no shimmer.

**Live answer**: text streams into a normal oracle bubble; the bubble grows downward; the view follows only if the user was already at the bottom.

**To-do plan**: card above the composer (attached to its top edge), `raised`, radius 14, max 760. Collapsed, 32 tall: ring progress 14 + "แผน 2/5" + current item.
Open: list, each 24 tall, `circle` / animated dots / `checkmark.circle.fill`, done items text3. Max height 180. Hidden when all done and the turn ended.

**Attachments**: file card radius 14, 1 pt `strongLine`, padding 12: 40 pt tinted square (radius 10) with a type icon, name 13 semibold, "PDF · 1.2 MB" 12 text3, download 20. Max 320 wide.
Images are thumbnails as above. Dragging a file over the chat covers it with `c` at 14%, 2 pt dashed `c`, "วางไฟล์ที่นี่".

**Reply quote**: inside the bubble above the text: 2 pt leading bar, 12 text, max 2 lines; click scrolls to the original and flashes it for 600 ms.

**New messages**: divider with "ข้อความใหม่" 12 bold in the count blue and 1 pt lines of the same colour.
**Jump to latest**: capsule 32 tall, `raised`, 1 pt `strongLine`, bottom centre of the list, `arrow.down` + count of new messages; shown when more than 120 pt from the end.
**Load older**: small text button at the top, keeps the scroll position.
**Search in chat**: bar 36 tall under the header: field, "3/12", up, down, close; matches get `needsYou` at 30%.
**Empty chat**: face 72, name 18 semibold, about 13 text3, then up to 3 capsule starter prompts. Composer focused.

## 7. Composer

A card under the lane: max 760, 6 below it to the window edge, at least 12 at each side, `raised`, radius 14, 1 pt `strongLine`, padding 10.
Focused: border becomes #8E8E93 (light) / #6A6A6A (dark). No glow, no shadow.

- **Compact** (empty or one line, no attachments): one row, 48 tall: `+` 28, text, send 28.
- **Tall** (2+ lines, attachments or reply): text on top (min 48, grows to 130, then scrolls), toolbar row 28 below: `+` leading; model capsule and send trailing.
- Send: 28 circle `primaryButton`, `arrow.up`. Grows / shrinks with a spring of 0.3 s.

| State | Looks and behaves |
|---|---|
| idle | placeholder "ถาม {name}" (group: "ส่งถึง {group}"); send dimmed 35% |
| typing | send enabled |
| busy, empty | send becomes Stop (`stop.fill`) |
| busy, typing | send = "queue" (`text.line.last.and.arrowtriangle.forward`), plus a separate 28 Stop |
| asleep | placeholder "พิมพ์เพื่อปลุก {name}" |
| offline | text stays editable, send disabled, one line above: "ออฟไลน์ ข้อความจะยังอยู่ที่นี่" |

- **Waiting line**: stacked card joined to the composer top: rows 32 tall: index, one-line text, edit, delete. Sent top first. Edit moves the text back into the composer.
- **Reply preview**: 42 tall strip above the text: author 12 semibold, quote 1 line, x.
- **Attachment row**: 56 pt thumbnails or chips with x, scroll sideways. Paste and drop add here.
- **@ and / picker**: popover above the caret, rows 32, face 20 + name + about.
- **Model**: capsule 24 tall, 12 text3, in the tall layout's toolbar; hidden when compact. Always listed in Details. Click = model menu*.
- Return sends, Shift-Return new line. Do not send while a Thai or other input method has marked text. Draft kept per chat.

## 8. Cards (inline at the end of the turn, leading, width = lane up to 440, `oracleBubble`, radius 16, padding 14, gap 10)

**Approval**

```
{name} ขออนุมัติ                                   12 text3
(shield.lefthalf.filled, needsYou)  รันคำสั่ง          14 semibold
[ cwd  (12 text3)                               ]
[ command, mono 13, wraps, max 160 then scroll  ]  codeBlock radius 12, padding 10
[ อนุญาต ] [ อนุญาตตลอดแชตนี้ ]            [ ไม่อนุญาต… ]
```

- Buttons: capsules 32 tall, padding 16. Allow = primaryButton, first. Allow for this chat = `selected` fill. Deny = `selected` fill, trailing.
- Deny… opens a reason field inside the card (1 to 3 lines) with "ยกเลิก" and "ส่งการปฏิเสธ" (danger). Return sends; empty reason allowed.
- A command too long to show in full: a "แสดงทั้งหมด" button must be pressed before Allow is enabled.
- After answering the card folds to one 24 pt line: "อนุญาตแล้ว · รันคำสั่ง" (or "ปฏิเสธแล้ว · reason").
- Better than the reference: buttons show their key (⌘↩, ⇧⌘↩, ⌘⌫) as 11 pt text on hover, and the composer draft is untouched by these keys.

**Menu with numbered choices**: same shell, `list.number` icon, question as title, then full-width rows 36 tall, radius 10, `selected` fill:
20 pt number square + label (+ 12 text3 description, row grows to 48). Keys 1 to 9 choose when the composer is empty. Last row "ตอบเอง" focuses a text field if free answers are allowed.

**Failure**: `exclamationmark.triangle.fill` danger, title "ทำไม่สำเร็จ", cause in one sentence, raw error folded under "รายละเอียด",
buttons: [ fix action such as "ลองใหม่" or "ปลุกใหม่" ] (primary) [ คัดลอกข้อผิดพลาด ].

**Limit**: `gauge.with.needle` needsYou, title "ถึงขีดจำกัดแล้ว", "รีเซ็ตเวลา 18:00 (อีก 2 ชม. 14 นาที)" with live countdown,
4 pt progress bar full, buttons: [ ส่งต่อเมื่อรีเซ็ต ] only if the core offers it, [ ดูรายละเอียด ]. The list row shows a `clock` badge and the reset time.

## 9. Signature views

**A. Team rail** (teams/workspaces). Column 72. Items top to bottom: "All" tile, one tile per team, dashed `+` tile* (new team); then after a flexible space: Fleet, Tasks, Settings.
Tiles: 40 art inside a 46 hit area, radius 12, gap 8; team art = emoji or 2-letter monogram 13 bold on `raised`. Selected: 3 x 26 bar at the column's leading edge (hover 3 x 12).
Badge top trailing: orange count if something needs you, else 8 pt accent dot for unread. Tooltip to the right with name and ⌘n. Drag to reorder. ⌘1…⌘9 switches.

**B. Faces over the list** (pinned oracles). Section 5. This is the home view: 3 to 8 big faces with live badges, one click to the chat.
Drag a row onto the grid to pin (empty grid while dragging: 112 tall dashed box "ลากมาปักหมุด"); drag out to unpin.

**C. Needs you, everywhere the same card** (approvals and menus). List group (section 5.1), the in-chat card (section 8), a menu bar popover and a notification.
All show the same title and command and answer the same request; answering in one place removes it from all within 200 ms.
On hover, a row that needs an approval replaces line 3 with two 20 pt capsule buttons: [อนุญาต] [ดู]; a menu shows only [ดู]. (Better than the reference.)

**D. One room, many oracles** (groups) **and thread tabs** (topics). Groups look like a channel: each answer block has face 32 bottom-aligned in a 36 column,
name 12 text3 above the bubble, bubbles neutral. Turns are answered one after another: under the last message a queue line shows small faces 16 in order,
the active one with dots, "{name} กำลังตอบ · ต่อไป {name}". `@` picks who; picked names show as chips. Header: a 2 x 2 face stack in 26 pt with "+2", title, "กลุ่ม".
Topic tabs: section 6.

## 10. Other views

- **Details panel** (⌘⌥I, column 320, `page`, 1 pt leading line): face 72, name 18, about, state chip; then grouped blocks (radius 14, `raised`, rows 36):
  model; context used (6 pt bar, "62%", warn above 80 orange); limit and reset time; folder (click reveals in Finder); branch; health; toggle keep awake; button "ให้หลับ".
  Groups: member list with add* / remove*.
- **Tasks** (rail item): replaces the chat column. Segments ต้องทำ / กำลังทำ / เสร็จ / ล้มเหลว with counts; rows 56: face 32, job title 14, "oracle · state · clock" 12; click opens the result (Markdown) with "เปิดแชต". "+ งานใหม่": oracle picker + text.
- **Group create**: sheet 420: name, about, checklist of faces with names; Create disabled under 2 members.
- **Settings**: standard Settings window, 560 wide, tabs ทั่วไป (ภาษา ไทย / English, ลักษณะ สว่าง / มืด / อัตโนมัติ, ขนาดอักษร), การแจ้งเตือน. Grouped form, radius 14.
- **Command palette** (⌘K): centred panel 600 x max 420, top at 18% of the window, radius 24, material. Field 44 tall, 15. Rows 40: face 24 or icon 16, title, hint and shortcut trailing.
  Sections: needs you, oracles and topics, groups, commands (new topic / group / task, settings, toggle appearance, language). Empty query shows recent first.
- **Menu bar item**: template glyph (our own: two dots in a rounded square) + count when > 0. Popover 340 wide, max 480: header "รอคุณอยู่ 2", compact approval / menu cards with face 20,
  then "กำลังทำงาน" rows (face, step, clock), footer "เปิด Oracle Chat". Nothing waiting: "ไม่มีอะไรรอคุณ".
- **Dock badge**: number of waiting requests only (not unread).
- **Notifications**: needs you: title = oracle name, body = action + first line of command, actions อนุญาต / ไม่อนุญาต (text input for the reason); click opens the chat at the card.
  Answer finished (only when the app is in the background and the chat is not muted): first 120 characters. Muted chats never notify, but still count in the menu bar.
  The oracle's face is attached as the image.

## 11. Motion

| What | Duration | Curve |
|---|---|---|
| hover fill | 0 | instant |
| press (rows 0.99, buttons 0.96) | 0.12 | ease-out |
| fades, chevrons | 0.16 | timingCurve(0.23, 1, 0.32, 1) |
| new bubble (scale 0.97 to 1 from its bottom corner) and card (rise 5, fade) | 0.2 | same |
| folding steps, sections, plan | 0.24 | same |
| panel open / compact list | 0.24 | timingCurve(0.32, 0.72, 0, 1) |
| composer growth | 0.3 | spring, no overshoot |
| dialog, palette | 0.1 | ease-out |
| working dots (rise 3 pt, staggered 0.12) | 0.9 loop | ease-in-out |

Must stay still: list order while the pointer is over the list (re-sort after it leaves), the reading position when older messages load or a fold opens,
faces (no idle breathing), header and composer position. Reduce Motion: dots become static, all moves become 0.12 fades.

## 12. Keyboard

| Keys | Action |
|---|---|
| ⌘K | command palette |
| ⌘1…⌘9 / ⌘0 | team n / All |
| ⌘↑ / ⌘↓ | previous / next chat |
| ⌘J | jump to the next thing that needs you |
| ⌘T / ⌘⇧N / ⌘⇧T | new topic / group / task |
| ⌘N | new window for this chat |
| ⌃Tab | next topic tab |
| ⌘F / ⌘G / ⇧⌘G | search in chat / next / previous |
| ↩ / ⇧↩ | send / new line |
| ⌘. or Esc | stop (Esc first closes a popover or search) |
| ⌘↩ / ⇧⌘↩ / ⌘⌫ | allow / allow for chat / deny (card visible; ⌘⌫ only with an empty composer) |
| 1…9 | pick a menu choice (empty composer) |
| ↑ in empty composer | edit last waiting message |
| ⌘⌥I / ⌘⌃S | details / show or hide list |
| ⌘+ ⌘- / ⌘, | text size / settings |

## 13. Ten rules of ease (check on a screenshot)

1. Every waiting request is visible without scrolling: top group in the list and a count on the rail tile.
2. Each row shows who (face, name), what it is for (about) and what is happening (line 3).
3. A working oracle shows its step and a clock in both the row and the chat.
4. One approval needs one click from the list, the chat, the menu bar or a notification.
5. A finished turn takes one line of steps above the answer, not a wall of tool output.
6. Only one filled primary button per card; deny is never the filled one.
7. No icon-only button without a tooltip (name + shortcut); hit areas are at least 24 x 24.
8. Text on any bubble or badge reaches 4.5:1 (large or bold 3:1) in light and dark.
9. No Thai mark is clipped and no control's label is cut off at 640 x 480 in either language.
10. Every empty, loading and offline place says in words what is happening and what to do.

## 14. Left out, and why

- Routines, schedules, webhooks: not in our product.
- Agent browser, screen preview, computer use, floating agent dock, notch island, screen ask: not available.
- Marketplace, templates, plugins, billing, credits, hosted servers, accounts, team members as humans, reactions: not ours.
- Voice input and calls (the mic in their composer): not available; the composer has no mic.
- Their felt / plush art, mascots, textured badges, chat backdrops, sounds and confetti: their identity, not ours. Badges here are flat.
- Glass window option and custom bubble styles / colours: one solid look; colour comes from the oracle.
- Rail help and usage meters, promo cards in the list: noise; usage lives in Details.
- Dashboards, tables, CRM, email, workflows, files library: not ours.
- Full-text search across chats and times on old messages: the core does not have them.
