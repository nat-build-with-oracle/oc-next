// The real Claude Code gets another model and thinks harder, out of Oracle Desk. Run by ../minds.sh, which says what it proves: bun minds.ts FOLDER
import { mkdirSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
const here = import.meta.dir, out = realpathSync(process.argv[2]), home = join(out, "home"), lanes = ["mind"]
let failed = 0
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok ? "" : `\n${typeof more === "string" ? more : JSON.stringify(more)}`.slice(0, 1500)}`); if (!ok) failed++ }
const until = async (f: () => boolean | Promise<boolean>, ms = 12000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(80) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }

// ── a home in which the first questions of a new one are answered, and nothing of the person who runs this ──
const port = (() => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p })()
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
const herdr = async (...a: string[]) => { const p = Bun.spawn([herdrs, "--session", "half", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "ignore" }), t = await new Response(p.stdout).text(); await p.exited; return t }
await herdr("integration", "install", "claude")
const server = Bun.spawn([herdrs, "--session", "half", "server"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }), pane: Record<string, string> = {}, id: Record<string, string> = {}


// ── what stands in that terminal, what was written down of it, and what the settings of everybody say ──
const w = "mind", exe = process.env.EXE!, data = join(out, "data"); mkdirSync(data, { recursive: true }); writeFileSync(join(data, "places.json"), JSON.stringify({ accounts: [], purrbots: [], asksHerdr: false }))
const screen = async () => (await herdr("pane", "read", pane[w], "--source", "visible")).split("\n").map(l => l.trimEnd())
const field = async () => { const l = await screen(), at = l.flatMap((x, i) => /^─{10,}/.test(x) ? [i] : []); return at.length < 2 ? "(no field)" : l.slice(at.at(-2)! + 1, at.at(-1)!).join("\n").replace(/\u00a0/g, " ").replace(/^❯ ?/, "").trim() }
const last = () => { const d = join(home, ".claude/projects", folder(w).replace(/[^A-Za-z0-9]/g, "-")); let a: any[] = []; try { for (const f of readdirSync(d)) if (f.endsWith(".jsonl")) for (const l of text(join(d, f)).split("\n")) if (l) { const o = JSON.parse(l); if (o.type === "assistant") a.push(o) } } catch {} return a }
const now = () => { const m = last().at(-1); return m ? `${m.message.model} ${m.effort}` : "-" }
const kept = () => JSON.stringify(Object.keys(JSON.parse(text(join(home, ".claude/settings.json")) || "{}")).filter(k => /model|effort/i.test(k)))
const says = async (t: string) => { const n = last().length; await herdr("agent", "prompt", pane[w], t); return until(() => last().length > n) }
let turn = 0
/** one run of the app beside it, and what it printed */
const app = async (steps: string) => { const f = join(out, `app${++turn}.txt`), p = Bun.spawn([exe, "--live", "--lang", "en", "--size", "900x800", "--limit", "60", "--do", `settled;watch=Mind;wait=1.5;${steps}`], { env: { ...env, OC_NEXT_DATA: data }, stdin: "ignore", stdout: Bun.file(f), stderr: "ignore" }); await p.exited; return text(f).split("\n").filter(l => /^(MIND|THOUGHT|STAGE)/.test(l)).join("\n") }

await until(async () => (await herdr("pane", "list")).includes("result"))
pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w)).result.root_pane.pane_id
await herdr("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions"); await Bun.sleep(1200)
await says("Good evening"); let t = await app("mind;think=Opus/xhigh")
check("the app knows with which model it thinks, and how hard", /^MIND Opus \S+ medium$/m.test(t), t)
check("it shall think harder: Claude Code says so", /^THOUGHT Opus \S+ xhigh \| $/m.test(t), t); await says("And now?")
check("  and does", / xhigh$/.test(now()), now()); check("  what is chosen for new sessions stays what it was", kept() === "[]", kept())
await herdr("pane", "send-text", pane[w], "please do not delete"); await Bun.sleep(400); t = await app("think=Sonnet/low")
check("another model, while half a sentence stands in its field", /^THOUGHT Sonnet \S+ low \| $/m.test(t), t); check("  the sentence stands there again", await until(async () => await field() === "please do not delete", 4000), await field())
await herdr("pane", "send-keys", pane[w], "ctrl+u"); await says("Who are you?"); check("  and it is that model", /^claude-sonnet-\S+ low$/.test(now()), now()); check("  the choice for new sessions is still the old one", kept() === "[]", kept())
t = await app("mind;think=Opus/medium;think=Haiku"); check("and back, and on to the next, one after the other", /^MIND Sonnet \S+ low$/m.test(t) && /^THOUGHT Opus \S+ medium \| $/m.test(t) && /^THOUGHT Haiku /m.test(t), t)
const was = (await screen()).filter(l => l.includes("/model")).length; herdr("agent", "prompt", pane[w], "SLOW, please"); await Bun.sleep(1200); t = await app("think=Opus/high")
check("while it works nothing is touched, and the app says why", /It is at work/.test(t) && (await screen()).filter(l => l.includes("❯ /model")).length <= was, t + "\n" + (await screen()).join("\n"))
console.log(`${turn} runs of the app, ${failed} failed`); await herdr("session", "stop", "half"); server.kill(); brain.kill(); process.exit(failed)
