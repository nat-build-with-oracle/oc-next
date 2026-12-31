// What every case of ../discord.sh stands on: a home of its own with a herdr, a stand-in for Discord, the oracles, the app, and the hand of an oracle that answers
import { appendFileSync, copyFileSync, chmodSync, existsSync, mkdirSync, readdirSync, readFileSync, realpathSync, utimesSync, writeFileSync } from "fs"
import { join } from "path"
import { FakeDiscord } from "../../../channel/test/discord"
export const [what, to] = process.argv.slice(2)
const here = import.meta.dir, exe = process.env.EXE!
mkdirSync(to, { recursive: true })
export const out = realpathSync(to), home = join(out, "home"), data = join(out, "data"), steps = join(out, "steps"), said = join(out, "app.txt"), heard = join(home, "heard"), command = join(data, "discord", "discord")
export const PERSON = "100", FERN = "9001", OTTER = "9002", WREN = "9003", ROOM = "500", DM = "700", DM2 = "701"
export const discord = new FakeDiscord({ "token-fern": { id: FERN, name: "fern" }, "token-otter": { id: OTTER, name: "otter" }, "token-wren": { id: WREN, name: "wren" } }, { id: "1", channels: [{ id: ROOM, type: 0, name: "garden" }], threads: [] })
let failed = 0
export const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok || more === undefined ? "" : `   ${JSON.stringify(more).slice(0, 900)}`}`); if (!ok) failed++ }
export const until = async (f: () => boolean | Promise<boolean>, ms = 12000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(60) } return true }
export const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }
export const count = (s: string, w: string) => s.split(w).length - 1

// ── a home, a herdr and two who live there ──
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|DISCORD|GATEWAY|OC_NEXT)/.test(k)))
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${home}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, OC_NEXT_DATA: data, OC_NEXT_CONTACTS: join(out, "none"), OC_NEXT_BUN: process.execPath, OC_NEXT_GATEWAY: join(here, "../../../channel/gateway/main.ts"), OC_NEXT_DISCORD_API: discord.api, OC_NEXT_DISCORD_TOKENS: "fern=token-fern,otter=token-otter,wren=token-wren" }
mkdirSync(join(home, ".local/bin"), { recursive: true }); mkdirSync(data, { recursive: true }); mkdirSync(join(home, ".config/purrbot"), { recursive: true })
// (the real herdr, and one line in a file for every piece that somebody puts into a terminal: the stand-in for Claude Code tells of words only when it takes them up)
writeFileSync(join(home, ".local/bin/herdr"), `#!/bin/sh\ncase "$*" in *"[Discord #"*) echo "$2 $3 $4 $5" >> "${out}/typed";; esac\nexec "${Bun.which("herdr")}" "$@"\n`); chmodSync(join(home, ".local/bin/herdr"), 0o755)
copyFileSync(join(here, "../sleep/claude.py"), join(home, ".local/bin/claude")); chmodSync(join(home, ".local/bin/claude"), 0o755)
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ "\n`)
writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(steps, "")
export const h = async (...a: string[]) => { const p = Bun.spawn([join(home, ".local/bin/herdr"), "--session", "fern", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "pipe" }); const t = await new Response(p.stdout).text(); await p.exited; try { return JSON.parse(t) } catch { return { text: t, code: p.exitCode } } }
const server = Bun.spawn([join(home, ".local/bin/herdr"), "--session", "fern", "server"], { env, stdin: "ignore", stdout: Bun.file(join(out, "herdr.log")), stderr: "ignore" })
export const pane: Record<string, string> = {}, folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`)
export async function lives(w: string) {
  mkdirSync(folder(w), { recursive: true })
  pane[w] = (await h("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id
  await h("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions")
}

// ── the app ──
export let app: Bun.Subprocess | null = null
// (what the app before it said goes first: bun writes over the beginning of a file and leaves the rest, and the old lines would be taken for what the new one says)
export const start = () => { writeFileSync(steps, ""); writeFileSync(said, ""); app = Bun.spawn([exe, "--live", "--lang", "en", "--size", "860x820", "--limit", "100", "--do", `follow=${steps}`], { env, stdin: "ignore", stdout: Bun.file(said), stderr: Bun.file(join(out, "app.err")) }) }
export const step = (s: string) => appendFileSync(steps, s + "\n")
let told = 0
export const look = async () => { const n = count(text(said), "TOLD\n"); step("told"); await until(() => count(text(said), "TOLD\n") > n, 6000); const t = text(said).split("TOLD\n"); told++; return t[t.length - 2] ?? "" }
export const stands = async (bot: string, stand: string) => count(await look(), `MAIL ${bot} ${stand}`)
export const register = async (w: string) => { step(`register=${w},${folder(w)},token-${w},${PERSON}`); return await until(() => text(said).includes(`REGISTER ${w} ok`), 20000) }
export const online = (w: string) => until(async () => (await look()).includes(`BOT ${w} live`), 15000)

// ── the oracle's own hand: what it hears from Discord it answers with the command that stands there ──
/** isAwake: it answers what it hears. answered: the pieces it has answered already, or is to leave alone */
export const hands = { isAwake: true, answered: new Map<string, string>() }
void (async () => { while (true) { await Bun.sleep(50); if (!hands.isAwake) continue
  for (const l of text(heard).split("\n")) { const m = /^SAID \w+ \[Discord #(\w+)\].*with: (\S+) answer \1/.exec(l); if (!m || hands.answered.has(m[1])) continue
    hands.answered.set(m[1], l); const p = Bun.spawn([m[2], "answer", m[1], "-"], { env, stdin: new Blob([`answer to ${l.split("\\n").slice(1).map(x => x.replace(/^person\d+: /, "")).join(" + ")}`]), stdout: "pipe", stderr: "pipe" }); const t = await new Response(p.stdout).text(); if (await p.exited) console.log("     the command said:", t.trim()) } } })()
export const pieces = () => text(heard).split("\n").filter(l => /^SAID \w+ \[Discord #/.test(l)), words = (l: string) => l.split("\\n").slice(1).map(x => x.replace(/^person\d+: /, ""))
export const five = (name: string, chat = DM, bot = FERN) => ["one", "two", "three", "four", "five"].map(x => { discord.says(chat, PERSON, `${name} ${x}`, {}, bot); return `${name} ${x}` })
export const same = (a: string[], b: string[]) => a.join("|") === b.join("|")

// ── for the harder cases ──
/** how often a piece was put into a terminal, whether the oracle has taken it up or not */
export const typed = () => text(join(out, "typed")).split("\n").length - 1
export const reason = async (bot: string, why: RegExp, ms = 12000) => await until(async () => new RegExp(`MAIL ${bot} waits \\d+ (${why.source})`).test(await look()), ms)
export const screen = async (w: string) => String((await h("pane", "read", pane[w], "--source", "visible")).text ?? "")
export const press = (w: string, ...keys: string[]) => h("pane", "send-keys", pane[w], ...keys)
/** the piece in which these words were heard last */
export const number = (words: string) => /\[Discord #(\w+)\]/.exec(pieces().filter(l => l.includes(words)).at(-1) ?? "")?.[1] ?? ""
export const hears = (words: string, ms = 15000) => until(() => pieces().some(l => l.includes(words)), ms)
/** the command of the app, run by sh as Claude Code would */
export const runs = async (script: string) => { const p = Bun.spawn(["/bin/sh"], { env, stdin: new Blob([script]), stdout: "pipe", stderr: "pipe" }); const t = await new Response(p.stdout).text() + await new Response(p.stderr).text(); return { code: await p.exited, said: t.trim() } }
/** the conversation of an oracle, as its Claude Code writes it down */
export const talk = (w: string) => {
  const f = join(home, ".claude/sessions"), s = readdirSync(f).map(x => JSON.parse(text(join(f, x)) || "{}")).find(x => x.cwd === folder(w))
  return join(home, ".claude/projects", folder(w).replace(/[^A-Za-z0-9]/g, "-"), `${s?.sessionId}.jsonl`)
}
/** a line of Claude Code's own at the end of the conversation. ago: written so many seconds before now */
export function own(w: string, words: string, ago = 0) {
  const f = talk(w), t = Date.now() / 1000 - ago
  appendFileSync(f, JSON.stringify({ type: "assistant", uuid: crypto.randomUUID(), cwd: folder(w), timestamp: new Date(t * 1000).toISOString(), message: { role: "assistant", model: "<synthetic>", content: [{ type: "text", text: words }] } }) + "\n")
  if (ago) utimesSync(f, t, t)
}
/** "6pm", so many hours from now */
export const hour = (n: number) => { const x = new Date(Date.now() + n * 3_600_000).getHours(); return `${x % 12 || 12}${x < 12 ? "am" : "pm"}` }
/** every file in which one of these stands. (What this check itself wrote for the app to do is no file of the app) */
export const holding = (dir: string, all: string[]): string[] => readdirSync(dir, { withFileTypes: true }).flatMap(e => {
  const f = join(dir, e.name)
  return e.isDirectory() ? holding(f, all) : !e.isFile() || f === steps ? [] : all.some(w => readFileSync(f).includes(w)) ? [f.slice(out.length + 1)] : []
})

/** One case from its beginning to its end: who lives there, and whose bots are registered at the start */
export async function play(cases: Record<string, { live: string[]; bots: string[]; run: () => Promise<void> }>) {
  const c = cases[what]
  try {
    // (on a loaded computer it takes long. Without it a red line would say nothing about the app)
    if (!await until(async () => (await h("pane", "list")).code === undefined, 40000)) throw new Error("herdr did not start: " + text(join(out, "herdr.log")).slice(-400))
    await Promise.all(c.live.map(lives))
    start()
    let isIn = true
    for (const w of c.bots) isIn = await register(w) && await online(w) && isIn
    check(c.bots.length === 1 ? "a bot is registered against the stand-in, and it is online" : `${c.bots.length} bots are registered against the stand-in, and they are online`, isIn, text(said).slice(-600) + text(join(data, "discord/gateway.log")).slice(-600))
    await c.run()
    const secrets = holding(out, ["token-fern", "token-otter", "token-wren", "token-moth"])
    check("no token in a file of the app, in a log or in a conversation", !secrets.length && !existsSync(join(data, "discord/pipes/fern")), secrets)
    // (what one has to know when something failed)
    if (failed) console.log("     gateway.log:\n" + text(join(data, "discord/gateway.log")).slice(-2500))
  } catch (e: any) { check(`it broke: ${e.stack}`, false) } finally {
    step("quit"); await Promise.race([app?.exited, Bun.sleep(2000)]); app?.kill(9)
    const g = Number(text(join(data, "discord/gateway.pid"))); if (g > 1 && Bun.spawnSync(["ps", "-o", "command=", "-p", String(g)]).stdout.toString().includes(out)) process.kill(g)
    await h("server", "stop").catch(() => {}); Bun.spawnSync([join(home, ".local/bin/herdr"), "session", "stop", "fern"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }); server.kill(); discord.server.stop(true)
  }
  process.exit(failed)
}
