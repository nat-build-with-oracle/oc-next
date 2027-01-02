# A mascot on the screen: the architecture

A kitten that walks along the lower edge of the Mac's screen, over all apps. It calls when an oracle waits for the person, sits while they work, and sleeps when there is nothing. **Steps 1 to 3 are built** (issue #153); `scripts/mascot.sh` proves them.
It is a plugin like any other (docs/plan-plugins.md), with one new place to stand in and one new part.

## The model in six sentences

1. The plugin says *what*: a pose, a few words, and which oracle it is about. It does not know where the kitten stands, nor that it walks.
2. The mind says *how*: from the last pose and the new one it makes steps (walk there, turn, sit). It is plain Swift without a window, so a check can run it in no time.
3. The stage says *where*: one small clear window, the pictures, the pointer. It decides nothing.
4. Oracle One has all three, because it has the plugins and is always open. Nothing goes over a socket.
5. What does not change does not move: no timer draws while the kitten sits or sleeps.
6. A press opens the chat of the oracle it speaks of, in Oracle One. A plugin hears nothing of that.

## The layers

    native/plugins/mascot/plugin.ts      WHAT    { "part": "mascot", "pose": "calls", "say": "...", "agent": "a1" }
              |
              |  PluginHost.view(id, .screen)     as it is: granted "agents", limits, three mistakes and off
              v
    OracleCore/Plugins                   WORDS   Parts.Part.mascot, read by PartsReader, for the place "screen" alone
              |
              v
    OracleOne/Mascot.swift               LOOP    after each look of the host: asks when something changed, hands the pose on
              |
              v
    OracleCore/MascotMind.swift          HOW     (mood now, pose wanted, room) -> steps
              |
              v
    OracleOne/MascotStage.swift          WHERE   NSPanel, pictures, bubble, pointer

## The contract

In `plugin.json`: `"places": ["screen"]`, `"wants": { "agents": ... }`. An app that does not know the place skips it, as it does today with every unknown place.

| Field | |
|---|---|
| `pose` | `calls`, `works`, `sleeps`, `idle`, `cheers`. The first four are the states attention, busy, sleep and idle of OraclePet, so the pet on the desk and this one can show the same. A pose that is not known is `idle` |
| `say` | words in the bubble, 48 characters, one line, cleaned like all others. Missing: no bubble |
| `agent` | an id from `agents`. A press opens that one. Missing: a press does nothing |

One mascot for a view, and nothing beside it. `{ "view": null }`: it goes away.

**Why a part and no answer of its own:** the reader, the cleaning, the names of the oracles and `desk plugin check` then work as they are. `say` in the menu of an oracle is made the same way: a part for one place.

## The mind

              calls                      calls
    asleep ---------> walks to the ---------> calls, with the bubble
      ^               middle                       |
      | sleeps                                     | nobody waits any more
      |                                            v
    sits  <------------- walks home <------------- turns

- It takes a mood, a pose and the width, and gives a list of steps: `walk(to:)`, `show(picture)`. No clock, no window, no chance in it: the same input gives the same steps.
- A new pose while it walks: it ends the walk at the next step of its feet, and never jumps.
- A pose has to hold for 3 seconds before it counts. An oracle that changes all the time does not make the kitten run to and fro.
- It walks when something changes, and when it has nothing else to do at most once in ten minutes.

## The stage

- **A small window as large as the kitten, and a second one for its words** while it stands still. No clear one over the whole width: what lies beside it belongs to the other apps without any trick, and a press on the words falls through.
- Borderless, never the key window, like `CardPanel` in PluginCard.swift. It is on every desktop, and not over an app that fills the screen: a film or a talk stays clean.
- It stands on the Dock, on the screen with the menu bar (`visibleFrame`). Dragged by hand it stays where it was put.
- Pictures are finished `CGImage`s in one ordinary layer, as the rings are (Rings.swift): no filter, no shadow that is calculated.
- Right click: *Rest for an hour*, *Put away*.
- In a run for a check it stands past the edge of the last screen, as every window does there.

## What it may cost

| State | Pictures a second | |
|---|---|---|
| sleeps, sits, calls | 0 | no timer, no animation |
| walks | 6 steps of its feet, 30 for the way | some seconds, then it stops |
| Low Power Mode, Reduce Motion | 0 | it stands in the new place at once |
| the screen is locked or asleep | 0 | and nobody asks the plugin |

**The looking is there already.** `PluginHost` looks at the oracles every 5 seconds as long as one plugin that is on may see them (its `watch`, which also rings the bells). The mascot takes that same look and asks its plugin only when something in it has changed. So for
whoever has such a plugin on, new is only the window; for everybody else the look is new, too. Without a change it is asked once a minute, as a tile is.
To be measured at rest and while it walks: Oracle One *and* WindowServer, because moving a window costs there and not in the app (docs/heat.md).

## Walls

- **In the first version only a plugin that comes with the app may stand there** (`Plugin.ours`). Words of a stranger over every app could pass themselves off as macOS, or as us.
- No button, no field and no link in the bubble. A press opens a chat and nothing else; it never answers a question of an oracle.
- It is off until the person says yes on its card, because it wants to see the oracles.
- One mascot at a time.

## What changes

The part was added once for a trial, and the compiler named the places (3 files, 5 lines, builds). Those it cannot name were found by reading.

| File | | Found by |
|---|---|---|
| `OracleCore/Plugins/Parts.swift` | the part, and how it is written | compiler |
| `OracleCore/Plugins/PartsRoom.swift` | its room in a tile, its name | compiler |
| `OracleKit/PartsView.swift` | nothing to draw on a page | compiler |
| `OracleCore/Plugins/PartsReader.swift`, `Marks.swift` | reading it, for the place `screen` alone; and out of an answer that went over the socket, as with `say` | reading |
| `OracleCore/Plugins/PluginWire.swift` | `Parts.agents` has to name its oracle, or a press would not know whom to open | reading |
| `OracleCore/Plugins/Plugin.swift` | the place, `ready`, `ours`, and that only ours may use it | reading |
| `OracleOne/PluginCardView.swift` | **a trap:** an app with neither page nor tile is taken for one of the menu, and its card would show a menu. Also the cell that says where it stands | reading |
| `OracleRun/PluginHost.swift` | one line in `watch`: whoever wants to know hears that it has looked | reading |
| `OracleOne/Plugins.swift` | starts the mascot after `host.start()` | reading |
| `OracleDesk/PluginHelp.swift`, `scripts/app.sh` | help for agents; plugin and pictures go into the bundle | reading |
| `OracleCore/MascotMind.swift`, `OracleOne/Mascot.swift`, `OracleOne/MascotStage.swift` | new | |
| `native/plugins/mascot/`, `scripts/mascot.sh`, pictures | new | |

The runner, the seal, the limits and the yes stay as they are.

## On an iPad

No app may draw over others there. The same part can later stand in a tile of Oracle Desk on all devices: the contract is the same, only the place is another one. Until then the place is skipped.

## The order of work

1. Place, part, plugin: `desk plugin try mascot view screen` prints the right pose. Nothing is seen yet.
2. The stage with still pictures: it calls, sits, sleeps. **Measure.**
3. The mind and the walk, with the one walking picture there is. **Measure again**, and let the person judge.
4. The pictures of the walk.
5. The tile, for the iPad.

Each step can be stopped after, and what stands then is whole.

## One for each oracle, and on the iPad (2 January 2027)

Asked for after the first try: each oracle has a kitten of its own, and it walks while that one works.

- **The plugin** names up to six: the one that calls, then one for each oracle at work (five in all), or one that sleeps. `agent` says whose it is.
- **Whose it is** one sees by the scarf, in the colour of the oracle, and by the name on its tag. `OracleKit/Kittens.swift` dyes each picture once.
- **On the Mac** each has a small window of its own, on the screen where the mouse is. Until then it stood on the main one, and with four screens nobody found it.
- **On the iPad** no app may stand over the others. So they walk at the foot of Oracle Desk (`OracleKit/KittenYard.swift`, `OracleDesk/Kittens.swift`), behind its buttons. The system moves finished pictures, and the app does nothing meanwhile.
- **Each rests 4 to 10 seconds after each way.** With less motion, in Low Power Mode and with the rings set to Still they stand. What it costs on a real iPad has to be measured.

## In the hand (2 January 2027, later)

- **It walks at the lower edge** until the person drags it: where it is let go, it walks at that height from then on, and it is there again the next time.
- **A bin** stands in the middle of the lower edge while one is in the hand. Let go over it, the kitten of that oracle is gone for today on this device; the app switched off and on brings all back.
- **Under its name stands what it does**: thinking, writing, or the tool, with the name of a file. Never a command: one may have a key in it, and the screen may be shown to others. Oracle One reads the last 200 kB of the transcripts of those with a kitten, every ten seconds (`MascotEyes.swift`, `Reach.glance`), and lays it beside what the plugin said; the plugin hears nothing of it.
- **In Oracle Desk** they stand before everything but a question that wants a yes. When the chat of its oracle is opened, it climbs to the corner of that card and works there, and walks home when the chat is closed.

## It stands still (2 January 2027, noon)

Nat had them walk for an hour and wants them quiet: three are enough, and where each stands is for the person to say.

- **Three**, those whose work began last (the plugin sorts by `since`).
- **None walks by itself.** A new one stands in the first free place at the lower edge: from the right on a Mac, from the left over the buttons in Oracle Desk. Dragged, it stays there. Only to the corner of its open chat does it still walk, and home again. Never two at a time: the one whose chat was opened goes first, and the one that goes home waits for it.
- **Who thinks sits still** with three dots over its head (`thinks.png`); who writes its answer has lines there that grow three times and then stand (`writes`); who uses a tool has the laptop; who asks or waits for the person waves (`calls`).
- **In the hand it hangs by the skin of its neck** and swings: `held-1` to `held-6`, a white glove has it by the neck, made by `kitten-frames.py` from our own picture, like the others.
- What was written above about walking to and fro, resting between two ways and five at a time holds no more. Nothing is drawn while nothing happens.
