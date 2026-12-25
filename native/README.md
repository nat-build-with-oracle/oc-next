# Oracle Chat, native

Three Mac apps over one core. Each is a thin client of purrbot (`127.0.0.1:4747`): it lists your oracles, topics, teams,
groups and running sessions, and every answer, permission and task goes through purrbot. The apps start no agent themselves.

| App | Look | For |
|---|---|---|
| Oracle Maus | light paper, faces first, one wide list | seeing who does what |
| Oracle Grok | quiet, light or dark, narrow list, large text | long conversations |
| Oracle Open | a rail of teams, then chats, then the talk | many teams at once |

They share pins, topics, looks and what was read (`~/.config/oc-next`), so you can change from one to the other in the
middle of a conversation. Drafts and waiting messages stay in the app where they were typed. With several open, only the
one you used last sends notifications.

## Build and open

```bash
scripts/app.sh all              # dist/Oracle Maus.app, Oracle Grok.app, Oracle Open.app
open "dist/Oracle Maus.app"
```

Needs Xcode 27 and macOS 26 or later. Try one without purrbot: `"dist/Oracle Maus.app/Contents/MacOS/OracleMaus" --demo`.

## Good to know

- Messages typed while an oracle works wait in line and go out together. The line is kept on this Mac: it moves on only while
  the app you typed them in is open.
- ⌘K finds chats and commands. ⌘J goes to the next chat that waits for you, ⌘↩ allows, ⌘. stops.
- The menu bar item shows who waits, who works and who answered.
- A question with choices can be answered here only when its session runs in a pane of [herdr](https://herdr.dev), a terminal
  that keeps many agents running side by side (purrbot has no other way yet). An answer that runs in such a pane cannot be
  stopped from here.

Inside: `Sources/OracleCore` (purrbot client, sessions, queue), `Sources/OracleKit` (parts without a look),
`Sources/Oracle{Maus,Grok,Open}` (one look each). How to build a look, take pictures and prove it: [docs/kit.md](docs/kit.md).
