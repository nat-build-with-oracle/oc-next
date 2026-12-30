# A plugin that draws by itself: the compiled guest

A plugin (docs/plan-plugins.md) names parts, and our app draws them. A **guest** is its native face on a Mac: a `guest.swift` beside `plugin.ts`, a SwiftUI view that an oracle wrote. It
draws inside the window of Oracle Desk, from a process of its own. Everything else stays with the WebAssembly: it calculates, keeps, has the tools and what was allowed, and gives the closed
parts. An iPad, an iPhone, and a Mac where the guest is not switched on, has crashed or took too much, show those.

`native/plugins/orbit` is the first one: the computers as suns, the oracles round them.

## The model in six sentences

1. A guest is handed one value, `"guest"` in its plugin's answer to `view`, and with it the language, its size, light or dark, and whether it may move now. It knows nothing else.
2. It can say three things: `press`, `open` an oracle that stands in its value, `link`. They count only when a hand of the person's was on it a moment ago.
3. It runs behind the sandbox of the App Store, and we take away again what that leaves open.
4. We compile it here, from the source that the person said yes to, and write everything round it ourselves.
5. macOS asks the person for a switch of its own, and there is no way round that, also not for us.
6. It lives while somebody looks and a minute longer, and it is ended when it takes too much.

## The words between the app and a guest

| To the guest | |
|---|---|
| `show { place, lang, moves, value }` | when one of them is another one. `value` is the JSON of `"guest"`. The answer says that it has drawn |
| (by itself, through macOS) | size, light and dark |

| From the guest | What we do |
|---|---|
| `press(name, value)` | the plugin's `press`, when that button stands in the newest parts, or the plugin named it in `"presses"`. As from a button of ours |
| `open(id)` | opens the oracle, when its id stands in the parts or in the value |
| `link(address)` | shows the whole address, with *Open* and *Do not open*. Only https, only plain letters |
| `scroll(x, y, …)` | two fingers over it, that it had no use for, move the page under it. Only while they really are there |

Ten in five seconds, not more, and none of them without a press of a mouse on it in the last second and a half. More than 240 words in a second are lost before our main
thread hears of them. The line itself asks for the very program that was looked at
(its `cdhash`): another one that macOS starts under the same name gets no word, and nothing of it is seen.

## What stands round it

- **The sandbox** (`com.apple.security.app-sandbox`) and no right beside it: no files of the person, no network.
- **And less than that.** The sandbox of the App Store lets a program open links and files in other programs, start programs, read the clipboard and the keychain files. Four lines in the signature
  (`com.apple.security.temporary-exception.sbpl`: `deny lsopen`, `process-exec* process-fork`, the clipboard's service, `~/Library/Keychains`) take that away. They hold from the first
  moment. Apple does not document this key; `guests.sh` proves each of the four, and the check refuses a guest without them.
- **The shape.** One app that holds it, a script of two lines that does nothing; one extension; our two `Info.plist`; only the libraries and public frameworks of macOS. We write all of it, and look at
  it again from the disk before macOS is told, and each time before it is used.
- **Signed ad hoc**, never with the person's certificate, with the hardened runtime.
- **Windows** that it opens are closed (menus, sheets and popovers, too). After five it is stopped.
- **Our own apps have the hardened runtime now** (`scripts/app.sh`): before, a library could be slipped into them at their start.

What is left: it has a folder of its own that it can write in, and it sees the pointer over its place. It could draw something that looks like a part of our app inside its place; over it always
stands *Plugin* with its id, drawn by us.

**Compiled here, from the source.** So what is shown as source is what runs, and an agent cannot say one thing and send another. The compiler runs nothing of the source: Swift has no code that runs while it
is compiled, besides macros, and a guest can only use those of Apple's own toolchain. It takes 3 to 20 seconds, once for each version; after the first second the person reads that it is being made ready. A mistake in the
compiler itself would be a way in; so would be one in every other program that opens files of an agent. **On a Mac without a compiler there is no guest**, and the closed parts stand there. (At first a program that came
with the source was taken then. Nobody could have told whether it was made of that source.)

## The two yeses

1. **Ours**, in Oracle One: the card says *Draws its page by itself*, how many lines, that this Mac compiles it, and where that page is; a button leads to the source. The hash that the button carries is made of `guest.swift`, too, so a yes
   belongs to that source. A new version with another `guest.swift` always waits, also where a plugin with no grant would go live by itself.
2. **macOS's**: when the page is open for the first time, *Show the switch* opens a sheet with one sentence of ours, and under it macOS's own list.
   macOS knows one name for all languages, the English one, so in Thai the sentence says both.

## Life

| | |
|---|---|
| The page is on the screen | it runs. The closed parts stand there until it has drawn, and then one fades into the other |
| away, hidden, or another page | a minute longer |
| more than a tenth of a core for ten seconds, nobody touches it | ended, with how much it took. *Try again* is a press |
| more than 500 MB; five windows; a crash; no answer within 40 s | the same |
| the plugin is off or gone | ended, taken out of macOS's list, its files are removed |

Whether somebody touches it we see for ourselves: the pointer moved, pressed, or two fingers scroll, on its place, and no window of another app lies over it there. What the guest says of it counts for nothing. The one who made
it reads in `desk plugin list` how it fares: `"guest": "waits for macOS's switch …"`, `"draws"`, `"stopped: it took 40 % of a processor core while nobody touched it …"`.

`moves` is false at rest, with Reduce Motion, in Low Power Mode, and under a pointer that has lain still for 15 seconds while no fingers scroll.

## Where it is

| File | |
|---|---|
| `OracleGuest/GuestKit.swift` | what is compiled together with a guest: `Desk`, `Ink`, the extension round it, who gets two fingers, and a program for pictures: the view in a window that is never shown |
| `OracleGuest/GuestMaker.swift` | compiles, wraps, signs, paints |
| `OracleGuest/GuestCheck.swift` | everything that is refused, and how to mend it; the walls |
| `OracleGuest/GuestHouse.swift` | which there are, macOS's list, life and watchdog |
| `OracleGuest/GuestPlace.swift` | the SwiftUI view that shows a guest or the closed parts, the line, both sheets |
| `OracleCore/Plugins/PluginGuest.swift` | the guest in its plugin: its source, its places, the hash, its name, whom it may name and what it may say, what goes over the socket |
| `OracleDesk/PackPage.swift` | its page: `GuestPlace` round the parts, under the head and the mark that we draw |
| `OracleDesk/Guests.swift`, `GuestWords.swift`, `GuestHelp.swift` | what the house needs of the app, and the steps of a check; `desk plugin … --guest`; `desk plugin help guest` |
| `OracleOne/GuestPart.swift` | its part of the card |
| `scripts/guest-point.sh`, `scripts/guests.sh` | the place for guests in a bundle; the proof |

Made ones lie in `~/.config/oc-next/guests/<desk or desk-lab>/<id>/<version>/`, each version in a folder of its own: made in the place of the old one, macOS lost it when it was told that the old one is gone. Each app has a point of its own (`<bundle id>.guest`), so the Lab and Oracle Desk ask for a switch each.
