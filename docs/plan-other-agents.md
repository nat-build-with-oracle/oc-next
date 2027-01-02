# Oracles that run in omx or omp: the plan

An oracle that runs in **omx** (oh-my-codex, over the Codex CLI) or in **omp** (oh-my-pi) shall be an oracle like any other in Oracle Desk and Oracle One. Issue #178.

Everything here was tried on 2 January 2027 on real programs: omx 0.20.5 over Codex CLI 0.180.0, omp 19.2.1, herdr 0.9.5, each in a herdr session of its own, with a made-up folder and a small program of
ours in the place of the model. No oracle, no account and no setting of anybody was touched. What was only read is marked so.

## For a person to decide

1. **omx always with `--direct`?** Without it omx puts Codex into a tmux of its own. herdr then sees only the tmux: it says "working" all the time, never that something is asked, and it refuses every message
   (`agent_not_ready`). **Recommended: yes**, for every omx that our app starts or wakes. One that somebody started without it is shown with the words "runs in tmux: its state is not known".
2. **omp asks for nothing unless it is told to.** Its usual mode is `yolo`: every command runs without a yes. `omp --approval-mode always-ask` asks as Claude Code does.
   **Recommended: leave the person's own setting alone**, and say in New session which one counts there. A safety setting is not for an app to change in silence.
3. **May a package from somebody else bring a new kind of agent?** Such a package says which command starts in a terminal. That is more than any plugin of ours may do today. **Recommended: not yet.** First only the
   ones that come with the app. The file has the same form from the start, so that the answer can become yes later without building anything anew.

Until somebody says otherwise the steps below follow the recommendations.

## Can this be a plugin?

**Yes, as a package of a new kind, and not as today's plugin.** A plugin of today can only calculate: it never sees a conversation, a terminal or a file, on purpose ([plan-plugins.md](plan-plugins.md), "Not now").
An agent needs exactly those. So the work is divided differently:

| | who | what |
|---|---|---|
| the package | `codex`, `omp`, later others | a small table: what it is called, how it starts, how it takes up a conversation again, how it ends, what its field looks like, where its conversations lie, what it can do |
| the engine | the app | everything that touches a terminal or a file: it reads, types, waits, checks, and refuses what does not fit |

The kitten on the screen was built in the same way (a small contract in the package, the hands in the app; [plan-mascot.md](plan-mascot.md)). Each kind has a card under **Apps** that says what works with it and what
does not, and where it was found. What a package can *say* but not *do* stays in the app: the reader of its conversations. A reader turns a line into a message and nothing else, so it can become WebAssembly like
every other plugin when somebody wants a kind that we do not know.

## How t3code, herdr and Orca do it

Three programs that run several kinds of agents, read in their sources on 2 January 2027 (not run).

| | t3code | herdr | Orca | here |
|---|---|---|---|---|
| **reaches an agent** | through a protocol, without a terminal: `codex app-server`, omp as `omp acp`, Claude Code through its SDK | owns the terminal | owns the terminal | through the terminal of herdr, and the files |
| **a person sits at the same agent** | no. What was begun in a terminal can be taken over afterwards, not joined while it runs | yes | yes | yes |
| **knows the state** | the protocol says it | a signal of the agent itself (OSC 7501), then hooks, then rules about its screen and title. An omp without herdr's extension reads as idle, always | hooks and extensions that it installs, the same signal, the title, rules about the screen, the process tree | what herdr says, and where herdr cannot know: title, file, open files |
| **a question** | a record with its choices, answered by one command | only that there is one | presses the keys for Claude Code and Codex. omp's have to be answered in its terminal | read off the screen and answered from the app, omp's too; each key only while that question stands there |
| **half-written words** | nothing is typed into a terminal, so there are none | not looked at | can be refused, not kept | put aside, or our message waits |
| **a new kind** | code. From outside: any agent that speaks ACP | code; the rules about the screen are files that are renewed without a release. From outside: an agent that reports itself | code and many lists. From outside: a form with a name, a command, arguments, the process to look for | one entry in one table |
| **what a kind cannot do** | a long table, each field decided for each kind; the refusal names what is missing | | many lists; what is missing is hidden | one table, and it is said |
| **omx** | not known | seen as Codex; inside tmux not at all | not known | seen as Codex, also inside tmux, and started as omx |

**What we take from them**

- The id of a conversation is written down *before* the agent ends, and one that cannot be taken up again is not put to sleep (Orca).
- Screens of Codex on which a Return does harm: "Update available" installs and ends, the menu after a plan owns the keyboard although the turn is over, and a Codex that still says "loading" swallows what is typed (Orca).
  A wake must know them.
- omp may end a turn while its work goes on in the background, and then it hands a message back (t3code, Orca). So "sent" is only what stands in its conversation.
- The form for an agent of one's own (Orca) is the model for the package file: name, command, arguments, how it is found, how it takes up a conversation.
- Rules that change more often than the app belong in a file that can change without it (herdr, Orca). Ours are still code, with real screens that hold them.

**What we do not take**: starting agents with every permission (Orca's usual mode), writing down beforehand that a folder is trusted, or a life without a terminal (t3code). Our oracles sit in terminals where people look
in and type.

### A better road for Codex, tried

Codex has a server of its own, and since 0.180.0 a plain `codex` starts it by itself and joins it. Its socket lies in the home of Codex (`app-server-control/app-server-control.sock`). That is t3code's road *with* a terminal: on
2 January a small program of ours sat down at the conversation of a Codex that ran in herdr, and nothing had to be started for it.

- What it said stood in the terminal as if it had been typed there, and the answer came to both.
- A question stood in the terminal and arrived as a record (`item/tool/requestUserInput`, with its choices). It was answered with the word "Blue": the question went away in the terminal and Codex went on. No key, no screen.
- The state comes by itself: `active`, `active` and `waitingOnUserInput`, `idle`.

**An omx is not on it**: it hands settings of its own to Codex, and such a Codex keeps to itself. That is also why an omx holds the lock of its conversation itself, and for a plain Codex the server does: that one is in the list
from its first message on.

Not tried: a yes or no to a command, and what happens when the terminal closes. Its makers call it experimental. So it is no step yet, but the place where reading screens could end for Codex one day (#198). omp has `/collab` for
the same wish; that one goes through a relay, by default one on the internet, and so it is for a person to decide.

## What works, and what it takes

**today**: worked already · **built**: works now, steps 1 to 6 and 8 · **small**: a small change · **work**: real work · **no**: not possible. File names are in `native/Sources/OracleCore/Reach` unless another
folder is named.

| | Claude Code | omx | omp |
|---|---|---|---|
| **listed** | **today.** By the id that herdr tells; without herdr's hook by the newest file of its folder | **built**, also before its first message, where herdr knows of no conversation yet: the Codex of an omx holds `<CODEX_HOME>/thread-writer-locks/<id>.lock` open from the start, and `held` in `Scripts.swift` looks which files a program has open | **built.** herdr tells it as a path, `{"kind":"path","value":"…/sessions/<folder>/<time>_<id>.jsonl"}`, or not at all (below): then the open file says it, and before anything was said its note `~/.omp/agent/terminal-sessions/<tty>` |
| **state**: at work, asks, done | **today** | **built** with `--direct`; in tmux **no**. What herdr says is not always right (below), so the end of its file counts, too: `task_started`, `task_complete`, `turn_aborted` | **built**, with herdr's extension and without it: omp writes its state into its title, `π > …` rests, `π ! …` asks, a wheel in that place is work |
| **chat read** | **today** | **today.** What omx tells the model itself comes as `developer` and is left out | **built.** One JSON object in a line: `message` with `role` and `content` (`text`, `thinking`, `toolCall`), `toolResult` with `toolCallId`. `model_usage` and `custom` are not for reading |
| **message sent**, also while it works | **today** | **built** with `--direct`; while it works it goes into the running answer. A last word like `@name` or `$skill` opens a list, and the list takes the Return: a space behind it closes the list | **built.** At work it shows `Steering · 1` and takes it when the answer ends. The same space behind `@README.md` or a path |
| **half-written words** respected | **today.** Put aside with Ctrl+S and brought back | **today, by waiting.** Codex has no such key: the message stays in our line until the field is empty. Its grey words are told apart from real ones | **built, by waiting.** Its field is what stands behind `╰─` or `❯`; its own guess of the next message is grey, a draft is not. It has eight shapes of a field, and where ours is not one of those two nobody can say what stands in it: then the message waits, and the app says so |
| **question answered** | **today** | **built**, `Questions.swift`: one or several, and words of one's own (Tab on the last row opens a field). In a narrow terminal its keys stand in two lines | **built**: one or several in one box, boxes to tick, words of one's own right on `Other`. A Return on an empty `Other` would send "(no answer)", and a letter on any other row is a command, so the app presses neither. An Esc only takes the keys away from the question, and a second one ends it; one that somebody left that way can still be answered, an Up gives the keys back |
| **Allow and Deny** | **today** | **built**, the same reader: `Yes, proceed`, `Yes, and don't ask again …`, `No, and tell Codex what to do differently` | **built**: `Approve`, `Approve bash for this session`, `Deny`. In a narrow terminal omp cuts a long command off; the whole one stands in the chat above it |
| **picture sent** | **today**, `Reach.swift:636` | **small.** Its path goes along as words today. Alone through `herdr pane send-text` it became `[Image #1]`, and the model got the picture | **small.** `@<path>` with words behind it: `Read … (image)`. A bare path stays words |
| **started** | **today**, `Starting.swift` | **built.** herdr starts `codex`, not omx: omx is typed into the new terminal, a plain Codex gets `--no-daemon`. Before it is ready it may ask for trust in the folder (herdr: `blocked` or `working`), for a look at its hooks (`unknown`), or show news of a model (`idle`): each is answered on the page for a new session. A second omx in the same folder does not come up, and the page says why | **built.** `herdr agent start NAME --kind omp --pane P` gave `idle`, `interactive_ready` and the path at once. The first start of all asks about its settings: that is answered in its terminal |
| **put to sleep** | **today**, `Sleeping.swift` | **built**, `SleepingOthers.swift`: `/quit` and Return. Half-written words are taken out with Ctrl+C and kept: Codex writes them into its history, word for word. At work, or with a question open, only when the person says so; then an Esc comes first. **No** for an omx that was set up for one project alone (below) | **built**, the same with `/exit`. Half-written words are read off its screen; where the screen does not show all of them (something pasted, a picture, a very tall draft) it stays awake, and the app says why |
| **woken in the same conversation** | **today**, `--resume <id>` | **built.** herdr does not know omx, so `omx resume --direct <id>` and its old switches are typed into the new terminal, and then it gets its name; a plain Codex is started by herdr, `codex resume <id>`. Same file, and it knows what was said | **built.** herdr starts `omp --resume <id>`. Same file, and it knows what was said |
| **model and effort** | **today**, shown and changed, `Minds.swift` | **small** to show: each turn begins with `turn_context` that has `model` and `effort`. **Work** to change: a list as in Claude Code (read, not tried) | **small**, both. The file has `model_change` and `thinking_level_change`; `/switch PROVIDER/MODEL` said "Session-only model", `/effort low` "Thinking set to low" |
| **weight and tokens** | **today**, `Weigh.swift`, `Tokens.swift` | weight **small**: `herdr pane process-info` has the process. How much of the limits is used stands in the conversation (`token_count`, `rate_limits`): **small**. Another token for one oracle alone: **no**, Codex signs in once for the account | weight **small**, the same way. What an answer used and cost stands beside it (`usage`). Another token: **no**, as with Codex |
| **turns counted** | **today** | **today**, `Turns.swift`: `task_started`, `task_complete`, `turn_aborted` | **built.** From the person's message to the answer with `stopReason: stop` |
| **found in the search** | **today** | **today**, `Recalling.swift`, in its own conversation | **built**, the same script with another reader |
| **shared** | **today** | **small.** `Share/ShareKeeper.swift:79` and `Door/Door.swift:237` ask for `claude`, since only of that one the words were known to be read right | **small**, after "chat read" |
| **its helpers** | **today**: a step "Had a helper do …", what they say among themselves is left out | **today** for the step: `spawn_agent` is told as one, `Reading.swift:217`. Each helper has a file of its own, so nothing of it gets into the chat (read, not tried) | **small** for the step: its tool is called `task`. The helpers' files lie in a folder beside the conversation (read, not tried) |

## What herdr said, each time

omx, started both ways in the same minute, with all its hooks:

| | `omx --direct` | `omx` (its own tmux) |
|---|---|---|
| ready, nothing said yet | `done` or `idle`, no conversation | `working`, no conversation |
| after the first message | the id is there; `working` for one or two seconds more, then `done` | the id is there; `working` |
| at work | `working` | `working` |
| asks for a yes | `blocked`, title `[ ! ] Action Required` | `working` |
| asks a question | `blocked` | `working` |
| finished | `done` | `working` |
| a message from herdr | taken | refused: "is no longer the pane foreground process" |

`blocked` comes half a second before the question is drawn. In tmux the real title is still there, one layer further in (`tmux display -p '#{pane_title}'`), and the chat can be read from its file all the same.

omp with herdr's extension: ready `idle`, at work `working`, a yes or a question `blocked`, finished `idle`, and the conversation is known from the first moment.

**herdr 0.9.5 is not one program.** The same number stands on the official one of December and on builds from the newest sources, and the two differ where it matters here:

| | official, 9 December | built from the sources of 1 January |
|---|---|---|
| omp, state | right with the extension; without it `idle` or `unknown`, always | right, from a signal that omp sends to its terminal (OSC 7501) |
| omp, which conversation | from the extension | **nobody knows**: the extension's report is answered with "ok" and dropped, as soon as that signal has come |
| omx, state | `working` for ever: the report that omx makes at its start stays | right |
| omx, which conversation | after the first message | after the first message |

**omp guesses what one will write next** and shows that in the empty field after every turn, as it comes (`composer.predictions`; each guess is one more request that is paid for). It has the grey of omp's theme, and by that the app tells it from
half-written words. The grey is read from the `π` in the line above, and that one has another colour for 0.3 s after each turn: what looks like words is looked at twice.

**An omx that is cut off closes its folder.** When the terminal of an `omx --direct` is closed under it, or its computer goes off, its note about itself stays in the folder (`.omx/state/session.json`), and from then on omx
starts nobody there: "Selected session pointer is stale-dead and is preserved". That is its own rule: a person shall look, and move the file away. So the app ends each of them with its own key before its terminal goes, and when omx
refuses a folder for that reason it says which file it is.

So the app believes herdr and looks for itself where herdr cannot know: the title, the end of the file, the files that a program holds open. `native/scripts/agents.sh` was green with both.

## One place in place of twenty

Today 36 lines name a kind (`agent == "claude"`, `--kind claude`). Each of them means something else: "has a field that can put a draft aside", "its end is known", "its file can be read". So the question is asked by
what is meant, and one table answers:

```swift
/// Nothing else in the apps asks for a name
public struct AgentKind {
  let id: String                 // as herdr calls it: "claude", "codex", "omp"
  let name: String               // as people call it: "Claude Code", "Codex", "omp"
  enum Can { case sleeps, minds, tokens, weighs, serves, shares, sprouts, mail, pictures, hides }
  let can: Set<Can>              // what a button, a menu or a script needs
  enum Field { case lines, arrow, corner, unknown }
  let field: Field               // how its field and its questions look, and whether a key puts a draft aside
}
```

- `body.can(.sleeps)` stands where `b.agent == "claude"` stood. A kind that nobody knows can do nothing but be seen, and no button offers more.
- omx is not a kind of its own for herdr, and not for us: it is `codex` with another way to start. Which way it was started is seen from its parent process (`node …/omx --direct`) and kept with one that sleeps, so that it wakes
  the same way.
- What a kind cannot do is said where a person looks for it: on its card under Apps, and in the words of the refusal ("Codex has one sign-in for all: no token of its own").
- The iPad has the same table. An older app that gets a kind it does not know shows the chat and offers nothing else, as today.
- `scripts/kinds.sh` holds the door shut: it fails when a new line outside the table asks for a kind by its name.

## The steps, the smallest useful one first

| issue | | done when | |
|---|---|---|---|
| 1: #181 | **omp is listed, and its chat can be read and written to**: the id out of the path, a reader, the draft in its field respected | an omp oracle stands in the list with its state; its real conversation reads as it was said; a message arrives, also at work; a draft in its terminal is never sent along | **built** |
| 2: #182 | **One table in place of the names** | `scripts/kinds.sh` finds no name outside the table, and every check of Claude Code is as green as before | **built** |
| 3: #183 | **A question and a yes or no of Codex and omp are answered from the app** | real screens of both are read right; keys from the app answer them; what does not fit is no question | **built** |
| 4: #184 | **omx is there before its first message**, and a message that ends in `@name` goes out | a fresh omx and one just woken stand in the list; the last word of a message never stays behind | **built**, also for an omx that was set up for one project alone. Left: an omx inside its own tmux |
| 5: #185 | **Sleep and wake** for Codex, omx and omp | each ends, is listed as asleep, and comes up again in the same conversation, omx as omx | **built**, except an omx that was set up for one project alone |
| 6: #186 | **New session** with Claude Code, omx, Codex or omp | the choice is there where the program is; trust and other first questions come back to the person | **built**, on the page for a new session, on the iPad, and as `desk new … --with omx` |
| 7: #187 | **Model, effort, weight, turns, search, pictures, sharing** | each cell above that says "small" is built, and a check holds it |  |
| 8: #188 | **A card for each kind under Apps** | the card says what works, what does not, and on which computers it was found | **built**: *What runs the oracles*, on the Mac and the iPad |

omx in tmux stays as it is: seen, read, and said so. It is not a step, because the answer to question 1 makes it rare.

## What a trial needs

`native/scripts/agents.sh` starts a real omx and a real omp, when they are installed, in a herdr session of its own, with an empty home and a stand-in for the model (`native/scripts/real/model.ts`): it can answer, work, run a command and
ask, on a word. Nothing is signed in, nothing is paid, and the session is closed afterwards. Oracle One reads both, writes to them and answers them there. Worth a run after every update of omx, Codex, omp or herdr.
Real screens of both lie in `native/scripts/real/screens` (`codex-…`, `omp-…`, also from a terminal of 58 columns), and `reach.sh` reads each of them on every run.

Found on the way, for whoever goes on:

- Ctrl+C in an empty field **ends** Codex. To leave it, only `/quit`.
- An omx that was set up for one project alone cannot take up a conversation again, by nobody's hand. While it runs, its Codex notes where the conversation lies, and that is in a home which omx makes for this one run
  (`.omx/runtime/codex-home/<run>`) and clears away at the end. A resume looks there: "no rollout found". So the app does not let such a one sleep, and says so.
- omx lets only one run in a folder. When another one was opened there meanwhile, the one that sleeps cannot wake ("session_pointer_owner_conflict"); the app says that, too.
- A plain Codex leaves its conversation to the server beside it, and that one may hold it for a while after `/quit`. Whoever looks whether somebody has it already must not count `codex … app-server`.
- Taken up by its id, Codex goes on with the model, the effort, the rights and the sandbox of its last turn.
- Of a program that has ended again a newer herdr says "idle", for ever, when somebody had given that terminal a name. Whether it still runs is asked of the processes: `herdr pane process-info`, and there is only the shell.
- omp scrolls a draft that is taller than its field, and nothing on the screen says so.
- An omx that was killed with its terminal does not start again in that folder: "session pointer … is stale-dead and is preserved". `omx session lock inspect` and `recover` are its own way out.
- omx may ask at its start whether it shall update itself; `OMX_AUTO_UPDATE=0` keeps it quiet.
- omp as it comes needs a newer bun (1.4.4) than some computers have.
