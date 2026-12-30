import OracleGuest

/// `desk plugin help guest`: enough to draw a page in Swift without another file
enum GuestHelp {
  static let text = """
  A plugin can draw its page by itself on a Mac: a guest.swift beside plugin.ts, a SwiftUI view of yours. For what our parts cannot do: a map, a dial, something one moves.
  plugin.wasm stays: it calculates, keeps, has the tools and what was allowed, and gives the parts. iPad, iPhone and a Mac that has not switched it on show those.

  desk plugin new ID --guest               a folder with both, and it works
  desk plugin build [FOLDER]               plugin.wasm, and whether guest.swift compiles. The app compiles it again by itself: only the source goes to it
  desk plugin check [FOLDER]               makes it as the app does, and says what would be refused, and what is allowed but will do nothing ("careful")
  desk plugin try [FOLDER] view page --shot FILE.png       draws YOUR view: FILE-760-dark.png, -760-light, -1440-dark, -1440-light, and FILE-parts.png as an iPad shows it
    With --width 760 and --look dark it is one picture. --moves: as if the pointer were on it. --walk 0.5: its first ScrollView is moved so far, 0 to 1. --grant, --with,
    --lang, --store as always. Look at every one of them, and read stderr: what it prints, and where the value of plugin.ts does not fit what guest.swift reads
  desk plugin add [FOLDER]                 the person says yes twice: to the plugin in Oracle One, and to macOS, the first time its page is open. One opens that page in Oracle Desk
                                           in Apps (⌘0), by the icon of the plugin: tell the person so. No command does either
  desk plugin list                         "guest": how it fares there: it waits for macOS's switch, it draws, or it was stopped, and why

  plugin.json   "places": ["page"], or ["tile", "page"]. guest.swift draws the page; a tile has your parts
  plugin.ts     the answer to view: { "view": { "parts": [ … ] }, "guest": any JSON, "presses": ["in"] }. All of it together up to 64 KB
                guest: the one thing guest.swift is handed. presses: names it may say with a value of its own; besides these it may say what stands on a button of the parts
  guest.swift   one file, up to 256 KB. struct Guest: View { let desk: Desk … }. No @main. With it are compiled:
    desk.read(T.self)      the value, as a Decodable of yours; nil when it does not fit, so draw that as a mistake and not as "nothing there". For a new one body runs again
    desk.place, desk.lang, desk.t("ไทย", "English")      its size is the size of your view, light and dark is \\.colorScheme
    desk.moves             true while the pointer is on it, and never with Reduce Motion or Low Power Mode. Move only then: TimelineView(.animation(paused: !desk.moves))
    desk.press("in", "30") to your plugin's press, as from a button. desk.open(id) opens an oracle whose id stands in the value. desk.link("https://…") shows the address first
                           All three count only when the person has just pressed something in it: from a timer or at the start nothing happens
    Two fingers            a ScrollView of yours gets them; whatever it cannot use moves the page under you. onScrollGeometryChange tells where one stands
    Keys                   nobody has tried yet whether they reach you. Let everything go with the pointer
    Ink.page card line text second needs works done free danger accent, Ink.state("waiting"), Ink.of(0xLIGHT, 0xDARK)

  THE WALLS. It runs in a process of its own: no file, no network, no clipboard, no other program, no menus and no window of its own (they are closed). Libraries: those of macOS.
  It lives while its page is on the screen and a minute longer; @State goes with it, so keep things in plugin.ts. More than a tenth of a processor core for ten seconds while
  nobody touches it, or 500 MB: it is stopped, the person is told, and the parts stand there. So it is, too, when it crashes. It does not begin again by itself.

  A WHOLE guest.swift, as new --guest writes it

  """ + GuestKit.example
}
