// The real Claude Code with somebody's half-written words in its field, and Oracle One that sends into it. Run by ../drafts.sh, which says what it proves: bun drafts.ts FOLDER
import { appendFileSync, mkdirSync, readdirSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
const here = import.meta.dir, out = realpathSync(process.argv[2]), home = join(out, "home"), lanes = ["words", "keeps", "works", "classic"], only = (process.env.ONLY ?? lanes.join(" ")).split(" ")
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
// (a new herdr would fetch its newest rules from herdr.dev: nothing leaves this computer)
writeFileSync(join(home, ".config/herdr/config.toml"), "onboarding = false\n[update]\nmanifest_check = false\nversion_check = false\n")
writeFileSync(join(home, ".claude.json"), JSON.stringify({ hasCompletedOnboarding: true, lastOnboardingVersion: "9.9.9", theme: "dark", bypassPermissionsModeAccepted: true, numStartups: 5, projects: Object.fromEntries(lanes.map(w => [folder(w), { hasTrustDialogAccepted: true, hasCompletedProjectOnboarding: true }])) }))
writeFileSync(join(home, ".claude/settings.json"), JSON.stringify({ skipDangerousModePermissionPrompt: true })); writeFileSync(join(folder("classic"), ".claude/settings.json"), JSON.stringify({ tui: "default" }))
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ " ANTHROPIC_BASE_URL=http://127.0.0.1:${port} ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=false DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1\n`)
const brain = Bun.spawn(["python3", "-I", join(here, "asks.py"), String(port), join(out, "seen")], { stdin: "ignore", stdout: "ignore", stderr: "ignore" })
const herdr = async (...a: string[]) => { const p = Bun.spawn([herdrs, "--session", "half", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "ignore" }), t = await new Response(p.stdout).text(); await p.exited; return t }
await herdr("integration", "install", "claude")
const server = Bun.spawn([herdrs, "--session", "half", "server"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }), pane: Record<string, string> = {}, id: Record<string, string> = {}

// ── what a person does in that terminal, and what stands there ──
const keys = async (w: string, ...k: string[]) => { await herdr("pane", "send-keys", pane[w], ...k); await Bun.sleep(350) }
const types = async (w: string, t: string) => { await herdr("pane", "send-text", pane[w], t); await Bun.sleep(450) }
// (one for each line, and one for each break between two)
const wipe = (w: string) => keys(w, ...Array(8).fill("ctrl+u"))
// (its classic look scrolls in herdr, and there "visible" is what the person's window shows)
const screen = async (w: string) => (await herdr("pane", "read", pane[w], ...w === "classic" ? ["--source", "recent", "--lines", "60"] : ["--source", "visible"])).split("\n").map(l => l.trimEnd())
/** the words in its field: between the last two rules */
const field = async (w: string) => { const l = await screen(w), at = l.flatMap((x, i) => /^─{10,}|^─{3,} [↑↓] \d+ more ─/.test(x) ? [i] : []); return at.length < 2 ? "(no field)" : l.slice(at.at(-2)! + 1, at.at(-1)!).join("\n").replace(/\u00a0/g, " ").replace(/^❯ ?/, "").trim() }
const stands = async (w: string, what: string, words: string) => { let f = ""; check(what, await until(async () => (f = await field(w)) === words, 4000), `there stands: ${f}`) }
/** all that went out there, as Claude Code wrote it down */
const sent = (w: string) => { const d = join(home, ".claude/projects", folder(w).replace(/[^A-Za-z0-9]/g, "-")); let all: string[] = []; try { for (const f of readdirSync(d)) if (f.endsWith(".jsonl")) for (const l of text(join(d, f)).split("\n")) if (l) { const x = JSON.parse(l); if (x.type === "user" && !x.isMeta) { const c = x.message.content; all.push(typeof c === "string" ? c : c.map((y: any) => y.text ?? y.type).join(" + ")) } } } catch {} return all }

// ── the app: one for each Claude Code, and its steps one by one ──
const step = (w: string, ...s: string[]) => appendFileSync(join(out, w, "steps"), s.join("\n") + "\n"), said = (w: string) => text(join(out, w, "app.txt"))
const says = (w: string, t: string, ...files: string[]) => step(w, ...files.map(f => `file=${f}`), ...files.length ? ["wait=1"] : [], `draft=${t}`, "send")
const goes = async (w: string, what: string, t: string, ms?: number) => { const ok = await until(() => sent(w).includes(t), ms); check(what, ok, { sent: sent(w).slice(-3), field: await field(w), app: said(w).slice(-400) }) }
const dump = async (w: string) => { const n = said(w).split("DUMP ").length; step(w, "dump"); await until(() => said(w).split("DUMP ").length > n, 5000); await Bun.sleep(60); return said(w).split("DUMP ").at(-1)! }
/** nothing goes out, the app says why, and keeps the message */
const waits = async (w: string, what: string, t: string, why: string) => { let d = ""; const ok = await until(async () => (d = await dump(w)).includes(`queue=1 problem=${why}`), 15000); check(what, ok && !sent(w).some(x => x.includes(t)), { app: d.slice(0, 300), sent: sent(w).slice(-2) }) }

const HALF = "half-written words stand in its field", NOFIELD = "its field is not there"
const life: Record<string, (w: string) => Promise<void>> = {
  async words(w) {
    says(w, "Nothing stands there"); await goes(w, "an empty field: it goes", "Nothing stands there")
    const calls = text(join(out, "calls")).split("\n").filter(l => l.includes(` ${pane[w]} `) || l.endsWith(` ${pane[w]}`)), i = calls.findIndex(l => l.includes("agent prompt")), mine = calls.slice(i - 2, i + 1).map(l => l.split(" "))
    check("  and is looked at no more often than before: two calls, then the words", /pane get/.test(calls[i - 2]) && /pane read/.test(calls[i - 1]) && !/pane get/.test(calls[i - 3] ?? ""), calls)
    console.log(`      (${Math.round((Number(mine[2][0]) - Number(mine[0][0])) * 1000)} ms from the first look to the words)`)
    await types(w, "please do not delete "); says(w, "Hello from the app"); await goes(w, "half a sentence stands there: ours goes alone", "Hello from the app"); await stands(w, "  and it stands there again", "please do not delete")
    await keys(w, "Enter"); await goes(w, "  the person sends it, whole", "please do not delete"); const lines = "first line\n  second, set in\nthird"
    await types(w, lines); says(w, "Between the lines"); await goes(w, "several lines", "Between the lines"); await stands(w, "  stand there again", "first line\n    second, set in\n  third"); await wipe(w)
    // (these two Claude Code does not bring back by itself)
    await types(w, "!"); await types(w, "ls -la"); says(w, "Beside a shell line"); await goes(w, "half a shell line", "Beside a shell line"); await stands(w, "  stands there again, as one", "! ls -la"); await wipe(w); await keys(w, "Backspace")
    // (typed in three parts: at once Claude Code would fold it up)
    for (const n of [0, 8, 16]) await types(w, Array.from({ length: 8 }, (_, i) => `row ${n + i} of a tall one`).join("\n") + (n < 16 ? "\n" : "")); const seen = await field(w), isTall = (await screen(w)).some(l => /↑ \d+ more/.test(l))
    says(w, "Beside a tall one"); await goes(w, "a draft that is taller than its field", "Beside a tall one"); await stands(w, "  stands there again", seen); check("  (it was taller)", isTall, await screen(w)); await keys(w, "Enter")
    check("  and goes out whole", await until(() => sent(w).some(x => x.startsWith("row 0 of") && x.endsWith("row 23 of a tall one"))), sent(w).slice(-2))
    await types(w, "/rename some"); says(w, "Beside a command"); await goes(w, "half a command", "Beside a command"); await stands(w, "  stands there again", "/rename some"); await wipe(w)
  },
  async keeps(w) {
    const mine = join(out, "mine.png"), ours = join(out, "ours.png"), heavy = join(out, "heavy.png"); await herdr("pane", "send-text", pane[w], "see https://example.com "); await herdr("pane", "send-text", pane[w], `\x1b[200~${mine}\x1b[201~`); await until(async () => (await field(w)).includes("[Image #1]"))
    says(w, "Without a picture"); await goes(w, "a picture in what they wrote", "Without a picture"); await stands(w, "  stands there again", "see https://example.com [Image #1]")
    says(w, "With one of ours", ours); await goes(w, "and a picture in ours, too", "[Image #2] With one of ours + image", 20000); await stands(w, "  theirs was not sent along", "see https://example.com [Image #1]")
    says(w, "With a heavy one", heavy); await goes(w, "and a heavy one, that takes Claude Code a moment", "[Image #3] With a heavy one + image", 30000); await stands(w, "  theirs stands there as before", "see https://example.com [Image #1]")
    await keys(w, "Enter"); await goes(w, "  the person sends theirs, with its picture", "see https://example.com [Image #1] + image")
    const long = Array.from({ length: 40 }, (_, i) => `line ${i} of a long thing`).join("\n"); await types(w, long); says(w, "Beside what is folded up"); await goes(w, "something long, folded up", "Beside what is folded up")
    await stands(w, "  stands there again", "[Pasted text #4 +39 lines]"); await Bun.sleep(2500); await keys(w, "Enter"); check("  and goes out whole", await until(() => sent(w).some(x => x.includes("line 0 of") && x.includes("line 39 of"))), sent(w).at(-1))
    // a slow computer: our words are out and the person is on at once, while the script still looks whether theirs stand there again
    await types(w, "sent at once"); writeFileSync(join(out, "slow"), pane[w]); says(w, "On a slow computer"); await goes(w, "a slow computer: ours goes alone", "On a slow computer", 20000)
    await until(async () => await field(w) === "sent at once"); await keys(w, "Enter"); await herdr("pane", "send-text", pane[w], "the older words"); await Bun.sleep(200); await keys(w, "ctrl+s"); await types(w, "the newer words"); await Bun.sleep(6000); rmSync(join(out, "slow"))
    check("  what the person writes right after it is not sent off", sent(w).at(-1) === "sent at once" && await field(w) === "the newer words", { sent: sent(w).slice(-3), field: await field(w) })
    // Claude Code keeps one draft: a second one would take the place of the first
    says(w, "Not over the older ones"); await waits(w, "one is put aside already: nothing is sent, and the app says why", "Not over", HALF)
    await stands(w, "  the newer words stand there as before", "the newer words"); await wipe(w); await goes(w, "  they are gone, and it goes by itself", "Not over the older ones", 40000); await stands(w, "  the older ones are back", "the older words"); await wipe(w)
  },
  async works(w) {
    says(w, "SLOW, please"); await until(async () => (await screen(w)).some(l => l.includes("esc to interrupt")) || sent(w).length > 0); await types(w, "while it works"); says(w, "One more thing")
    await stands(w, "at work: the words stand there again", "while it works"); await goes(w, "  and ours went alone", "One more thing", 20000); await wipe(w)
    // somebody is writing at this very moment
    const typing = (async () => { for (const x of ["some", "body", "writes", "here", "now"]) { await herdr("pane", "send-text", pane[w], x + " "); await Bun.sleep(420) } })()
    await Bun.sleep(500); says(w, "Not in between"); await typing; await goes(w, "somebody is writing there: it waits for a pause", "Not in between"); await stands(w, "  and not a letter is lost", "some body writes here now"); await wipe(w)
    await types(w, "beside a dialog"); says(w, "/status"); const open = await until(async () => await field(w) === "(no field)"); await Bun.sleep(1500); const d = await dump(w)
    check("our own message opens a dialog beside half a sentence, and counts as sent", open && d.includes("queue=0 problem=-"), { open, app: d.slice(0, 300) })
    says(w, "Not into a dialog"); await waits(w, "a dialog stands there: nothing is sent, and the app says why", "Not into", NOFIELD)
    await keys(w, "Escape"); await goes(w, "  it is closed, and it goes by itself", "Not into a dialog", 40000); await stands(w, "  and half a sentence stands there again", "beside a dialog")
  },
  async classic(w) {
    await types(w, "half a thought"); says(w, "The classic look"); await goes(w, "Claude Code's classic look: ours goes alone", "The classic look"); await stands(w, "  and the words stand there again", "half a thought"); await wipe(w)
    await types(w, "see @"); await Bun.sleep(500); says(w, "Not over a list"); await waits(w, "a list hides whether one is put aside: nothing is sent", "Not over", HALF); await wipe(w); await goes(w, "  it is gone, and it goes by itself", "Not over a list", 40000)
    says(w, Array.from({ length: 12 }, (_, i) => `a message with many words, so that there is something to scroll through ${i}`).join(" ")); for (const i of [1, 2, 3, 4, 5, 6]) { says(w, `Row ${i}`); await until(() => sent(w).includes(`Row ${i}`)) }
    // a window on it, and the wheel turned up in it, as a person leaves it when they read
    const p = Bun.spawn(["python3", "-I", "-c", WINDOW, herdrs, pane[w]], { env, stdin: "ignore", stdout: "pipe", stderr: "ignore" }), up = async () => Number(/"offset_from_bottom":(\d+)/.exec(await herdr("pane", "get", pane[w]))?.[1] ?? 0)
    if (await until(async () => await up() > 0, 9000)) { await Bun.sleep(1200); const at = await up(); await types(w, "read above"); says(w, "Into one that is scrolled up"); await goes(w, "somebody has scrolled up: ours goes alone", "Into one that is scrolled up"); check("  and they still read above (what is new came under it)", await up() >= at, { before: at, now: await up() }) } else check("the window scrolls", false)
    p.kill(); await p.exited; await stands(w, "  the words stand there again", "read above")
  },
}
const WINDOW = `
import fcntl, os, pty, select, struct, subprocess, sys, termios, time
pid, fd = pty.fork()
if pid == 0: os.execv(sys.argv[1], ["herdr", "--session", "half"])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 150, 0, 0)); began = time.time(); turned = 0; subprocess.run([sys.argv[1], "--session", "half", "workspace", "focus", sys.argv[2].split(":")[0]], capture_output=True)
while time.time() - began < 40:
    if turned < 3 and time.time() - began > 2 + turned * 0.3: turned += 1; os.write(fd, b"\\x1b[<64;80;8M")
    if select.select([fd], [], [], 0.05)[0]:
        try: os.read(fd, 65536)
        except OSError: break
`

// ── all four at the same time ──
const png = (name: string, w: number, h: number) => Bun.spawnSync(["python3", "-I", "-c", `
import random, struct, sys, zlib
w, h = int(sys.argv[2]), int(sys.argv[3]); part = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
open(sys.argv[1], "wb").write(b"\\x89PNG\\r\\n\\x1a\\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(b"".join(b"\\0" + (random.randbytes(w * 3) if w > 1000 else b"\\xc8\\x1e\\x1e" * w) for _ in range(h)), 1)) + part(b"IEND", b""))`, join(out, `${name}.png`), String(w), String(h)])
png("mine", 640, 400); png("ours", 300, 200); png("heavy", 1900, 1300)
const apps: Bun.Subprocess[] = []
const end = async () => { for (const w of lanes) step(w, "quit"); await Bun.sleep(300); for (const a of apps) a.kill(9); await herdr("server", "stop"); server.kill(); brain.kill() }
setTimeout(async () => { check("it is through in 150 seconds", false); await end(); process.exit(failed) }, 150_000).unref()
await until(async () => (await herdr("pane", "list")).includes("panes"))
console.log(`Claude Code ${Bun.spawnSync([join(bin, "claude"), "--version"], { env }).stdout.toString().trim()}, ${Bun.spawnSync([herdrs, "--version"]).stdout.toString().trim().split("\n")[0]}`)
await Promise.all(lanes.filter(w => only.includes(w)).map(async w => {
  pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id
  await herdr("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions")
  // (on a busy computer herdr hears of its conversation some seconds later)
  if (!await until(async () => { try { id[w] = JSON.parse(await herdr("agent", "get", pane[w])).result.agent.agent_session.value } catch {} return !!id[w] && (await field(w)) !== "(no field)" }, 40000)) return check(`${w}: Claude Code is there`, false, await screen(w))
  const data = join(out, w, "data"); mkdirSync(data); writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(join(out, w, "steps"), "")
  apps.push(Bun.spawn([process.env.EXE!, "--live", "--lang", "en", "--size", "900x760", "--limit", "170", "--do", `until=listed;open=s:${id[w]};wait=1;only=s:${id[w]};note=READY;follow=${join(out, w, "steps")}`], { env: { ...env, OC_NEXT_DATA: data }, stdin: "ignore", stdout: Bun.file(join(out, w, "app.txt")), stderr: "ignore" }))
  if (!await until(() => said(w).includes("NOTE READY"), 40000)) return check(`${w}: the app shows that chat`, false, said(w))
  await life[w](w)
}))
await end(); console.log(`${failed} failed`); process.exit(failed)
