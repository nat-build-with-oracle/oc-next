# The kit: how a look is built

Three Mac apps, one core. **OracleCore** talks to purrbot and holds the state. **OracleKit** has everything that behaves
but has no look. An app (`Sources/OracleMaus`, `OracleGrok`, `OracleOpen`) is only its look: SwiftUI views on top of these.
Read the sources, they are short: `Sources/OracleCore/{Types,Conversation,Store,Actions}.swift`, `Sources/OracleKit/*.swift` and
`Sources/OracleKit/Mac/*.swift` (`Touch/` is the same for phones: [ios.md](ios.md)).

A fourth look is a folder `Sources/Oracle<Look>` with its own `@main App`, a target of that name in `Package.swift`, and its
short name in `scripts/app.sh` (the list behind `all`) and `scripts/icon.swift`. The quickest start is a copy of the look that
is nearest to what you want.

## Core: what to show and what to call

`OracleStore` (main actor, observable). Views read it and are redrawn by themselves.

- Lists: `oracles`, `groups`, `fleet` (sessions running on this Mac), `topics(of:)`, `teams`, `bots(of: team)`, `recent`
  (everything one talks to), `needsYou` (longest wait first), `working`, `unread`, `find(words)`, `jobs`, `workers`.
- A row is a `Chat`: `name about face state last at unread news draft pinned muted queued asks team leads bot members place`.
  `state` is `.needsYou .failed .working(Doing, since) .awake .asleep`. An oracle that is also in a team is one chat with
  one id; `Team.bots` holds chat ids.
- An open chat is a `Conversation` (`store.conversation(id)`): `phase messages hasOlder turn queue newFrom problem`, and the
  text field's own `draft files quote` (bind to them with `@Bindable`).
- A `Message`: `author (.me .oracle .note) name text files steps took plan failure delivery at`. `turn` is the answer being
  made: `doing since text steps plan own name stopBy`. Old messages have no time (`at == nil`): show none, never invent one.
- Do: `send say edit unqueue takeBack sendAgain forget retry stopTurn answer(ask, in:, .allow/.allowAlways/.deny/.choose/.cancel)
  markRead markUnread toggle(pin:) toggle(mute:) newTopic rename hide unhide setFace setPicture newGroup newJob run(job)
  attach setModel model(of:) models health wake sleep loadOlder reconnect connection`.
- The store decides when a message goes out. While an oracle works it waits in `queue` and goes by itself: the app only
  calls `send`. `conversation.canStop` says whether Stop works: true for every answer purrbot runs as a chat turn (started
  here, in another app, or by a group's round, where it stops the one who answers now); false for an answer made in a
  pane. Show Stop only while it is true. In a group it is true from the first moment, when the speaker's session is not known
  yet, and false as soon as Stop was pressed: the button that goes is the sign that it was taken. What was written so far
  stays, with a note under it, and is no failure. A task is stopped with `store.stop(job)`, shown while `job.canStop`; it then
  ends as done, with the words written so far.
- What waits for a person is `chat.asks`; what a group's round or a task asks for stands in the chat of the group or of its
  oracle. An approval has its `parts` (`Ask.parts`: the command, the file, the words before and after, what else was set), read
  from the tool's own fields. Left out are only a command's description and time limit, and known switches that are off.
  Characters nobody can see are written out (`⟨U+202E⟩`). A card shows the parts, and where it cuts one it must not offer Allow
  until that part was opened to its end. `ask.isWhole` is true only for a short command that a list row or a notification can
  show completely: only there may they offer Allow, and never in a row's menu.
- `store.answer(ask, in:, …)` gives back nil when the answer was not taken (the card is newer than half a second, or another
  question stands there by now), else a task that says whether purrbot has it. Say "allowed" only after that.
  `ask.place(in: chat)` is where it happens.
- Messages on their way are written down (`local-<app>.json`). After a quit the transcript tells whether they arrived; one
  that did not is shown as not sent, with "Send again" and "Remove". Nothing goes out a second time by itself.
- `conversation.isUploading`: a file is still on its way. `send` may be called anyway: the message goes out by itself when
  all files are there. `conversation.problem` is raw; show `Say.problem(it)`.

## Kit: parts without a look

- `Boot.shared.store`, `.nav`, `.isStage`.
- `Nav` = what a window shows: `chat page(.chat .tasks .new .menu .settings) panel(.details .needs) sheet palette words team
  listHidden openSteps find hits hit mentions mentionIndex`, and `go send keys choose(n) newTopic toggle findNext nextNeed escape
  reply(to:) wake sleep paletteSections`. `isFolded(section, count:)` and `fold(section, count:)` for list sections named `fleet`,
  `groups`, `oracles`, `team:<id>`, `topics:<oracle>` (fleet and teams of more than 8 start closed). One `Nav` per window.
- `AskGate.shared`: the one place that decides whether a request may get a yes. `mayAllow(ask)`; `finished(ask)` when a card or
  a sheet showed it to its end. `nav.cardTakesKeys` says whether a card's own hidden buttons for ⌘↩ and ⇧⌘D may be there: its
  chat is open, nothing lies over it, the text field is empty and the end of the chat is on the screen.
- `Say.step(step)` gives the words and the sign of one step, `Say.folded(message)` the line over the folded ones. A step ends as `.ok`,
  `.failed` or `.denied`: a command somebody did not allow never ran, so it is no fault and is worded "Not allowed: …".
- `NewJobForm`: a new task. `worker` is nil until somebody is picked, when the chat one came from cannot take tasks; `Say.noWorker` and
  `Say.whoCan` are the two lines for that row, and `canMake` stays false.
- `Say.asker(ask, chat, called:)` for whose request it is, `Say.always(ask)` for "every time": purrbot remembers the tool, not
  the command.
- `KitCommands(nav:) { order }`: the whole menu bar and its shortcuts, in App.swift already; `order` gives the chats as that window's
  list shows them, for ⌘1…9 and ⌥⌘↑↓. Do not define shortcuts twice. Tooltips name them:
  ⌘K search and commands · ⌘T new topic · ⌘N new chat · ⇧⌘N group · ⇧⌘T task · ⌘F find · ⌘I details · ⇧⌘I waiting for you · ⇧⌘K tasks
  · ⌃⌘S list · ⌘↩ allow · ⇧⌘↩ allow for this chat · ⇧⌘D deny · ⌘. stop · ⌘J next that waits · ⌥⌘↑↓ chats · ⌘1…9 · ⌘L text field
  · ⌘↓ newest · ⇧⌘O own window · ⌘, settings. Where a spec lists other keys, these win. They act on the window in front
  (`FrontWindow`). ⌘↩ and ⇧⌘D answer only while the chat is open with nothing over it, and of several requests the last one,
  whose card stands at the end of the chat (`chat.asks.last`: only that card names the keys). A command that the card shows
  only in part is not allowed from the menu: ⌘↩ brings its card into view. The card in the chat takes ⌘↩ and
  ⇧⌘↩ itself: while it shows a long request only in part, the first press opens it and the next one answers.
  On an iPad ⌘F and ⌘I do nothing as the very first key after a start; after any other key they work. Seen in the simulator only.
- `conversation.rows` = the messages with `first last stamp isNew`: grouping, time lines and the "new" line are decided there.
- `ChatScroll(nav.scroller, hasOlder:, loadOlder:) { … }`: opens at the end, stays there while text grows, stays still while
  one reads further up. Give every message `.message(message.id)`; a stack of your own around the messages needs
  `.scrollTargetLayout()`. `scroller.atBottom below flash jump() show(id)`. A search goes on to the marked words when the message
  is taller than the screen. `nav.findOlder()` searches in older messages too.
- `ComposerField(text:focus:placeholder:size:color:hint:maxHeight:keys:onFiles:)` with `keys: nav.keys`: Return sends, Shift-Return a
  new line, safe with Thai typing, paste and drop files, 1 to 9 answer a menu, ↑ takes the last waiting message back, `@` names
  (`nav.mentions`, `nav.mentionIndex`, `focus.complete(name)`). `ComposerField.line(size)` is the height of one line.
- `KeyField(placeholder, text:, size:, …, keys:)`: a one-line search field; ↑ ↓ Return Esc go to `PaletteModel(nav).key` (⌘K) or to
  `PaletteModel(close:) { words in sections }` (any other list, for example "whom to write to"). `.sections .chosen .point(at:)`.
- `NewJobForm(store, for:)`, `NewGroupForm(store, for:)`: what those dialogs hold and do. `Looks.colours`, `Looks.emoji`.
- `MarkdownView(text, style:, find:)` with `.equatable()`. The style is `T.markdown` in the app's Theme.swift.
- `Txt("words", .role, color)`: words in a role of Theme.swift with the right line height for Thai and Latin. Use it for every label;
  for text you build yourself use `.font(role.font)` and `.lineBox(height, size:)`. Never a fixed frame height around Thai text that
  is smaller than the Thai line.
- `FaceView(face, size:, corner:)`, `Picture(file, width:, height:, radius:, crop:)` (click = Quick Look), `Pictures.image(url, max:)`,
  `RunningClock(since:)`, `Countdown(to:)`.
- `SpinArc(color)`, `Comet(color)` (a ring with a tail), `PulseDots(color, size:, count:, gap:, rise:)`: marks that move while an oracle works. Use only these for endless
  motion: they cost no CPU and stop with Reduce Motion.
- `Hover(id) { over in … }`: content that depends on the pointer; `hover=ID` in a stage script points at it. `Steady`: `order(rows,
  still: over)` keeps rows in place while the pointer is over the list.
- `PaneDivider(width:range:normal:fromRight:line:)` with `@AppStorage` widths. `.takesFiles(over:) { nav.store.attach($0, to: id) }`.
- `L("ไทย", "English")` for every word on screen, `Say.*` for states, steps, asks, failures, times, placeholders, starters. Use `Say`
  so the three apps speak alike.
- `PartsTile(id:, name:, icon:, size:, state:, look:, …)`, `PartsRound(…)`, `PartsPage(parts, width:, look:, …)`: what an app shows (`Parts`, read once out of its answer) as a tile, round, and on a
  page of its own, in the colours of the app it stands in (`PartsLook`, for example `T.parts` of Oracle Desk). A press comes back as a `PartsDeed`. `PackIcon(symbol, colour, size:, state:, corner:)`
  is its icon. How it looks: [design-lab.md](../../docs/design-lab.md), how it works: [plan-plugins.md](../../docs/plan-plugins.md). In a made-up run `--plugins DIR` has the ones of that folder there,
  as if oracles had made them, and `--ours DIR` as what comes with the app.
- `RGB(hex)`: `.readable(on:) .holdingWhite() .mixed() .text`, `Color(light: "#…", dark: "#…")`.
- `.hand()` on everything one can click, `.dragsWindow()` on the empty part of a header, `.thinScrollers()` inside a list's ScrollView,
  `.moves(animation, value)` = animation that respects Reduce Motion.
- `Mac.copy pickFiles reveal open`. `Prefs.shared`: `lang look textSize step tellNeeds tellAnswers sound`.
- `@Environment(\.openWindow)`: `openWindow(id: "chat", value: chatID)` opens a chat in its own window. `SettingsLink { }` opens settings.

## Files of an app

Given (do not change them; put additions into your own files): `App.swift`, `Theme.swift` (colours `T.*`, type `Role.*`), `Controls.swift`
(buttons, chevron, card). Names that stay as they are, so that the parts fit together:

| Main screen | Surfaces |
|---|---|
| `Root(nav:)` `ChatList(nav:)` `ListOrder.ids(nav)` `ChatView(nav:)` `Composer(nav:c:chat:)` `ChatWindow(nav:)` | `AskCard(ask:chat:nav:place:)` `FailureCard(message:chat:nav:)` `PaletteView(nav:)` `DetailsPanel(nav:)` `NeedsPanel(nav:)` `TasksPage(nav:)` `NewChatPage(nav:)` `SheetView(nav:sheet:)` `MenuBarPanel(nav:)` `SettingsView()` |

Files stay under about 250 lines, one part each. Types are named, not inline.

## Look at it

```bash
swift build --scratch-path .build-maus --product OracleMaus     # own folder per app: builds do not wait for each other
scripts/shot.sh maus out/maus home approval menu live           # PNG + list of controls (name, place, size) per scene
scripts/shot.sh maus out/maus-dark --look dark --lang en --size 900x640 home
.build-maus/debug/OracleMaus --scene home --do "click=640,30;key=cmd+k;type=sol;key=return;wait=.5;shot=/tmp/a.png"
scripts/sheet.py out/maus/sheet.png 2 900 out/maus/{home,approval,menu,live}.png     # several on one sheet (needs Pillow)
```

Scenes: `home live queue working approval menu limit empty group topic fleet attach offline tasks newtask newgroup picker
details needs palette settings menubar find steps up crowd bare fresh longask longmenu late` (crowd = ten teams, one of them with 40 oracles; bare = nobody
there; fresh = a computer just connected: one team, nobody has written to anybody yet; longask, longmenu = a request, a question too long for its card;
late = Allow for a request that somebody else has answered already). Steps for `--do` are at the top of `Sources/OracleKit/Mac/Stage.swift`.
Windows open past the edge of the last screen and never take the focus. Demo data only: never start an app without
`--scene`, `--do` or `--demo` while building.

The made-up chats (`Sources/OracleCore/Demo`) are in Thai and English: `T("…", "…")` there, picked by the language of the app at the
moment they start. A language changed afterwards shows in them the next time they are opened. Write every new sentence in both; ids and
names stay the same.

## Does it really work

The demo proves the screens. `scripts/real.sh maus|grok|open` proves the client (it needs bun and a purrbot checkout, with
`PURRBOT_SRC=/path/to/purrbot` when `ghq` does not know it): it starts a separate purrbot (own port, own
data, a fake engine, no herdr; never the live one on :4747) and walks the app through a first message, typing and Return,
allowing and denying a command (also in a group and in a task), a queue, Stop, an answer that ends before it begins, a
picture and a file, a team bot, a group, a task, another app's turn, a chat that is open in herdr (`scripts/real/pane.ts` stands in for herdr with one pane: no real pane is touched), and the
server going away and coming back. `EXE=` runs another binary (a release build: name the one inside its `.app`, macOS stops a copy taken out of a signed
bundle), `BOX=` and `PORT=` give a second walk its own server.

One answer from the real engine: start the test purrbot with `REAL=1 PORT=4995 bun scripts/real/run.ts` (it signs in with
`CLAUDE_CODE_OAUTH_TOKEN`; sessions stay under the box folder), then
`PURRBOT_URL=http://127.0.0.1:4995 OC_NEXT_DATA=… OC_NEXT_CONTACTS=… Oracle<Look> --live --do "wait=2;open=solis;model=haiku;say=…;wait=20;dump"`.

| Setting | Meaning |
|---|---|
| `PURRBOT_URL` | another purrbot than `http://127.0.0.1:4747` |
| `OC_NEXT_DATA` | another folder than `~/.config/oc-next` for pins, drafts, waiting messages and what was read |
| `OC_NEXT_CONTACTS` | another contact list than `~/.config/oracle-chat` (it is only read) |
| `OC_NEXT_ENGINE` | the engine an oracle's own chat asks for, `pool` when not set |

`scripts/reach.sh` does the same for Oracle One, on made-up computers ([design-one.md](design-one.md)), and `scripts/desk.sh` for Oracle Desk
([design-desk.md](design-desk.md)). `scripts/plugins.sh` proves plugins, on the optimised build, and with a simulator's name their tiles on an iPad, and `scripts/apps.sh` the bar, Apps and the page of one. A look may have steps of its own for `--do`: `Boot.shared.ownStep`.

`scripts/app.sh maus|grok|open|one|desk|all` builds `dist/Oracle <Look>.app`, signed.
