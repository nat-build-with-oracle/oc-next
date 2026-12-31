# Oracle Discord: the app over the gateway

An app of its own for the Mac, beside Oracle One and Oracle Desk. In it a person registers the bots of their oracles, sees who is online, and sees every message on its way. What comes from Discord goes into
a database first. A dispatcher brings it to the oracle when it is right, never in the middle of something.

**A prototype: it does not connect to the real Discord.** The gateway ([DESIGN.md](DESIGN.md)) and the core of the apps are as they were; all of this stands beside them, in `native/Sources/OracleDiscord`.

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

**The seat.** The gateway gives a bot's messages to whoever has its key and names the bot's folder. Today that is its plugin in Claude Code; here it is the app. The receipt goes back when the message is written
in the app's own database, and not before. Every line to the gateway has a life of its own, so what was on its way when it broke comes again. One bot has one seat: **an oracle served by the app must not use the
gateway's plugin as well**, or its `reply` is refused.

**The token.** A person puts it into a field that hides it. It goes into the Keychain, and from there to the gateway through a named pipe that only this account can open. It is never in a file, a log, a command
line or the surroundings of a program. A token that another bot has already is refused, and so is one with a letter that nobody sees.

## Where a message stands

| state | it means | what brings it further |
|---|---|---|
| **waits** | written down, with a reason a person can read: *at work*, *it asks you something*, *you have begun to write there*, *one is with it already*, *asleep*, *at its usage limit until 18:00*, *nobody is signed in there*, *held by you* | the reason ends |
| **given** | it went into the terminal | its number stands in the conversation |
| **heard** | its number stands in the conversation | the oracle answers |
| **answered** | the gateway has the answer in its book | nothing, it is through |
| **heard, no answer** | the turn is over and no answer came | an answer that comes late still counts; or a person: *send again* |
| **given up** | it waited longer than the rule allows | a person: *send again* |

**given** is written down *before* the words go out. If the app ends right then, it looks for the number in the conversations of that folder at the next start, also when it is another conversation by now. It is
there: heard. It is not there, and the terminal is free: it waits again. So a message may come late, but not twice.

## The rules of the dispatcher

They stand in this order; the first one that says "wait" gives the reason. Each can be set for all, and otherwise for one oracle.

| rule | |
|---|---|
| **Held by a person** | waits until the person lets it go |
| **One at a time** | the next goes when the one before is answered, or its turn has ended |
| **Not while it works**, not over a question, not into words the person has begun to write | always, and it cannot be switched off. After the end of a turn it waits 3 more seconds |
| **Nobody signed in, usage limit** | waits until that is over. A piece that met the limit waits again and does not count as heard |
| **Asleep** | *wait until it is awake* (at first), or *wake it*: the words themselves wake it, and what the person had left in its field comes back after them. It does not wake: again after 1, 5 and 15 minutes, and then a person has to look |
| **Several short ones together** | what waits from the **same room** goes in one piece, in order, up to 10 messages or 4000 letters. Another room is another piece, or an answer would land in the wrong one |
| **Give up after** | 24 hours, with a sign on the message in Discord |

*Send now* passes over "held", "one at a time" and "asleep", and over nothing else.

**The moment that counts.** Right before words go in, the app looks at this one terminal: is it still the same conversation, does it work, is something asked there, is the field empty? What was known a minute ago does
not count.

**Nothing asks in a circle.** The gateway pushes. While something waits for one that works, herdr tells when that ends (`herdr agent wait`), and nobody asks meanwhile. Only for what herdr does not know, words in the field
and somebody who signs in, the app looks again at that one terminal: every 12 seconds at first, then more and more seldom, up to five minutes. Who is there at all it asks once a minute, once in ten when nothing waits and nobody sees the
window, and only on this computer: the command an oracle answers with is here. Measured over a minute with two bots, against the stand-ins: the app took 0.01 seconds of the processor while nothing waited, and 0.05 while five
messages waited for one at work.

**Where two live in one folder**, the one that had the last piece goes on having them.

## What goes into the terminal

One line of ours first: from Discord, which room, which number, and the command to answer with. Then the words, each line behind the name of whoever wrote it. So nothing a stranger writes stands at the beginning of a
line, where `/` and `!` mean something. Control characters, letters nobody can see and what turns the direction of writing are taken out. So is what Claude Code takes for more than words, because it believes that the person has
typed it: `@/some/file` and the path of a picture, which it would read into the conversation without the question its own tools ask, and words like `ultracode`, which change how it works. Who may write at all is decided by the gateway, with `access.json`. **Words from Discord are still words of somebody else**: the oracle's own
permissions have to hold.

## The answer

`discord answer K3F7Q2 - <<'K3F7Q2'`, the words, and the number alone on the last line. Not between double quotes: the shell would run what stands in `` `…` `` and `$(…)` and post what comes of it.

- **Once.** A second answer to the same number is refused, and the oracle is told; `discord more` adds something on purpose
- **Never "not sent" when nobody knows.** While Discord is away it is told that the answer is written down and goes out later. While the app is closed the answer lies beside it, and goes out when it is open again
- `discord files K3F7Q2` fetches the files that came with a message, from Discord alone, and says where they lie
- The command has to be allowed in the oracle's settings, or it asks before every answer, and a question holds up all that comes after it. The page of registration has the line for it

## Registering a bot

1. On Discord's page for developers: make the app, on its page *Bot* switch on *Message Content*, press *Reset Token* and copy it: it is shown once. Without that switch the gateway is refused (4014)
2. The token goes into the hidden field, for one oracle
3. Who may write to it, by their user number in Discord
4. The link that invites it, with the permissions it needs and no more. It takes somebody with *Manage Server* there

The gateway reads its bots at its start, so it is started anew here. It resumes the lines of the others, which costs nothing if it is back within a few minutes; after that each of them signs in anew, and Discord allows a
bot 1000 of these a day.

**Connected somewhere else already?** Discord allows several connections with one token and ends none of them: all of them get everything, and all of them answer. A bot is not told of the others. So the app looks for the
Discord plugin in the same folder on this Mac, and asks the person about the rest. It cannot promise that there is none.

## What goes wrong with bots, and what this does about it

| seen before | here |
|---|---|
| two programs with one token: every answer twice | a token is taken once, plugins in the same folder are looked for, and the person is asked |
| an oracle was not sure whether its answer had gone out, and said it again | an answer counts once, and nobody is told "not sent" who may have been heard |
| online and deaf: the light said nothing about whether messages arrive | *online* only while they reach the app. Else it says *online, but deaf* |
| at its usage limit the bot stayed online and used up one message after the other | the limit is read, also with a date in it, and the messages wait |
| words lay in the terminal's field and were pasted once more | a message counts by its number in the conversation, and never goes into a field that is not empty |
| the oracle stood before a question, and people on Discord saw silence | the page says so and leads there. **In Discord nobody sees it yet** |
| a tag of the bot's role was no tag | **still so**: that is the gateway's part |

## The two parts

The page asks for a few things and knows nothing else (`PostOffice` in `Office.swift`): the bots, what is on its way, what got no answer, the rules, *do this*, and it is told when something changed. That is what a package of
Oracle Desk would ask for later.

## The checks, and what each proves

| | runs | stand-ins | proves |
|---|---|---|---|
| `OracleDiscord rules` | at once, without anything | everything | each rule by itself, and that a terminal is read rightly from what one looked like |
| `OracleDiscord vault` | at once, in a keychain of its own | nothing | the way of a token through a real keychain and the pipe |
| `native/scripts/discord.sh` | three or four minutes | Discord, Claude Code, the token | the real app, the unchanged gateway and the real herdr: every row of the tables above that can be made to happen |
| `native/scripts/discord-real.sh`, by hand | about a minute, after every update of Claude Code | Discord, the model | that the real Claude Code does what its stand-in pretends |

## Proven, and not

| proven, with stand-ins for Discord and for the model | not proven |
|---|---|
| Five and ten messages at once for one who works: they wait, and come when it is through, once each and in order, also when the app or the gateway is killed in between, when nothing can be written down for a moment, and when another bot is registered meanwhile | Anything with the real Discord: it was never contacted, and no real token was ever in the app |
| Nothing goes into a turn, over a question or into half-written words. That is counted at herdr itself, not taken from the app's word | A day of real use, a Mac that sleeps and wakes, two weeks of messages in the database |
| The same with the real Claude Code (2.1.358), without an account: an empty field with its grey proposal, words, a turn, questions, a shell in the background, `/clear`, `/compact`, a letter of thirty lines | A real oracle with a real model: whether it answers with the command every time |
| One who sleeps is woken once, in its own conversation, and gets back what the person had begun to write | That a Return which got lost is pressed again in the real Claude Code. With the stand-in it is; how such words look in the real one is checked |
| A limit, also with a date; nobody signed in; the question of trust; a message that is given up, held, taken out, sent again | An oracle that is not Claude Code, or in another account or on another computer: it cannot have a bot here |
| An answer counts once, `` `…` `` and `$(…)` in it are not run, and one given while the app is closed goes out later | The pages under a real hand: they were looked at in both languages and looks, and pressed by a check, not by a person |
| A token goes through a real keychain and a pipe, and is in no file, log or conversation | |

## To be decided before the first real bot

1. **Which bot is first**, and that its old plugin is switched off
2. **Asleep: wait, or wake it?** Waiting is set at first. Waking answers sooner and uses its limit
3. **When the app is quit**: today all bots go offline with it, and closing the window alone does not quit it. When it is gone without a word (it crashed) its gateway follows after two minutes, or the bots would look online with
   nobody there. Shall the gateway go on by itself instead, and shall the app open at login?
4. **Shall the people on Discord see** that a message waits, and why? Today they see a sign only when it is given up
5. How the app gets its switch for the real Discord. There is none in it now, on purpose
