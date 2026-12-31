// The rarer cases of ../discord.sh: bun rarer.ts lost|two|kept FOLDER. They were found by breaking the app on purpose: without them it could be broken in these places and nobody would notice
import { Database } from "bun:sqlite"
import { chmodSync, existsSync, readdirSync, readFileSync, writeFileSync } from "fs"
import { join } from "path"
import { DM, FERN, PERSON, app, check, data, discord, folder, h, hands, heard, hears, home, look, number, online, out, pane, pieces, play, reason, runs, start, step, text, typed, until } from "./stage"

const says = (w: string) => discord.says(DM, PERSON, w, {}, FERN), times = (w: string) => pieces().filter(l => l.includes(w)).length, answers = () => discord.said(DM).length
/** which conversation heard these words */
const who = (w: string) => /^SAID (\w+)/.exec(pieces().find(l => l.includes(w)) ?? "")?.[1]
const again = async () => { app!.kill(9); await app!.exited; start(); await online("fern") }

await play({
  // ── what gets lost on the way ──
  lost: { live: ["fern"], bots: ["fern"], async run() {
    // somebody else holds the buffer longer than the app waits for it: the message cannot be written down
    const db = new Database(join(data, "discord/buffer.sqlite")); db.exec("begin immediate"); says("comes while nothing can be written"); await Bun.sleep(4500); db.exec("commit"); db.close()
    check("it could not be written down: the gateway gives it again, and it is heard once", await hears("comes while nothing can be written", 30000) && await until(() => answers() === 1) && times("comes while nothing") === 1, await look())
    // it takes the words up a moment late, as on a loaded computer: longer than one look, shorter than the app waits
    const pid = Number(readdirSync(join(home, ".claude/sessions"))[0].replace(".json", "")), had = typed(); process.kill(pid, "SIGSTOP"); says("taken up late")
    const isTyped = await until(() => typed() === had + 1); await Bun.sleep(1800); process.kill(pid, "SIGCONT")
    check("the words are taken up two seconds late: typed once, heard once, answered once", isTyped && await hears("taken up late") && (await Bun.sleep(4000), typed() === had + 1) && times("taken up late") === 1 && answers() === 2, { typed: typed(), now: await look() })
    // the Return behind the words does not arrive: they stand in the field, and nobody sent them
    const f = join(home, ".local/bin/herdr"), real = /exec ("[^"]+")/.exec(readFileSync(f, "utf8"))![1]
    writeFileSync(f, `#!/bin/sh\ncase "$*" in *"agent prompt"*"[Discord #"*) echo "$2 $3 $4 $5" >> "${out}/typed"; if [ -e "${out}/swallow" ]; then mv "${out}/swallow" "${out}/swallowed"; exec ${real} "$1" "$2" pane send-text "$5" "$6"; fi;; esac\nexec ${real} "$@"\n`); chmodSync(f, 0o755)
    writeFileSync(join(out, "swallow"), ""); says("its Return gets lost")
    check("a Return that got lost is pressed once more: heard once, and typed once", await hears("its Return gets lost", 20000) && existsSync(join(out, "swallowed")) && await until(() => answers() === 3) && typed() === had + 2 && times("its Return") === 1, { typed: typed(), now: await look() })
    // the app is gone without a word, and does not come back
    const g = text(join(data, "discord/gateway.pid")), isUp = () => Bun.spawnSync(["ps", "-o", "command=", "-p", g]).stdout.toString().includes("gateway.json"), was = isUp()
    app!.kill(9); await app!.exited; await Bun.sleep(3000); const isStill = isUp()
    check("the app is gone and does not come back: its bots do not stay online alone", was && isStill && await until(() => !isUp(), 45000), { was, isStill })
  } },
  // ── two live in one folder ──
  two: { live: ["fern"], bots: ["fern"], async run() {
    says("the first"); await hears("the first"); await until(() => answers() === 1); const a = who("the first")
    const b = (await h("workspace", "create", "--cwd", folder("fern"), "--label", "second", "--no-focus")).result.root_pane.pane_id
    await h("agent", "start", "second", "--kind", "claude", "--pane", b, "--timeout", "30000", "--", "--dangerously-skip-permissions")
    await h("agent", "prompt", b, "hello there"); await Bun.sleep(1500); await again(); says("the second"); await hears("the second")
    check("a second one lives in the folder, and the app starts anew: the one that had the last piece hears the next", !!a && who("the second") === a, { a, got: who("the second") })
    await until(() => answers() === 2)
    await h("agent", "prompt", pane.fern, "/exit"); await until(() => text(heard).includes("END ")); await Bun.sleep(1000); says("the third"); await hears("the third", 25000); const c = who("the third")
    await until(() => answers() === 3)
    await h("agent", "start", "fernagain", "--kind", "claude", "--pane", pane.fern, "--timeout", "30000", "--", "--dangerously-skip-permissions"); await h("agent", "prompt", pane.fern, "hello again"); await Bun.sleep(1500)
    await again(); says("the fourth"); await hears("the fourth")
    check("and the other way round", !!c && c !== a && who("the fourth") === c, { a, c, got: who("the fourth") })
  } },
  // ── what is kept ──
  kept: { live: ["fern"], bots: ["fern"], async run() {
    const command = join(data, "discord/discord")
    hands.isAwake = false; discord.files.set("list.txt", "three eggs")
    discord.says(DM, PERSON, "the list", { attachments: [{ id: "77", filename: "list.txt", content_type: "text/plain", size: 10, url: `${new URL(discord.api).origin}/files/list.txt` }] }, FERN); await hears("the list")
    const n = number("the list"), r = await runs(`${command} files ${n}`), f = /\/\S*list\.txt/.exec(r.said)?.[0] ?? ""
    check("the files of a piece: fetched, and the command says where they lie", r.code === 0 && text(f) === "three eggs" && (pieces().at(-1) ?? "").includes(`files ${n}`), { r, f, letter: pieces().at(-1) })
    const long = await runs(`${command} files ${"X".repeat(6)}`)
    check("and none for a number that nobody knows", long.code !== 0, long)
    await runs(`${command} answer ${n} "seen"`); hands.isAwake = true
    step("holds=fern"); await look(); await again(); says("while it is held")
    check("held outlives the app: it waits", await reason("fern", /held/) && (await Bun.sleep(2500), times("while it is held") === 0), await look())
    step("frees=fern"); check("let go: it goes", await hears("while it is held"), await look())
    // closed, and an answer that could never go out
    app!.kill(9); await app!.exited; const k = number("while it is held"), late = await runs(`${command} more ${k} "${"y".repeat(9000)}"`); start(); await online("fern")
    check("too long, said while the app is closed: it is refused at once, and nothing is promised", late.code !== 0 && late.said.includes("too long") && !readdirSync(join(data, "discord")).includes("answers"), late)
  } },
})
