// `desk tell` into the real Claude Code, in whose field somebody has begun to write. Run by ../tell.sh, which says what it proves: bun tell.ts FOLDER
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
const here = import.meta.dir, out = realpathSync(process.argv[2]), home = join(out, "home"), lanes = ["draft", "busy", "asker", "boxes", "sleeper"]
let failed = 0
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok ? "" : `\n${typeof more === "string" ? more : JSON.stringify(more)}`.slice(0, 1500)}`); if (!ok) failed++ }
const until = async (f: () => boolean | Promise<boolean>, ms = 15000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(80) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }

// ── a home in which the first questions of a new one are answered, and nothing of the person who runs this (as in drafts.ts) ──
const port = (() => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p })()
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|OC_NEXT)/.test(k)))
const sock = join(out, "desk.sock"), data = join(out, "data"), bin = join(home, ".local/bin"), herdrs = Bun.which("herdr")!, folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`)
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${bin}:/usr/bin:/bin:/usr/sbin:/sbin`, TERM: "xterm-256color", OC_NEXT_CONTACTS: join(out, "none"), OC_NEXT_DATA: data, OC_NEXT_DESK_SOCK: sock }
for (const d of [data, bin, join(home, ".claude"), join(home, ".config/herdr"), ...lanes.map(folder)]) mkdirSync(d, { recursive: true })
symlinkSync(herdrs, join(bin, "herdr")); symlinkSync(realpathSync(process.env.CLAUDE!), join(bin, "claude")); writeFileSync(join(bin, "security"), "#!/bin/sh\nexit 44\n", { mode: 0o755 })
writeFileSync(join(home, ".config/herdr/config.toml"), "onboarding = false\n[update]\nmanifest_check = false\nversion_check = false\n")
writeFileSync(join(home, ".claude.json"), JSON.stringify({ hasCompletedOnboarding: true, lastOnboardingVersion: "9.9.9", theme: "dark", bypassPermissionsModeAccepted: true, numStartups: 5, projects: Object.fromEntries(lanes.map(w => [folder(w), { hasTrustDialogAccepted: true, hasCompletedProjectOnboarding: true }])) }))
writeFileSync(join(home, ".claude/settings.json"), JSON.stringify({ skipDangerousModePermissionPrompt: true }))
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ " ANTHROPIC_BASE_URL=http://127.0.0.1:${port} ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=false DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1\n`)
writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(join(out, "steps"), "")
const brain = Bun.spawn(["python3", "-I", join(here, "asks.py"), String(port), join(out, "seen")], { stdin: "ignore", stdout: "ignore", stderr: "ignore" })
const herdr = async (...a: string[]) => { const p = Bun.spawn([herdrs, "--session", "told", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "ignore" }), t = await new Response(p.stdout).text(); await p.exited; return t }
await herdr("integration", "install", "claude")
const server = Bun.spawn([herdrs, "--session", "told", "server"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }), pane: Record<string, string> = {}, id: Record<string, string> = {}

// ── what a person does in that terminal, and what stands there ──
const keys = async (w: string, ...k: string[]) => { await herdr("pane", "send-keys", pane[w], ...k); await Bun.sleep(350) }
const types = async (w: string, t: string) => { await herdr("pane", "send-text", pane[w], t); await Bun.sleep(450) }
const screen = async (w: string) => (await herdr("pane", "read", pane[w], "--source", "visible")).split("\n").map(l => l.trimEnd())
const field = async (w: string) => { const l = await screen(w), at = l.flatMap((x, i) => /^─{10,}|^─{3,} [↑↓] \d+ more ─/.test(x) ? [i] : []); return at.length < 2 ? "(no field)" : l.slice(at.at(-2)! + 1, at.at(-1)!).join("\n").replace(/\u00a0/g, " ").replace(/^❯ ?/, "").trim() }
const stands = async (w: string, what: string, words: string) => { let f = ""; check(what, await until(async () => (f = await field(w)) === words, 5000), `there stands: ${f}`) }
const state = async (w: string) => { try { return JSON.parse(await herdr("agent", "get", pane[w])).result.agent.agent_status as string } catch { return "" } }
/** all that went out there, as Claude Code wrote it down: also what waits in its line */
const sent = (w: string) => { const d = join(home, ".claude/projects", folder(w).replace(/[^A-Za-z0-9]/g, "-")), all: string[] = []; try { for (const f of readdirSync(d)) if (f.endsWith(".jsonl")) for (const l of text(join(d, f)).split("\n")) if (l) { const x = JSON.parse(l); if (x.type === "user" && !x.isMeta) { const c = x.message.content; all.push(typeof c === "string" ? c : c.map((y: any) => y.text ?? y.type).join(" + ")) } else if (x.type === "queue-operation" && x.content) all.push(x.content); else if (x.type === "attachment" && typeof x.attachment?.prompt === "string") all.push(x.attachment.prompt) } } catch {} return all }

// ── the command, run in the folder of Busy, and with no shell between ──
type Said = { rc: number, did?: string, session?: string | null, who?: string | null, say?: string }
const tell = async (...a: string[]): Promise<Said> => { const p = Bun.spawn([process.env.EXE!, "tell", "tell", ...a, "--json"], { env, cwd: folder("busy"), stdin: "ignore", stdout: "pipe", stderr: "ignore" }), t = await new Response(p.stdout).text(), rc = await p.exited; try { return { rc, ...JSON.parse(t) } } catch { return { rc, say: t } } }
const is = (what: string, r: Said, did: string, rc: number, w?: string) => check(what, r.did === did && r.rc === rc && (!w || r.session === id[w] && !!r.who?.startsWith(`${w}@`)), r)
const mark = /^\[[a-z][^\]:]*: Busy, desk\] /
/** (Claude Code writes what was long or had several lines down as something pasted, between two tags of its own) */
const bare = (t: string) => /^\s*<pasted_content id="\w+">\n([\s\S]*)\n<\/pasted_content[^>]*>\s*$/.exec(t)?.[1] ?? t
/** the words as they arrived, without the mark before them */
const got = async (w: string, what: string, t: string, ms?: number) => { const all = () => sent(w).map(bare).filter(x => mark.test(x)).map(x => x.replace(mark, "")), ok = await until(() => all().includes(t), ms); check(what, ok, { wanted: t.slice(0, 300), sent: sent(w).slice(-2).map(x => x.slice(0, 500)) }) }
const step = async (s: string) => { const n = `DONE${++steps}.`; appendFileSync(join(out, "steps"), `${s}\nnote=${n}\n`); return until(() => text(join(out, "app.txt")).includes(n), 60000) }
let steps = 0, app: Bun.Subprocess | undefined
const end = async () => { app?.kill(9); await herdr("server", "stop"); server.kill(); brain.kill() }
setTimeout(async () => { check("it is through in 240 seconds", false, text(join(out, "app.txt")).slice(-600)); await end(); process.exit(failed) }, 240_000).unref()

await until(async () => (await herdr("pane", "list")).includes("panes"))
console.log(`Claude Code ${Bun.spawnSync([join(bin, "claude"), "--version"], { env }).stdout.toString().trim()}, ${Bun.spawnSync([herdrs, "--version"]).stdout.toString().trim().split("\n")[0]}`)
await Promise.all(lanes.map(async w => {
  pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id
  await herdr("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions")
  if (!await until(async () => { try { id[w] = JSON.parse(await herdr("agent", "get", pane[w])).result.agent.agent_session.value } catch {} return !!id[w] && await field(w) !== "(no field)" }, 50000)) check(`${w}: Claude Code is there`, false, await screen(w))
}))
app = Bun.spawn([process.env.EXE!, "--live", "--lang", "en", "--size", "900x760", "--limit", "230", "--do", `settled;note=READY;follow=${join(out, "steps")}`], { env, stdin: "ignore", stdout: Bun.file(join(out, "app.txt")), stderr: "ignore" })
const listed = () => { const t = Bun.spawnSync([process.env.EXE!, "tell", "list"], { env }).stdout.toString(); return lanes.every(w => t.includes(id[w])) }
if (!await until(() => text(join(out, "app.txt")).includes("NOTE READY") && existsSync(sock) && listed(), 50000)) check("Oracle Desk knows all of them", false, text(join(out, "app.txt")))

// ── free, and words of every kind ──
is("one that is free: told, 0", await tell("draft", "Hello from a script"), "told", 0, "draft"); await got("draft", "  it arrived, with the name of whoever ran it", "Hello from a script")
await until(async () => await state("draft") !== "working")
await types("draft", "please do not delete ")
const odd = `"Quotes", 'single ones', \`touch ${out}/shell1\` and $(touch ${out}/shell2); $HOME \\n * ! | & < >\n\n  second line, set in\nสวัสดีครับ ฝากดู "แหมว" ตัวนี้ด้วยนะครับ น้ำ กำลัง\n{"json": [1, "two"]} 🐈`
is("half a sentence stands there: told all the same", await tell("draft", odd), "told", 0, "draft"); await got("draft", "  quotes, line feeds, Thai and a shell's signs arrive whole", odd); await stands("draft", "  and the half sentence stands there again", "please do not delete")
check("  nothing of it was read by a shell", !existsSync(`${out}/shell1`) && !existsSync(`${out}/shell2`))
await until(async () => await state("draft") !== "working")
const long = Array.from({ length: 900 }, (_, i) => `${i}: a line of a long letter, ภาษาไทยด้วย "${i}"`).join("\n")
is(`a letter of ${Math.round(Buffer.byteLength(long) / 1024)} KB`, await tell("draft", long), "told", 0, "draft"); await got("draft", "  arrives whole", long, 20000); await stands("draft", "  and the half sentence stands there again", "please do not delete")
await until(async () => await state("draft") !== "working")
// Claude Code keeps one draft: a second one would take the place of the first
await keys("draft", "ctrl+s"); await types("draft", "the newer words"); const no = await tell("draft", "Not over two of them")
is("one is put aside already: failed, 1", no, "failed", 1, "draft"); await stands("draft", "  the newer words stand there as before", "the newer words"); check("  nothing was sent", !sent("draft").some(x => x.includes("Not over two")), sent("draft").slice(-2))

// ── at work ──
await types("busy", "my own half"); await herdr("pane", "send-keys", pane.busy, "ctrl+u"); await herdr("agent", "prompt", pane.busy, "SLOW, please"); await until(async () => await state("busy") === "working")
// (the app looks every few seconds: this is before it can know)
is("one that has begun to work a moment ago: works, 3", await tell("busy", "Not in between"), "works", 3, "busy"); await types("busy", "while it works")
is("  with --now: told, 0", await tell("busy", "In between", "--now"), "told", 0, "busy"); await stands("busy", "  what a person has begun to write stands there again", "while it works"); await got("busy", "  and it arrived", "In between", 25000)
check("  the other one did not", !sent("busy").some(x => x.includes("Not in between")), sent("busy"))

// ── it asks: with one answer, and with boxes, which herdr does not know for a question ──
for (const [w, a, shows] of [["asker", "ASK-ONE", "Which colour"], ["boxes", "ASK-MANY", "Which fruits"]] as const) {
  await herdr("agent", "prompt", pane[w], a); const there = async () => (await screen(w)).some(l => l.includes(shows)); await until(there); await Bun.sleep(600)
  is(`one that asks (${a}): asks, 4, whatever is said`, await tell(w, "1", "--now", "--wake"), "asks", 4, w); check("  the question stands there as before, and nothing was sent", await there() && !sent(w).some(x => mark.test(bare(x))), { screen: await screen(w), sent: sent(w) })
}

// ── asleep ──
await herdr("agent", "prompt", pane.sleeper, "Something to remember"); await until(() => sent("sleeper").length > 0); await until(async () => await state("sleeper") !== "working"); await Bun.sleep(3000)
await types("sleeper", "written before it slept"); await step("doze=Sleeper"); check("one is let sleep", text(join(out, "app.txt")).includes("DOZE Sleeper sleeps"), text(join(out, "app.txt")).slice(-500))
is("asleep: 5", await tell("sleeper", "Not in its sleep"), "asleep", 5, "sleeper"); check("  and it sleeps on", !(await herdr("agent", "list")).includes(id.sleeper))
is("with --wake: woken, 0, in the same conversation", await tell("sleeper", "Good morning", "--wake"), "woken", 0, "sleeper"); await got("sleeper", "  and it has the words", "Good morning"); check("  the other ones did not go along", !sent("sleeper").some(x => x.includes("Not in its sleep")))
pane.sleeper = JSON.parse(await herdr("agent", "list")).result.agents.find((a: any) => a.agent_session?.value === id.sleeper)?.pane_id ?? "none"; await stands("sleeper", "  what stood in its field before it slept stands there again", "written before it slept")
await end(); process.exit(failed)
