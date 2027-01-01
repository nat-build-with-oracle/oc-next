// The real Claude Code gets another model and thinks harder, out of Oracle Desk, out of Oracle One, and out of a device that asks Oracle One. Run by ../minds.sh, which says what it proves: bun minds.ts FOLDER
import { mkdirSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
const here = import.meta.dir, out = realpathSync(process.argv[2]), home = join(out, "home"), lanes = ["mind", "soul"]
let failed = 0, whose = ""
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : `FAIL  ${whose}:`} ${w}${ok ? "" : `\n${typeof more === "string" ? more : JSON.stringify(more)}`.slice(0, 1500)}`); if (!ok) failed++ }
const until = async (f: () => boolean | Promise<boolean>, ms = 12000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(80) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }

// ── a home in which the first questions of a new one are answered, and nothing of the person who runs this ──
const free = () => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p }, port = free()
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|OC_NEXT)/.test(k)))
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${home}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, OC_NEXT_CONTACTS: join(out, "none"), TERM: "xterm-256color" }
const folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`), bin = join(home, ".local/bin"), herdrs = Bun.which("herdr")!
for (const d of [bin, join(home, ".claude"), join(home, ".config/herdr"), ...lanes.flatMap(w => [join(folder(w), ".claude"), join(out, w)])]) mkdirSync(d, { recursive: true })
// (every call of herdr is written down: how often a message looks is part of what is proven. And for a pane that stands in the file "slow" each look takes long, as on a busy computer)
writeFileSync(join(bin, "herdr"), `#!/bin/bash\necho "$(date +%s.%N) $*" | head -n 1 | cut -c1-120 >> ${out}/calls\n[ -f ${out}/slow ] && case "$*" in *"pane get $(cat ${out}/slow)") sleep 0.6;; esac\nexec ${herdrs} "$@"\n`, { mode: 0o755 })
symlinkSync(realpathSync(process.env.CLAUDE!), join(bin, "claude")); writeFileSync(join(bin, "security"), "#!/bin/sh\nexit 44\n", { mode: 0o755 })
writeFileSync(join(home, ".config/herdr/config.toml"), "onboarding = false\n")
writeFileSync(join(home, ".claude.json"), JSON.stringify({ hasCompletedOnboarding: true, lastOnboardingVersion: "9.9.9", theme: "dark", bypassPermissionsModeAccepted: true, numStartups: 5, projects: Object.fromEntries(lanes.map(w => [folder(w), { hasTrustDialogAccepted: true, hasCompletedProjectOnboarding: true }])) }))
writeFileSync(join(home, ".claude/settings.json"), JSON.stringify({ skipDangerousModePermissionPrompt: true }))
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ " ANTHROPIC_BASE_URL=http://127.0.0.1:${port} ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=false DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1\n`)
const brain = Bun.spawn(["python3", "-I", join(here, "asks.py"), String(port), join(out, "seen")], { stdin: "ignore", stdout: "ignore", stderr: "ignore" })
const herdr = async (...a: string[]) => { const p = Bun.spawn([herdrs, "--session", "half", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "pipe" }), t = await new Response(p.stdout).text(), why = await new Response(p.stderr).text(); await p.exited; return t || why }
await herdr("integration", "install", "claude")
const server = Bun.spawn([herdrs, "--session", "half", "server"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }), pane: Record<string, string> = {}, id: Record<string, string> = {}

// ── what stands in its terminal, what was written down of it, and what the settings of everybody say. w: whose it is; each app has a Claude Code of its own ──
let w = "", turn = 0
const data = join(out, "data"), pad = join(out, "pad"); for (const d of [data, pad]) mkdirSync(d, { recursive: true })
writeFileSync(join(data, "places.json"), JSON.stringify({ accounts: [], purrbots: [], asksHerdr: false })); writeFileSync(join(data, "door.json"), JSON.stringify({ key: "stage", isOn: true }))
const screen = async () => (await herdr("pane", "read", pane[w], "--source", "visible")).split("\n").map(l => l.trimEnd())
const field = async () => { const l = await screen(), at = l.flatMap((x, i) => /^─{10,}/.test(x) ? [i] : []); return at.length < 2 ? "(no field)" : l.slice(at.at(-2)! + 1, at.at(-1)!).join("\n").replace(/\u00a0/g, " ").replace(/^❯ ?/, "").trim() }
const talks = () => { const d = join(home, ".claude/projects", folder(w).replace(/[^A-Za-z0-9]/g, "-")); try { return readdirSync(d).filter(f => f.endsWith(".jsonl")).map(f => join(d, f)) } catch { return [] } }
const last = () => { let a: any[] = []; try { for (const f of talks()) for (const l of text(f).split("\n")) if (l) { const o = JSON.parse(l); if (o.type === "assistant") a.push(o) } } catch {} return a }
const now = () => { const m = last().at(-1); return m ? `${m.message.model} ${m.effort}` : "-" }
const kept = () => JSON.stringify(Object.keys(JSON.parse(text(join(home, ".claude/settings.json")) || "{}")).filter(k => /model|effort/i.test(k)))
const says = async (t: string) => { const n = last().length, r = await herdr("agent", "prompt", pane[w], t), ok = await until(() => last().length > n); if (!ok) console.log(`      (${JSON.stringify(t)} had no answer: ${r.slice(0, 300)}\n${(await screen()).filter(l => l).join("\n")})`); return ok }
/** how often an app has looked at that terminal, or pressed something there */
const looks = () => text(join(out, "calls")).split("\n").filter(l => l.includes(` ${pane[w]}`) && !l.includes("process-info")).length   // (which program runs there says nothing of what stands on its screen)

// ── one run of an app beside it, and what it printed ──
const runs = async (exe: string, at: string, steps: string, ...how: string[]) => {
  const f = join(out, `app${++turn}.txt`), p = Bun.spawn([exe, ...how, "--lang", "en", "--size", "900x800", "--limit", "60", "--do", steps], { env: { ...env, OC_NEXT_DATA: at }, stdin: "ignore", stdout: Bun.file(f), stderr: "ignore" })
  await p.exited; return text(f).split("\n").filter(l => /^(MIND|THOUGHT|STAGE|MenuButton "Model)/.test(l)).join("\n")
}
const desk = (steps: string) => runs(process.env.EXE!, data, `settled;watch=Mind;wait=1.5;${steps}`, "--live")
/** (Oracle One opens a chat by its session, and has read it when the first answer stands there) */
const chat = () => `until=listed;open=s:${talks()[0]?.match(/([^/]+)\.jsonl$/)?.[1]};until=here=ok;wait=.5`, one = (steps: string) => runs(process.env.ONE!, data, `${chat()};${steps}`, "--live")

await until(async () => (await herdr("pane", "list")).includes("result"))
/** the same for either app: what it knows, what it changes, and what it leaves alone */
const proves = async (name: string, lane: string, app: (steps: string) => Promise<string>) => {
  (whose = name, w = lane); console.log(name)
  pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w)).result.root_pane.pane_id
  await herdr("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions"); await Bun.sleep(1200)
  await says("Good evening"); const n = looks(); let t = await app("mind;tree")
  check("the app knows with which model it thinks, and how hard", /^MIND Opus \S+ medium$/m.test(t), t); check("  it stands at the field, to be pressed", /^MenuButton "Model Opus \S+, effort medium"/m.test(t), t); check("  and nobody looked at its terminal for that", looks() === n, text(join(out, "calls")).split("\n").slice(-6))
  t = await app("think=Opus/xhigh;tree"); check("it shall think harder: Claude Code says so", /^THOUGHT Opus \S+ xhigh \| $/m.test(t), t); check("  and so does the field, at once", /^MenuButton "Model Opus \S+, effort xhigh"/m.test(t), t); await says("And now?")
  check("  and it does", / xhigh$/.test(now()), now()); check("  what is chosen for new sessions stays what it was", kept() === "[]", kept())
  await herdr("pane", "send-text", pane[w], "please do not delete"); await Bun.sleep(400); t = await app("think=Sonnet/low")
  check("another model, while half a sentence stands in its field", /^THOUGHT Sonnet \S+ low \| $/m.test(t), t); check("  the sentence stands there again", await until(async () => await field() === "please do not delete", 4000), await field())
  await herdr("pane", "send-keys", pane[w], "ctrl+u"); await until(async () => await field() === ""); await says("Who are you?"); check("  and it is that model", /^claude-sonnet-\S+ low$/.test(now()), now()); check("  the choice for new sessions is still the old one", kept() === "[]", kept())
  t = await app("mind;think=Opus/medium;think=Haiku"); check("and back, and on to the next, one after the other", /^MIND Sonnet \S+ low$/m.test(t) && /^THOUGHT Opus \S+ medium \| $/m.test(t) && /^THOUGHT Haiku /m.test(t), t)
  const was = (await screen()).filter(l => l.includes("/model")).length; herdr("agent", "prompt", pane[w], "SLOW, please"); await Bun.sleep(1200); t = await app("think=Opus/high")
  check("while it works nothing is touched, and the app says why", /It is at work/.test(t) && (await screen()).filter(l => l.includes("❯ /model")).length <= was, t + "\n" + (await screen()).join("\n"))
}
await proves("Oracle Desk", "mind", desk); await proves("Oracle One", "soul", one)

// ── an iPad has no ssh: it asks the Oracle One of a Mac. Here the app itself comes in through that door (--far) ──
whose = "A device"; console.log(whose); await until(() => now().startsWith("claude-haiku"), 9000)
const door = free(), url = `http://127.0.0.1:${door}`
const mac = Bun.spawn([process.env.ONE!, "--live", "--lang", "en", "--limit", "80", "--door", String(door), "--do", "until=listed;wait=75"], { env: { ...env, OC_NEXT_DATA: data }, stdin: "ignore", stdout: "ignore", stderr: "ignore" })
await until(async () => { try { return (await fetch(`${url}/one/door?n=1`)).ok } catch { return false } }); await Bun.sleep(1500)
let t = await runs(process.env.ONE!, pad, `${chat()};mind;think=Sonnet/high`, "--far", url); check("it knows it out of the messages that the Mac hands over, and changes it there", /^MIND Haiku /m.test(t) && /^THOUGHT Sonnet \S+ high \| $/m.test(t), t)
await says("And from far away?"); check("  and it is that model", /^claude-sonnet-\S+ high$/.test(now()), now()); check("  the choice for new sessions is still the old one", kept() === "[]", kept()); mac.kill()
console.log(`${turn} runs of the apps, ${failed} failed`); await herdr("session", "stop", "half"); server.kill(); brain.kill(); process.exit(failed)
