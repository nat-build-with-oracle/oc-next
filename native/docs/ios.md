# The three looks on iPhone, iPad and iPhone Duo

The same core and the same kit as on the Mac ([kit.md](kit.md): the store, conversations, `Nav`, `Say`, forms, palette), with
a touch layer in `Sources/OracleKit/Touch`. A look is one folder: `ios/Maus`, `ios/Grok`, `ios/Open`. One app for all
devices; the project is made from `ios/project.yml` with `xcodegen` and reads the folders as they are (a new Swift file
needs nothing).

purrbot stays on the computer. The app is another thin client: it is paired once with a code, then talks to purrbot over your
own network. Nothing runs on the phone.

## What the touch layer does, so that a look does not

- `Boot.begin("maus")` in the App's `init`, `@UIApplicationDelegateAdaptor(KitDelegate.self)`, and `Doorway(style) { Root(nav: $0) }`
  as the window's content. The doorway shows how to connect (`ConnectStyle` gives it the look's colours and mark) until there is
  a purrbot, or the made-up chats of "try it without a computer". `Boot.shared.server`, `.isDemo`, `.leave()` (to another
  computer) are for the settings. `Boot.shared.startsInChat = true`: a phone opens with the last chat instead of the list.
- Coming back from the background makes a new connection and reads what was missed. An answer that ends within about half a minute
  after leaving is still told by a notification; later ones are not, because purrbot has no way to wake a phone. Say so where
  the settings speak of notifications.
- `Shell(nav:) { list } main: { chat(id) } empty: { … } beside: { panel($0) }` is the system's split view: list and chat side by
  side from 640 points on (an upright iPad, an open iPhone Duo), one column with the list first where it is narrow, and from
  1100 points the details as a third column. `nav.isSplit` says whether both stand there: only then is the open chat marked in
  the list. The chat (`main`) brings its own toolbar and title.
- `.layers(nav) { layer in … }` on the root, once: whatever lies over the chat is ONE sheet whose content changes:
  `.form(Sheet)` (new group, new task, rename, look), `.palette`, `.page(.tasks/.new/.settings)`, `.panel(.details/.needs)`.
  Open them the same way as on the Mac (`nav.page = .tasks`, `nav.toggle(.details)`, `nav.sheet = .rename(id)`,
  `nav.palette = true`); close with `nav.closeLayers()`, or `nav.closeForm()` to go back from a form. A look that gives a page
  or a panel its own tab names it in `nav.ownPages` or `nav.ownPanels`. Never add a second `.sheet` beside it, except from inside that sheet's content or
  for the reader below: two at once and iOS shows none.
- `ChatScroll` keeps the end in sight while an answer grows, holds the place while one reads further up, and goes under the bars.
  `nav.scroller.atBottom`, `.below`, `.jump()`. Put the text field into `.safeAreaInset(edge: .bottom)` (or `.safeAreaBar`): the
  keyboard then moves it by itself. Pull the chat down to put the keyboard away.
- `ComposerField(text:focus:placeholder:color:hint:keys:) { files in … }`: grows to a third of the screen, takes pasted and
  dropped pictures, knows a real keyboard (Return sends, Shift-Return makes a line; on the screen's keyboard Return makes a line).
  `nav.focus.call()` puts the cursor in, `.drop()` out, `.mention` is what stands after an "@", `nav.mentions` the names for it,
  `.complete(name)` takes one.
- `AttachMenu(nav) { label }`: photos, camera, files. Files under way: `conversation.files`, `.isUploading`.
- What waits for a person: a card in the chat for each of `chat.asks`. `ask.parts` is all the tool was given; `Asked.hidden(part)`
  says how many lines a card has to leave out (then show `Asked.limit` lines and the number), `Asked.text(part, in: folder)` the
  words, `Say.part(kind)` the small title. `AskGate.shared.mayAllow(ask)` decides whether Allow may be offered; if not, the
  button reads "Read it all first" and opens `AskReader(ask, chat:, store:, style:) { close }`, where Allow wakes up when the
  last line was on the screen. In a list row Allow may stand only for an approval that is `whole`.
- `LineTrouble.now(store)`: what to say when purrbot cannot be reached or no longer knows this device, with the one button that
  helps (`words button symbol run`). On top of the list; nil while all is well.
- `SelectText(text)`: the words of a message in a sheet, to pick from (a bubble only copies all of it).
- `.mark(.send)` and the other `Mark`s name the controls, for `ios/Walk`, the same in all three looks. Every one of them must be
  there: list chat composer send stop attach back search newChat newTopic details needs tasks settings readAll allow allowAlways
  deny denySend newest model close.
- `.touchable()` makes a small picture 44 points large for a finger. `.readingWidth()` keeps text and text field to 720 points in
  the middle of a wide screen. `Room.of(width)` for a view that must know how much room it has. `.moves(animation, value)`
  animates, and does not when less motion is asked for.
- `KitCommands` gives an iPad with a keyboard the whole menu bar and its shortcuts; `OwnWindow(id)` a chat in a window of its own.
- `Prefs.shared` (language, light or dark, text size), `Haptics`-like feedback with `.sensoryFeedback`, sparingly: sent, allowed.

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

## Look at it

```bash
scripts/ios.sh build maus                                            # into .build-ios/maus; builds of other looks do not wait
scripts/ios.sh shot maus "iPhone 18 Pro" out/a.png home --lang en    # one scene, one picture
scripts/ios.sh shot open "iPhone Duo" out/b.png approval --fold 180 --side landscapeLeft --look dark
scripts/ios.sh shot grok "iPad Pro 13-inch (M5)" out/c.png home --side landscapeLeft --size accessibility-large
scripts/ios.sh shot maus "iPhone 18 Pro" out/chat.png home --do "column=list;shot=$PWD/out/list.png;column=chat;up=600;shot=$PWD/out/up.png;bottom"
scripts/ios.sh walk maus "iPhone 18 Pro"                             # taps through the app
scripts/ios.sh tap maus "iPhone 18 Pro" "tap=Solis;type=hello;tap=send;wait=2;see=/tmp/a.png;audit" --demo --lang en
scripts/real-ios.sh maus "iPhone 18 Pro"                             # against a separate test purrbot, never a live one
```

A scene shows a state; `tap` uses the app as a hand does, and says for each step whether it found its target, whether it was
covered, and what Apple's accessibility check finds (`audit`). The words of all its steps are at the top of `ios/Walk/Taps.swift`.
It opens the app with the arguments that follow (no spaces inside one of them), upright; the Duo stays folded as it was, so say
`fold=0` or `fold=180` first when it matters.

Scenes are those of the Mac (kit.md) and `connect`. Steps are in `Sources/OracleKit/Scenes.swift` and at the top of
`Sources/OracleKit/Touch/TouchStage.swift`: `column=list|chat` says which one a phone shows, `key=on|off` moves the cursor in or
out. Several pictures in one run are quicker than several runs. A device does one thing at a time; the script waits for its
turn. Folding needs a simulator with iOS 27.3.
