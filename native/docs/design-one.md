# Oracle One: one oracle, many places

The fourth app. It takes the best of the other three and answers the question none of them could: *the same oracle runs on several
computers, in several accounts and several herdr sessions. Which one am I talking to?*

## Words

| Word | Meaning | Example |
|---|---|---|
| **soul** | the oracle itself: its repo, the same everywhere | `demo-co/solis-oracle` |
| **body** | one session of it, in one pane | `kim@attic/river`, pane `w2:p1` |
| **place** | account @ computer / herdr session | `kim@attic/river` |

Two bodies of one soul do not know what the other was told. So a body is a talk of its own, and nothing is ever sent to "the oracle":
it goes to one body, and the text field names its place.

## What comes from where

| From | Taken |
|---|---|
| Maus | light paper, a face first, what each one does now in its row, the round text field |
| Grok | "Waiting for you" on top of the list, the name and the state at the left of a quiet header |
| Open | the rail (computers in the place of teams), tabs over the chat (bodies in the place of topics) |
| new | places in every row, the terminal's screen in the details, one list over all computers |

## The window

- **Rail**: every place, then this computer, then the others. A number: so many wait for you there. A ring of a dot: somebody works.
  Crossed out: no account there answers, and the tooltip says why.
- **List**: waiting for you; pinned; in many places; in one place. One row for each soul. A click opens the body that waits, else the one
  that was open last.
- **Tabs**: the bodies of the open soul, always in the same order (this computer first, worktrees last).
- **Details** (⌘I): the screen of its terminal, the place, the size of the transcript, all places. Two panes with the same conversation
  are marked: two writers of one transcript.

## Reach

`Sources/OracleCore/Reach` answers the same protocol (`PurrAPI`) as one purrbot does, so the store, the chats, the cards and the search are
the ones of the other apps.

| What | How |
|---|---|
| who is where | one script for each account, every 4 s: `herdr session list`, `herdr --session S agent list`, size and time of each transcript |
| other computers | the same script behind `ssh` (key only, one connection kept open): the ones `herdr machine list` knows, and the ones added in the settings |
| reading | the last 4 MB of the JSONL transcript, without the bytes of pictures. A transcript of a gigabyte opens as fast as a small one |
| writing | `herdr agent prompt`, after a look that the pane still holds that conversation |
| questions | the menu is read off the pane's screen; the answer goes in as keys |
| Stop | Esc in that pane |
| asleep, wake, let sleep | through a purrbot on that computer, when one is set (`https://computer:4748`) |

Nothing is installed on the other computers. The list of places stands in `~/.config/oc-next/places.json` on this Mac only.

Not there yet: files to another computer, topics, groups and tasks (they belong to one purrbot), new sessions, iPhone and iPad (they
have no ssh: they need a purrbot on every computer).
