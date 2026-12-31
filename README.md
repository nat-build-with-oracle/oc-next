# oc-next

Native apps for Mac, iPhone, iPad and iPhone Duo, for talking to a team of AI agents ("oracles") that run on your own computer.
You write to an oracle the way you write to a person, see what it is doing, and allow or deny what it wants to run.

**Oracle Desk has a page of its own, with a set-up step by step:** https://desk.buildwithoracle.com ([ภาษาไทย](https://desk.buildwithoracle.com/th/)).

There are three apps with the same abilities and three different looks. They are thin clients: a
[purrbot](https://github.com/nat-build-with-oracle/purrbot) on your computer runs the agents (Claude Code), and the apps show
them and pass on what you say.

| Oracle Maus | Oracle Grok | Oracle Open |
|---|---|---|
| ![Oracle Maus: light paper, faces first](docs/pictures/maus.jpg) | ![Oracle Grok: quiet, one conversation](docs/pictures/grok.jpg) | ![Oracle Open: a rail of teams, then chats](docs/pictures/open.jpg) |
| light paper, faces first: see who does what | quiet and large: long conversations | a rail of teams: many teams at once |

The pictures show made-up chats.

**Oracle One** is the fourth, for the Mac, the iPad and the iPhone: when the same oracle runs on several computers, accounts
and herdr sessions, you see every one of them, and always which one you are talking to. It needs no purrbot. How it works:
[native/docs/design-one.md](native/docs/design-one.md).

![Oracle One: every oracle with the computers it is on, a chat with its terminal beside it, and one message about to go to four chats](docs/pictures/one.jpg)

**Oracle Desk** is the fifth, for the Mac and the iPad: how many computers, how many sessions on each and what they do, all on one page, and a new session on
any of them. A click on somebody shows what they said last, at every computer and worktree they are on, by the clock; a tab leaves one place alone, and one writes back there. The whole chat is in
Oracle One, one click further. Every oracle has a canvas there, too: it lays its pictures and drafts on it, you press the one you want, and it hears which. Hold somebody (or press the right button) for what one can do with them: let them sleep and wake them again, or take them to the left or the right edge, so that two stand open side by side. An oracle can also make
you a small app, which runs once you have said yes: [docs/plan-plugins.md](docs/plan-plugins.md). How it works: [native/docs/design-desk.md](native/docs/design-desk.md).

![Oracle Desk on an iPad: 9 sessions on 4 computers, who works at this moment in rings that turn, those who stopped paler by the minute, and beside them what was said to one oracle at all its places](docs/pictures/desk.jpg)

It keeps the work, too: ideas, tasks and the open GitHub issues of the repositories your oracles live in, as a list or as a board. The columns come from what is true on GitHub, and an AI
takes a card with `desk card take`.

![The board in Oracle Desk: five columns from "waits for you" to "done in 7 days", and above them a row of oracles with what each has](docs/pictures/board.jpg)

## Try it

Oracle One and Oracle Desk are there to [download](https://github.com/nat-build-with-oracle/oc-next/releases) for a Mac with Apple silicon and macOS 26 or later. They read
[herdr](https://herdr.dev) on your Mac, and on others over ssh. The tasks and the board also need the GitHub command `gh`, signed in.

Claude Code can set Oracle Desk up with you, one step at a time, up to the first answer. Type these in it, one after the other:

```
/plugin marketplace add nat-build-with-oracle/oc-next
/plugin install oracle-desk@oc-next
/oracle-desk:setup
```

To build all five you need Xcode 27, too.

```bash
git clone https://github.com/nat-build-with-oracle/oc-next
cd oc-next/native
scripts/app.sh maus                                                      # or grok, open, one, desk, all
"dist/Oracle Maus.app/Contents/MacOS/OracleMaus" --demo                  # made-up chats, no server needed
```

With your own agents:

1. Get [purrbot](https://github.com/nat-build-with-oracle/purrbot) and start it: `bun install`, then `bun server.ts`. It
   listens on `127.0.0.1:4747` (another address goes into `PURRBOT_URL`).
2. Open `dist/Oracle Maus.app`. The folders you used Claude Code in lately are in the list, each as one oracle; its chat goes
   on in the newest session of that folder. With three or more folders called `something-oracle`, only those are shown.
3. For teams, groups and tasks make a team, in purrbot's folder: `bun bin/purrbot.ts ws new home`, then
   `bun bin/purrbot.ts add <folder> --ws home`.

**No oracle yet?** [box/](box/README.md) makes a computer for a whole team of them in one Docker container, on Linux, from a small file that says who is in it. The apps show it like any other:
`just setup`, then `just up garden box/teams/garden.yaml your-mac.pub`. `just` alone lists the rest.

## On an iPhone, an iPad or an iPhone Duo

The same three looks, each one app for all three devices (iOS 26 or later). The agents stay on your computer; the phone talks
to purrbot over your own network.

![On an iPhone: Oracle Maus, Oracle Grok and Oracle Open, each with its list and a chat](docs/pictures/phone.jpg)
![On an iPad: Oracle Maus with a request that waits. On an iPhone Duo: Oracle Open unfolded, Oracle Grok closed](docs/pictures/tablet.jpg)

In a simulator, with made-up chats:

```bash
cd oc-next/native
scripts/ios.sh build maus                                                # or grok, open
scripts/ios.sh run maus "iPhone 18 Pro" --demo
```

On a real device: open `native/ios/OracleChat.xcodeproj` in Xcode, pick the scheme `OracleMaus` (or `OracleGrok`,
`OracleOpen`). Under Signing & Capabilities choose your own team and write a Bundle Identifier of your own, choose your
device, and press Run.

To reach your own agents, both the computer and the phone are in your [Tailscale](https://tailscale.com) network. On the
computer, once, in purrbot's folder:

```bash
tailscale serve --bg --https=4748 http://127.0.0.1:4747                  # inside your own network only
bun bin/purrbot.ts pair                                                  # shows a code
```

Then open the app and scan the code (or paste the link under it). The link is the key to your computer's agents: keep it to
yourself. `bun bin/purrbot.ts pair --new` makes a new one; every device that was paired with the old one has to pair again. A
device that is signed in to Tailscale with your own account needs no code, so when you lose one, remove it from your Tailscale
network as well.

Oracle One and Oracle Desk (schemes `OracleOne`, `OracleDesk`) come in another way: open Oracle One on your Mac, Settings > iPad, turn it on, and scan the code it
shows. It reaches every computer your Mac reaches, and works while Oracle One is open there.

![Oracle One on an iPad: a tree of oracles and the computers they are on, a chat, and beside it its terminal](docs/pictures/one-ipad.jpg)

An iPhone puts an app to sleep about half a minute after you leave it, and purrbot has no way to wake it. So notifications
come only until then; what was missed is there when you open the app again. For the same reason a message that waits in line
goes out when the oracle is free and the app is open.

## What it does

- **One list of what waits for you.** A request can be answered in the list, in the chat or from the menu bar.
- **A long command is read before it is allowed.** A card that shows only a part of it says "Read it all first"
  where "Allow" would be; the list and the notifications offer "Allow" only under a request that stands there in full.
- **Nothing typed is lost, nothing goes out twice.** Messages written while an oracle works wait in line; drafts stay. One
  that did not get through says so and waits for you.
- **You see the work.** Steps, plan, time and failures fold above each answer. Stop works in the
  middle, except for an answer that runs in a terminal pane.
- **Teams, groups and tasks**, topics per oracle, search, pictures and files, notifications.
- Thai and English (the language of your device, or pick one in the settings), light and dark, a shortcut for the daily things.

## Inside

| Folder | What |
|---|---|
| `native/Sources/OracleCore` | purrbot client, conversations, queue, state |
| `native/Sources/OracleKit` | parts that behave but have no look: text field, chat scroll, Markdown, notifications |
| `native/Sources/Oracle{Maus,Grok,Open}` | one look each, on the Mac |
| `native/ios/{Maus,Grok,Open}` | the same looks for touch, on iPhone, iPad and iPhone Duo |
| `native/docs/kit.md`, `native/docs/ios.md` | how a look is built on the kit, how to take pictures of it and prove it works |

More in [native/README.md](native/README.md).

## Thanks

The looks were learned from three apps we like: [OpenMausBot](https://github.com/milind-soni/OpenMausBot), Grok Bot and
[OpenBot](https://github.com/openbot-hub/openbot). No code, text, icons or sounds of theirs are in here. The colours of
Oracle Maus follow OpenMausBot's daylight and midnight themes (Apache-2.0). This project has no connection to them, to xAI or
to Oracle Corporation.

MIT licence, for what is ours in this repository; what comes from others: [native/THIRD-PARTY-NOTICES.txt](native/THIRD-PARTY-NOTICES.txt). Written by AI agents, with a human deciding.
