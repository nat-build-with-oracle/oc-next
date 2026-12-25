# Oracle Chat, variant "Grok": the quiet three-pane messenger

All numbers are points. `REF/` is our own earlier SwiftUI prototype (MIT), written by us from scratch.
"**BTR**" = better than the reference. UI strings are written Thai / English.

## 1. The feel in five lines

1. Near-black, flat and very quiet: three panes split by 1 pt lines, no gradients, no cards around panes.
2. It reads like a messenger: faces on the left, one conversation in the middle, facts on the right.
3. Soft shapes against that quiet: 12 pt selected rows, 22 pt bubbles, one big capsule composer. Colour comes from the faces.
4. Easy because there is one place to type, one row per oracle, and the right pane leaves first when space runs out.
5. **BTR:** under the chat there is only the composer. No model picker, recipient list or help paragraphs.

## 2. Window

```text
default 1280 x 880                       min 760 x 600 (inspector hidden)
+--------- 280 ----------+|+---------------- flex >= 424 -----------------+|+------ 320 ------+
| (o o o)           [+]  ||| (face) Name  .state          [find][...][i]  |||            [x]  | 52
| [ search, h38 r10 ]    ||+----------------------------------------------+||  face 64, name  |
| rows h70, r12          |||        lane max 720, centred, pad 22         |||  cards r10      |
|                        |||  [bubble r22]                                |||  pad 19         |
| Tasks row h44          |||                              [own bubble]    |||                 |
| connection + gear h36  |||  ( +  message.................       (^) )   |||                 |
+------------------------+|+----------------------------------------------+|+-----------------+
```

| Pane | min | ideal | max |
|---|---|---|---|
| List | 240 | 280 | 400 |
| Chat | 424 | flex | no limit (content lane stops at 720) |
| Inspector | 280 | 320 | 440 |

- Collapse order: inspector first, automatically, when width < list + inspector + 426 (1026 at ideal widths). Auto-collapse does not overwrite the user's saved choice. Then the list narrows to `max(240, width - 425)`. The list only hides by command.
- Take `REF/WorkspaceLayout.swift` (the arithmetic) and `PaneDivider` in `REF/WorkspaceView.swift` (1 pt line, 7 pt drag zone, accessibility adjust).
- Title bar: hidden, content runs under it (`.windowStyle(.hiddenTitleBar)`, `ignoresSafeArea`; the reference's AppKit setup in `REF/NativeShellApp.swift` also works: `fullSizeContentView`, transparent title bar, separator none). No toolbar, no title-bar separator. System traffic lights sit over the list's 52 pt top strip; keep its left 80 pt empty. All three pane headers are exactly 52 high and draggable.
- Use a plain `HStack` of three views. Not `NavigationSplitView`, not `.toolbar`: on macOS 26 they add floating glass, which breaks this look.
- Materials: opaque fills only. No vibrancy, no Liquid Glass. Shadows only on floating menus, palette and popovers (black 30% dark / 16% light, radius 12, y 5).
- Radii: row 12, search 10, card inside a pane 10, approval card 16, popover 17, bubble 22, composer 27, chips and pills full.
- Secondary windows (chat in its own window): chat column plus optional inspector, no list, min 480 x 480.

## 3. Colour tokens

Extend the adaptive `NSColor` helper in `REF/Theme.swift`. Dark / Light / Auto; default Auto.

| Token | Dark | Light | Use |
|---|---|---|---|
| page | #070707 | #FAFAFA | chat and inspector ground |
| side | #111111 | #F1F2F4 | list |
| raised | #1C1C1C | #FFFFFF | cards, palette, popovers, sheets; 1 pt `line` border in light |
| hover | #1F1F1F | #E6E7EA | row, button hover |
| selected | #353535 | #D8DADF | selected row |
| line | #292929 | #CDD0D5 | dividers, card border |
| strong line | #3D3D3D | #B9BDC4 | composer border, focused field |
| text | #F3F3F3 | #1B1C1E | |
| second text | #ABABAB | #5C6066 | previews, labels |
| third text | #8A8A8A | #666B71 | section titles, hints; never on `selected` (use second) |
| accent | #3295F6 | #0068D9 | focus ring, primary button, new line |
| link in bubble | #5AAEFF | #005BBF | Markdown links |
| own bubble | #4A4A4A | #D9E8FC | |
| own bubble text | #FFFFFF | #1B1C1E | |
| oracle bubble | #262626 | #E8E9EB | |
| composer | #2D2D2D | #E7E8EA | |
| code block | #101010 | #FFFFFF | also inline code ground; table grid uses `line` |
| needs you | #FF9F0A | #924600 | ring, text, card edge. Text on a solid fill: #111111 / #FFFFFF |
| danger | #FF6B63 | #B3261E | failed, Deny label |
| success | #35C27A | #17703F | done, connected |
| unread badge | #F3F3F3 fill, #111111 text | #1B1C1E fill, #FFFFFF text | **BTR**: reference badge is nearly invisible grey |

**Oracle colour** (one hex per oracle). It is used in exactly four places:

1. Face fill, when there is no picture: the raw colour, with the emoji on top.
2. Speaker name in rooms.
3. The 3 pt bar of a reply quote.
4. The dot of the working line.

For 2 to 4 derive `ink`: start from the raw colour; while WCAG contrast against `oracle bubble` is under 4.5, mix 8% more white (dark) or black (light) in sRGB. Cache per colour and appearance. Never tint bubbles, rows, headers or the window with it. No oracle colour: use #777777.

## 4. Type, spacing, radii

System font (SF Pro; Thai falls back to the system Thai face). Ship no fonts. Text size setting: Small -1, Normal 0, Large +2 on every role.

| Role | Size / weight | Line box EN | Line box TH |
|---|---|---|---|
| Empty-state title | 21 medium | 26 | 32 |
| Sheet title | 18 semibold | 23 | 28 |
| Header name, list name | 16 medium (semibold when unread) | 20 | 24 |
| Message, composer | 15.5 regular | 22 | 26 |
| List preview, card body | 14 regular | 19 | 22 |
| Buttons, inspector rows | 13 regular / medium | 17 | 21 |
| Time, status, chips | 12 regular, digits monospaced | 16 | 19 |
| Section title, badge | 11 semibold | 14 | 18 |
| Code | 13 SF Mono | 19 | 22 |

- Pick the line box by the text's content (any scalar in U+0E00 to U+0E7F means TH), not by the interface language. Set it with line spacing or line height on each `Text` and on the composer's paragraph style.
- Never clip or fix the height of a Thai text container: rows use `minHeight`. Markdown headings in bubbles: H1 19, H2 17, H3 15.5, all semibold.
- Text styles are fixed point sizes above, not Dynamic Type styles.
- Spacing scale: 2, 4, 6, 8, 10, 12, 16, 19, 22, 32. Radii scale: 6 (inline code, small tags), 10, 12, 16, 17, 22, 27, full.
- Icons: SF Symbols, 17 regular, in 32 x 32 hit areas, second-text colour.

## 5. The list

**Row (70 high min):** list inset 13 | row padding 9 | face 42 | gap 10 | two lines, 4 apart. Rows are 4 apart, radius 12.
- Line 1: name (16, one line), muted glyph `bell.slash` 11, spacer, pin glyph on pinned rows, time (12, second).
- Line 2: preview (14, second, one line), spacer, unread badge (11 semibold, padding 6 x 2, min width 18, cap "99+").
- No last message: preview shows the oracle's "about" line.
- Face: circle, 42. Picture cropped to fill, or emoji at 22 on the oracle colour. No drawn eyes or mascot shapes.

**State**, shown on the face (10 pt dot at bottom-right, 2 pt ring in `side` colour) and line 2:

| State | Face | Line 2 |
|---|---|---|
| needs you | 2 pt `needs you` ring, gap 2 | "รอคุณอนุญาต / Waiting for you" + tool name, in `needs you` |
| failed | `danger` dot | "ล้มเหลว / Failed: reason", in `danger` |
| working | oracle-ink dot, pulsing | current step (truncate tail) and clock `0:42` right-aligned |
| awake | `success` dot | preview |
| asleep | no dot, face at 55% opacity | preview (tooltip: "พิมพ์เพื่อปลุก / Type to wake") |

**Needs-you row (BTR):** grows to about 108 and gains a button line: "อนุญาต / Allow" (solid `needs you`) and "ดู / Open". For a numbered menu: one button "ตอบ / Answer" opening a popover with the menu card of section 8. Allow here approves once only. Its tooltip shows the full command.

**Sections, in order** (title 11 semibold third text, 24 high; titles only when two or more sections show):
1. "รอคุณ / Needs you": every waiting row, oldest first. A row moves here and returns when answered.
2. "ปักหมุด / Pinned": manual order, drag to reorder.
3. "แชท / Chats": oracles and rooms with no team, newest first. Room face: two member faces of 28, overlapped, inside 42.
4. One section per team: disclosure chevron, team name, unread total when closed. Its oracles and rooms use normal rows. An oracle appears once (pinned beats team).
5. "Fleet" plus count, closed by default. Rows 44 high: 24 face, session name 14, state dot, folder 12 third. Sessions already shown as a contact are omitted.

**Topics** nest under their oracle: a chevron at the row's left edge appears if any exist. Topic rows 34 high, indented 52, name 14, badge. A closed chevron shows the sum of topic unread on the parent. There is no deeper level.

**Header strip:** `+` button (32) at right: menu New chat, New topic, New group, New task. Below it the search field (38 high, radius 10, 13 inset, `magnifyingglass`, clear button). It filters names, about lines and last previews. It does not claim to search history.
**Hover:** row fill `hover`; time is replaced by two 24 pt buttons: pin, and `ellipsis` (context menu). Height does not change.
**Context menu:** Open in new window, New topic, New task, Pin / Unpin, Mute / Unmute, Mark read, Edit name and look, Keep awake, Sleep, Copy name. No destructive item next to a common one; delete is last after a divider.
**Freeze order** while the pointer is inside the list, so a row never moves under a click (**BTR**). A newly waiting row still gets its ring and buttons at once, in place; it moves to the Needs you section when the pointer leaves.
**Empty:** "ยังไม่มี oracle / No oracles yet" with one button. Empty search: "ไม่พบ / No matches" plus "ล้างการค้นหา / Clear".
**Footer:** "งาน / Tasks" row (44, `checklist`, open count), then a 36 line: 6 pt dot, "เชื่อมต่อแล้ว / Connected", gear at right.

## 6. The chat

**Header (52, padding 18, 1 pt line below):** face 26, name 16 medium, then 12 second state: "กำลังทำงาน 0:42", "หลับ · พิมพ์เพื่อปลุก". A topic shows "Name / topic". Right: find `magnifyingglass`, menu `ellipsis` (topics, new window, keep awake, sleep), `sidebar.right`. Clicking name or face opens the inspector.

**Lane:** max 720, centred, side padding 22 (**BTR**: the reference stretches with the window). Top 16, bottom 12.

**Bubbles** both sides, padding 15 x 11, radius 22, no tails, no border.
- Own: trailing, max 520. Oracle: leading, hugs content, max 600; with code or a table it may take the full lane.
- Code: `code block` fill, radius 10, padding 12, language label and copy button in a 24 top row, horizontal scroll inside the block only. Table: 1 pt `line` grid, cells 8 x 6, header semibold, scrolls inside the block. Images: radius 12, max 420 x 320, click opens Quick Look.
- Grouping: consecutive messages of one speaker are 4 apart; speaker change 18 apart. In one-to-one chats show no name or face on messages (the header has them).

**Time and day lines:** centred, 12 second, 16 above and below. Draw one only where the data has a real time and the gap exceeds 15 minutes or the day changes: "วันนี้ 14:50", "25 ธ.ค." Use the Gregorian year when a year is needed, never "BE" mixed into an English date. Old messages without times get no line and no placeholder.

**Message actions (BTR: not always visible):** on hover a 26 high capsule (`raised`, 1 pt line) appears over the bubble's top trailing corner: Reply, Copy. Also in the context menu. It takes no layout space.

**Folded steps:** above the answer bubble, one 24 high line, 12 second: `chevron.right` "ทำงาน 29 วิ · 6 ขั้น / Worked 29 s, 6 steps". Open state: chevron down, a list indented 14 with a 1 pt left line; each step 13 with a symbol (thought, read, edit, run, web), one-line summary, failed ones `danger`. Clicking a step shows its input and output in a code block, max 200 high, scrollable. Closed by default, stays as the user left it.

**Working line:** under the last content, 28 high: 8 pt oracle-ink dot (pulsing), current step 13 second, clock, and a "หยุด / Stop" capsule. It is the only spinner-like thing on screen.
**Live answer:** a normal oracle bubble that grows; 2 x 16 caret block at the end. Steps stream as a single folded line whose text is the current step.
**To-do plan:** a `raised` card above the working line, radius 12, padding 12. Closed: "แผน 2/5 · current item". Open: rows 24 with `checkmark.circle.fill` (success), `circle.dotted` (current), `circle`. When the run ends it folds into the steps of that answer.

**Attachments in a sent message:** images as 96 thumbnails, 6 apart; files as chips 48 high, radius 10: `doc` glyph, name 12 medium, size 10. They sit inside the bubble above the text.
**Reply quote:** above the bubble, max 520: radius 10, 3 pt bar in oracle ink (own messages: accent), sender 11 semibold, 2 lines of excerpt 12 second. Click scrolls to the original and flashes it once. Reuse `REF/ReplyPreviewView.swift`, changing the bar colour.
**New messages line:** 1 pt accent rule with "ข้อความใหม่ / New" 11 semibold centred on it. Set when the chat opens; stays until you leave. A chat marks read only when the window is key and the bottom is visible (see `docs/UNREAD-CONVERSATIONS.md` in the reference).
**Jump to latest:** shows when more than 50 above the bottom: capsule, `selected` fill, `arrow.down` + count of new, centred 8 above the composer. While scrolled up, streaming must not move the view.
**Older:** reaching the top loads automatically with a 16 spinner and keeps the scroll position (**BTR**: no button).
**Find in chat (Cmd-F):** 40 high bar under the header: field, "3 / 12", up, down, close. Searches loaded messages and says so: "ค้นในข้อความที่โหลดแล้ว".
**Empty chat:** centred: face 62, name 21 medium, about line 14 second (max 340). Asleep adds "พิมพ์เพื่อปลุก". No setup text.
**Drop:** dragging files over the chat draws a 2 pt dashed accent inset (radius 16) with "วางเพื่อแนบ / Drop to attach".

## 7. Composer

```text
        ( (+)33   message text ...........................   (^)33 )     radius 27
```

- Aligned to the lane (max 720), margins 22 sides, 20 bottom. Padding 9 x 7, gap 10, buttons bottom-aligned. Fill `composer`, 1 pt `strong line`.
- Height 50 at one line. Text grows 36 to 160, then scrolls inside (reference caps at 130; raise it).
- Left `+` (33 circle, 8% contrast fill): file picker. Right: 33 circle, `arrow.up` 17 semibold, solid white on dark / near-black on light; at 30% opacity when empty.
- Take `REF/NativeComposer.swift` (NSTextView, IME guard, Return / Shift-Return, undo). Add: paste and drop of images and files, Thai paragraph line height, placeholder aligned to the first baseline.

| State | What shows |
|---|---|
| idle, empty | placeholder "พิมพ์ถึง {name}" / "Message {name}"; asleep: "พิมพ์เพื่อปลุก {name}" |
| typing | send button solid |
| busy, empty | right button becomes Stop (`stop.fill`, same circle) |
| busy, typing | send stays send (queues); Stop remains on the working line |
| offline | 28 line above: `wifi.slash` "ต่อเซิร์ฟเวอร์ไม่ได้ · กำลังลองใหม่ใน 5 วิ" + "ลองเลย"; field stays editable, send disabled, draft kept |
| waiting line | queued rows stacked above the capsule |
| replying | quote strip with close button above the capsule |
| attachments | 64 thumbnails or file chips in a row above the text, inside the capsule (radius becomes 22), each with a remove button |

- **Queued row:** 32 high, `raised`, radius 10, "รอคิว 1" 11 third, text 13 one line, edit and delete buttons. Edit puts it back in the field and removes it from the queue. Max 4 rows visible, then scroll.
- Hints: none as text. Only the placeholder and button tooltips with shortcuts.
- Model picker: **not here**. It lives in the inspector's Model row and in Cmd-K. Drafts are per chat and topic.
- Room `@`: typing `@` opens a popover above the caret (section 10).

## 8. Cards

Cards sit in the lane at the point where the oracle stopped, max 560, `raised`, radius 16, padding 16, 1 pt border. Buttons 30 high, capsule, 13 medium, 8 apart. While a card waits and is scrolled off screen, a 32 high `needs you` bar above the composer says "รอคุณอยู่ / Waiting for you" and jumps to it.

**Approval** (border `needs you`; `hand.raised` icon):
```text
(icon) ขออนุญาตใช้ Bash / Wants to run Bash                    14 semibold
one-line description, 13 second
| exact command or file path, mono 13, max 6 lines, "show all" |
[ปฏิเสธ…]                         [อนุญาตในแชทนี้]  [อนุญาต]
```
Left: Deny (danger label, plain). Right: Allow for this chat (bordered), then Allow (solid `needs you`, rightmost, Cmd-Return). Deny turns the bottom row into a field "เหตุผล (ไม่บังคับ) / Reason (optional)" with "ยกเลิก" and "ปฏิเสธ". Plain Return never approves. After answering, the card folds to one 24 line: "อนุญาตแล้ว · Bash" or "ปฏิเสธ: reason".

**Menu with choices** (border `needs you`): question 14 semibold; then full-width rows, min 36, radius 10, a 20 pt number square, label 14, optional detail 12 second. Click or key 1 to 9 (when the composer is empty) answers. The chosen row gets a check, then the card folds to "เลือก: label". A free-text choice opens a field in that row.

**Failure** (border `danger` 50%): `exclamationmark.triangle`, title "ทำไม่สำเร็จ / That failed", cause in plain words 13, raw error folded under "รายละเอียด". Buttons, right: the one fix that applies, primary ("ลองอีกครั้ง", "ปลุก", "เริ่มเซสชันใหม่"), and "คัดลอก" plain. Partial answer text stays above the card.

**Limit** (border `line`): `hourglass`, "ถึงลิมิตแล้ว / Usage limit reached", "กลับมาใช้ได้ 18:00 (อีก 2 ชม. 14 นาที)" 16 medium with live countdown. Buttons: "แจ้งเตือนเมื่อพร้อม / Notify me" primary. Messages typed now join the waiting line and the card says so.

## 9. Signature views

**A. The roster** (section 5). Faces with state on them; the whole fleet's attention readable without opening anything. Reached: always visible; Cmd-1…9.

**B. The quiet conversation** (sections 6 and 7). Two bubble tones, one capsule, nothing else under the chat.

**C. The "To:" picker** replaces the chat pane (list stays). Reached: `+`, Cmd-N.
- 52 header: "ถึง: / To:" then a field with focus; `x` at right (Esc).
- Below: floating panel, max 660, radius 17, `raised`, shadow, padding 8. Rows 49, radius 9, 28 face or glyph, name 14 medium, right hint 12 third.
- Order: "หัวข้อใหม่กับ {current}", "ห้องใหม่ / New group", oracles, Fleet sessions (hint: folder). Arrows move, Return opens.
- Group mode: picked oracles become capsules in the header; footer button "สร้างห้อง (3)". Needs 2 or more; room name is optional.
- **BTR:** arrow keys, Thai-aware matching and "no match" text; the list scrolls inside the panel.

**D. The side panel "Now"**: where the reference shows a screen preview and recurring jobs, show live work (section 10). Reached: header button, Opt-Cmd-I, click on the header name.

## 10. Panels and other surfaces

**Inspector** (page fill, padding 19, scrolls; 52 header with close only). Top to bottom:
1. Face 64 centred, name 18, about 13 second, "แก้ไข / Edit" capsule.
2. "ตอนนี้ / Now" card (radius 10, `side` fill, min 120): state, current step, clock, plan progress; idle shows "ว่าง" and last activity; waiting shows the same Allow and Deny buttons.
3. Rows 32, label second left, value right: Model (a menu only if the server lists choices, else text), Context (percent + 4 bar; bar in second text, `danger` above 90%), Limit (percent, reset time), Folder (click: Finder; middle truncation), Branch, Health (dot + word).
4. "งาน / Tasks" with `+`: up to 5 rows.
5. Toggle "ตื่นตลอด / Keep awake", button "ให้หลับ / Sleep" (confirm only if working).
For a room: member list with faces and state, add and remove.

**Tasks** (footer row or Cmd-Shift-K) replaces the chat pane: header with filter segments ทั้งหมด / รอทำ / กำลังทำ / เสร็จ / ล้มเหลว and "งานใหม่". Grouped list, not a board: rows 56: status glyph, title 14, oracle face 20 and name, age. Selecting expands: result (Markdown), "เปิดแชท / Open chat", retry if failed. New task sheet: 480 wide: oracle menu, title, details, "มอบงาน".

**Group chat:** header shows stacked faces 22, name, member count. Each oracle message has a 26 face at left and its name 11 semibold in oracle ink above the first of a group; bubbles stay neutral. `@` popover: 240 wide, rows 36, arrows and Tab or Return insert `@Name` in accent. **BTR:** no visible IDs or braces; keep identity in the draft model. Above the composer, only when names are present, one 20 line: "จะตอบตามลำดับ: A → B". With no `@`, hide the line: the server decides who answers, so the UI promises nothing. Waiting members show as a 12 second line "ถัดไป: B".

**Settings** (`Settings` scene, 520 wide, tabs): General (language ไทย / English, applies at once), Look (Auto / Light / Dark, text size with a live sample bubble), Notifications (needs you, finished, failed; sound; respect mute), Server (address, state, reconnect). Changes apply immediately (**BTR**: no Save button).

**Command palette (Cmd-K):** floating over the window, 640 x max 420, top 96, radius 17, `raised`. Field 49 high, rows 40 as in view C with a shortcut hint at right. Groups: Needs you, Chats and topics, Fleet, Actions (new topic, group, task; model; sleep; settings). Esc closes and restores focus.

**Menu bar item:** glyph `bubble.left.and.bubble.right`, plus count of waiting requests (no number at 0). Window style popover 340 wide: each request as a compact card (face, name, command 2 lines, Deny, Allow; menus show numbered rows), then working oracles with clocks, then "เปิด Oracle Chat". Empty: "ไม่มีอะไรรออยู่". Dock badge shows the same count.

**Notifications:** title = oracle name, body = tool and first line of command, thread id = chat, face as attachment. Actions: "อนุญาต" (requires authentication), "ปฏิเสธ" (text input for reason). Menus: up to 4 choice actions, else click to open. None for the chat that is frontmost and visible, or for muted chats except needs-you.

**Offline:** besides the composer line, the footer dot turns `danger` and says "ออฟไลน์ · ลองใหม่"; cached chats stay readable; Allow buttons disable.

## 11. Motion

| What | Motion |
|---|---|
| hover, selected fill | 0.10 s ease-out |
| popover, palette, menu | opacity + scale 0.98 to 1, 0.14 s ease-out; out 0.10 s |
| inspector, list show / hide | width, 0.22 s ease-in-out |
| step and plan fold | height + chevron, 0.18 s ease-in-out |
| new message | opacity + 6 up, 0.18 s ease-out |
| card folding to its result line | 0.20 s ease-in-out |
| working dot | opacity 1 to 0.35 to 1, 1.2 s loop |
| jump to latest | scroll 0.25 s ease-out; further than 2 screens: no animation |

Must stay still: faces, streamed text (no per-word fade), list order under the pointer, composer position, scroll position while the user reads above. Reduce Motion: opacity only, no scale or pulse.

## 12. Keyboard

| Keys | Action |
|---|---|
| Cmd-K | command palette |
| Cmd-N / Cmd-Shift-N | "To:" picker / new group |
| Cmd-T / Cmd-Shift-T | new topic / new task |
| Cmd-Shift-K | Tasks |
| Cmd-1…9 | nth row of the list |
| Opt-Cmd-Up / Down | previous / next chat |
| Cmd-J | next chat that needs you |
| Cmd-F | find in chat |
| Return / Shift-Return | send / new line (never send while IME text is marked) |
| Up, in empty composer | edit last queued message |
| Cmd-. | Stop |
| Cmd-Return / Cmd-Shift-Return | Allow / Allow for this chat |
| Cmd-Shift-D | Deny, focus the reason field |
| 1…9, empty composer | answer the menu |
| Cmd-Down | jump to latest |
| Ctrl-Cmd-S / Opt-Cmd-I | list / inspector |
| Cmd-Shift-O | open chat in new window |
| Cmd-+ / Cmd-- / Cmd-0 | text size |
| Cmd-, | settings |
| Esc | close the top layer: popover, palette, find, reply quote, picker |

Every shortcut also has a menu bar command.

## 13. Ten rules for ease of use (check on a screenshot)

1. Below the last message there is only: card bar, queue, quote, mention line, composer. In the idle state, only the composer.
2. A waiting request is visible in the list without scrolling, and has a button right there.
3. Orange means "you must act" and nothing else. Red means failed. White badge means unread.
4. Every list row shows face, name, one line of preview, and at most one badge.
5. A working oracle shows what it is doing and for how long, in the row and in the chat.
6. The chat column is never narrower than 424 and text never wider than 720.
7. No Thai vowel or tone mark is clipped at Small, Normal or Large.
8. Both Thai and English fit: no truncated button label at 760 width.
9. No internal ids, URLs of the server, or protocol words appear in the chat.
10. Every empty or broken state says what happened in one line and has at most one primary button.

## 14. Left out, and why

- Screen or computer preview, "teach" button, recurring jobs: we have no such feature; no fake panels.
- Marketplace and account row in the footer: not offered; the footer holds Tasks and connection.
- Provider picker, "reply as" list, destination and help text above the composer: clutter. Model is in the inspector and `@` picks who.
- Send-confirmation sheets: our server is local; approval happens per tool call.
- Microphone, share icon, reactions: no voice, export or reaction feature.
- Mascot eyes and blob shapes: our faces are the oracles' own pictures and emoji.
- Always-visible Reply and Copy text under each bubble: noise; moved to hover and context menu.

**Build order:** tokens and layout, list, transcript and composer, cards, picker, inspector, tasks, menu bar and notifications.
