# Oracle Chat, variant "Maus": design spec

Behaviour studied from OpenMausBot (read only, `501d5efc6c`); wording, icons and faces are ours. Sizes in points. "Better" = better than the reference.

## 1. The feel in five lines

1. A calm messenger, not a dashboard: a list of characters on the left, one quiet conversation on the right.
2. Flat warm-grey or near-black surfaces; everything you press is a pill, everything that holds content is a soft rounded card.
3. The chat has no toolbar band: a name pill, a few round controls and the composer float over the transcript.
4. Colour belongs to the agents (face, your bubble, main button); the chrome is neutral ink.
5. Easy because every row says what that oracle is doing now, and every question is answered with one click where it appears.

## 2. Window

```
+----+-----------------+-------------------------------------------+------------------+
|Rail| Sidebar 280     | Chat (min 440)          header 60 floating | Side panel 320   |
| 56 | o o o   [] + Q  |        ( face name v )      ( model )( i ) |  or Details 370  |
| MC | [Search......]  |        column max 840, centred, inset 24  |                  |
| (A)| Needs you   (2) |  [oracle bubble 18r]                      |                  |
| (B)| [tile][tile]    |                        [your bubble 18r]  |                  |
| +  | rows 54         |  Worked 29 s, 6 steps >                   |                  |
|    | ...             |  ( + Message ..........................^ )|                  |
|    | Tasks / Fleet 36|            bottom inset 16, height 44     |                  |
+----+-----------------+-------------------------------------------+------------------+
```

| Pane | Min / ideal / max | Notes |
|---|---|---|
| Team rail | 56 / 56 / 56 | Shown only when at least one team exists |
| Sidebar | 240 / 280 / 360, drag to resize | Icons-only state 80 wide (68 beside the rail) |
| Chat | 440 / flex / none | |
| Inbox or thread panel | 320 / 320 / 420 | |
| Details panel | 340 / 370 / 420 | |

- Window: minimum 760 x 520, default 1220 x 800. Each window restores its size, position, pane widths and chat.
- Collapse order as width shrinks: (1) side panel floats over the chat's right edge instead of taking room, when the chat would
  drop under 440; (2) sidebar folds to 80; (3) rail hides and teams move into a menu at the sidebar top.
- A side panel with the sidebar open needs 1040 (320 panel) or 1280 (wider panel).
- Title bar: `.windowStyle(.hiddenTitleBar)`, full-size content, no title, no system toolbar. Traffic lights keep their system place
  (about x 16, centre y 24); the sidebar's top row reserves 72 on the left and holds three 36x36 round buttons on the right:
  fold sidebar, new (+), search. With the rail shown, the lights sit over rail and sidebar.
- Materials: flat opaque token colours. No vibrancy, material or Liquid Glass on any pane. The header's 60 is the window drag area.
- Dividers: 0.5 pt `edge` between panes, full height. No divider under any heading or header.
- Radii: 0 panes, 6 menu rows and keycaps, 8 fields, 12 cards / menus / sidebar rows / tiles, 14 sheets, 16 window-level popups,
  18 bubbles and transcript cards, 22 composer (18 once it has two lines), capsule for buttons, chips, avatars. Use `.continuous`.

## 3. Colour tokens

Light follows OpenMausBot's "daylight" theme, dark its "midnight" (Apache-2.0). Semi-transparent values are written as the flat result.

| Token | Light | Dark | Use |
|---|---|---|---|
| page | #FFFFFF | #171717 | chat background |
| side | #F2F1EE | #0E0E0E | sidebar, rail, side panels |
| raised | #E1E0DB | #202020 | selected sidebar row |
| raisedHover | #D6D5CF | #2C2C2C | hover on the selected row |
| hover | ink 6% | ink 6% | hover on any other row or button (pressed: 8%) |
| card | #EEEDE9 | #1F1F1F | oracle bubble, grouped rows |
| sheet | #FFFFFF | #1F1F1F | composer, floating pills, menus, plan and approval cards |
| inset | #E6E5E1 | #1B1B1B | search field, chips in cards |
| line | #E2E2E2 | #2A2A2A | 1 pt borders (on sheets: ink 10% at 0.5 pt) |
| strongLine | #C4C4C5 | #383838 | field borders, focused shells |
| edge | ink 12% | ink 6% | pane dividers, 0.5 pt |
| text | #0B0B0C | #F5F5F5 | primary |
| text2 | #636364 | #AAAAAA | secondary |
| text3 | #6D6D6D | #959595 | times, hints, placeholders |
| accent | #126FD4 | #1084FE | focus ring, unread dot, links |
| accentText | #0B69CC | #7FC0FF | link and "new messages" text |
| primaryFill / its text | #0B0B0C / #FFFFFF | #F5F5F5 / #171717 | the neutral ink pill for a card's main answer without an oracle |
| ownBubble / text | oracle tint / text | oracle tint / text | see below |
| oracleBubble | #EEEDE9 | #1F1F1F | light only: inner 0.5 pt ink 6% ring |
| codeBlock | #E6E5E1 | #151515 | plus 1 pt line, radius 8 |
| needsYou | #9C5B00 | #FF9800 | needs-you text, icon, tile badge |
| danger | #CD2834 | #FF5667 | failed, Deny text |
| success | #007A44 | #38D591 | done marks, awake dot |
| unread | accent | accent | 8 pt dot |

**Per-oracle colour** (input: the oracle's own colour `c`, any hex):
- `face`: `c` unchanged, behind the emoji. A picture replaces both.
- `ownBubble` (your messages in that chat): sRGB mix of `c` into `page`, 20% light, 26% dark. Text stays `text`; secondary inside
  it is text mixed 76% over the bubble fill.
- `oracleFill` (send, Allow, working ring): `c` if white on it is at least 4.5:1. Otherwise lower OKLCH lightness by binary search
  until white reaches 4.6:1. Exception: yellows (OKLCH hue 65 to 115) keep lightness 0.80 and use text #101410.
- `oracleName` (speaker names in groups): `c` adjusted in lightness until 4.5:1 on `page`.
- Never tint sidebar rows, headers, panes or oracle bubbles with `c`.

## 4. Type, spacing, radii

System font (SF Pro with the system Thai face), no bundled fonts. Three weights only: regular, medium, semibold. No bold, no caps,
no extra letter tracking on any string that can hold Thai. Text-size setting scales the chat rows: Small 13, Medium 15, Large 17.

| Role | Size | Line box EN / TH | Weight | Colour |
|---|---|---|---|---|
| Sheet or page title | 20 | 26 / 30 | semibold | text |
| Panel / section title | 17 | 22 / 27 | semibold | text |
| Chat text (M) | 15 | 22 / 25 | regular | text |
| Chat text S / L | 13 / 17 | 20, 24 / 22, 28 | regular | text |
| Card title | 14 | 20 / 23 | medium | text |
| Name in list | 14 | 18 / 21 | medium (semibold when unread) | text |
| Preview, row meta | 13 | 17 / 20 | regular | text2 |
| Body, menu row | 13 | 18 / 20 | regular | text |
| Section label | 13 | 18 / 20 | regular | text2 |
| Time, hint, group label | 12 | 16 / 19 | medium / regular | text3 |
| Speaker name in group | 13 | 18 / 20 | semibold | oracleName |
| Code | 13 mono | 19 / 21 | regular | text |
| Keycap, tiny badge | 11 | 14 / 16 | regular | text2 |

- Thai line boxes apply to any text containing Thai, not only when the interface is Thai. In SwiftUI set `lineSpacing` = box minus
  the font's natural line height, and check that stacked marks (for example "ที่ ปั๊ม") are not clipped in one-line rows: give rows
  a minimum height, never a fixed text frame.
- Timers, counts and percentages use `monospacedDigit()`.
- Spacing scale (4 grid): 2, 4, 6, 8, 10, 12, 16, 20, 24, 32. Control heights: 24, 28, 32, 36. Menu rows 30 (32 in composer menu).

## 5. The list (sidebar)

**Order, top to bottom**
1. Window row (52): traffic-light space, fold, +, search buttons.
2. Search field (36, radius 8, inset, 12 side margin, magnifier 16, "ค้นหา" placeholder, trailing keycap ⌘K). It opens the palette.
3. **Needs you** row (44): 36 round inset plate with a tray icon, label, count in a 20 capsule of needsYou. Hidden count when 0.
4. **Pinned** tiles: grid of 3, each 82 x 92, radius 12, 60 face, 12 pt caption under it (one line). Selected tile: `raised`.
5. Team sections (the chosen team, or all): label 30 high with a 14 chevron, then rows, newest activity first. Oracles with no
   team sit under "Oracles". A pinned oracle shows only as a tile. Clicking "Needs you" opens the inbox (section 9).
6. **Groups** section, then **Fleet** section (collapsed by default, label shows the live count).
7. Footer: "Tasks" row (32) with a list icon and doing-count; then profile row (44): 28 circle, your name, gear button.

**Oracle row** (height 54, 8 padding inside, 8 margin from pane edges, radius 12, 4 between rows)
- Face 36 circle: picture, or emoji at 20 on `face`. State mark bottom-right: 10 circle with a 2 pt `side` ring.
- 10 gap. Line 1: name (14 medium), pin / mute glyphs 12, spacer, time 12 medium text3.
- Line 2: preview 13 text2, one line, Markdown marks stripped (better: the reference shows raw `**` and backticks). Trailing 8 unread dot.

| State | Line 2 | Face mark |
|---|---|---|
| Needs you | "รอคุณ: <tool or question>" in needsYou | 10 needsYou dot; row also appears in the Needs you count |
| Failed | "ไม่สำเร็จ: <short reason>" in danger | 10 danger dot |
| Working | current step, then "· 0:42" running clock | rotating 1.5 pt arc ring of `oracleFill`, 2 pt outside the face |
| Awake | last message | 10 success dot |
| Asleep | last message | face at 60% opacity, no dot |
| Draft | "ร่าง: <text>", prefix in accentText | unchanged |

- A working step phrase stays at least 5 s before changing, so the row does not flicker. The clock still ticks.
- Unread: name semibold, 8 accent dot. No unread number on rows; the Dock badge counts requests only.
- Priority when several apply: needs you, failed, working, draft, unread, idle.
- **Nesting.** Topics: a 12 chevron in the row's 8 left padding (nothing shifts) appears when an oracle has 2 or more; open rows are 32 high, indented to x 46,
  with a 0.5 pt guide line at x 26, 13 pt title, unread dot, then a "+ หัวข้อใหม่" row. Teams: the rail filters which section
  shows; "All" shows each team as a collapsible section. A bot in two teams appears in both.
- **Fleet rows** are compact (32): 20 face or terminal glyph, session name, folder in text3, state dot.
- **Hover:** row fill `hover` in 120 ms; the time is replaced by a 24 "more" button (same menu as right click). Better: a needs-you
  row also shows two 24 capsules "อนุญาต" and "ดู" over the right end of line 2, so it is answered without opening.
- **Context menu** (groups split by separators): Open in new window; Pin, Mute, Mark unread | New topic, New task |
  Details, Keep awake, Sleep | Copy folder path.
- **Icons-only state:** faces 36 centred in 80, marks kept, tooltip shows name and step.
- **Empty:** one line "ยังไม่มี oracle" and one pill button. Search with no hit: "ไม่พบ <q>". Never an illustration.
- **Offline:** a 32 strip above the footer: "เชื่อมต่อ purrbot ไม่ได้ · กำลังลองใหม่" with "ลองเลย"; rows dim to 60%.

**Team rail** (56, `side`): 36 circles with team initials on the team colour, 10 apart, first one "All". Selected: 2 pt text ring with
2 pt gap. Red 8 dot top-right = a member needs you; partial arc ring = a member is working. Last: dashed circle "+". ⌃1 to ⌃9 switch.

## 6. The chat

**Header** (60, no background band, floats over the transcript)
- Centre of the chat pane: a capsule 36 high (`sheet`, 0.5 ring, float shadow y4 blur 12, 8%): face 24, name 14 semibold, topic name in text2 after "/",
  chevron when topics exist. Click opens the topics menu.
- Right: Stop capsule (only while working), model capsule, 36 round buttons for find, new topic (+), Details. Nothing else.
- Transcript fades from 0 to 100% opacity across the header's 60 (a gradient mask on the scroll view). The first message rests below it.
- Dark mode draws no shadows on floating items; the 0.5 ring is enough.

**Lane.** Column max 840, centred, side inset 24. Scroll view is full width so the wheel works anywhere.

**Bubbles.** Yes, both sides. Radius 18, padding 14 x 10, min width 36.
- Oracle: left aligned, `card`, max width min(560, 80% of column). One reply is one bubble; tables, code and quotes sit inside it.
  Better: a reply holding a table or code block may widen to 720 so columns do not wrap.
- Yours: right aligned, `ownBubble`, max min(560, 80%).
- In a run from one sender, 4 between bubbles, and the bottom corner on the sender's side tightens to 6 (top corners stay 18).
  12 between different senders. Activity rows break a run.
- No avatar beside bubbles in a one-to-one chat.

**Markdown.** Paragraph gap 8, list indent 20, headings 17 / 15 / 14 semibold. Inline code: 0.93em mono, ink 4% fill, radius 4.
Code block: 28 top row with language and a copy button, then 12 padding, horizontal scroll, no wrap. Table: 1 pt lines, radius 8,
header row ink 4%, cell padding 10 x 6. Image: max 360 x 320, radius 12, click for Quick Look.

**Time and day.** One centred 12 medium text3 line ("วันนี้ 09:29") before the first message of a day or after a 1 h gap. Messages with
no stored time get no line and no invented time. Hovering a message with a time shows it in the action row.

**Message actions.** On hover or keyboard focus, a capsule of 28 icon buttons under the bubble's outer corner: copy, reply, more
(copy Markdown). Reserve its 28 height only for the latest message; on older ones it floats over what is below, so nothing moves on hover.

**Working line** (below the last message): face 24 inside the working ring, 13 text2 step ("กำลังอ่านไฟล์"), "·", clock.
Before any step: three 4 dots pulsing in turn.

**Folded steps.** A capsule chip, 30 high, 12 x 6 padding, `side` fill, 0.5 line: check 13 success, "ทำงาน 29 วิ · 6 ขั้นตอน" 13 medium
text2, chevron 13 right. Open: chevron turns down and a list appears under it, indented 12, rows 28: 20 square icon plate (radius 6,
ink 6%), verb phrase 13, target truncated text3. Click a row for input and result in a mono box (inset, radius 12, max 160 high,
scrolls). Thinking is the first row, "คิด 4 วิ". A failed step keeps the chip visible with a danger cross and count.

**Live answer.** Text streams into the oracle bubble. First words appear at once; each later block fades in 180 ms. The bubble grows
downward; the view follows only if you are within 80 of the bottom.

**To-do plan.** Card max 680, radius 18, `sheet` with 0.5 ring. Header 16 x 12: title 14 medium, state chip 20 high
(กำลังทำ / เสร็จ / หยุด), chevron. Then "3 / 7" 12 text2 and a 4 high success bar. Rows: mark 16 (spinner, check, cross, slashed
circle, empty circle), 8 gap, text 14, pending in text2; 8 between rows; after 6 rows a "ดูอีก 4" button. Folded: title, count, chip.
One plan per turn, updated in place.

**Attachments.** Above your bubble, right aligned: images 120 square radius 12; files as 44 high chips (radius 12, icon, name, size).
Drag over the chat: dashed 2 pt accent frame at 12 inset, radius 18, "วางเพื่อแนบ".

**Reply quote.** Inside the bubble top: 3 wide oracleFill bar, sender 12 medium, two lines 13 text2. Click scrolls to the original and
tints it accent 12% for 1 s. A queued or composing reply shows the same block above the composer with a close button.
**New messages.** A line, 1 pt accent 40% each side of a 12 medium accentText "ข้อความใหม่". Placed on open, removed when you leave.
**Jump to latest.** 36 round `sheet` button with a down arrow, centred 12 above the composer, shown when 200 or more from the bottom;
an 8 accent dot if something arrived.

**Older messages.** Load automatically near the top, keeping position; a small spinner row, then "จุดเริ่มต้นของแชท".
**Find in chat** (⌘F): 36 capsule under the header, right: field, "2 / 7", up, down, close. Matches tinted accent 35%.
**Empty chat.** Face 60, name 17 semibold, the "about" line 13 text2, centred; up to three starter capsules above the composer.
An asleep oracle adds "หลับอยู่ · พิมพ์เพื่อปลุก".

## 7. Composer

- Column width (max 840), 24 side inset, 16 from window bottom. `sheet`, 0.5 ring ink 12%, light shadow y2 blur 10, 6%.
- One line: 44 high, radius 22: 28 round plus button (8 from the left), text 15, 28 round send button (8 from the right).
- Grows with text to 8 lines (then scrolls); radius becomes 18; buttons stay on the bottom row. The transcript's bottom inset follows.
- The area below the composer's middle is solid `page`, so messages slide under its top curve and nothing shows beneath it.
- Placeholder: "ส่งข้อความถึง <name>". No hint row under the field; keys are taught in tooltips and the palette.

| State | Send button | Field and extras |
|---|---|---|
| Idle, empty | disabled: inset fill, text3 arrow | placeholder |
| Typing | `oracleFill`, up arrow 14 semibold | draft saved per chat on each change |
| Busy, empty | `oracleFill` square stop glyph | placeholder "พิมพ์ต่อได้ จะเข้าคิว" |
| Busy, typing | queue arrow; separate 28 stop left of it | ⏎ queues |
| Approval or menu waiting | stop | placeholder "ตอบคำถามด้านบนก่อน"; typed text is kept and queued |
| Offline | disabled | text stays editable and saved; 12 needsYou line above: "ออฟไลน์" |
| Asleep | normal | placeholder "พิมพ์เพื่อปลุก <name>" |

- **Waiting line.** A tray tucked behind the composer's top (inset 12, overlaps 12, top radius 16, max 144 high): rows 40, clock glyph,
  one-line text 14, buttons edit and delete (28). Better: header "รอส่ง 2" 12 text2 so it is clear they are not sent.
- **Attached files** appear inside the composer above the text as 56 thumbnails or chips with a remove button.
- **Plus menu:** attach file, attach photo, and in groups "mention an oracle". Typing **@** opens a list above the composer, 32 rows.
- **Model picker:** header capsule (glyph, model name, chevron), opening a menu of models. Under a chat width of 560 it becomes a 36
  round glyph button. When context use is 80% or more, the capsule shows "ctx 84%" in needsYou.

## 8. Cards

Cards live in the lane, left aligned, radius 18, padding 16, `sheet` with 0.5 ring, no shadow. Capsule buttons 36 high, 14 medium,
16 side padding, 8 apart, right aligned. Settled cards shrink to one 13 text2 line with a mark: "อนุญาตแล้ว · Bash · npm run build".

**Approval** (max 680)
1. Line: shield 15 + "<name> ขอใช้ <tool>" 13 text2; chevron at right.
2. Summary 15 medium (Thai 25 box).
3. Command or path in a mono box: ink 4.5%, radius 12, 12 x 8, 12 pt, max 160 high, shown open (better: not behind the chevron).
4. Buttons, left to right: **ปฏิเสธ** (inset fill, danger text), **อนุญาตในแชทนี้** (inset fill), **อนุญาต** (`oracleFill`, far right, ⌘⏎).
Deny swaps the buttons for a capsule field "เหตุผล (ไม่ใส่ก็ได้)" plus "ยกเลิก" and "ปฏิเสธ". ⏎ sends.

**Menu with choices** (max 560, fill `card`)
- Title 15 semibold, optional 13 text2 line, close X 28 (sends Esc to the oracle).
- Choices: rows min 40, radius 12, 0.5 ring ink 14%: a 24 key plate (radius 6, inset) with the **number**, then text 14. 6 apart.
- A free-text capsule below when the menu allows it. Keys 1 to 9 answer when the card is focused; arrows move; ⏎ picks.
- Once answered, the chosen row keeps a check and the others fold away.

**Failure** (max 560, inline after the last message)
- danger triangle 15, title 14 medium ("ทำงานไม่สำเร็จ"), one plain sentence 13 text2 saying why.
- Buttons: "รายละเอียด" (quiet, opens mono box with copy), then the fix on the right as primaryFill: ลองอีกครั้ง, ปลุก, or เปิดโฟลเดอร์.

**Limit** (max 560)
- clock glyph in needsYou, "ถึงขีดจำกัดการใช้งาน" 14 medium, "ใช้ต่อได้ 14:00 · อีก 1:12:08" 13 monospaced, 4 high bar full.
- Buttons: "เปลี่ยนโมเดล" (quiet), "ส่งให้เมื่อรีเซ็ต" (primaryFill; keeps the message in the waiting line). Card disappears at reset.

## 9. Signature views

1. **Living sidebar** (always visible). Contents and states as in section 5: Needs you row, pinned tiles, face rows with step and
   clock. This is what people recognise first: large faces, two-line rows, no boxes around anything except the selection.
2. **Floating-header conversation** (default view). Name pill centred, round controls right, soft bubbles, floating composer, no bars.
   States: empty, streaming, working line, waiting card, offline (strip under header), asleep.
3. **Needs-you inbox** (⌘I or the sidebar row). Right panel 320 on `side`; expand button fills the chat area.
   - Top: title 17, close. Segmented control 30 high: ต้องตอบ / งาน / ล่าสุด.
   - ต้องตอบ: cards radius 12, 12 padding: face 24, name 13 medium, waiting time, request summary, command box (3 lines), and the
     same buttons as section 8 at 28 high; menus show their numbered rows. Failed items follow, with their fix button.
   - งาน: rows with status glyph 16, title 14, "oracle · state" 12, time right, 0.5 dividers.
   - ล่าสุด: finished turns with unread first; click opens the chat.
   - Answered cards fade out in 180 ms. Empty: "ไม่มีอะไรรอคุณ".
4. **Team rail** (section 5): one click changes whose oracles you see, and its dots tell you which team needs you.

## 10. Other surfaces

**Details** (⌘⇧I, header button; right panel 370 on `side`)
- Centred face 96, name 20, about 13 text2, state chip. Three 56 wide action tiles: New topic, Keep awake, Sleep.
- Grouped cards (radius 12, `card`, rows 40, label left, value right): Model (menu), Context (4 bar and %), Limit (% and reset
  time), Folder (click copies; button shows in Finder), Branch, Health, Keep awake (switch). Then Topics, Tasks, Teams lists.
- Missing values show "ยังไม่ทราบ", never blank. Opening it must not change the sidebar.
- Own picture: click the face for a popover: choose image, 10 colour circles (40, ring on selected), emoji field.

**Tasks** (footer row or ⌘⇧T; replaces the chat area)
- Title 20 and one primary "งานใหม่". Segments: ทั้งหมด / รอทำ / กำลังทำ / เสร็จ / ไม่สำเร็จ. One list, column max 720, rows 56:
  glyph (empty circle, spinner ring, check, danger "!"), title 14, "oracle · clock or result first line" 12, chevron.
- Row opens in place: full job, result as Markdown, "เปิดแชท", retry on failure.
- New task sheet 480 wide: oracle picker, job field (3 to 10 lines), ยกเลิก / สร้างงาน (⌘⏎).

**Group chat**
- Sidebar row: two overlapping 26 faces in the 36 slot. Header pill: group name plus up to 4 faces 20 and a "+2".
- No bubbles for oracles here: face 32 at left, name 13 semibold in oracleName, "@you" or "ต่อคิว" 12, text 15, up to 720 wide.
  Your messages keep a right bubble tinted with the neutral `inset`.
- Queue strip above composer: "ตอบอยู่: A · ถัดไป: B, C" with a Stop that cancels the whole queue. @ picks who answers; a chip shows the chosen.

**Settings** (⌘, ; own window 760 x 560): left column 200 on `side` with search and rows 36 (General, Appearance, Notifications,
Connection, Shortcuts); right page title 17 and grouped cards (radius 12, padding 16). Language (ไทย / English), Light / Dark / Auto,
text size S / M / L, notification switches, server address with status dot.

**Command palette** (⌘K): sheet 560 x max 480, radius 12, 14% from the top, dim scrim 20%. Input 36 with magnifier and "esc" keycap.
Groups with 12 medium labels: Oracles, Topics, Groups, Fleet, Actions (new topic / group / task, toggle theme, sleep, settings).
Rows 32: face 20, name 14, about 13 text2. Selected row ink 8%. ⏎ opens, ⌘⏎ opens in a new window.

**Menu bar item** (`MenuBarExtra(.window)`): template glyph plus the count of waiting requests (no number at 0). Panel 340 wide,
max 440 high: inbox cards (compact), then "กำลังทำงาน" rows with step and clock, then "เปิด Oracle Chat" and Quit.

**Notifications.** Title = oracle name; body = the request in one or two lines; thread per chat; face as attachment image. Category
"approval": actions อนุญาต and ปฏิเสธ (destructive, text input for reason). Menus: "ตอบ" opens the chat unless 4 or fewer choices,
which become actions. Also: answer ready and failed, only when the app is not frontmost and the chat is not muted. Dock badge =
waiting requests.

## 11. Motion

| What | Time | Curve / form |
|---|---|---|
| Hover, press colour | 120 ms | ease-out; pressed rows and buttons scale 0.98 over 50 ms |
| New message | 180 ms | (0.22, 1, 0.36, 1), rise 6 and fade |
| Menu, popover | 200 ms | fade, scale from 0.96 |
| Side panel | 240 ms | slides at full width; the chat takes its new width at once (one rewrap) |
| Card settle, fold open | 180 ms | fade and height |
| Working ring | 1.2 s loop | linear rotation |
| Typing dots | 1.2 s loop | opacity, 150 ms stagger |

Stays still: sidebar order while the pointer is over it, faces at rest, header, composer position, text already streamed, all chrome
when a card appears. Nothing loops unless real work is running. Reduce Motion: fades only, ring becomes a static 3/4 arc.

## 12. Keyboard

| Keys | Action |
|---|---|
| ⌘K | Command palette |
| ⏎ / ⇧⏎ | Send or queue / new line (never send while Thai or other IME text is marked) |
| Esc | Close panel or popup; with nothing open, a second Esc within 1 s stops the running turn |
| ⌘. | Stop |
| ⌘1…⌘9 / ⌘⇧[ ] | Open nth oracle / previous, next |
| ⌃1…⌃9 | Switch team |
| ⌘T / ⌘⇧N / ⌘⌥N | New topic / new group / new task |
| ⌘N | New window |
| ⌘I / ⌘⇧I / ⌘⇧T | Needs you / Details / Tasks |
| ⌘F / ⌘L | Find in chat / focus composer |
| ⌘\ | Fold sidebar |
| ⌘⏎ / ⌘⌫ | Allow / Deny the focused card |
| 1…9, ↑↓, ⏎ | Choose in a focused menu card |
| ⌘R / ⌘⇧C | Reply to / copy the last answer |
| ⌘, / ⌘/ | Settings / shortcut list |

## 13. Ten rules for ease of use

1. Every working oracle's row shows a step and a clock; no row says only "working".
2. A waiting request is visible in the row, the Needs you count, and as a card; all three give the same answers.
3. At most one filled button per card, and it is the rightmost; Deny is leftmost, red text, never a filled red.
4. No more than five controls right of the header's name pill; no button bar anywhere.
5. Every line of chrome text is 12 pt or larger except keycaps; no Thai mark touches or is cut by the line above.
6. Selection is one neutral fill; accent blue appears only on focus, links, unread and the new-messages line.
7. Hover reveals never move anything, and each has a keyboard and context-menu route.
8. Every state has words as well as colour (needs you, failed, asleep, offline).
9. Empty screens are one line and at most one button.
10. Offline, typed text is kept and the reconnect strip is visible with a "try now" button.

## 14. Left out, and why

- Schedules and automations, agent browser or computer panel, app connections and marketplace, billing, plans, cloud places,
  storage view, voice calls and dictation button: not in our product.
- Full-text message search in the palette: not available; the palette searches names, and ⌘F searches the open chat.
- The arrow-shaped mascot, its faces and expressions, the crown badge, product names and copy: theirs. We use pictures or emoji.
- Extra skins and seasonal themes, Simple / Advanced modes: three variants already; one mode, light and dark.
- Geist fonts and 0.012em tracking: tracking harms Thai; system fonts read better on a Mac.
- Room feed of threads, person-to-person direct messages, pinned messages, reactions, forking, message editing: no server support
  or one user only.
- Dropping approval cards in favour of full access (their rule): our oracles ask, so approvals are first-class here.
- Lettered choices: we show numbers, because that is what the oracle's menu takes.
