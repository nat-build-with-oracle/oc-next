# Oracle Discord: the app over the gateway

A design, and not built yet. An app of its own for the Mac. In it a person registers the bots of their oracles, sees who is online, and sees every message on its way. What comes from Discord goes into a
database first. A dispatcher brings it to the oracle when it is right, never in the middle of something.

The gateway ([DESIGN.md](DESIGN.md)) and the core of the apps stay as they are. All of this stands beside them.

```
  Discord
     │  one connection for each bot
┌────┴───────────┐  seat   ┌──────────────────────────────────────┐  words   ┌──────────────┐
│ gateway        ├────────►│ Oracle Discord                       ├─────────►│ the oracle   │
│ unchanged      │ receipt │                                      │ into its │ in its       │
│ tokens in its  │◄────────┤  buffer ──► dispatcher ──► the way   │ terminal │ terminal     │
│ memory alone   │         │  SQLite     the rules      to it     │          │              │
│                │◄────────┤                                      │◄─────────┤              │
└────────────────┘ answer  └──────────────────────────────────────┘  answer  └──────────────┘
                                                                     by a small command
```

**The seat.** The gateway gives a bot's messages to whoever has its key and names the bot's folder. Today that is its plugin in Claude Code; here it is the app. The app gives the receipt only when the message is
written in its own database, so between the two nothing is lost. One bot has one seat: **an oracle served by the app must not use the gateway's plugin as well**, or its `reply` is refused.

**The token.** A person puts it into a field that hides it. It goes into the Keychain, and from there to the gateway through a named pipe that only this account can open. It is never in a file, a log or a command line.

## Where a message stands

| state | it means | what brings it further |
|---|---|---|
| **came** | written down, nobody has looked at it yet | the dispatcher reads the rules |
| **waits** | with a reason a person can read: *at work*, *asleep*, *usage limit until 18:00*, *one is with it already*, *held by you*, *it asks you something* | the reason ends |
| **given** | it went into the terminal | its number stands in the conversation |
| **heard** | its number stands in the conversation | the oracle answers |
| **answered** | the gateway has taken the answer | nothing, it is through |
| **given up** | it waited longer than the rule allows, or a person took it out | only a person: *send again* |

**given** is written down *before* the words go out. If the app ends right then, it looks for the number in the conversation at the next start. It is there: heard. It is not there and the oracle is free: it waits again.
It cannot be told: it stays *given* and a person decides. So it may come late, but not twice.

## The rules of the dispatcher

They stand in this order; the first one that says "wait" gives the reason. Each can be set for all, and otherwise for one oracle.

| rule | at first |
|---|---|
| **Held by a person** | waits until the person lets it go |
| **One at a time** | the next goes only when the one before is answered, or its turn has ended |
| **Not while it works**, and not while a question stands in its terminal | waits for the end of the turn, then 3 more seconds |
| **Usage limit** | waits until the limit ends. Nobody else is asked instead, and it is not woken for it |
| **Asleep** | *wake it* or *wait until it is awake*, as the person has set it. At first: wait. Once woken for all that waits; if it does not come, again after 1, 5 and 15 minutes, and then a person is told |
| **Several short ones together** | what waits from the **same room** goes in one piece, in order, up to 10 messages or 4000 letters. Another room is another piece, or an answer would land in the wrong one |
| **Nobody ever answers** | heard and no answer when the turn has ended: it is shown as *heard, no answer* and not given again. Not given within 24 hours: *given up*, with a sign on the message in Discord |

*Send now* passes over "one at a time", "asleep" and "hold". It never writes into a turn or over a question.

**After a restart** the app reads its database, looks after what was *given*, and goes on in order. While the app is closed the gateway keeps what comes, if it runs; if it does not run either, it fetches what it can
from Discord afterwards (DESIGN.md says what can be lost).

**Nothing asks in a circle.** The gateway pushes. The dispatcher runs when a message comes, when an oracle changes its state, and at the one next moment a rule names.

## What goes into the terminal

One line of ours first: from Discord, from whom, which room, which number, and the command to answer with. Then the words. So nothing a stranger writes stands at the beginning, where `/` and `!` mean something, and
control characters are taken out. Who may write at all is decided by the gateway, with `access.json`. **Words from Discord are still words of somebody else**: the oracle's own permissions have to hold.

## Registering a bot

1. The person makes the bot on Discord's page for developers
2. The token goes into the hidden field. *Message Content* has to be switched on there: without it Discord sends empty words for most messages in rooms, and refuses a connection that asks for it (4014)
3. Which oracle it is, and who may write to it
4. The link that invites it, with the few permissions it needs

The gateway reads its bots at its start, so it is started anew here, and resumes the connections of the others.

**Connected somewhere else already?** Discord's page on the gateway names no way for a bot to see a second session of its own token. The app looks for signs on this Mac (another program with the Discord plugin in the same
folder) and asks the person about the rest. It cannot promise that there is none.

## The two parts

The page asks for five things and knows nothing else: the bots, what is on its way, the rules, *do this* (hold, send now, send again, take out, set a rule, register), and *tell me when something changed*. That is what a
package of Oracle Desk would ask for later.

## Proven, and not

| proven, against the stand-in for Discord | not yet |
|---|---|
| the unchanged gateway gives its seat to a program that is not Claude Code; three messages came in order, the receipts were taken, an answer went out | the app, the database, the dispatcher: not built |
| it takes a token from a named pipe | the Keychain |
| | that the others resume without loss when one is registered |
| | anything with the real Discord |

## What Nat decides before the first real bot

- which bot is first, and that its old plugin is switched off
- asleep: wake it, or wait
- whether the gateway goes on when the app is closed
