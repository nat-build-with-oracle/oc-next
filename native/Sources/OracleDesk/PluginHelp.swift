/// What an agent reads before it writes a plugin. It has to be enough by itself: whoever reads it may be on a computer without this repository
enum PluginHelp {
  static let text = """
  A plugin is an app in Oracle Desk: a tile in Apps (⌘0; the person can put it on the first page, too), a page of its own if it wants one, and tools that other agents can call. It is a
  small WebAssembly program that can only calculate: it reaches no file, no network, no clock and no key. It gets JSON and gives JSON back. The host hands it what the person allowed, keeps its store, and draws what it describes.

  desk plugin new ID                       a folder ID with a plugin that works (ID: a-z 0-9 -, 2 to 24 characters, a letter first)
  desk plugin build [FOLDER]               plugin.ts becomes plugin.wasm (needs bun: https://bun.sh)
  desk plugin check [FOLDER]               everything the host would refuse; its hash, size, and one view with nothing allowed and one with everything
  desk plugin try [FOLDER] tool NAME '{"at":"21:30"}'      runs it here, on made-up oracles. Nothing of it reaches an app
  desk plugin try [FOLDER] view tile [--shot FILE.png]     what it shows, as JSON, and one picture with small, wide, tall and round, dark and light. Look at it
  desk plugin try [FOLDER] press tile PRESS [VALUE]        as if the person pressed that button; then the view again
    --store FILE       keeps its store there between two calls (without it each call begins with none)
    --grant agents,note      what the person allowed; without it, nothing
    --now "2026-12-29 21:30"      --lang th|en      --with FILE.json (your own {"agents": […], "tasks": […]} in place of the made-up ones)
    for the picture: a page with its head, dark and light under each other; a tile with --size small|wide|tall|round (one of them alone)      --look dark|light      --width 360 (a tile in a window that narrow; 760 is the usual one)
      --state fed|old|nothing|unfed|stopped|waits (how the host shows it then) with --say "words"      (the face at the foot is made up)
  desk plugin add [FOLDER|FILE.desk|-]     into Oracle One of this Mac. It is off there until the person has looked at it and says yes; no command does that
  desk plugin list                         as JSON: on, off or waiting, what it was allowed, its tools, and its last mistake with the place in your program
  desk plugin call ID TOOL '{…}'           a tool of one that is on. In desk mcp the same is desk_plugin_call, and each tool also has a name of its own: plugin_ID_TOOL
  desk plugin off ID     desk plugin remove ID      (remove takes out one that nobody has said yes to. Any other is only switched off, and the person hears who did it)
  desk plugin pack ID|FOLDER [FILE|-]      one file to give away, ID-2.desk. What it knows and what it was allowed never go along
  desk plugin help menu                    an app in the menu of an oracle: one line with a live word, a small view, and words the person can send to it
  desk plugin help guest                   a page that you draw yourself, in Swift (on a Mac), for what the parts below cannot do
  FOLDER is the one you are in, if you name none. The answer stands in stdout, what it took and what was left out in stderr. It ends with 1 when something is wrong.
  Way: new, change plugin.json and plugin.ts, build, check, try with --store and --shot, in both languages, with and without what it wants, look at the picture, add. Then tell the
  person what it is, tell whoever will feed it (in the words of its tool), and feed it once with true numbers.
  A new version (add once more) is live at once when plugin.json is the same to the byte, it was allowed nothing, and you put the old one in. Any other waits beside the old one.
  After the person has taken a version back, each new one waits.

  THE FOLDER. Its name is the id. plugin.json, plugin.wasm, and the source, for whoever changes it next.
  plugin.json: { "api": 1, "name", "about", "icon", "wants", "places", "tools" }
    name (40 characters), about (200)   plain words, or one for each language: { "th": "…", "en": "…" }. A name does not say Oracle One, Oracle Desk or Claude, nor is it that of
              a page of Oracle Desk: Computers, Teams, Sessions, Projects, Tasks, Canvas, Apps
    icon      the name of an SF Symbol, like "hourglass"
    wants     what the person is asked to allow, each with your reason: { "agents": { "th": "…", "en": "to see who waits" } }. Ask for nothing you do not need:
              a plugin that wants nothing is the best. Agents have a shell, so let them bring the data with a tool
    places    ["tile"], ["tile", "page"], ["oracle"] (in the menu of an oracle: desk plugin help menu), or [] for tools alone. ("screen" is for those that come with the app.) One that is not known is skipped, and check says so
    size      small, wide or tall: how large its tile begins. The person can change it, and can make it round
    fresh     seconds, 60 to 2678400: when no tool has changed anything for so long, it is shown as old
    colour    gold green blue copper purple red teal olive pink slate
    ring      { "weight": 45, "about": "…" }: with the place "oracle", a round button of its own round the face that is held. 1 to 99, the smaller stands earlier: Chat has 10, Last shot 20, Task 30,
              Worktree 40. It is a wish: the person brings it in, and can give it another weight; two apps stand there at most
    sample    up to 8 calls of its own tools with made-up numbers, [{ "tool": "set", "input": {…} }]: so the person sees what it will look like before the yes
    tools     up to 8: { "name": a-z 0-9 _ up to 20, "about": "…", "input": JSON Schema with "type": "object" }. about and all descriptions together: 200 characters.
              The host checks type, required and enum of the top level before you are called; pattern and the rest are your own work. Other words a schema may use here:
              properties, items, description, minimum, maximum, minLength, maxLength, minItems, maxItems, additionalProperties. At the top only type, properties, required, description and
              additionalProperties. A field is called with a-z A-Z 0-9 _ . -, up to 40 characters, never in Thai. required names its fields, a pattern is one of JavaScript. All names,
              choices and patterns together: 1000 characters. The person reads every word of it on the card. check says what is wrong, with its place

  THE PROGRAM exports memory, alloc(n: i32) -> i32 (a place for n bytes) and call(p: i32, n: i32) -> i64 (reads the UTF-8 JSON at p; gives the place of its answer in the upper
  32 bits and its length in the lower 32). It imports nothing: no WASI. Each call has a fresh instance, so nothing has to be freed, and a variable does not last.

  WHAT GOES IN, for every call:
    { "api": 1, "call": "tool" | "view" | "press", "now": 1798546500, "zone": 420, "day": "2026-12-29", "clock": "19:15", "lang": "th" | "en",
      "store": what you gave back last (missing at first), "without": ["note"] (what you want and were not allowed) }
    now: seconds since 1970; zone: minutes from UTC to the person's time.
    with agents allowed: "agents": [{ "id": "a1", "name": "Solis", "state": "waiting" | "working" | "finished" | "free", "computer": "studio", "since": 1798544040 }]
      since: when this state began. It is missing when nobody knows, and that happens for just those that wait. "waiting": for the person
    with tasks allowed: "tasks": [{ "id": "t1", "text": "…", "state": "open" }], the person's own notes (waiting, reading, asking, proposed: an AI is still sorting it)
    tool: "tool": "set", "input": { … }        view: "place": "tile" | "page", [size: small wide tall round]        press: "place": "tile", "press": "stop", "value": ""

  WHAT COMES OUT:
    tool    { "out": any JSON } or { "no": "which app?" }, and "store": any JSON (null empties it; without it the old one stays), [say], [badge]
    view    { "view": { "parts": [ … ] } }, or { "view": null }: nothing to show now. A view changes nothing: no store, no wish
    press   { }, and "store"; with note allowed also "do": [{ "note": "words" }], up to 5, and 10 in an hour: written into the person's list in the name of the plugin
  Whoever calls a tool gets {"from": "plugin ID", "out": …}, {"from": …, "no": …} or {"error": "…"}; when your program stopped, {"error": "…", "from": "plugin ID", "trace": […]}.

  THE PARTS, up to 12, one under the other. Field in brackets: may be missing.
   The five that make a tile alive (up to one line each where nothing else is said):
    { "part": "big", "value" | "since" | "until", [unit], [about], [change], [good], [ink] }     one very large number. value up to 9 characters, unit 6. change like "+3.1 on yesterday":
                                                                                          the sign becomes an arrow, good (true, false) its colour
    { "part": "ring", "all": [{ "value", "of" | "from", "until", [show], [short], [about], [sub], [ink] }] }     1 or 2 rings; show (6) and short (10) stand in the middle, about and sub beside it.
                                                                                          With from and until the host empties it by itself, minute by minute
    { "part": "chart", "look": "bars" | "line" | "squares", "all": [{ "value", [about] }], [ink], [low], [top], [now], [line: { "value", "ink" }] }     1 to 84 values. What stands after now
                                                                                          (a number, from 0) is expected, and pale. about is seen under the first, now and the last. squares: 7 to a week
    { "part": "faces", "all": [{ "agent", [sub], [ink] }] }                               1 to 8 oracles, a press opens one. Needs agents
    { "part": "steps", "title", [sub], "all": [{ "title", "state": "done" | "now" | "no" | "next" }] }     2 to 6 steps on a way, each up to 14 characters
   The older five:
    { "part": "text", "text", [look: title body small mono], [ink] }                      up to 2000 characters and 20 lines
    { "part": "numbers", "all": [{ "value" | "since" | "until", [about], [ink] }] }       up to 4 large figures
    { "part": "ticks", "all": [{ "count": 0 to 60, [ink] }] }                             up to 6 groups of small strokes, one for each
    { "part": "rows", "all": [{ [title], [sub], ["value" | "since" | "until"], [icon], [ink], [agent], [button] }] }      up to 40; a tile has room for 1 to 8. title or agent has
                                                                                          to be there: with agent the name is drawn already, so title is for something else
    { "part": "buttons", "all": [ button, … ] }                                           up to 4
    button: { "words", "press", [value], [look: primary quiet] }          a press comes back to you with press and value. In a row it has no look
            { "words", "press", "ask": "time", [value: "21:30", where the clock begins] }      the host asks for a time of the day first, and value is then like "21:30"
            { "words", "agent": "a1" }                                    opens that oracle, and you do not hear of it
    ink: text second needs (orange: the person has to come) works done free danger accent. It colours the icon of a row, a figure, a tick or a text.
    since, until: seconds since 1970. The host counts up or down by itself, in minutes; until ends at 0.
    agent: an id from "agents". The host draws the face and the name, your title and sub stand under it, and a press on the row opens that oracle.
    Other texts are up to 200 characters, on one line. Write them in the language of "lang". What does not fit is left out, and check and try name it.

   For a page alone (places: page), up to 40 parts, and "head": { "value" | "since" | "until", [unit], [about], [sub], [ink] } beside "parts": the large number over it
    { "part": "section", "title", [count], [note], [half: true] }                          begins a box; what follows lies in it
    { "part": "table", "columns": ["Bill", "Due in"], [sort], "all": [{ "cells": ["Water", { "until": … }], [icon], [ink], [button] }] }      up to 6 columns, 200 lines, sorted by a press

  A GOOD TILE is read in one second. The host lays it out, small, wide, tall and round, by one rule: it takes your parts in their order, and what has no room is not shown.
    small   the first part. Under a big also a chart (bars or line), faces, ticks or the first buttons; under a text the first buttons.
            (A view is told its "size": when a button must not be missing in a small one, say something shorter there)
            (A text gives way down to two lines before the buttons after it are left out)
    wide    the first at the left, the next ones at the right. steps, rows, text, numbers have all of it, and the next ones stand under them
    tall    under each other, as many as fit
    round   the number of the first big or ring, else the first steps or faces, else your icon
  So: the one thing one wants to know comes first, as big, ring or steps. Two or three parts are enough. check names what has no room ("no_room"): that is fine for what comes third.
    One colour that means something, and only where it does: no ink is right for a plain number. Grey is not for you: the host makes a tile grey when it is old ("fresh").
    You say nothing about motion, size or place. When a tool of yours changed something and somebody sees the tile, the face of whoever called flies to it, digits roll, bars grow, and your
    "say" stands there for four seconds: { "out": …, "store": …, "say": "Best hour today: 12:00" }, up to 48 characters. "badge": 0 to 99 is the number on its icon.
    Compare in the program, not in the caller: keep the last days in the store, and let the tool take what the caller has at hand. A tool that is called again with the same numbers changes nothing.
    Nothing to show is { "view": null }: the tile stays and says so. Better is a sentence of yours: "Nobody waits for you".
    Never make a number up. What stands in "sample" is shown on the card alone, in grey, and never on the page.

  LIMITS. A view or a press: 50 million steps, 2 s, 64 MB, an answer of 64 KB. A tool: 500 million steps, 5 s, 256 KB. The store: 256 KB. 60 calls of tools a minute. Steps are the same on every Mac.
  A view is asked for once a minute while the page is seen, after a press, and when the store or something it was allowed to see has changed. It does not run in between:
  it cannot ring, notify, or do something at a time. The person can press, and pick a time; they cannot type. No links, no pictures, no colours of your own.
  When agents or tasks is taken back, the store is emptied, because it may hold what was seen with it, and so are the number on its icon and what it said last.
  Three mistakes in a row (too many steps, too much memory, a crash, an answer that is no JSON) and it is switched off. A "no" is no mistake.
  "Trap: unreachable" is a check in your program that failed, mostly an index outside a list: the trace names the function, like ~lib/array/Array<json/J>#__get.

  OTHER LANGUAGES. build knows AssemblyScript alone. Any other makes a plugin, too, when plugin.wasm has the three exports and imports nothing:
    Rust    cargo build --release --target wasm32-unknown-unknown      (crate-type cdylib; dependencies run their own code while they are built)
            then cp target/wasm32-unknown-unknown/release/NAME.wasm plugin.wasm
    Zig     zig build-exe plugin.zig -target wasm32-freestanding -fno-entry -rdynamic -O ReleaseSmall -femit-bin=plugin.wasm
    C       zig cc -target wasm32-freestanding -nostdlib -Os -Wl,--no-entry plugin.c -o plugin.wasm
  AssemblyScript looks like TypeScript, but: every variable has one type, a closure cannot see the variables around it (use a for loop, or a variable outside of all functions),
  no regular expressions, no JSON (json.ts reads and writes it), no try, no for…of. A number in words: J.num(15).text() is "15", (15.0).toString() is "15.0". true and false: J.bool(true).
  Nothing is given back while a call runs, so a long text that grows letter by letter takes all the memory: push the pieces into a list and join them.

  A WHOLE PLUGIN, as new writes it (json.ts beside it says at its top how to use it)

  plugin.json
  """ + "\n" + PluginMade.manifest() + "\nplugin.ts\n" + PluginMade.program
}
