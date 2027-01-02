# Oracle Chat, native

Five Mac apps over one core. Maus, Grok and Open are thin clients of purrbot (`127.0.0.1:4747`): it lists
your oracles, topics, teams, groups and running sessions, and every answer, permission and task goes through purrbot. Oracle One reads herdr on
several computers itself, and so does Oracle Desk: the only one that starts an agent, when you open a new session with it.

| App | Look | For |
|---|---|---|
| Oracle Maus | light paper, faces first, one wide list | seeing who does what |
| Oracle Grok | quiet, light or dark, narrow list, large text | long conversations |
| Oracle Open | a rail of teams, then chats, then the talk | many teams at once |
| Oracle One | one list of chats in the order you talked, or a tree of oracles and computers; the terminal beside the chat; one message to a whole herdr session | the same oracle on many computers ([design-one.md](docs/design-one.md)) |
| Oracle Desk | one number, then every computer with its teams, and everybody in them | how many there are, what they do, and a new session on any computer ([design-desk.md](docs/design-desk.md)) |

**Oracle Discord** is a sixth, and a prototype: what people write to the bots of your oracles on Discord waits in it until the oracle is free, and never lands in the middle of something ([APP.md](../channel/APP.md)). It does
not connect to the real Discord yet.

**An app for one oracle alone**, with its own name and icon: `scripts/solo.sh demo-co/solis-oracle` makes it out of Oracle Desk ([design-solo.md](docs/design-solo.md)).

They share pins, topics, looks and what was read (`~/.config/oc-next`), so you can change from one to the other in the
middle of a conversation. Drafts and waiting messages stay in the app where they were typed. With several open, only the
one you used last sends notifications.

## Build and open

```bash
just calver                     # the version, and the next one (--apply writes it)
scripts/app.sh all              # dist/Oracle Maus.app, Oracle Grok.app, Oracle Open.app, Oracle One.app, Oracle Desk.app
open "dist/Oracle Maus.app"
```

Needs Xcode 27 and macOS 26 or later. Try one without purrbot: `"dist/Oracle Maus.app/Contents/MacOS/OracleMaus" --demo`.

Oracle One and Oracle Desk need no purrbot: they read herdr on this Mac, and on others over ssh. On an iPad or iPhone they ask the Oracle One of your
Mac: open Settings > iPad there and scan the code.

## iPhone, iPad and iPhone Duo

```bash
scripts/ios.sh build                                           # all five for the simulator, side by side
scripts/ios.sh run maus "iPhone 18 Pro" --demo                 # made-up chats
```

`ios/OracleChat.xcodeproj` is the same in Xcode, and the way onto a real device: pick your team there, and give the app a Bundle
Identifier of your own when Xcode says that ours is taken. A device is paired once
with the code of `purrbot pair` (Oracle One: with the code in its settings on the Mac); each app is paired by itself and keeps its own drafts.

## Good to know

- Messages typed while an oracle works wait in line and go out together. The line is kept on this Mac: it moves on only while
  the app you typed them in is open.
- ⌘K finds chats and commands. ⌘J goes to the next chat that waits for you, ⌘↩ allows, ⌘. stops.
- The menu bar item shows who waits, who works and who answered.
- What an oracle asks in a chat of these apps is answered there, a question with choices too. A question on a terminal's screen
  can be answered from here when that terminal is a pane of herdr, which keeps many agents running side
  by side. An answer that runs in such a pane cannot be stopped from here.

- `desk tell WHO "WORDS"` hands words to an oracle from a script, and only to one that is free: what you have half written in its terminal stays. What it answers, and with which exit code:
  [design-desk.md](docs/design-desk.md#words-for-somebody-who-is-awake).
- An agent can write a plugin: a tile and a page for Oracle Desk and tools for other agents, in WebAssembly that can only calculate. `desk plugin help` is all it has
  to read, the ones in `plugins/` are examples with their source. The command `desk` lies in the app; once:
  `mkdir -p ~/.local/bin && ln -s "/Applications/Oracle Desk.app/Contents/Resources/desk" ~/.local/bin/desk`. `desk plugin add` puts one in: Oracle One shows it to you and runs it once you say yes,
  and its tile stands in Oracle Desk, on the Mac and on the iPad.

Inside: `Sources/OracleCore` (purrbot client, sessions, queue), `Sources/OracleKit` (parts without a look), `Sources/OracleRun` (runs plugins, on the Mac alone,
with [WasmKit](https://github.com/swiftwasm/WasmKit), MIT),
`Sources/Oracle{Maus,Grok,Open,One,Desk}` (one look each on the Mac), `ios/{Maus,Grok,Open,One,Desk}` (the same for touch). How to build a look,
take pictures and prove it: [docs/kit.md](docs/kit.md) for the Mac, [docs/ios.md](docs/ios.md) for iPhone and iPad.
