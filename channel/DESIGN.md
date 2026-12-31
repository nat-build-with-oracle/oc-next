# One gateway for all bots

A prototype. It has never talked to the real Discord.

With the Discord plugin for Claude Code every session holds its own connection: when the oracle sleeps, its bot is offline. Here one program holds the connections of all bots, and
Claude Code gets the messages from it through a small channel plugin. The oracle can sleep, its bot stays online, and a message wakes it.

```
   Discord
      │  one connection for each bot (websocket), answers (REST)
┌─────┴──────────────────────────────────────────┐
│ gateway      the only one with the bot tokens  │
│   gate       who may write: access.json        │      asleep: runs the command in its settings,
│   book       every message until it is heard,  ├────► `desk wake NAME`; the conversation goes on
│              every answer until it is sent     │      where it stopped
└─────┬──────────────────────────────────┬───────┘
      │ 127.0.0.1, with a key            │
┌─────┴─────────────┐          ┌─────────┴─────────┐
│ plugin            │          │ plugin            │   no token, no line to Discord.
│ Claude Code, fern │          │ Claude Code, otter│   It says in which folder it is,
└───────────────────┘          └───────────────────┘   the gateway knows whose that is
```

## Who holds what

| | holds |
|---|---|
| gateway | the bot tokens, one file each, readable by this account only; the book (SQLite); the place in Discord's events |
| plugin | the key to the gateway, out of a file only this account can read. Never a bot token |
| `access.json` of a bot | who may write to it; the same file as with the official plugin. It is read anew for every message; one that cannot be read lets nobody in |

A program of the same account can read all of this, as it can today. Other accounts of the computer and pages in a browser cannot get in.

## When a message comes

It goes into the book together with the number of its event, and then on. Claude Code never says whether a channel's message arrived. But it runs a hook for each message
when it takes it up, and the plugin's hook tells the gateway: that is the receipt. **What has no receipt is given again only when that Claude Code has ended.**

| the oracle is | what happens |
|---|---|
| awake | it hears the message and answers with `reply`, as its own bot |
| at work | Claude Code keeps the message until the turn allows it. Several are taken up together, in their order |
| asleep | the gateway runs the command to wake it, once however many messages wait. When its plugin is there it gets them all. If it does not come, the message gets a 💤 and waits; it is tried again every minute |
| awake in two places | the first one hears and speaks. The other gets nothing, and its `reply` is refused. When the first one ends, the second takes over |
| ended with a message in its hands | not heard yet: it waits again and wakes it. Heard and not answered: it is **not** given again, the person has to ask once more |
| running, but its plugin has stopped | nobody is woken, or there would be two. The messages wait until a person presses Reconnect in `/mcp`; `/state` of the gateway says `cutOff` |
| started without the channel | it gets no seat: it would drop the words silently |

**Threads.** A thread that is opened on a message has that message's number. So the gateway knows it before Discord has answered, and two bots that are addressed in one message meet in one thread.
Where a bot may not open one, the answer stands in the room.

**Files.** The gateway copies a file before it sends it, and deletes the copy when Discord has it. It never sends what is its own (the book, the key, the tokens, `access.json`), also not
through a link. It fetches from Discord's two addresses for files and from nowhere else; what it fetched is deleted after a week.

## When something breaks

| | what happens |
|---|---|
| the gateway starts anew | the plugins come back by themselves. The gateway goes on in Discord's events where the book stands, and Discord replays the rest. What was given to somebody who is still running is not given again |
| Discord does not answer | an answer stays in the book, the oracle is told so, and it goes out later in its order. Each carries a number, by which Discord recognises one it has already. It does so for some minutes; after a longer break one answer could stand there twice |
| Discord has forgotten the session | the gateway signs in anew and fetches what was written in each room since the last message it knows of, up to 100 a room. The very first direct message of a person is lost if it falls into these seconds: Discord does not tell a bot of it afterwards |
| Discord refuses the token | that bot stops, and the log says why. The others go on |

## May it run?

Claude Code asks at the computer and through the channel at once. The gateway sends the question with the command and two buttons to the people on the bot's own list (`allowFrom`), as a
direct message, never into a room. The first answer counts, by button or by `yes abcde`, and it goes only to the Claude Code that asked. If somebody answered at the computer already, a
later press changes nothing. If Discord is away the question stands at the computer alone. Allow the tool `mcp__plugin_gateway_discord__reply` in the oracle's settings, or it asks before every answer.

## Two checks, and what each proves

| | `check.sh` | `check-real.sh`, by hand |
|---|---|---|
| Claude Code | **a stand-in** for its side of the channel | **the real one**, in a herdr session of its own |
| account | none | a Mac account where Claude Code is signed in; nothing of it is used up |
| model, Discord | none, a stand-in | a stand-in, a stand-in |
| proves | the gateway and the plugin: every row above except "its plugin has stopped" and "refuses the token"; who gets in; no token in log, book or conversation | that Claude Code really does what the stand-in pretends: it takes the messages, the hook gives the receipt also in the middle of a turn, a yes from Discord lets a command run, and a message wakes it in the same conversation |
| does **not** prove | anything about Claude Code itself | breaks of the lines, two at once, or an answer by a real model |

**Neither proves** the real Discord, or a real oracle woken through `desk wake`: both checks wake with a small script of their own.

Without an account the real Claude Code says "Channels are not currently available": it fetches that switch from Anthropic for people who are signed in. So the first check needs a stand-in.
`check-real.sh` was right with Claude Code 2.1.358; run it after every update.

## The question at every start

A channel that is not on Anthropic's list starts only with `--dangerously-load-development-channels`, and then Claude Code asks "I am using this for local development" **every time, also
when it is woken**. Nobody may be there to press it, and the message would wait. So Oracle Desk and Oracle One press it when they wake somebody, on these conditions (`Sleeping.swift`, `asksForOurChannel`):

- the question names `plugin:gateway@oc-next` and nothing else
- the oracle was started with exactly that before it went to sleep

About every other channel, and at the first start by hand, the person is asked. `native/scripts/sleep.sh` tries all three with a stand-in for Claude Code. The plugin has to come from the marketplace of this
repository, called `oc-next`: `claude plugin marketplace add`, `claude plugin install gateway@oc-next`. An organisation on a Team, Enterprise or Console plan can put it on its own list
(`allowedChannelPlugins`) instead, and there is no question at all.

Oracle Desk still says "its bot goes offline" when it lets such an oracle sleep. With this gateway that is not so; to be changed when the first real bot has moved.

## What our bots use today

| from the fork of the plugin | here |
|---|---|
| a policy for a whole server, `deny`, threads follow their room | built |
| `reply`, `react`, `edit_message`, `fetch_messages`, `rename_thread` | built |
| files, both ways | built: up to 10 of 20 MB with an answer; what came is fetched when the oracle asks (`download_attachment`), so also days later |
| threads: `threadOnMention`, `!thread on`, `off` and NAME, a tag in a thread joins it, `!leave` | built |
| `!ears off`, `!ears on` | built: a room, or a thread; only somebody on the bot's own list, and never more than `access.json` allows |
| `!here`, `!lock`, `!!summon`, `!kick`, `!join` | not yet; belongs into the gateway |
| `forwardTo`, `mirrorTo` | not yet; easier here, the gateway knows every session |
| `roleCall`, `historyBackfill`, `access.local.json` | not yet; belongs into the gateway |
| the tool feed (hooks that write to Discord) | not yet; it reads the token today and has to ask the gateway instead |
| pairing by a code | left out: a person writes the list |

## To try it

`channel/check.sh`. For more, see the first lines of [gateway/main.ts](gateway/main.ts): the settings, and the switch without which it refuses the real Discord. **A bot whose gateway runs must not also run
with the old plugin**, or it answers twice.
