# Why a calm page made an iPad hot

What moves for ever costs outside of the app, where its own meter does not look. Code: `native/Sources/OracleKit/Rings.swift`, `Calm.swift`, `Touch/TouchMotion.swift`.

```
╔══════════════════════════════════════════════════════════════════════════════════╗
║ WHY A CALM PAGE MADE AN IPAD HOT                     iPad Pro M1 · 31 Dec 2026   ║
║ app 1-3 % of a core  ·  screen system 7-25 %  ·  3,000 wake-ups in 9 s           ║
╚══════════════════════════════════════════════════════════════════════════════════╝

 1 ─ ONE SMALL THING MOVES, AND EVERYTHING BELOW IT WORKS

   Oracle Desk                                1-3 %. It only said once: "turn this".
   ┌──────────┐  ┌──────────┐                 our own processor meter saw nothing
   │ rings    │  │ light    │                 rings: one for each that works
   │ turn     │  │ breathes │                 light: NEW that day, large and soft
   └────┬─────┘  └────┬─────┘
        └──────┬──────┘                       20 new pictures a second, for ever
               ▼
   ┏━━━━━━━━━━━━━━━━━━━━━━━┓                  7-25 %. A system process, not the app.
   ┃ backboardd            ┃                  puts the screen together anew each time:
   ┃ the compositor        ┃                  every layer, shadow and blur in the way
   ┗━━━━━━━━━━━┯━━━━━━━━━━━┛
               ▼
   graphics + display                         8.8-10.2 W from the battery, 38.0 C

 2 ─ WHAT WAS CHANGED

   light breathes        ──►  on or off, still                 Glow
   20 pictures a second  ──►  10                               Rings.pace
   turns for ever        ──►  stops 30 s after the last touch  Calm
   turns on a hot device ──►  stops as soon as it is warm      Calm

   TRAP  an animation that names nothing to move is still an animation:
         it would have kept the screen busy. None is added at all.

 3 ─ BEFORE AND AFTER, THE SAME METER

                              before          after
   backboardd, % of a core    7.0 · 24.9      5.2
   its wake-ups               3,374 · 2,993   1,022        about a third
   battery                    38.0 C          37.7 C       it was charging
   power                      8.8-10.2 W      ?            cannot be told while charging

 4 ─ NOT PROVEN

   (!)  All four changes went in together: nobody knows how much each one gives.
   (!)  One measure after, two before, and the page in front was not written down.
   (!)  Screen recording, charging and Facebook heated it that day, too.
```

## Two hours later: a ring that stops says something wrong

Stopped by itself, a ring said "nobody works" while somebody did, and at 10 pictures a second it jerked. So since then the person chooses in the settings: **Smooth** (the default: it turns for as long as somebody works, 60 pictures a second), **Save** (30, and it rests after 30 seconds without a touch, or when the device is warm), **Still**. In Low Power Mode it always stands still. The light round a computer stays on or off in all three.

What an iPad really shows can be read from outside: `pymobiledevice3 developer dvt fps --userspace` gives one number a second. With 10 pictures asked for it was 9 to 12 for as long as nothing else moved, and that is what "it jerks" was.
An iPad Pro can show 120, 60, 40, 30 or 24 a second, and 60 at most when it is warm: so 60 and 30, which go evenly into both.

What it costs, on the first page with a chat open and nobody touching it (31 Dec 2026, the same meter):

| pictures a second | shown | `backboardd`, % of a core |
|---|---|---|
| 10 (v959 to v1017) | 9 to 12 | 5 |
| 60 (v1051, Smooth) | 59 to 60 | 50 |

So one picture of this page takes about 8 ms of the system's time, whatever moves in it: the next thing to make cheaper is the page (its layers, shadows and clips), not the ring.
