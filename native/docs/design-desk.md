# Oracle Desk: how many, where, and one more

The fifth app, for the Mac and the iPad. It answers three questions on one page: *how many computers are there, how many sessions on each, and what do
they do?* And it opens a new session on whichever computer. Nobody is talked to here: a session opens in Oracle One, and a button leads back.

## The page

- **One number**: all sessions, on so many computers. Under it how many work, have finished, are free, and wait for you.
- **A computer** is a row: its sign (a laptop, a Mac mini, a PC: the app asks the computer what it is), one tick for each session in the colour of what it
  does, and their number. All accounts of a computer stand together.
- **A team** is a herdr session there; the account is told when it is not one's own.
- **A session** is a box: the oracle's face, its name, and what it is about. A ring turns around the face of one that works. Only one that waits says so in words.
- At first every computer shows its teams, and a folded team shows a few faces of those who are in it. A click opens or closes a computer or a team, and the
  switch beside the numbers does it for all: *computers*, *teams*, *sessions* (⌘1 to ⌘3). The app remembers both.
- Rows do not move under the pointer. One that does not answer stands last, with the reason.

## A new session

`+` at the top, at a computer, or at a team; the last two have the place chosen already. Then the oracle, by a few letters, and what it shall do first.

| Step | On that computer (`Reach/Starting.swift`) |
|---|---|
| which oracles there are | the repos under `ghq root`, the one used last on top, and every folder an oracle runs in now |
| open | `herdr workspace create --no-focus` in that folder, then `herdr agent start --kind claude`. The shell needs a moment and a name may be taken: it is tried again for both. What does not start leaves nothing behind |
| a folder Claude Code was never in | it asks whether the files there may be trusted, and so does the app. A no closes the terminal again |
| nobody is signed in there | the app says so, and sends nothing |
| the first task | goes the way of every message (`herdr agent prompt`) |

Claude Code starts with the settings of that account: the app adds no permission of its own.

## On an iPad

It asks the Oracle One of a Mac, through the same door and with the same code as Oracle One on the iPad ([design-one.md](design-one.md)). What may be asked for
stays narrow: a folder that the Mac has told, a herdr session that runs there, and only terminals that were opened this way are answered or closed.

`scripts/desk.sh` proves the app on made-up computers, and with a simulator's name the iPad app through a Mac's door.
