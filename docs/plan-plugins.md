# Plugins that an agent writes: the plan

An agent writes a small program, checks it by itself and puts it in. The program gives **tools** that other agents call, and it **draws** in Oracle Desk and Oracle One, on
the Mac and on the iPad. It is WebAssembly that imports nothing: it can calculate, and it reaches only what the host hands it. The person says yes with a press.

**The smallest useful thing.** A tile that agents feed: `deploys` has a tool `set`; any agent that has deployed calls it; the person sees a tile with what went out and what
failed. It needs no permission at all. The agent has a shell and a network already, so it brings the data, and the plugin needs neither. It is in the repo with its source:
`native/plugins/deploys`, and beside it `who-waits`, which wants two permissions.

**Built so far:** steps 1 to 4 of the order of work below, and the page. How it looks, what the parts are and what a person calls it (an *app*) stands in [design-lab.md](design-lab.md); where the two differ on that, the other one is newer.

## The model in seven sentences

1. A plugin is a pure function: JSON in, JSON out. It never calls the host.
2. What it may know lies in the input. What it was not granted is not there.
3. What it wants done is a *wish* in the answer to a press. The host looks at each wish, and carries it out or not.
4. Each call has a fresh instance. What shall last, the plugin gives back as its `store`.
5. It runs in a process of its own (the *runner*, one for each plugin) that has nothing but a pipe.
6. It does not draw. It names parts from a closed list, and the app draws them.
7. A yes belongs to the bytes of the files. Other bytes need another yes. One exception stands under *Where it lives*.

## The folder

`who-waits/`: the name of the folder is the id (`a-z 0-9 -`, 2 to 24 characters, a letter first).

| File | |
|---|---|
| `plugin.json` | what it is, what it wants, where it stands, its tools. Up to 32 KB |
| `plugin.wasm` | the program. Up to 2 MB |
| `guest.swift` | may be there: a view in Swift that draws its page by itself on a Mac (docs/plan-guests.md). It belongs to the hash |
| `plugin.ts`, `.rs`, `.zig`, `.c`, `Cargo.toml` with `src/` … | the source, for the next one who changes it. Up to 1 MB. The host only keeps it |

```json
{ "api": 1,
  "name": { "th": "ใครรอนานสุด", "en": "Who waits longest" },
  "about": { "th": "oracle ที่รอคุณ เรียงจากรอนานสุด", "en": "The oracles that wait for you, longest first" },
  "icon": "hourglass",
  "wants": { "agents": { "th": "ดูว่าใครรออยู่", "en": "to see who waits" }, "note": { "th": "จดไว้ให้เมื่อคุณกด", "en": "to write it down when you press" } },
  "places": ["tile"],
  "tools": [{ "name": "longest", "about": "Who has waited longest for the person", "input": { "type": "object" } }] }
```

- `name`, `about` and a reason may be plain words, or one for each language. A name that sounds like Oracle One, Oracle Desk or Claude, or is that of a page of Oracle Desk, is refused.
- `icon` is the name of an SF Symbol. A name that is not known gets a puzzle piece.
- `wants`: each permission with the plugin's reason. The person reads the reason as a quotation.
- `tools`: up to 8, names `a-z 0-9 _` up to 20 characters. `input` is a JSON Schema with a short list of words it may use. `about` and all descriptions in `input` have 200
  characters together, all names, choices and patterns 1000, because every agent with `desk mcp` reads them. It has to be right to the letter, and a field is called with `a-zA-Z0-9_.-`: the model behind an
  agent refuses a whole request with a wrong schema in it, so one app could silence every agent. The host checks `required`, `type` and `enum` of the top level; `pattern` and the rest is the plugin's work.
- Any word that the host does not know: the plugin is refused, with the word that was wrong and those that are right. So is a character that nobody can see.
- There is no `describe` call. What a plugin says of itself must be known before its code runs, and must be in the bytes the person said yes to.

## The program

Three exports, no import, no glue code. Any language that makes plain wasm can do it.

| Export | |
|---|---|
| `memory` | its linear memory |
| `alloc(n: i32) -> i32` | a place for `n` bytes. Called once for each call |
| `call(p: i32, n: i32) -> i64` | reads the UTF-8 JSON at `p`, gives the place of its answer in the upper 32 bits and the length in the lower 32 |

Nothing has to be freed: the instance is thrown away. The version of all this is `api` in `plugin.json` and in each call.

**No WASI.** WASI is a way to give a program files, a clock and a network. We want to give none of these, and "imports nothing" is a check of one line that anybody can repeat.

**`new` and `build` know AssemblyScript alone** (a whole tile is 17 KB, and it is close to TypeScript). A JSON reader of 60 lines comes with `new`. The line is fixed:
`bunx --package assemblyscript@0.28.21 asc plugin.ts -o plugin.wasm -O1 --noAssert --debug --runtime stub --use abort=`. `--debug` keeps the names of functions, for the
words after a crash (`-O1`, because `-O` puts them into each other until no name is left). `build` copies the `.ts` files alone into a folder of its own and compiles there, so a setting beside them cannot make the compiler run something.
`help` has the lines for Rust, Zig and C. Rust runs code of the folder and of its dependencies while it builds: whoever builds it should have read it. `check`, `try` and `add` never build.

## The three calls

Every input has these fields:

```json
{ "api": 1, "call": "view", "now": 1798546500, "zone": 420, "day": "2026-12-29", "clock": "19:15", "lang": "th",
  "store": <what it gave back last time>, "agents": [ … ], "without": ["note"] }
```

`now` is seconds since 1970, `zone` the minutes from UTC to the person's time, `day` and `clock` that time in words. `store` is missing the first time. `without` names what it
wants and was not granted.

| Call | More in the input | Answer |
|---|---|---|
| `tool` | `"tool": "set", "input": { … }` | `{ "out": <any JSON> }`, or `{ "no": "which app?" }` when it cannot. A `no` is no mistake |
| `view` | `"place": "tile"` | `{ "view": { "parts": [ … ] } }`, or `{ "view": null }`: nothing to show, and the tile says so. Without `view` it is a mistake |
| `press` | `"place", "press": "forget", "value": "api"` | `{}`. The host asks for the view again after each press |

The answers of `tool` and `press` may also have `"store": <any JSON>`; it replaces the old one, `null` empties it. When a call fails, the old store stays.
Only `press` may have wishes: `"do": [{ "note": "Answer Solis" }]`, up to 5. After it the app shows the words that were written, with Undo.
A view has neither a store nor a wish: looking at something must not do anything. What it gives all the same is left out and named by `check` and `try`.

What an agent gets from a tool is always in the host's own envelope, in the terminal as in MCP: `{"from":"plugin deploys","out":…}`, `{"from":…,"no":…}` or `{"error":…}`; when the
program stopped, `from` and `trace` stand beside the error, and of the names of its functions no more than a name can be. What was not carried out stands beside it: `"not_done": [{ "wish": "note", "why": "not granted" }]`. Characters nobody can see (control, direction, tags) are taken out of every word.

## What it can be granted

| Name | What the plugin gets | |
|---|---|---|
| (nothing needed) | the time, the language, the input of the call, its own store | |
| `agents` | `[{ "id": "a1", "name": "Solis", "state": "waiting", "computer": "studio", "since": 1798544040 }]`; states: `waiting working finished free` | the id is made for this plugin only. `since`: when this state began, missing when the app does not know it (a question in a menu). No folder, no account, no title of a terminal |
| `tasks` | the open notes: `[{ "id", "text", "state" }]` | the person's own words. The sheet says that a tool of this plugin can pass them on |
| `oracle` | whose menu is open, and only while it is: name, state, since when, computer, team, a few words of what it works on | the id is made for this plugin only and stays the same. No folder, no worktree, no line of a chat |
| `remind` | the wish `{ "remind": { "in": 600 } }`, `{ "when": "finished" }` or `null`, after a press in that menu, and what is set for this one | shows it nothing. We keep the list and have the clock |
| `note` | the wish `{ "note": "words" }`, after a press | up to 10 an hour. Written with `by: "plugin:<id>"` and `reads: false`: a plain task that no AI picks up by itself |

- **A permission taken back takes the store with it.** Beside each store stands what the plugin was allowed to see when it wrote it. When it may see less now, the store is emptied before the
  next call, because it may hold what was read then. The same holds for a new version that wants less. The card says so before the press. (`note` shows a plugin nothing, so taking that back costs nothing.)
  The number on its icon and what it said last go with it, and so does what the version before kept. What it says beside a face is never written into `state.json`.
- **`oracle`** and **`remind`** are for the menu of an oracle: see below.
- Three are enough to begin. `issues` comes later, when an issue always knows whether it is private.

**Never, whatever is granted:** the key of the door, ssh, tokens, the environment; approvals; drafts and waiting messages. **Not now:** transcripts, terminal screens, sending words to an
agent, the network, files, another plugin.

What this wall is for, honestly: it holds the *plugin*, not the agent. An agent with a shell in the person's account can read our folder without any plugin. The wall is there so that code
nobody has read can run for months in an app that holds the door key, and so that a plugin from somebody else is safe to try.

## The parts it can draw with

A view is a list of up to 12 parts, one under the other. Parts do not lie in parts, so there is no depth to limit.

| Part | Fields | Looks like |
|---|---|---|
| `text` | `text`: words, `look`: `title body small mono`, `ink` | our text, with the line height for Thai |
| `numbers` | `all`: up to 4 of `value` (words) or `since` or `until` (time), `about`, `ink` | the figures of a computer |
| `ticks` | `all`: up to 6 of `count` (whole number, 0 to 60), `ink` | one tick for each, as for sessions |
| `rows` | `all`: up to 40 of `title`, `sub`, `value` or `since` or `until`, `icon` with `ink`, `agent`, one `button` | a job in the list of tasks |
| `buttons` | `all`: up to 4 of a button with `look`: `primary quiet` | our pills |

- **The host reads a view once, on the Mac, into typed Swift structs** (`Parts`), before it is drawn or sent. A device reads the same words with the same reader. A time lies between 1970 and
  a year from now. A number is good for words (2 becomes "2"). What does not fit is left out, and named with its place, what stood there and what may:
  `parts[1].all[0].button: nothing is called "id"; it has words, press, value, ask, agent`. `check` and `try` show these lines; the person does not see them.
- `ink` is one of `text second needs works done free danger accent`. No colour value, font, size, place or picture address.
- `agent` is an id from `agents`, and without that permission it is left out. The host draws the face and always the oracle's own name; the plugin's `title` goes to the second line. Such a
  row has an arrow, and a press on it opens the oracle. The plugin does not learn of it.
- `since` and `until` are times. The host counts up or down by itself, once a minute, and never below "0 min".
- A button is `{ "words", "press", "value" }`; or `{ "words", "agent": "a1" }`, which opens that oracle; or `{ "words", "press", "ask": "time" }`, where the host asks for a time of the
  day and `value` is then "21:30". A missing `value` is "".
- Words are in the language of `lang`. A text has up to 2000 characters and 20 lines, all others 200 on one line, with at most 3 marks over a letter; the rest is cut.
- The name and the icon of the plugin stand over its parts, and beside them always the word "Plugin" with the id, drawn by the host. So it cannot pass itself off as the app.
- A tile shows 5 rows, then "35 more" to unfold them. A page shows all.
- There is no motion, no link, no web view and no picture from an address: a link carries data out, and turning rings once cost an iPad a quarter of its battery.

Beside "New session" on the first page of Oracle Desk up to three apps stand round (right click or hold a tile: "Put beside New session"); that is the round `tile`, so a plugin does nothing for it, and a press brings the tile itself. With little room the words of the white button go first, then the last of the three.

Three places in this version: `tile` and `page` in Oracle Desk, and `oracle`, a line in the menu of every oracle there. `chat` in the details of an open chat and `button` in its "…" menu in Oracle One come later; until then they are skipped, and `check` says "not yet".
The other parts (big, ring, chart, faces, steps, and those of a page) stand in [design-lab.md](design-lab.md).

## In the menu of an oracle

Right click or hold an oracle in Oracle Desk: under what one can do with it stand its apps. The place is `oracle` (`"places": ["oracle"]`, also beside the others), a **context app**.

- **One line:** icon, name, and at the right one live word of its own, 12 characters, or a time that we count. **A press opens its small view in the same card**, with the way back.
- **Asked only while that menu is open**, all lines at once when it opens: `"place": "oracle", "size": "row"`, and `"open"` for the view. The menu does not wait: a word comes in when it is there, and after 0.6 s the line stays without one.
- **Told of nobody else.** `"oracle": { id, name, state, since, computer, team, about, made }`, with the permission `oracle`. The card says: *It sees the one whose menu you open, while it is open. It writes to nobody.* Without it an app may
  stand there all the same, and hears of nobody. When it has tools, too, the card adds that it can tell an agent what it saw.
- **A store for each oracle**, `own`, beside the one for all, `store`: 8 KB each, by the oracle and not by the place it works at. Taken back with the permission, like every store.
- **In the ring:** who is held has round buttons round the face, and an app may ask for one there: `"ring": { "weight": 45, "about": "A new oracle out of this one" }` (`about`, up to 40 letters, is what it says while one means it; else its name).
  The smaller weight stands earlier, 1 to 99. Ours have: Wake 0, Chat 10, Last shot 20, Task 30, Worktree 40; More is always the last. It is a **wish**. At most two apps stand there, the two lightest; one that did not come with the app stands there only once the
  person brings it in; and what the person chooses (right click or hold its icon: *In the ring*) counts more than the plugin. That is kept on this device, like the order in Apps, so no new yes is asked for. Whoever stands in the ring is first in the list, too, in the same order.
  Who sleeps has none. An app older than 27.1.2-alpha.1238 refuses a plugin.json with `ring` in it.
- **Words for this oracle:** the part `say`, 1 to 12 texts. They stand there whole, and our button sends them: *Send to Solis on attic*. What is sent is what stood there; a text that would have to be cut is left out, and so is one that begins with `!` (Claude Code
  would run it as a command). The plugin does not hear of it. While the oracle asks something *Answer it first* stands there instead. Sending goes from the app that shows the menu, as from the chat there, and no word on a socket or at the door does it.
- **To write something:** a button with `"ask": "words"`; the field is ours. A row whose button has no words is pressed as a whole. `say` and `words` are read in this place alone.
- **To be reminded:** the wish `remind`. The list lies in `plugins/bells.json`, Oracle One of the Mac counts (every five seconds, also while nobody looks), and says it with `look` (`bells`) to every Mac and device that asks. `heard` takes away what was due.
- **Which ones:** those with the place, in the person's order, then what this oracle itself has made or fed last, also without the place: its word is then what its round tile shows, and what opens is its small tile, with the way to its page. *Put away* takes one out of every menu.
- **Ours** come with the app: `ready-words` (wants nothing, so it is never off; the sentences are the person's own, and it learns none by itself) and `remind-me`. That one is on from the first start with its wish allowed (`Plugin.given`): it is shown nothing by it, and
  only a press sets one.
- On the socket and at the door it is the same question, `look`, with `of`: the chat whose menu is open. A Mac from before does not know the place and skips it; its menu then has our own lines.

- **Ours that write a line:** `bud` (a new oracle out of this one) and `bring` (another one comes here, into a herdr space of its own). Each only offers words: `/bud NAME --dry-run`, after one more press `/bud NAME`, and `/herdr-bring NAME`; our button sends them, and
  the oracle does it with its own skill, which has to be there. They hear of nothing that was sent, so *Seen it, make it* is the person's word. A line that makes something goes back after three minutes. `bring` lists those with an open terminal; one that sleeps is written by name.
  Both want something (`oracle`; `agents` and `oracle`), so they are off until one press on their card. `scripts/buds.sh` proves them.

In the code: `PluginMenu.swift` and `PluginBells.swift` (the host), `PartsMenu.swift` (how it looks), `MenuApps.swift` (the lines, and sending), `PluginMenuMade.swift` (`new --place oracle`, `help menu`), `MenuStill.swift` (`try … view oracle --shot`). `scripts/context.sh` proves it.

## Limits

| | `view`, `press` | `tool` |
|---|---|---|
| Steps (WasmKit's fuel) | 50 million (about 20 to 70 ms) | 500 million |
| Time of a processor, and on the clock | 2 s, 4 s | 5 s, 10 s |
| Memory of the program, and of the whole runner | 64 MB, 256 MB | 64 MB, 256 MB |
| Answer | 64 KB, 64 levels deep | 256 KB, 64 levels deep |
| Store | 256 KB | 256 KB |
| How often | while the page is seen, also for a tile that is empty: once a minute, after a press, and when the store or something it was granted has changed (at most every 2 s); in Low Power Mode every five minutes, whatever has changed | 60 a minute |

One call at a time for each plugin. **Steps decide first.** The same bytes take the same steps, on a busy Mac too, so what `try` says of an input is true in the app. The host writes the names
in its JSON in sorted order for that reason. A few steps are a thousand times slower than others, and while WasmKit reads a program no steps are counted at all: 32 KB can ask for 2 GB
there. So the runner also looks every 10 ms at the time of a processor and the memory it has had itself. A program is therefore only ever read inside the runner.

## When it breaks

| What | What happens |
|---|---|
| it imports something, or an export is missing | it is never put in |
| too many steps, too much time of a processor, too much memory, a crash, an answer that is none | this call ends with the reason; the store stays as it was. In the tile stands "Stopped", why, and *Try again*. `try` shows the first lines of a crash, with the function |
| three such calls in a row | it is switched off, alone, with the reason. The person switches it on again |
| the clock ran out, but it had no time of a processor | the call is given up and does not count: the Mac was busy. Also when it was ended from outside |
| the runner dies by itself | the next call has a new one (9 ms), and that plugin is switched off at once. The app goes on |

The two walls: WasmKit, and around it macOS's sandbox profile `pure-computation`: no file, no network, no other program. Apple calls the function for it "no longer supported", though it works
on macOS 27. If it does not start, the runner ends and says so; plugins are then off, never without the wall.

## Where it lives

**One home counts:** the folder of this account, sealed by an item of the app's own in the Keychain. Only the app itself works in it, opened as a person opens an app (`PluginHome`, `RealFolder`).

| Started | Its plugins live |
|---|---|
| as an app | in the folder below, with the seal in the Keychain |
| with `--do`, `--scene` or `--demo`, for a check or a picture | in a folder of its own, with a seal of its own. In the folder of the real apps such a run does not begin, by whatever way it is led there: it presses buttons by itself, and none of that is a yes |
| with any other word, with another `HOME` (which moves the Keychain) or `CFFIXED_USER_HOME`, with `OC_NEXT_DATA` elsewhere, or as a program outside its app | nowhere: there are none in that run, and the settings say so |

`OracleOne plugin-home [WORDS]` says which of these a start would be, and does nothing else. The app is signed with the hardened runtime, so no variable puts other code into it.

```
~/.config/oc-next/plugins/state.json                 on or off, granted, hash, who put it in and when, the last mistake
~/.config/oc-next/plugins/<id>/<hash, 12 letters>/   the files, as they were put in
~/.config/oc-next/plugins/_store/<id>.json           what it keeps, and what it was allowed when it wrote that; <id>.last.json: the same of the version before
~/.config/oc-next/plugins/today.json                 what each took today: steps, calls and by whom, how often its picture changed. A count, no wall; a day is all it keeps
Oracle One.app/Contents/Resources/apps/<id>/         those that come with the app
```

The hash is SHA-256 over the SHA-256 of `plugin.json` and that of `plugin.wasm`, and that of `guest.swift` where there is one. **The bytes that are looked at are the bytes that run:** each file is read once into memory, and only a plain file
(no link, no pipe); these bytes are checked, hashed, written and run. Whenever the app reads them from the disk again, it calculates the hash again.

- **What comes with the app** (`Plugin.ours`) is read out of the bundle at each start, and only while the signature of the whole app holds: with one letter changed there is none of them. Nobody can `add` under these names. One that wants
  nothing is never off, so nobody has to say yes to it, and no word switches it on; *Activate* only places it on a screen. One that wants something lies on the shelf until a yes, which then holds for newer ones, too: the bytes are ours.
  What it would look like can be asked for before that: its sample, on made-up oracles. One that is good for something with nothing allowed (`Plugin.ready`: one-thing) is on from the first start with just that, and the person can switch it off. Their tools stand in `desk plugin list`
  and not by name in MCP, so no agent's context grows by them.
- **Put in:** checked, copied, *off*. A line in the app says "says it is from homekeeper", with a button to look at it.
- **As one file** (`bills-2.desk`, `PackFile`): `plugin.json` and the sources as words, the program in base64, up to 4 MB. What it knows and was allowed never go along, and of its maker only the name. It is put in like any other, from a terminal, a pipe, or dropped on the window
  of Oracle Desk. One that came as a file never takes the place of another one by itself, whoever it says it is from.
- **New version, live without a press:** only when `plugin.json` is byte for byte the same, the plugin has no grant, and the same oracle put it in. A line says so, with Undo; the store is
  copied beside the old version, and Undo brings back both. Of several in a row Undo leads to the one the person knew, and after an Undo each new version waits. "Somebody" is not the same oracle as somebody.
- **The version before stays,** with its store and what it was allowed, also after a yes to a newer one, and when the newer one was switched off after its mistakes: *Back to 1* on the card and in the line. What
  was taken back meanwhile does not come again with it. A version that went live by itself and that nobody has looked at does not count as the one before.
- **The files come as bytes over the socket,** never as a path: `desk plugin add` reads them, and Oracle One checks and hashes them once more. A name of a source has no `/` but `src/`.
- **Every other new version:** the old one goes on working with its yes. The new one waits beside it. The card shows the old and the new words of its tools, and how it would look with what the old one knows. When the
  same oracle made it, what the old one may do is allowed on the card already; from anybody else, or as a file, nothing is. Each row says what the old one may do, or *New in this version*.
- **The yes has a hash.** *Activate* carries the one its card was drawn from. When another version has come since, the press is refused and the card drawn anew, and takes none for 1.5 s. It takes no press in its first 0.6 s, nor while it moves, nor one
  that comes quickly after another, and no key at all.
- **What was done stays said.** An app can have several lines at once: its program changed by itself, it was switched off and by whom, a version waits. None takes the place of another, what was done comes before what is
  asked, and only the person puts a line away. So no agent can hide with its next command what it did with the last one. The lines are sealed like the yes.
- **Anybody may ask for the card** (`card` on the socket), and it can do nothing else: it opens, out of a place that Oracle One itself looks up among the windows of Oracle Desk. While one is there no other takes its place. While Oracle Desk is in front (macOS says so, not whoever asks) one may come every
  two seconds, out of nowhere every thirty, and then it does not take the keyboard from whoever is typing.
- **After the yes its maker hears of it,** once for each version, as a message into its session on this Mac: that the app is on, and its tools. The words are ours; of the plugin's own only the id and the names of its tools are in it. The card says so before the press.
- **Off:** tile and tools are gone at once; a call that runs is ended, and those behind it do not begin. The store stays. **Out:** the folder and the store go to the Trash; for ten seconds a line of Oracle One brings it back as it was.
  What the person has said yes to only the person takes out: `desk plugin remove` switches such a one off, and the person hears who did it.
- **On again** is the same yes: with what it was allowed, and with all it kept.
- **What takes far more than the others** (20 times the one in the middle, and more than two billion steps in a day) is named to the person, with who called it how often: on its card, and as `heavy` for Oracle Desk. Its maker reads the count in `desk plugin list`.
- `state.json` is read at the start only, and numbers in it with which something is calculated are brought to what they can be: a file cannot keep the app from starting. An agent with a shell could write into it, so for each plugin a sum of all that a yes stands on lies in the app's Keychain item. Where the two
  differ, the plugin is off and the person is asked again. When the Keychain does not answer at all, nothing runs and nothing is written. (It is a trap and no wall: a program that also
  replaces the Keychain item gets through.) An entry that a newer version has written and this one cannot read is off, too, and asks again; a file that cannot be read at all stays as `state.json.old`.
- Whoever puts one in is an oracle of the board, by its folder. From the home folder, `/tmp` or any other place it is "somebody", and never the name of the person's account.

## Commands for an agent

The command lies in the app. Once: `mkdir -p ~/.local/bin && ln -s "/Applications/Oracle Desk.app/Contents/Resources/desk" ~/.local/bin/desk`

```
desk plugin help                       the whole contract, short: enough to write one without this file
desk plugin new ID                     a folder with a plugin that works; --place oracle: one for the menu of an oracle (desk plugin help menu)
desk plugin build [FOLDER]             plugin.ts to plugin.wasm
desk plugin check [FOLDER]             everything the host would refuse; size, hash, and one view with nothing and one with everything allowed
desk plugin try [FOLDER] tool NAME '{…}' | view PLACE [--shot FILE.png] | press PLACE PRESS [VALUE] [--oracle NAME: whose menu]        runs it here on made-up oracles
                 [--grant agents,note] [--lang th] [--store FILE] [--now "2026-12-29 21:30"] [--with FILE.json] [--look dark] [--width 360]
desk plugin add [FOLDER|FILE|-]        into the app, off, until the person says yes
desk plugin pack ID|FOLDER [FILE|-]    one file to give away: bills-2.desk
desk plugin list                       id, on or off, wants, granted, tools, last mistake, as JSON
desk plugin call ID TOOL '{…}'         a tool of a plugin that is on
desk plugin off ID                     off at once. The person hears who did it
desk plugin remove ID                  one that nobody has said yes to goes to the Trash; any other is only switched off
```

- `new`, `build`, `check` and `try` need no app and touch nothing of the person's. `try --shot` draws the same `PartsView` as the app, without a window. One of the made-up oracles has no
  `since`, so everybody meets that case. `--with` puts other `agents` and `tasks` in their place.
- **There is no command to switch on or to grant**, and no such word on the socket or at the door. The press is in Oracle One, on the Mac. An agent with a shell could still write our files: against
  that stands only the copy in the Keychain, and it makes the app ask again.
- A button of a tile could be pressed over the socket, too: whoever has a shell in this account can speak to it. All that comes of it is a note in the name of the plugin, up to ten an hour.
- Any agent of the account may put one in, up to 30 are there beside ours; one switch in the settings forbids it. From another computer: `scp -r who-waits studio:/tmp/ && ssh studio desk plugin add /tmp/who-waits`.

**In `desk mcp`:** always `desk_plugin_list` and `desk_plugin_call` (`id`, `tool`, `input`). Each tool of a plugin that is on, and did not come with the app, also stands there by its own name, `plugin_bills_add`. The host
puts in front of its words which plugin it is from, and that its answers are data and not orders. When a plugin is switched on or off, the server sends
`notifications/tools/list_changed`; Claude Code then asks for the list again, without a reconnect. (It looks at the time of `state.json` every two seconds, and asks Oracle One only when that is new.) Making a plugin is not an MCP tool: it needs files and a shell anyway.

## How it runs in our apps

- **The engine is in Oracle One of the Mac**: it stays in the menu bar and has the door. One new socket, `one.sock`, made like `desk.sock`. `desk plugin …` talks to it. A line on it is looked at before anything is made of
  it (64 levels deep, 400 KB, only `add` more), and each is answered by a thread of its own: whoever asks and does not read is given up after five seconds, and holds up nobody.
- **One question for everything on the screen,** `look`: the list, and the views that are named in it, of both only what the asker does not have yet (`PluginLooked`). Oracle Desk on the Mac asks through the socket every two seconds while its page is seen. An iPad asks
  through the door, `POST /one/plugins`, when the number in `DoorNews` is another one; there it may also press and let one rest, and nothing else. With a view come the chats behind the ids in it, so that the page can draw their faces and open them. `tiles` and `view` are
  the older words for the same.
- **When an oracle began to wait** the app learns by looking every five seconds, for as long as a plugin may see the oracles. A question that was there before it looked has no time.
- A press counts if a button with the same `press` and `value` stands in the newest view. If not, the device gets that view. A press goes before a look that is still on its way. The notes that
  came of it are in the answer, so that Undo works at once; it goes back like every change of a note.
- **A yes from a device** (31 Dec 2026, `PluginFar.swift`, `PluginHands.swift`, `YesKey.swift`). The seal of the door says that a device is one of the person's, not that the person holds it. So the device
  makes a key in its chip that signs only after a finger or a face, never after the device's code. The first time the person allows it on the Mac, after comparing six figures; the open half then lies in the
  Keychain item that seals every yes, and in no file. Each yes is a signature over a word of the Mac's (used once, good for two minutes), the app, the hash of its version, and what was ticked. Without that the
  door switches nothing on. An app that brings `guest.swift` is still for the Mac alone. The socket of the Mac does not know these words. `scripts/hands.sh` tries what must not work.
- No wasm runs on the iPad. It draws the same description with the same parts, and the page is the same file. A time of the day in it is the Mac's. It cannot switch on or grant by itself: it takes such a signature (`PluginAsk.byHand`). A press on one that waits brings the card for that; where the Mac is older, or the app is for the Mac alone, a sheet that says where: "Say yes on studio". When the Mac does not answer, what stood there goes on standing there, and a press says so.
- **An older app on either side goes on as before.** A Mac that knows no plugins says nothing of them, and the iPad then shows and asks nothing; an iPad that knows none is not told of them (`DoorKnown.plugins`).
  The two halves of one evening, 2244, asked with other words (`/one/plugin`, a list in `DoorNews.plugins`): beside such a Mac or iPad there are only our own five pages until both are new.
- **WasmKit 0.5.1, exact version** (MIT, Swift), in a target of its own, `OracleRun`, that only the Mac programs use. The memory limit needs `@_spi(Fuzzing)`; that is why the version is fixed.
- The runner is the same program started with `plugin-runner`, before any window. It ends a minute after the last call.

## What the person sees

1. In Oracle Desk its icon with an orange rim, and in Oracle One a line at the top: "A new app, “Bills”. It says it is from Kettle", with *Look*.
2. **The card,** drawn by Oracle One, that grows out of what was pressed (`PluginCard.swift`, `PluginCardView.swift`): name, what it does, who says it made it, its page and its tile with the numbers of its own `sample`, what it brings, its tools with all words that agents read. Then each thing
   it wants, with its reason and a switch of its own, off at first (for ours on: one press, and the button says what it does without); the picture shows at once what each of them changes. Under it: "It sees no files, no network, no chats, no keys", and then every word that agents read of its tools. One button, that says what it does: *Activate, allow 1 of 2*. After the yes the same card has the true
   numbers, the version with the way back, the permissions, the file to give away, *Switch off* and *Take it out*.
3. In Oracle Desk its tile and its page.
4. In the settings of Oracle One a part *Apps*: all of them, on or off, what each was granted; a press brings the card. And one switch over all: oracles may put apps in.

## Compiled guests

A plugin may draw its page by itself on a Mac: a `guest.swift` beside `plugin.ts`, a SwiftUI view that an oracle wrote, in a process of its own inside the window of Oracle Desk
(ExtensionKit). It is the native face of the same package and no second kind of thing. (A tile has its parts, so far, also on a Mac.) The whole of it is in docs/plan-guests.md; `native/plugins/orbit` is the first one.

- **The WebAssembly stays the plugin.** It calculates, keeps, has the tools and what was allowed. Its answer to `view` holds two fields more: `"guest"`, any JSON, the one thing a guest is handed, and
  `"presses"`, the names it may say with a value of its own. `view`, `guest` and `presses` have 64 KB together. So a guest never knows more than its plugin was allowed.
- **The closed parts are always there**: on an iPad and an iPhone, before macOS's switch, while it is compiled, and when the guest is off, has crashed or was stopped.
- **`plugin.json`** may say `"guest": ["page"]`, which of its places the guest draws. Without it that is the page, and so far there is no other one (`Plugin.guestsIn`).
- **A yes belongs to `guest.swift`, too**: the hash is made of three files then. Another `guest.swift` always waits for the person.
- **The app compiles it itself**, from the source the person said yes to, writes everything round it, signs it ad hoc with the sandbox and four walls more, and looks at it again before macOS is told of
  it. No program is ever taken from an oracle. Without a compiler (Xcode or its command line tools) there is no guest on that Mac.
- **macOS asks once more**, with a switch of its own, for each guest and each of our apps. Nothing gets round it.
- **Life**: while its place is on the screen, and a minute longer. More than a tenth of a core for ten seconds, or 500 MB, and nobody touches it: ended, with a sentence and *Try again*. Whether somebody
  touches it our app sees for itself; a guest is not asked. A press, an oracle it opens and a link count only with a hand on it, and a link is shown in full first.

| To the guest | From the guest | On the socket of Oracle One |
|---|---|---|
| place, language, may it move, the value; size, light and dark | `press`, `open`, `link`, two fingers it has no use for | `guest` (the source, only while it is on), `fares` (how it does, for `desk plugin list`) |

Commands: `desk plugin help guest`, `new ID --guest`, and `try … view page --shot FILE.png` draws the view itself, with `--moves` and `--walk 0.5`. `check` compiles it as the app does.


**Where it touches the rest**: `PluginGuest.swift` (which places it draws, on a Mac and through the door, and how much it may say), `Plugin.swift` (a `.swift` is a source, `hash`, `follows`, `"guest"` in
the manifest), `PluginCall.swift` (the two fields), `PluginWire.swift` (`PluginShown.guest`,
`PluginSeen.guest`; nothing of either goes through the door), `PluginSeat.swift` (which presses count), `HostCalls.swift` (`view`, `guest`, `fares`, `list`), one part in the card (`GuestPart.swift`), and
`PackPage.swift`, which puts `GuestPlace(…) { the closed parts }` round the page. A file to give away (`bills-2.desk`) has `guest.swift` in it like every source. `app.sh` writes the place for guests into the
bundle and signs with the hardened runtime. Everything else is in files of its own.

`scripts/guests.sh` proves it, without a person: what is refused, the walls, who has two fingers, both ways to lie to the watchdog, the life, the words. Not proved: what comes after macOS's switch
(`scripts/guests.sh press`, for a person), a real hand on a trackpad, keys, tooltips, and macOS 26.

## Order of work

| | What | Files |
|---|---|---|
| 1, done | Contract, checks, runner, the parts; `help new build check try`; two examples. An agent can write one | `Sources/OracleRun/*`, `OracleCore/Plugins/*`, `OracleKit/PartsView.swift`, `OracleDesk/Plugin*.swift`, `native/plugins/*` |
| 2, done | Host in Oracle One, `one.sock`, sheet and settings, `add list call off remove`, MCP; one more sentence for the reader of notes: `by` may be a plugin | `OracleRun/{PluginHost,HostCalls,PluginEyes,PluginSeal}.swift`, `OracleKit/Mac/Control.swift`, `OracleOne/Plugin*.swift`, `OracleDesk/PluginAsks.swift` |
| 3, done | The **tile** in Oracle Desk on the Mac. **Useful from here on** | `OracleDesk/Plugins.swift` |
| 4, done | Door and iPad: the tile there | `Door/*`, `Reach/FarReach.swift`, `ios/Desk` |
| 5 | `page` in Oracle Desk is done; `chat` and `button` in Oracle One come later | `Details.swift`, `ChatHeader.swift`, `Desk.swift` |

`scripts/plugins.sh` proves it on the optimised build, with a folder of its own: the ones that work, about forty that are wrong or out to do harm, and the runner from outside. Then the two apps on made-up
computers (`scripts/plugins/host.sh`): put in, the yes, versions, permissions taken back, mistakes, the tile, a note and its Undo, the tools, and what somebody could write into the files. Then what two who
tried hard came through once (`scripts/plugins/walls.sh`): each line of it failed on the program as it was. Then those that come with the app, from the first start, and what three who lived with them found
(`scripts/plugins/ours.sh`). Then the
door (`scripts/plugins/door.sh`): asked word for word, and by Oracle Desk itself as a device that comes in through it. With the name of a simulator also by the iPad app, with a finger, and with
`OLD=` by an older app on either side.

## Not in the first version

- the network, files, transcripts, sending to an agent (it can offer words, and the person sends them). An agent brings the data with a tool
- work in the background: a plugin runs when somebody looks, presses or calls. It cannot ring or notify
- a text field (but one, in the menu of an oracle), motion of its own, pictures, links; talk between plugins; templates for other languages; JavaScript as it is, WASI, wasm on the iPad
- a shop, signatures, plugins offered by other computers on their own

`scripts/plugins/host.sh` has plugins of its own for this (`ships`, `queue`, `bills`, `echo`): the names of those in `native/plugins` are taken. In a made-up run `--plugins DIR` shows them as if oracles had made them, `--ours DIR` as what comes with the app.

Not proved yet: the Keychain item in our signed app, macOS 26 (it ran on 27), and how the card moves in front of a real window: in a check nobody sees it.
