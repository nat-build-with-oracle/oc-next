/// What `desk plugin new ID --place oracle` writes: an app for the menu of every oracle. The same words stand in `desk plugin help menu`
enum PluginMenuMade {
  static let manifest = #"""
  { "api": 1,
    "name": { "th": "ทำมานานเท่าไร", "en": "How long" },
    "about": { "th": "oracle ตัวนี้ทำสิ่งนี้มานานเท่าไรแล้ว และทักถามได้", "en": "How long this one has been at it, and a word to ask" },
    "icon": "hourglass",
    "colour": "green",
    "wants": { "oracle": { "th": "บอกว่าทำมานานเท่าไร", "en": "to say how long it has been at it" } },
    "places": ["oracle"] }
  """# + "\n"

  static let program = #"""
  import { J, K, read } from "./json"
  export function alloc(n: i32): usize { return heap.alloc(n) }
  export function call(p: usize, n: i32): u64 {
    const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
    return (u64(changetype<usize>(b)) << 32) | b.byteLength
  }

  function answer(q: J): J {
    // the one whose menu is open. Null when the person has not allowed "oracle", and `since` is missing when nobody knows it
    const th = q.at("lang").s == "th", o = q.at("oracle"), since = o.at("since"), knows = since.k == K.Num
    if (q.at("call").s == "press") {                                 // "I looked": kept for this one alone
      return J.obj().set("own", J.obj().set("looked", q.at("now")))
    }
    // the word at the right of its line in the menu: short, or null. The host counts a time by itself
    if (q.at("size").s == "row") return J.obj().set("view", knows ? J.obj().set("since", since) : new J())
    // what opens in the card
    const parts: J[] = []
    if (knows) parts.push(J.obj().put("part", "big").set("since", since).put("about", state(o.at("state").s, th)))
    else parts.push(text(th ? "ไม่รู้ว่าเริ่มเมื่อไร" : "Nobody knows since when", "body"))
    // words for this oracle. They stand there whole, and the person sends them with a button of the app
    parts.push(J.obj().put("part", "say").set("all", J.list([J.str(th ? "ตอนนี้ถึงไหนแล้ว ติดอะไรไหม" : "How far are you, and does anything hold you up?")])))
    const looked = q.at("own").at("looked")
    if (looked.k == K.Num) parts.push(J.obj().put("part", "rows").set("all", J.list([J.obj().put("title", th ? "ดูครั้งล่าสุด" : "You looked last").set("since", looked)])))
    parts.push(J.obj().put("part", "buttons").set("all", J.list([J.obj().put("words", th ? "ดูแล้ว" : "I looked").put("press", "looked")])))
    return J.obj().set("view", J.obj().set("parts", J.list(parts)))
  }
  function state(s: string, th: bool): string {
    if (s == "working") return th ? "กำลังทำงาน" : "at work"
    if (s == "waiting") return th ? "รอคุณ" : "waiting for you"
    return s == "finished" ? (th ? "เสร็จแล้ว" : "finished") : th ? "ว่าง" : "free"
  }
  function text(words: string, look: string): J { return J.obj().put("part", "text").put("look", look).put("text", words) }
  """# + "\n"

  static let help = """
  An app in the menu of an oracle (right click, or hold, anywhere in Oracle Desk). It has one line there: its icon, its name, and at the right one live word of its own. A press opens its
  small view in the same card. It is for the one whose menu is open, and stands in the menu of every oracle.

  desk plugin new ID --place oracle        a folder with one that works
  desk plugin try [FOLDER] view oracle --oracle Solis [--shot FILE.png]          what opens, and a picture of the line and the card. (Others: Homekeeper, River, Petkeeper, Pulse)
  desk plugin try [FOLDER] view oracle --oracle Solis --size row                 the word at the right of its line
  desk plugin try [FOLDER] press oracle PRESS [VALUE] --oracle Solis             as if the person pressed that there
    --grant oracle,remind      --store FILE      --lang th|en      --now …       as for every try. Without --grant oracle it is told of nobody
  build, check and add are as for every plugin (desk plugin help).

  plugin.json: "places": ["oracle"], also beside "tile" and "page". And only when you need it:
    "wants": { "oracle": "to say how long it has been at it" }      you are told of the one whose menu is open. The person reads: "It sees the one whose menu you open, while it is open. It writes to nobody"
    "wants": { "remind": "to bring it to the front when you say so" }      you may wish, after a press, that the person is reminded of it

  WHAT GOES IN, beside what every call has:
    "place": "oracle", "size": "row" | "open"
    "oracle": { "id": "o7", "name": "Solis", "state": "waiting" | "working" | "finished" | "free", "since": 1798597740, "computer": "attic", "team": "river", "about": "Sun forecast for tomorrow", "made": true }
      about: a few words of what it works on, no line of a chat; missing when there are none. since: missing when nobody knows. made: this app is from it, or it fed it last. The id is made for you alone, and stays the same.
      No folder, no worktree, nothing of a conversation, and nothing of any other oracle
    "own": what you gave back last in the menu of this one (with "oracle" allowed). "store" is one for all oracles, as always
    "remind": { "at": 1798599060 } | { "when": "finished" } | null, with "due": true when its time has come      (with "remind" allowed)

  WHAT COMES OUT:
    view, size row     { "view": { "value": "18.4 kWh" | "since": … | "until": …, "ink": "done" } }, 12 characters; or { "view": null }: the line stands without a word. After 0.6 s it does so by itself
    view, size open    { "view": { "parts": [ … ] } }, up to 12, as in a tile, and two things that are only here:
      { "part": "say", "all": ["Go on", "Commit and push what you have"] }        1 to 12 texts for this oracle, up to 500 characters and 12 lines each. They stand there whole; the button "Send to Solis" is
                                                                                  the app's, and what is sent is exactly what stood there. One text has a box, several a line each. You do not hear of it. A text that is
                                                                                  too long, or begins with "!", is left out: check and try name it
      a button { "words", "press", "ask": "words" }                               the person writes something, and that is the value (up to 500 characters)
      a row with "title", whose button has no words: { "title": "In 10 minutes", "value": "09:51", "icon": "clock", "button": { "press": "in", "value": "600" } }      the whole row is pressed
    press              { }, and "store", "own" (8 KB for each oracle, null empties it), and "do": [{ "remind": { "in": 600 } }], { "when": "finished" } or null. (in: 60 seconds to 7 days.) At its time the app
                       brings that oracle to the front with a bell, until the person looks at it. You have no clock, and need none

  You are asked only while the menu is open. You never write to an oracle: you offer words, and the person sends them.
  A GOOD LINE says one thing that one wants to know of an oracle before one opens it: 2 h 10, 82 %, 3 left. Without a wish for "oracle" an app may stand here, too, with words that fit everybody.

  A WHOLE ONE, as new writes it (json.ts beside it is the same as for every plugin)

  plugin.json
  """ + "\n" + manifest + "\nplugin.ts\n" + program
}
