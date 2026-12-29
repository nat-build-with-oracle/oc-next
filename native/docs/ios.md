# The looks on iPhone, iPad and iPhone Duo

The same core and the same kit as on the Mac ([kit.md](kit.md): the store, conversations, `Nav`, `Say`, forms, palette), with
a touch layer in `Sources/OracleKit/Touch`. A look is one folder: `ios/Maus`, `ios/Grok`, `ios/Open`. One app for all
devices; the project is made from `ios/project.yml` with `xcodegen` and reads the folders as they are (a new Swift file
needs nothing).

purrbot stays on the computer. The app is another thin client: it is paired once with a code, then talks to purrbot over your
own network. Nothing runs on the phone.

The fourth, `ios/One`, talks to the Oracle One of a Mac and not to a purrbot ([design-one.md](design-one.md)): `Boot.begin("one", places: true)`, and
`Boot.shared.reach` is every place at once. It shares the parts of a chat with `ios/Maus` and the lists behind it with `Sources/OracleOne`; both are
named file by file in `ios/project.yml`, so a new one there needs a line and `xcodegen`.

The fifth, `ios/Desk`, asks the same Mac ([design-desk.md](design-desk.md)). `Boot.begin("desk", places: true, chats: false)`: it tells nothing by itself and asks for no
notifications. Its pages are the Mac app's own files. Every app has an address, `oracle-one://chat/<id>`; `?from=oracle-desk` gives that chat a way back.

## What the touch layer does, so that a look does not

- `Boot.begin("maus")` in the App's `init`, `@UIApplicationDelegateAdaptor(KitDelegate.self)`, and `Doorway(style) { Root(nav: $0) }`
  as the window's content. The doorway shows how to connect (`ConnectStyle` gives it the look's colours and mark) until there is
  a purrbot, or the made-up chats of "try it without a computer". `Boot.shared.server`, `.isDemo`, `.leave()` (to another
  computer) are for the settings. `Boot.shared.startsInChat = true`: a phone opens with the last chat instead of the list.
- Coming back from the background makes a new connection and reads what was missed. An answer that ends within about half a minute
  after leaving, or after a request was answered from its notification, is still told; later ones are not, because purrbot has no
  way to wake a phone. Say so where the settings speak of notifications.
- `Shell(nav:) { list } main: { chat(id) } empty: { … } beside: { panel($0) }` is the system's split view: list and chat side by
  side from 640 points on (an upright iPad, an open iPhone Duo), one column with the list first where it is narrow, and from
  1100 points the details as a third column. The chat keeps at least 320 points; with less than that left the system would lay the
  list over it. `nav.isSplit` says whether both stand there: only then is the open chat marked in
  the list. The chat (`main`) brings its own toolbar and title. The third column is the system's inspector. A look that opens the details
  by itself at the start must not use it: iPadOS 26 then lays them over the chat. `besideWidth: nil` leaves it out, and the look puts a column of
  its own beside the shell and says `nav.panelIsLayer` itself (`ios/One/Root.swift`).
- `.layers(nav) { layer in … }` on the root, once: whatever lies over the chat is ONE sheet whose content changes:
  `.form(Sheet)` (new group, new task, rename, look), `.palette`, `.page(.tasks/.new/.settings)`, `.panel(.details/.needs)`.
  Open them the same way as on the Mac (`nav.page = .tasks`, `nav.toggle(.details)`, `nav.sheet = .rename(id)`,
  `nav.palette = true`); close with `nav.closeLayers()`, or `nav.closeForm()` to go back from a form. A look that gives a page
  or a panel its own tab names it in `nav.ownPages` or `nav.ownPanels`; `nav.ownsPalette = true` says the same of the search.
  Never add a second `.sheet` beside it, except from inside that sheet's content or for the reader below: two at once and iOS
  shows none.
- `ChatScroll` keeps the end in sight while an answer grows, holds the place while one reads further up, and goes under the bars.
  `nav.scroller.atBottom`, `.below`, `.jump()`. Before something in the messages opens or closes on a tap: `.stay()`, and the line
  under the finger keeps its place. Put the text field into `.safeAreaInset(edge: .bottom)` (or `.safeAreaBar`): the
  keyboard then moves it by itself. Pull the chat down to put the keyboard away.
- `ComposerField(text:focus:placeholder:color:hint:maxHeight:keys:) { files in … }`: grows to `maxHeight` (190 points), takes
  pasted pictures and files, knows a real keyboard (Return sends, Shift-Return makes a line; on the screen's keyboard Return makes a line).
  `nav.focus.call()` puts the cursor in, `.drop()` out, `.mention` is what stands after an "@", `nav.mentions` the names for it,
  `.complete(name)` takes one. `.take()` is for what the app does by itself (a chat was opened, a card answered): only with a real
  keyboard, so that iOS's own never comes up unasked. `ComposerFocus.hasKeys` says whether there is one: show key hints only then.
- `MarkdownStyle.codeColours = false`: code without colours, for a look that has none (weight and a quieter grey tell its parts).
- `AttachMenu(nav) { label }`: photos, camera, files. Each stands in `conversation.files` at once, in the chat it was picked for,
  also while a photo still has to come out of iCloud (`local` is nil until then, `path` until purrbot has it). Send may be
  pressed right away: the message waits for its files. `.takesFiles(over: $isOver) { files in … }` on the chat takes what is
  dragged in from another app.
- What waits for a person: a card in the chat for each of `chat.asks`. `ask.parts` is all the tool was given; `Asked.hidden(part)`
  says how many lines a card has to leave out (then show `Asked.limit` lines and the number), `Asked.text(part, in: folder)` the
  words, `Say.part(kind)` the small title. `AskGate.shared.mayAllow(ask)` decides whether Allow may be offered; if not, the
  button reads "Read it all first" and opens `AskReader(ask, chat:, store:, style:) { close }`, where Allow wakes up when the
  last line was on the screen. A long question with choices is the same: it is opened before one chooses. In a list row Allow
  may stand only for an approval that is `ask.isWhole`. Since when it waits: `Say.waits(ask.at, now)`, in whole minutes. What
  `store.answer` gives back, whose request it is and what "every time" means: [kit.md](kit.md).
- `LineTrouble.now(store)`: what to say when purrbot cannot be reached or no longer knows this device, with the one button that
  helps (`words button symbol run`). On top of the list; nil while all is well.
- iOS asks whether the app may notify with the first message one sends, not at the start (nobody who only looks around is asked).
  `Notices.shared.trouble` is for the settings: nil while notifications may come, else the words and the one button that helps
  ("Turn on", or iOS's own settings); `.task(id: scenePhase) { await Notices.shared.look() }` keeps it true. While the list, or
  the panel with what waits, is on the screen, nothing covers it with a banner: a sound is enough there.
- `SelectText(text)`: the words of a message in a sheet, to pick from (a bubble only copies all of it).
- `RunningClock(since:)` counts how long a turn has been running, and shows nothing for one that was under way before the app came:
  purrbot does not say when a turn began, and counting from now would be wrong. `RunningClock.knows(since)` tells whether it will
  show anything, for a dot or a word that belongs to it.
- What this device keeps (`store.files.state`: the order of the pins, looks) and `store.model(of:)` are observed: a view that
  reads them changes with them.
- `.mark(.send)` and the other `Mark`s name the controls, for `ios/Walk`, the same in all three looks. Every one of them must be
  there: list chat composer send stop attach back search newChat newTopic details needs tasks settings readAll allow allowAlways
  deny denySend newest model close. `.mark(.close)` also gives its button Escape.
- `.touchable()` makes a small picture 44 points large for a finger. `.readingWidth()` keeps text and text field to 720 points in
  the middle of a wide screen. `Room.of(width)` for a view that must know how much room it has. `.moves(animation, value)`
  animates, and does not when less motion is asked for.
- `KitCommands` gives an iPad with a keyboard the whole menu bar and its shortcuts; `OwnWindow($id) { Root(nav: $0) }`
  a chat in a window of its own: the whole app with its list closed, because iPadOS opens an app again in its last window, and
  from there one has to find the other chats. The window belongs to the chat it shows now (`$id` follows), so iPadOS brings it
  back with that one. Menu, shortcuts and a tapped notification act on the window one looks at (`FrontWindow`).
- `Prefs.shared`: language, light or dark, text size. A light knock of the device (`.sensoryFeedback`) only when something was
  sent or answered.

## A look

Keep these names, so that the parts of a look can be found in all three: `Root ListView RowView ChatView MessageRow LiveRow
AskCard FailureCard Composer QueueView DetailsView NeedsView TasksView NewChatView PaletteView SettingsView GroupForm JobForm
RenameForm LookForm`. A file per part, under about 250 lines. Its design note is `docs/design-<look>-touch.md`: one page, the
decisions and not the code. Colours are those of the Mac app; type is a step larger (17 for reading, never under 13 except on a
badge) and grows with the reader's text size (`Role` and `Txt` do that).

Everything a person can do on the Mac has a place:

| | |
|---|---|
| The list | what waits first, then the chats; search; teams; topics under their oracle; unread, working, failed and sleeping are told by more than a colour; swipe or long press for pin, read, mute, rename, hide; pull to ask again; a new chat; tasks; settings |
| The chat | title with state, folder and model; older messages; day and "new" lines; steps, plan and time folded above an answer; the live answer with what it does now; files and pictures (tap for full size); long press: copy, reply, select, ask again; the newest button when scrolled up; find in the chat; topics |
| The text field | files, names after "@", reply, the waiting line (edit, take back), Stop beside Send while it works, a message that did not arrive with "Send again" and "Remove", what could not be done in one line |
| What waits | cards for approvals and choices, deny with a reason, allow for this chat, a list of all of them |
| Details | facts, model, topics, tasks, members of a group, look and name |
| Tasks | running, waiting, done; stop, run, a new one |
| Settings | which computer, connected or not, another computer; language; light or dark; text size; notifications and what they cannot do |

## Phone, iPad, Duo

- Ask the view for its size, never the device, its name, its side or `UIScreen.main`. An app is resized while it runs: an iPad
  window is dragged, a Duo is opened.
- Bars, tools, search, sheets, menus and alerts are the system's own (`.toolbar`, `.searchable`, `.sheet`, `Menu`, `List`,
  `ScrollView`). On a Duo they stand at the side and move out of the fold by themselves, and only if they are the system's own.
  Every item in a toolbar has a title and a symbol. The circle with three dots means "what did not fit": use another symbol
  for a menu of your own.
- The most used things are within reach of a thumb: the text field, Send, Stop, Allow, a new chat. 44 points at least, 8 between
  two of them.
- Nothing important lies under the Dynamic Island, the home bar, the corners or the keyboard. Backgrounds go to the edge, words do
  not.
- One colour fills at most the one button that matters. Glass is for what floats over the content, not for content.
- Every picture on a control has words for VoiceOver; what belongs together is one element; a row reads as one sentence. Contrast
  4.5 to 1 for words, 3 for signs, in light and in dark.
- With very large text, lines may wrap and rows grow; nothing is cut off, and two things side by side go under each other.
- No animation without an end, except the small dots while an oracle works, and those stand still when less motion is asked for.
- Every screen once on the oldest iOS we promise as well (26). Three things are different there: a lazy grid in a row of a `List`
  ends the app ("stuck in a recursive layout loop"; a plain `Grid` is right), a bar cuts its buttons off at 36 points, and the
  title of a chat turns white over a dark picture (`Shell` prevents it, and `.steadyTop(scheme)` in a window without one).

## Look at it

```bash
scripts/ios.sh build maus                                            # into .build-ios/maus; builds of other looks do not wait
scripts/ios.sh shot maus "iPhone 18 Pro" out/a.png home --lang en    # one scene, one picture
scripts/ios.sh shot open "iPhone Duo" out/b.png approval --fold 180 --side landscapeLeft --look dark
scripts/ios.sh shot grok "iPad Pro 13-inch (M5)" out/c.png home --side landscapeLeft --size accessibility-large
scripts/ios.sh shot maus "iPhone 18 Pro" out/chat.png home --do "column=list;shot=$PWD/out/list.png;column=chat;up=600;shot=$PWD/out/up.png;bottom"
scripts/ios.sh walk maus "iPhone 18 Pro"                             # taps through the app
scripts/ios.sh tap maus "iPhone 18 Pro" "tap=Solis;type=hello;tap=send;wait=2;see=/tmp/a.png;audit" --demo --lang en
scripts/ios.sh idle maus "iPhone 18 Pro" --scene home --do "column=chat"   # 0 to 1 % of a core is right; what the system draws for it: 0 where nothing moves, up to 5 with rings
scripts/real-ios.sh maus "iPhone 18 Pro"                             # against a separate test purrbot, never a live one (PURRBOT_SRC as for real.sh)
```

A scene shows a state; `tap` uses the app as a hand does, and says for each step whether it found its target, whether it was
covered, and what Apple's accessibility check finds (`audit`). The words of all its steps are at the top of `ios/Walk/Taps.swift`.
It opens the app with the arguments that follow (no spaces inside one of them), upright; the Duo stays folded as it was, so say
`fold=0` or `fold=180` first when it matters. `see` takes a picture of the lit display. `window=700x800` pulls the window of the app to
about that size, on an iPad with windows (iPadOS 26); iPadOS keeps the size for the next start, so end with one as large as the screen.

With `--scene` or `--do` an app never notifies and never asks whether it may. To see that, open it with `--server ADDRESS` alone
(a test purrbot: `scripts/real/run.ts`; the bots of its team answer as they are, the oracle of a folder needs
`SIMCTL_CHILD_OC_NEXT_ENGINE=cli` before the command), tap your way, and answer iOS with `ios=Allow` after the first message.

`idle` is worth a look after every change of a bar or a layout. A view that decides by a measure whether a bar shows, while the bar
changes the measure, goes round in circles for ever: on a closed iPhone Duo that took a whole core, and nothing was to be seen.

An app that dies in one of these runs says why and leaves (`Sources/OracleKit/LastWords.swift`): `STAGE crashed: …` with the first
lines of its stack, and `shot` ends with an error. No crash box of macOS comes up for it.

Scenes are those of the Mac (kit.md) and `connect`. Steps are in `Sources/OracleKit/Scenes.swift` and at the top of
`Sources/OracleKit/Touch/TouchStage.swift`: `column=list|chat` says which one a phone shows, `key=on|off` moves the cursor in or
out. Several pictures in one run are quicker than several runs. A device does one thing at a time; the script waits for its
turn. Folding needs a simulator with iOS 27.3, and so does turning a Duo: `--fold` and `--side` do both with a short UI test
(6 to 10 seconds, only when something changes).
