# An app for one oracle

Oracle Desk shows everybody. Sometimes one wants one oracle alone: its own icon in the Dock, its own window, and nobody else in it. `scripts/solo.sh` makes such an app.

```sh
cd native
scripts/solo.sh demo-co/solis-oracle              # dist/Solis.app
scripts/solo.sh demo-co/solis-oracle --install    # and into ~/Applications
```

or `just solo demo-co/solis-oracle`. The repository alone does as well (`solis-oracle`): then it is that one of whatever owner. `--name` and `--picture` say another name and another picture; else they are those the
oracle has set itself (`~/.config/oc-next/avatars/solis-oracle.png` and `.name`).

## What it is

**The same program as Oracle Desk**, with a name, an icon and a bundle id of its own, and a word in its `Info.plist` that says whose it is (`OracleSolo`; `OracleKit/Solo.swift`). So whatever Oracle Desk learns about a
chat, these apps have with the next build, and there is no second chat to look after.

- **Its card is the window** (`OracleDesk/SoloRoot.swift`): every computer and worktree it is on, chat, mission, canvas and screen. ⌘1 to ⌘9 go to its places.
- **It opens by itself**, at the place of the last time. While that one is there, nobody is moved to another place: the words in the field are meant for that one.
- **Nobody else comes in.** What would open another oracle opens it in Oracle Desk. Nothing makes the card smaller or closes it.
- **A number on the icon** says how many of its places wait for an answer. With the window out of sight it is up to a minute old.
- **It is nowhere:** the window says so, and finds it as soon as somebody opens it in herdr.

- **Its home is a tab** (`OracleDesk/HomePage.swift`, `OracleCore/Reach/HomeFiles.swift`): its inbox with what is new, the open pull requests and issues of its repository, its notes to look through, and its labs.
- **Its notes are found by what they mean**, too (`OracleCore/Reach/HomeMind.swift`): a question in a sentence, in Thai or English, finds a note that says it in other words. That needs [Ollama](https://ollama.com) with the model `embeddinggemma` on the Mac; without it the words alone count. Nothing leaves the Mac. Notes are read while somebody waits for the answer, about 60 a second, and once; what is kept in `~/.config/oc-next/meanings` is numbers, paths and days, not the words.
- **It has a widget** (`OracleGlance`, `OracleWidget`): who waits, who works, and what is open. The app writes it down while it is open, in `~/.config/oc-next/glance` on a Mac; the widget says from when it is.
- **"Share" in any app of an iPad or iPhone** brings pictures, films, files, links and words into its field (`ios/ShareIn`, `OracleDesk/HandedIn.swift`). Oracle Desk has the same, and asks for whom. Nothing is sent before the person presses send.
  The files are those of its folder `ψ`, read on its own computer and never written; nothing hidden is shown, and nothing outside of that folder. "Talk about it" puts a beginning into the field of the chat.

## The way there from Oracle Desk

Every card has **App ↗** in its head. It opens the app of that oracle. Where there is none yet it asks once, and then tells the oracle in its chat how to make and install it: one command, which ends in
`scripts/solo.sh ORG/REPO --install --ipad`.

## What it leaves alone

- The command `desk` and the address `oracle-desk://` are Oracle Desk's. An app for one oracle takes neither, so both can be open.
- It runs no plugins and keeps no door for an iPad.
- **A computer where the oracle does not live is asked once a minute**, not every four seconds (`Reach.only`). With five such apps open each computer would else be asked five times as often. So an oracle
  that moves in on another computer is seen there after a minute at the latest.
- Pins, names, pictures and what was read are shared with the other apps, as they share them among themselves.

`solo.sh` never writes over an app that is not its own, whatever that is called, and the one before goes to `~/.tombstones/oc-next`. Apps made by it do not update themselves: run it again.

## On an iPad and an iPhone

```sh
scripts/solo.sh demo-co/solis-oracle --ios /tmp/solis-ios     # a folder ready to build: project, icon, build.sh
TEAM=ABCDE12345 /tmp/solis-ios/build.sh DEVICE                # the signed app, and onto the device (without DEVICE: built only)
```

For one's own iPad there is `--ipad`, which does all of it and pairs the app with this Mac. `~/.config/oc-next/ipad.env` says how: `TEAM=`, `DEVICE=`, and `AS=user@host` when another account holds the certificate.

The target `OracleSolo` in `ios/project.yml` is Oracle Desk's files with another name, icon and bundle id. Like Oracle Desk there it asks the Oracle One of a Mac, and is paired with it by itself: Settings > iPad on the
Mac, and scan the code. The card fills the screen; the settings are the gear on it (on an iPhone in its menu), for there is no page behind. A swipe does not fold the card away.

Not yet: a number on the icon there, and what would open another oracle does nothing useful unless Oracle Desk is installed.

Proof: `scripts/solo-check.sh` for the Mac. For the iPad so far only pictures: `scripts/ios.sh shot desk DEVICE OUT.png home --solo demo-co/solis-oracle`.

## The app group

On an iPad the widget and "Share" are programs of their own, and have one folder in common with the app: an app group, `OC_GROUP` in `ios/project.yml`. Apple wants it entered once at developer.apple.com (Identifiers, App Groups) and ticked for each app id: the app's, and the same with `.share` and `.widget` behind it. Until that is done for an oracle, `scripts/solo.sh` makes its app without the two and says so. With an Apple ID in Xcode and `-allowProvisioningUpdates` Xcode does it by itself.

## One login on a device

On an iPad or iPhone the apps that ask the Mac's Oracle One share its login: whoever is paired leaves it in the keychain of the app group, and an oracle's own app is in without a code, from its card (`oracle-solo-<slug>://in`) or by its icon. The address never carries the key. Who disconnects in one app stays out there until they press the card again. An app made without the app group still asks for the link. `ios/Walk/LoginWalk.swift` proves it against a made-up Oracle One.

## The menu at the side

From 820 points on, an oracle's own app has a menu at its side (`OracleDesk/SoloSide.swift`): its places, mission, canvas and screen, and its home (inbox, pull requests, issues, memory, labs) with how many there are. The card then leaves out its tabs, the row of places and the parts of the home. Narrower, and on a phone, it is as before. `ios/Walk/SideWalk.swift` presses through it.

## Plugins

An oracle's own app has the plugins of Oracle Desk (`OracleDesk/SoloApps.swift`), as lines in the menu at the side and as the part Apps of its home. The Oracle One of the Mac runs them, and a yes that was given once counts here, too. One with the place `oracle` speaks of this oracle; one with a `page` shows its page; the others wait under "Not in use", and are allowed on the card of Oracle One or with Face ID, never by the list itself. What a plugin offers to say is sent by our own button alone. Proof: `scripts/solo-check.sh`, `ios/Walk/AppsWalk.swift`.

## The sky of its notes

**Map** in the menu (`MapPage.swift`, `HomeMap.swift`) shows each note as a star; who means nearly the same stands nearby. A question lights the stars that answer it, and the oracle's kitten runs to the best one; from there one reads it or goes on to the next. While nothing is asked the kitten does what its oracle does: it works, waves, sleeps.

- The sheet is laid on the Mac, out of the numbers that the search by meaning keeps anyway (`POST /one/home/map`). A device gets titles, places and the words of nine regions, never a text. The same notes always give the same sheet.
- Measured on 6,400 notes of a real oracle: 31 of the 100 nearest notes are nearest on the sheet, too. UMAP keeps 40, and would be a library more.
- Nothing moves by itself. The sky is drawn when somebody moves it, and the kitten is a still picture as soon as it is there.
