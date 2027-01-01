# Apps in Oracle Desk: the one design of this wave

An oracle writes a small program, the person says yes once, and it is there: a tile that lives, a page of its own, tools for the other oracles. Five designs were drawn; this is what of them is
built now, and where they said different things, what was decided. The engine and its walls: [plan-plugins.md](plan-plugins.md). Where the two differ on what a plugin may say, this one is newer.

**In a sentence:** people are round, what they made is square; every app has one icon, stands in one list with our own pages, and when an oracle brings it something, its face carries it there.

| Word for the person | Thai | In the code |
|---|---|---|
| an app; the place where they all are is *Apps* | แอป | `Pack`, `Page.apps` |
| the mark on every tile and page, drawn by us: *Plugin · sun* | ปลั๊กอิน · sun | the id |
| Activate · Put away · Put back | เปิดใช้ · เก็บขึ้นชั้น · วางกลับ | the yes in One · `desk.place(id, false)` · `(id, true)` |
| Yours: every tile that is on | ของคุณ | `PluginTiles(isAll: true)` |
| Put on the first page · Take off the first page | วางไว้หน้าแรก · เอาออกจากหน้าแรก | `desk.putFirst`, `PackPlaces.first` |
| Keep in the bar · Take out of the bar | ปักไว้ที่แถบบน · เอาออกจากแถบบน | `desk.keepInBar`, `PackPlaces.kept` |
| On the shelf | บนชั้น | `Pack.isOnShelf` |

## Decided, where the drawings differ
1. **One press, one meaning.** A tile's own buttons and faces work; the rest of a tile opens its page, and without a page its card. No turning over. The menu (right click, long press) has everything else.
2. **`round` is a size, no place.** Every tile can be round; a plugin cannot ask for it. `places` are `tile`, `page` and `oracle` (a line in the menu of every oracle); what nobody knows is skipped and named by `check`.
3. **One order** for the bar, the tiles and Apps, on each device its own. No carrying yet: the order is that in which they came. Our own stand together, and each has its place from the beginning, Canvas, too.
4. **Nothing comes to the first page or into the bar by itself** (a bar that grows with every app gets too long). All apps live on one page, *Apps*, behind the nine dots. A tile stands on
   the first page, and one app in the bar, when the person puts it there with a press of his own. What an older version had placed by itself is forgotten: its word for it (`placed`) counts for the shelf alone, and `first` and `kept` begin empty.
   **Put away** takes tile and page together off this device. It stays on, and its tools go on working. *Switch off* is on the card, for the Mac.
5. **The switches on the card stand off at first** for what others made, and the button says what one press gives ("Activate, allow 1 of 2", "Activate, allow nothing"). For **ours** they stand on: one press, and
   whoever does not want it moves the switch, and the button says what it does without ("Activate without your notes"). What the person has allowed before is on already: when an app is switched on again, and
   on the next version of the same oracle. A yes that somebody else filled in is none.
6. **Oracle One counts versions**, not the file. `sample` is for the card alone; made-up numbers never stand on the page. Grey is made up or old, colour is true.
7. **Desk and Pins are no apps yet**, although drawn: there is nothing one could do with them before the screen is made of items. *+ New app* stands at the head of Apps; until the wish is built it brings the
   words that one takes to an oracle.
8. **One number for one word.** Beside the word *Apps* in the bar, and in the head of its page, stands how many wait for a yes, a first one or one for a newer version, and nothing else (`PackBar.asks`). A canvas that asks *Which one?* has its number at its own sign. *ปิด* only ever closes; switching off is *หยุดใช้*.
9. **On an iPad and a phone** no yes and no card: a small sheet says where ("Say yes on your Mac"). *Let it rest* works there, because it only takes away.

## The page, from top to bottom
Head (number, moods, bar) · At work · the list. Between the two last, on the first page alone, what the person has put there. **The first page** is the list as the person has chosen to group it, in the bar, with ⌘1 to ⌘4 or in Apps (`Desk.chosen`). At work is large there and one line on every other page: where one only walks past the other ways with the button for the thumb, and on Tasks (a card of the board is given to somebody by carrying it to its name there); on Canvas, in Apps and on the page of an app there is neither.
The head is as wide and as high on every page, and At work, too, also over a canvas or a board that takes the whole window: nothing in them moves when one goes from page to page.

### The bar
Four signs, with a hundred apps as with none (`PackBar`): **the list · Tasks · Canvas · the nine dots.** Computers, Teams, Sessions and Projects are one list, grouped in four ways, so they are one sign: it has the sign, the colour and the name of the way it is grouped now. From another page a press on it
goes back to the list as it was; while one is there it has an arrow, and a press opens a small menu with the four ways, each with its sign, its name and ⌘1 to ⌘4 (the right button brings the same from anywhere).
One app at most stands before the dots, when the person says *Keep in the bar* in its menu; the next one takes its place. The open one stands in its own colour, white on it; **the dots are white while Apps is open, or any page that has no sign of its own in the bar.** A number says how many wait
for the person, a blue dot over the sign that there is something new. The number at the dots: how many wait for a yes, and nothing else.
It is worked out once for all pages what fits beside the moods in two lines (`BarPlan`): at 760 the name of the list, and at all four where the moods leave room (in Thai, or when no computer is silent); from 900 on always all of them. The name of the list has the room of the longest of the four, and
the arrow its place, so nothing moves when one goes from page to page. Under 600 the bar has a **line of its own** under the moods and fills it. The colour moves to the open one in 0.18 s, without a spring: that would settle
for half a second and lay out the whole page in each frame. ⌘5 is Tasks, ⌘6 Canvas, ⌘7 the one that is kept, ⌘0 Apps, and ⌘K finds every oracle, page and app by its name. The moods stand 20 apart, not 26.

**The thumb** (the button at the lower left): a press goes to the next page, Computers, Teams, Sessions, Projects, Tasks, and round. That is a walk, and chooses nothing: at the other ways to group the list those at work are one line, and nothing that was put on the first page is in the way. Held 0.3 s: all of them, the apps, too, as icons (56) above it, over the blurred page; go there and let go, or let go and tap. The name stands above the finger. On a device the settings are among them, because their wheel stands at the top, where no thumb gets to.

### The tiles
Cells of at least 156 with 12 between, 168 high: 4 at 760, 6 at 1180 and 1440, 2 on a phone (`TileGrid`). At the right of the title stand the round ones (36, on a device 44).
**In Apps**, under *Yours* / *ของคุณ*, stands everything that is on, each in a cell, in as many rows as it takes; a canvas that asks *Which one?* before all others.
**On the first page** stands only what the person has put there by the menu (*Put on the first page* / *วางไว้หน้าแรก*: one goes there and sees it with its rim). Title *Apps*, and an arrow that folds. **One row**, until somebody makes a tile tall; then two.
What has no cell stands round in the line of the title; folded, all do. Beyond what fits in that line: "+3", which opens Apps. Size and order are the same in both places.

| Size | Cell | What stands in it (`PartsRoom`) |
|---|---|---|
| small · เล็ก | 1 x 1 | the first part; under a `big` one light one (chart 24 high, faces, ticks, its first buttons), under a `text` its first buttons |
| wide · กว้าง | 2 x 1 | the first at the left, the next ones at the right. `steps`, `rows`, `text` have all of it |
| tall · สูง | 1 x 2 | under each other, as many as fit |
| round · กลม | 36 | the first `big` or `ring`, else `steps`, a face, else its icon. "18.4" is 18, "6,480" is 6k |

**A tile:** box `T.well`, corner 20, inside 14. Head: icon and name, 13.5 semibold (the drawings; at 14.5 the ring has no room). Foot, 11.5: the mark, and at the right the face (16) of whoever fed it last, in a wide one with the minutes. A finger has 44 points everywhere.

| State | What stands there |
|---|---|
| fed just now | the face and "“Best hour today: 12:00”" in the place of the name, a rim all round in the ink of the tile, 4 s |
| old (`fresh` is over) | all grey, "since Fri 18:00" / "ตั้งแต่ ศ. 18:00" |
| nothing now | "Nothing now" / "ตอนนี้ไม่มีอะไร". It keeps its place |
| never fed | "Waits for its first number" / "รอข้อมูลแรก", "any oracle can bring it" / "oracle ตัวไหนส่งมาก็ได้". *What is left* says who alone can: "The status line of Claude Code brings it" / "status line ของ Claude Code เป็นคนส่งมา", *Copy the line* / *คัดลอกบรรทัด* |
| put here or activated a moment ago | a rim in the accent colour and "Here it is" / "อยู่ตรงนี้แล้ว" in the place of the name, 4 s; the same rim round its icon in Apps, and that page goes to where the tile stands. It does not move, so it is there with Reduce Motion, too |
| on the first page, and without a yes (it was taken out and came in again) | dashed, no box: the maker's face in orange, "River has finished it", *Look* / *ดู*, on a device "Say yes on your Mac" |
| on the first page, and switched off after its mistakes | "Switched off" / "ถูกหยุดใช้", why, *Look* |
| stopped | "Stopped" / "หยุดอยู่", why, *Try again* / *ลองอีกครั้ง* |

**Canvas among them** (`SlateItem`): the canvas of whoever asks, else of whoever put something last: small, wide (so it begins) or round. Its face and name stand where the others have icon and name, the pictures of its newest row are its parts, and under it lie the dots of a canvas.
A press on a picture brings it near, any other opens that canvas. Put away, it leaves the bar with its page, and put back it has the same rim. Its sign stands in the bar from the beginning; until something lies on a canvas its page says how to begin, and there is no tile.

**The marks** (`PartsMark`): `big` 46 points, 36 from six characters on, a `+` or `−` before `change` becomes an arrow. `ring` 94, in a tall tile 134, line 11, words inside. `chart`: bars with round corners, a line or squares; what comes after `now` is pale; words under
the first, `now` and the last. On a page its bars are 76 high, and no bar is wider than 48; a value of nothing is still a mark. `ticks`: strokes of 7, ten points apart, 18 high. `faces` with a ring in their ink; a press opens the oracle. `steps`: a way with circles of 22; small: the step it is at in large letters, and pieces of a bar. The older five look as before.
**The menu** (`PackMenu`), at a tile, an icon and a sign of the bar: Open · Size › Small Wide Tall Round · Put on the first page · Keep in the bar (one with a page) · About … · Put away. *เปิด · ขนาด › เล็ก กว้าง สูง กลม · วางไว้หน้าแรก · ปักไว้ที่แถบบน · เกี่ยวกับ… · เก็บขึ้นชั้น*

### The signature moment
A tool changed what a plugin keeps, and one sees its tile. The face of whoever called leaves its place under At work and goes to the tile's upper right corner (0.55 s; one that is not in that row comes up at the corner), the figures roll and rings and bars go to their
new length (0.4 s), the rim, the sentence for 4 s, then it fades (0.3 s). At its place in the row the face stays; nobody else moves. What rolls is what is another one than before: the plugin has no word for it.
At most once in ten seconds on the whole page, only for a tile on the screen, nothing in Low Power Mode (`PluginShelf.arrived` sees to it; the rest changes without motion). With Reduce Motion nothing flies and nothing
rolls: the new number is there at once, with the rim and the sentence. A minute that goes by moves nothing.

### Apps
The home of all of them. From the first visit on one sentence says what an app is and what to press, until its × is pressed (`PackPlaces.isTold`): "An app is a small card that an oracle made for you, like who is waiting for you. Press Activate and see it on this page. Right-click it to put it on
the first page." / "แอปคือการ์ดเล็กๆ ที่ oracle ทำไว้ให้ เช่น ใครรอคุณอยู่ กดเปิดใช้แล้วดูได้ที่หน้านี้ คลิกขวาถ้าอยากวางไว้หน้าแรก", on a device *Hold it* / *กดค้าง*.
From top to bottom: what waits, and what takes too much, one box for each · **Yours**, the living tiles · the icons, 72 (iPad 84, phone 60), six across at 760, nine at 1440, four on a phone · *On the shelf*, two beside each other from 600 on, each with its line and a button. While somebody looks for a word there
are icons and lines alone.

Head: "12 apps on your desk" / "แอปบนโต๊ะ", under it "1 waits for you" / "1 อันรอคุณ" or "nothing waits" / "ไม่มีอันไหนรอ". A field in the place of the moods: *Find an app* / *หาแอป*. At the right of the head *+ New app* / *แอปใหม่*, always: it brings
"Your oracles can make one for you" / "oracle ของคุณทำแอปให้ได้" to the top, with *Copy a request for an oracle* / *คัดลอกคำขอไปให้ oracle*. (Whoever has none of one's own finds that at the end of the page, too.)

| | Thai | English | Button |
|---|---|---|---|
| waits · newer | รอคุณเปิดใช้ · รุ่น 3 รอคุณ | waits for you · version 3 waits for you | เปิดใช้ / Activate · ดูรุ่น 3 / Look at version 3: both open the card |
| takes too much | กินแรงกว่าแอปอื่น 40 เท่า · วันนี้ Petkeeper เรียก 2,900 ครั้ง | Took 40 times as much as the others · Petkeeper called it 2,900 times today | ให้พัก / Let it rest |
| on the shelf | ของที่มากับแอป และที่ปิดอยู่ | what came with it, and what is off | เปิดใช้ / Activate · วางกลับ / Put back |
| nothing found | ไม่มี “ฝน” | No “rain” here | |

A press on an icon opens its page, without a page its card. `isFree` (came with the app, wants nothing): Activate is one press, no card, on a device, too; it is never off and only gets a place here.

**The icon** (`PackIcon`): a square, corner 0.27 of its size, `.continuous`; the sign white at 0.44, filled in two tones from 44 points on. Grey: on the shelf. Orange rim all round and `!`: waits; the same rim in its colour: a newer one waits. The maker's face at
the lower corner, 0.36, from 44 points on; a sheet when it came as a file, a question mark when nobody we know made it. Ours have none, and nothing else is without: no app may be called like one of our pages. A number: orange, at the upper corner.

### The page of an app
The head shows its `head` in the place of "38 sessions" (without one: icon and name, large), the moods stay; at the right, in the place of *New session*, icon 44, name with an arrow (the menu) and the mark. Under it `PartsPage`: a box for each `section` (`T.well`,
corner 20), halves beside each other from 600 on; a table with lines of 44, the first column strong, numbers at the right, a press on a title sorts here. Under 600 a table becomes rows, in the order the app gave, without titles: name, under it the others, a number and the button at the right.
Empty: "Waits for its first number. Any oracle can bring it" / "รอข้อมูลแรก oracle ตัวไหนส่งมาก็ได้".

**A page that draws itself** (Mac): an app may bring a `guest.swift` ([plan-guests.md](plan-guests.md)). It stands in the place of the parts, as wide as the page and 400 to 500 high, under the same head with icon, name and mark; one fades into the other. Its parts stand there
until it has drawn, and wherever it cannot: on a device, before macOS's switch (a line with *Show the switch*), and when it was stopped (a line that says why, *Try again*). The card says of it *Draws its page by itself*. `native/plugins/orbit` is the first; it does not come with the app.

## The card
Oracle One draws it, before the yes and after it: a floating panel (`.nonactivatingPanel`, no title bar), 560 wide, corner 28, at most as high as the screen less 80. It grows out of what was pressed (0.36 s) to the middle of Oracle Desk's window and goes back there
(0.30 s); Desk blurs its page while `PluginLooked.card` is said. If that does not feel like one movement: the panel fades in at its place in 0.15 s, which it does with Reduce Motion anyway. Without a place it stands in the middle of the screen.
- **Before:** "Oracle One", `×` · icon, name, its line, "It says it is from Kettle, 16:52 · Plugin bills, version 1" · tile and page in grey, "So it will look. These numbers are made up" / "หน้าตาจะเป็นแบบนี้ เลขยังสมมติ" · *It brings* / *มีอะไรมาบ้าง*: a page that
  opens from Apps, a tile in Apps, 2 tools for oracles · what it asks for, a switch each, or "It reaches nothing of yours" / "มันไม่แตะอะไรของคุณ" · *Every agent reads these words of it* / *agent ทุกตัวจะได้อ่านคำเหล่านี้* · *Take it out* / *เอาออก* · **Activate** / **เปิดใช้**.
- **After:** the same with true numbers, "as it is now" / "ตอนนี้เป็นแบบนี้"; *Version 2, since today 18:05* with *Back to 1* / *กลับไปรุ่น 1*; *Give it* / *ให้คนอื่น* as a file; *Switch off* / *หยุดใช้*, *Take it out*, *Open* / *เปิดดู*. Switched off it has *Back to 1*, too.
- **When it changes under one's eyes** (somebody switches it off, another version comes) it is drawn anew and takes no press for 1.5 s: other buttons stand in the same places then.
- **The yes** carries the hash the card was drawn from, takes no press in the first 0.6 s nor while the panel moves, and no key does it. Asked for over the socket, a card comes once in 2 s at most while Oracle Desk is in front, else once in 30 s and without
  taking the keys; and while one is up no other takes its place.
- **A version that waits** says in each row what the one in use may do, or *New in this version* / *ใหม่ในรุ่นนี้*, is drawn with what that one knows (when the same oracle made it), and says when the press empties what it keeps.
- `×`, Esc, or Oracle Desk's window moved or gone: "not now", nothing has changed. A line about what was done to it stays.
- Taken out: for ten seconds a line with *Undo* / *เอากลับ*, drawn by Oracle One.

## What a plugin may say (finished in the code, `api` stays 1)
```json
{ "places": ["tile", "page"], "size": "wide", "fresh": 7200, "colour": "gold", "sample": [ { "tool": "set", "input": { "kwh": 18.4 } } ] }
```
`size` small wide tall · `fresh` 60 to 2678400 s · `colour` gold green blue copper purple red teal olive pink slate, else by its id · `sample` up to 8 calls of its own tools. Ids nobody may take: `computers teams sessions works tasks canvas desk pins apps settings`, and those of what comes with the app.
A `tool` may add `"say"` (48 characters) and `"badge"` (0 to 99), a `press` a `"badge"`. A `view` of a tile gets `"size"`; that of a page may answer a `"head"` { value | since | until, unit, about, sub, ink }.

| Part | Fields | Limits |
|---|---|---|
| `big` | value, since or until; unit, about, change, good, ink | value 9, unit 6, others 28 |
| `ring` | all: value and of, or from and until; show, short, about, sub, ink | 1 or 2; show 6, short 10 |
| `chart` | look bars line squares; ink, low, top, now, line {value, ink}; all: value, about | 1 to 84; about 8 |
| `faces` | all: agent, ink, sub | 1 to 8, needs `agents` |
| `steps` | title, sub; all: title, state done now no next | 2 to 6; title 14 |
| `section` (page) | title, count or note, half | 12 |
| `table` (page) | columns, sort; all: icon, ink, cells, button. A cell: words, a number, or { value, since or until; ink } | 2 to 6 columns, 200 lines |

Beside `view` the answer for a page that draws itself holds `guest` (any JSON, all that it is handed) and `presses` (up to 20 names that it may say with a value of its own); 64 KB together.
A text gives way down to two lines before the buttons after it are left out. A tile has up to 12 parts, a page 40. What does not fit is left out and named by `check` and `try`; `check` also says what has no room in which size (`no_room`) and what to think of (`careful`).

## Between the apps
- `look` is the one question for everything on the screen: which views, with the sums of what one has; the answer brings only what is another one (`PluginLooked`). On the Mac every 2 s, on a device when the line says a new number (`DoorNews.apps`) and once a minute; calm (Low Power Mode): five.
- One of ours before its yes answers `look` with its sample (made-up oracles, nothing of the person's), for an Oracle Desk of before 30 Dec 2026, which showed it; who asks knows it by `state` *off*. A place or a size in `wants` that is not known is skipped.
- While a card stands there Oracle Desk asks four times a second how that goes, and for the tiles every 2 s as always. `rev` counts for nothing in the sum of the list.
- `PluginShown` is read kindly and says for each: state, version, next, badge, colour, maker, size, fresh, fed (by, at, say), wants, tools, stopped, heavy, isOurs. `card` opens the card and can do nothing else.
- On the Mac `look` also says whose card is up (`card`) and, for a moment, whose page was asked for on it (`go`: "Open"). Neither goes through the door. `PluginShown.file`: it came as a file, and who that says made it.
- Ours are never off, so *Let it rest* on one that `isFree` is *Put away* (`desk.place(id, false)`): Oracle One refuses `off` for it. One of ours that wants something is `off`, not `waits`, until its yes.
- **Older ones go on:** the Oracle Desk of today asks nothing. A Lab from before asks `tiles` and `view`, and gets them as before. An Oracle One from before does not know `look`: the shelf then asks it `tiles` and `view`. An older Mac says 404 at the door: only our five pages.
- A file is `bills-2.desk` (`PackFile`): `desk plugin pack ID|FOLDER [FILE|-]`, `desk plugin add FOLDER|FILE|-`. What it knows and what it was allowed never go along.

## What comes with the app
`ready-words` *Ready words* / *คำพร้อมส่ง* (free) and `remind-me` *Remind me* / *เตือนให้ดู* (remind) stand in the menu of every oracle ([plan-plugins.md](plan-plugins.md), *In the menu of an oracle*). `bud` *Bud* / *แตกหน่อ* (oracle) and `bring` *Bring* / *พามาที่นี่* (agents, oracle) stand there, too, after a yes. `plan-left` *What is left* / *โควตาที่เหลือ* (free): two rings. `who-waits` *Waits longest* / *รอนานสุด* (agents). `deploys` *On its way* / *ปล่อยงาน* (free, tile and page). `one-thing` *One thing* / *ทีละเรื่อง* (tasks). `sun` *Sun on the roof* / *แดดบนหลังคา* stays an example.
**one-thing** is good for something with nothing allowed: 25 minutes for one thing. So it is on from the first start, allowed nothing (`Plugin.ready`), which is as safe as one that wants nothing; the notes it gets by the switch on its card.

**plan-left** is fed by the status line of Claude Code. Its documentation of 29 Dec 2026 (code.claude.com/docs/en/statusline): `rate_limits.five_hour` and `.seven_day`, each with `used_percentage` (0 to 100, *used*, so left is 100 less it) and `resets_at` (seconds since 1970).
They come only for claude.ai plans, after the first answer of a session; either may be missing, and one goes when its time is over. So its tool `set` takes just that object, both fields optional, and the line for the script, with its input in `$input` (the tile and the card copy it: `PlanLine.swift`).
A `resets_at` more than eight days ahead (for the five hours six hours) is not taken, and one that was kept before counts for nothing: so a wrong one never blocks a true one.
```bash
l="$(jq -c '.rate_limits // {} | {five_hour, seven_day} | with_entries(select(.value))' <<< "$input")"; f="$TMPDIR/plan-left-$(jq -r '.session_id // "x"' <<< "$input")"; [ "$l" = "{}" ] || [ "$l" = "$(cat "$f" 2> /dev/null)" ] || { echo "$l" > "$f"; { desk plugin call plan-left set "$l" || { sleep 60; : > "$f"; }; } > /dev/null 2>&1 & }
```

## Where it stands in the code
| | |
|---|---|
| the tiles | `OracleKit/PartsTile.swift` `PartsMarks.swift` `PartsView.swift`, `OracleCore/Plugins/PartsRoom.swift`, `OracleDesk/Plugins.swift` `Flight.swift`; a try in a terminal: `PluginHelp.swift` `PluginMade.swift` `PluginWords.swift` |
| the bar, Apps, a page | `OracleKit/PackIcon.swift` `PartsPage.swift`, `OracleDesk/Bar.swift` `Apps.swift` `PackPage.swift` `ThumbGrid.swift` `Idea.swift` |
| Canvas ([design-desk.md](../native/docs/design-desk.md#canvas)) | `OracleCore/Slate/*`, `OracleKit/SlateView.swift` `SlateNear.swift` `Touch/TouchNear.swift`, `OracleDesk/Slate*.swift` |
| the card, the host | `OracleOne/PluginCard.swift` `PluginCardView.swift` `PluginRows.swift`, `OracleRun/*`, `OracleCore/Plugins/PackFile.swift` |
| a page that draws itself | `OracleCore/Plugins/PluginGuest.swift`, `OracleGuest/*`, `OracleDesk/Guests.swift` `GuestWords.swift` `GuestHelp.swift`, `OracleOne/GuestPart.swift` |
| what all of them share | `OracleDesk/Packs.swift` (what there is, in which order) `Shelf.swift` (what is asked for) `ShelfWay.swift` (how), `OracleCore/Plugins/*`; to a device: `OracleCore/Door/Door.swift` `Reach/FarReach.swift` |
| proved by | `scripts/plugins.sh` (with `parts.sh`, `host.sh`, `walls.sh`, `ours.sh`, `tiles.sh`, `door.sh`), `scripts/apps.sh`, `scripts/canvas.sh` and `scripts/guests.sh` |

## Not in this wave
The screen made of items, carrying, tiles at the sides, sets for the screen (they get a field of their own in `PackPlaces`) · the wish and changing by saying so · tiles in a chat, or on a canvas · giving to another computer by a press · a Mac app as a package · a shop, kinds, stars.

## Battery
Low Power Mode: a view is asked every five minutes at most, also when an oracle it sees has changed. What a plugin was not granted is not even made for it, and the names of the oracles are calculated once. Not on the screen: not asked for, not drawn (`shelved`). At rest nothing moves, and the only clock is that of the minute, where a time is counted. Motion once, up to 0.6 s. An icon and the bar never ask for a view, and the tiles of Apps only while that page is open.
