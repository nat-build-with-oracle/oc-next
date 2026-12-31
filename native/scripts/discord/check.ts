// One of the three cases of ../discord.sh, in a home of its own: bun check.ts work|restart|sleep FOLDER
import { appendFileSync, copyFileSync, chmodSync, existsSync, mkdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
import { FakeDiscord } from "../../../channel/test/discord"
const [what, to] = process.argv.slice(2), here = import.meta.dir, exe = process.env.EXE!
mkdirSync(to, { recursive: true })
const out = realpathSync(to), home = join(out, "home"), data = join(out, "data"), steps = join(out, "steps"), said = join(out, "app.txt"), heard = join(home, "heard"), command = join(data, "discord", "discord")
const PERSON = "100", FERN = "9001", OTTER = "9002", ROOM = "500", DM = "700", DM2 = "701"
const discord = new FakeDiscord({ "token-fern": { id: FERN, name: "fern" }, "token-otter": { id: OTTER, name: "otter" } }, { id: "1", channels: [{ id: ROOM, type: 0, name: "garden" }], threads: [] })
let failed = 0
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok || more === undefined ? "" : `   ${JSON.stringify(more).slice(0, 900)}`}`); if (!ok) failed++ }
const until = async (f: () => boolean | Promise<boolean>, ms = 12000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(60) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }
const count = (s: string, w: string) => s.split(w).length - 1

// ── a home, a herdr and two who live there ──
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|DISCORD|GATEWAY|OC_NEXT)/.test(k)))
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${home}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, OC_NEXT_DATA: data, OC_NEXT_CONTACTS: join(out, "none"), OC_NEXT_BUN: process.execPath, OC_NEXT_GATEWAY: join(here, "../../../channel/gateway/main.ts"), OC_NEXT_DISCORD_API: discord.api, OC_NEXT_DISCORD_TOKENS: "fern=token-fern,otter=token-otter" }
mkdirSync(join(home, ".local/bin"), { recursive: true }); mkdirSync(data, { recursive: true }); mkdirSync(join(home, ".config/purrbot"), { recursive: true })
symlinkSync(Bun.which("herdr")!, join(home, ".local/bin/herdr")); copyFileSync(join(here, "../sleep/claude.py"), join(home, ".local/bin/claude")); chmodSync(join(home, ".local/bin/claude"), 0o755)
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ "\n`)
writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(steps, "")
const h = async (...a: string[]) => { const p = Bun.spawn([join(home, ".local/bin/herdr"), "--session", "fern", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "pipe" }); const t = await new Response(p.stdout).text(); await p.exited; try { return JSON.parse(t) } catch { return { text: t, code: p.exitCode } } }
const server = Bun.spawn([join(home, ".local/bin/herdr"), "--session", "fern", "server"], { env, stdin: "ignore", stdout: Bun.file(join(out, "herdr.log")), stderr: "ignore" })
const pane: Record<string, string> = {}, folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`)
async function lives(w: string) {
  mkdirSync(folder(w), { recursive: true })
  pane[w] = (await h("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id
  await h("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions")
}

// ── the app ──
let app: Bun.Subprocess | null = null
const start = () => { writeFileSync(steps, ""); app = Bun.spawn([exe, "--live", "--lang", "en", "--size", "860x820", "--limit", "100", "--do", `follow=${steps}`], { env, stdin: "ignore", stdout: Bun.file(said), stderr: Bun.file(join(out, "app.err")) }) }
const step = (s: string) => appendFileSync(steps, s + "\n")
let told = 0
const look = async () => { step("told"); const n = count(text(said), "TOLD\n"); await until(() => count(text(said), "TOLD\n") > n, 6000); const t = text(said).split("TOLD\n"); told++; return t[t.length - 2] ?? "" }
const stands = async (bot: string, stand: string) => count(await look(), `MAIL ${bot} ${stand}`)
const register = async (w: string) => { step(`register=${w},${folder(w)},token-${w},${PERSON}`); return await until(() => text(said).includes(`REGISTER ${w} ok`), 20000) }
const online = (w: string) => until(async () => (await look()).includes(`BOT ${w} live`), 15000)

// ── the oracle's own hand: what it hears from Discord it answers with the command that stands there ──
const answered = new Map<string, string>()
let hands = true
void (async () => { while (true) { await Bun.sleep(50); if (!hands) continue
  for (const l of text(heard).split("\n")) { const m = /^SAID \w+ \[Discord #(\w+)\].*with: (\S+) answer \1/.exec(l); if (!m || answered.has(m[1])) continue
    answered.set(m[1], l); const p = Bun.spawn([m[2], "answer", m[1], "-"], { env, stdin: new Blob([`answer to ${l.split("\\n").slice(1).map(x => x.replace(/^person\d+: /, "")).join(" + ")}`]), stdout: "pipe", stderr: "pipe" }); const t = await new Response(p.stdout).text(); if (await p.exited) console.log("     the command said:", t.trim()) } } })()
const pieces = () => text(heard).split("\n").filter(l => /^SAID \w+ \[Discord #/.test(l)), words = (l: string) => l.split("\\n").slice(1).map(x => x.replace(/^person\d+: /, ""))
const five = (name: string, chat = DM, bot = FERN) => ["one", "two", "three", "four", "five"].map(x => { discord.says(chat, PERSON, `${name} ${x}`, {}, bot); return `${name} ${x}` })
const same = (a: string[], b: string[]) => a.join("|") === b.join("|")

try {
  await until(async () => (await h("pane", "list")).code === undefined, 8000)
  await Promise.all(["fern", ...(what === "restart" ? ["otter"] : [])].map(lives))
  start()
  check("a bot is registered against the stand-in, and it is online", await register("fern") && await online("fern"), text(said).slice(-600) + text(join(data, "discord/gateway.log")).slice(-600))

  if (what === "work") {
    await h("agent", "prompt", pane.fern, "LONG work of its own"); await until(async () => /BOT fern live works/.test(await look()))
    const all = five("busy")
    check("five come at once for one who works: all five wait, and the reason is its work", await until(async () => /MAIL fern waits \d+ works/.test(await look()) && await stands("fern", "waits") === 5), await look())
    await Bun.sleep(5000)
    check("five seconds later nothing has gone into its terminal", pieces().length === 0 && await stands("fern", "waits") === 5, pieces())
    await h("pane", "send-keys", pane.fern, "Escape")
    check("it is through: they are brought", await until(() => pieces().length > 0))
    check("the answer stands in Discord", await until(() => discord.said(DM).length > 0), text(said).slice(-800))
    await Bun.sleep(3000)
    check("once each, in order, in one piece", pieces().length === 1 && same(pieces().flatMap(words), all), pieces())
    check("one answer, and all five are answered", discord.said(DM).length === 1 && same([discord.said(DM)[0]], [`answer to ${all.join(" + ")}`]) && await stands("fern", "answered") === 5, discord.said(DM))
    // two rooms
    const tag = { guild_id: "1", mentions: [{ id: FERN }] }
    step("holds=fern"); await look()
    discord.says(DM, PERSON, "here a", {}, FERN); discord.says(ROOM, PERSON, "room b", tag); discord.says(DM, PERSON, "here c", {}, FERN)
    check("held by a person: they wait, though it is free", await until(async () => ((await look()).match(/MAIL fern waits \d+ held/g) ?? []).length === 3) && (await Bun.sleep(2500), pieces().length === 1), await look())
    step("frees=fern"); await until(() => pieces().length === 3 && discord.said(ROOM).length === 1, 20000)
    check("let go: each room is a piece of its own, and each answer lands in its own room", same(pieces().slice(1).map(l => words(l).join("+")), ["here a+here c", "room b"]) && same(discord.said(ROOM), ["answer to room b"]) && discord.said(DM).at(-1) === "answer to here a + here c", { p: pieces().slice(1), r: discord.said(ROOM) })
    // nobody answers
    hands = false; discord.says(DM, PERSON, "nobody answers this", {}, FERN)
    check("heard and never answered: it says so, and it is not given again", await until(async () => await stands("fern", "heard quiet") === 1, 20000) && (await Bun.sleep(2500), count(text(heard), "nobody answers this") === 1), await look())
    discord.says(DM, PERSON, "/exit\n!ls \u001b[31mred", {}, FERN); await until(() => text(heard).includes("red"))
    check("words that look like commands are words", text(heard).includes("person100: /exit\\n  !ls [31mred") && !text(heard).includes("END "), pieces().at(-1))
  }
  if (what === "restart") {
    await h("agent", "prompt", pane.fern, "LONG work of its own"); await until(async () => /BOT fern live works/.test(await look()))
    const all = five("before"); await until(async () => await stands("fern", "waits") === 5)
    const signed = discord.identified
    app!.kill(9); await app!.exited
    const away = five("while away")
    start()
    check("the app is killed and starts again: all ten wait", await until(async () => await stands("fern", "waits") === 10, 25000), await look())
    check("only one gateway runs, and nobody signed in anew", discord.identified === signed && count(Bun.spawnSync(["ps", "-axww", "-o", "command="]).stdout.toString(), join(data, "discord/gateway.json")) === 1, { signed, now: discord.identified })
    // another bot, while the first has some that wait and more come
    const during = five("meanwhile"), more = register("otter"); during.push(...five("still")); const isIn = await more
    check("another bot is registered meanwhile: both are online", isIn && await online("otter") && await online("fern"), text(said).slice(-500))
    check("and the first one lost nothing", await until(async () => await stands("fern", "waits") === 20, 15000), await look())
    const o = five("river", DM2, OTTER)
    check("the other one gets its own, and only those", await until(() => discord.said(DM2).length > 0) && same(pieces().flatMap(words), o), pieces())
    await h("pane", "send-keys", pane.fern, "Escape")
    await until(() => pieces().flatMap(words).length === 25, 25000); await Bun.sleep(1500)
    const mine = pieces().flatMap(words).filter(w => !w.startsWith("river"))
    check("then all twenty are brought, once each and in order, ten in a piece", same(mine, [...all, ...away, ...during]) && pieces().length === 3, pieces().map(l => words(l).length))
    check("all answered", await until(async () => await stands("fern", "answered") === 20), await look())
    // killed right when something was given
    hands = false; discord.says(DM, PERSON, "given and killed", {}, FERN); await until(() => text(heard).includes("given and killed")); app!.kill(9); await app!.exited; start()
    await until(async () => /BOT fern live free/.test(await look()), 20000); await Bun.sleep(4000)
    check("killed with one in the oracle's hands: it is not given a second time", count(text(heard), "given and killed") === 1, await look())
    hands = true
    check("and its answer still finds the way", await until(() => discord.said(DM).includes("answer to given and killed")), await look())
  }
  if (what === "sleep") {
    await h("agent", "prompt", pane.fern, "Good evening"); await until(() => text(heard).includes("Good evening")); await Bun.sleep(500)
    step(`nap=${folder("fern")}`); await until(() => /NAP (.*)\n/.test(text(said)), 20000)
    check("it sleeps", text(said).includes("NAP ok") && await until(async () => /BOT fern live asleep/.test(await look())) && text(heard).includes("END "), text(said).slice(-400))
    const all = five("night")
    check("five come for one who sleeps: they wait, its bot stays online, and nobody wakes it", await until(async () => await stands("fern", "waits") === 5 && (await look()).includes("asleep")) && (await Bun.sleep(3000), count(text(heard), "START ") === 1), await look())
    step("wakes=fern")
    check("the person allows it to be woken: it hears them", await until(() => pieces().length > 0, 40000), text(said).slice(-600) + text(join(out, "app.err")).slice(-300))
    await until(() => discord.said(DM).length > 0); await Bun.sleep(3000)
    check("woken once, in its own conversation", count(text(heard), "START ") === 2 && /START [\s\S]*START .*--resume/.test(text(heard)), text(heard))
    check("once each, in order, and answered", pieces().length === 1 && same(pieces().flatMap(words), all) && same(discord.said(DM), [`answer to ${all.join(" + ")}`]), pieces())
  }
  const secrets = ["app.txt", "app.err", "data/discord/gateway.log", "data/discord/gateway.json", "data/discord/buffer.sqlite", "data/discord/buffer.sqlite-wal", "home/heard"].filter(f => { try { return readFileSync(join(out, f), "latin1").includes("token-fern") } catch { return false } })
  check("no token in a file of the app, in a log or in a conversation", !secrets.length && !existsSync(join(data, "discord/pipes/fern")), secrets)
} catch (e: any) { check(`it broke: ${e.stack}`, false) } finally {
  step("quit"); await Promise.race([app?.exited, Bun.sleep(2000)]); app?.kill(9)
  const g = Number(text(join(data, "discord/gateway.pid"))); if (g > 1 && Bun.spawnSync(["ps", "-o", "command=", "-p", String(g)]).stdout.toString().includes(out)) process.kill(g)
  await h("server", "stop").catch(() => {}); Bun.spawnSync([join(home, ".local/bin/herdr"), "session", "stop", "fern"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }); server.kill(); discord.server.stop(true)
}
process.exit(failed)
