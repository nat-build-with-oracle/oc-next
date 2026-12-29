# Tasks in Oracle Desk: the plan

What the person asked for: write something down in a second with **+**; an AI reads it later and decides whether it becomes a GitHub issue or a task; some are tasks without any AI; an AI may
write notes, too; tasks and issues stand in one list. Drawn as boards B28 and B29. Decided: one chosen oracle reads; it opens issues by itself in private repositories, with a way back; in public
ones the person says yes first; issues come from the repositories of the oracles that are in the app.

## The contract (done first, nobody changes it alone)

`Sources/OracleCore/Notes.swift` (`Note`, `Issue`, `IssueBook`) and in `Files` (`Shared.swift`): `notes`, `reader`, `issues`, `note(_:)`, `note(_:_:)`, `reads(_:)`, `issue(_:)`, `onNote`.

Everything goes through the notes themselves. A view changes a note; Oracle One of the Mac does what a note wishes (`wish`), asks the reader, and asks GitHub; the reader answers with `desk note …`.
**No new route at the door and no command from a device:** a device can only change notes, and the Mac decides what that may set off.

## Who does what

| | Part | Files |
|---|---|---|
| A | **The way of a note.** iPad ↔ Mac through `DoorNews`/`DoorDone` as `titles` go, also what was written without a line and after the app was ended. `Clerk` in Oracle One of the Mac: open issues with `gh` every five minutes, the reader is told of new notes once in a bundle, `undo` closes the issue, `approve` is told to the reader | `Door/*`, `Reach/FarReach.swift`, new `Reach/Clerk.swift`, `OracleKit/Mac/Boot.swift`, `scripts/far.sh`, new `scripts/notes.sh` |
| B | **What an AI does with it.** `desk note add|list|read|issue|join|task|ask|propose|done`, the same as tools (MCP) | `OracleDesk/Tell.swift`, `Control.swift`, new `NoteWords.swift`, `scripts/desk.sh` |
| C | **What one sees.** The level *Tasks* on the Mac and the iPad, the field with +, the lists, answering, giving it to an oracle, the reader in the settings | new `OracleDesk/Tasks.swift`, `Overview.swift`, `Desk.swift`, `Settings.swift`, `Steps.swift`, `ios/Desk/*`, `ios/project.yml` |
| D | Putting it together, all checks, documents, a finger on the iPad | everything |
