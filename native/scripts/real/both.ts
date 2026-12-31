// The real Claude Code asks, and two apps answer it at the same moment. Run by ../both.sh, which says what it proves: bun both.ts FOLDER
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
const here = import.meta.dir, out = realpathSync(process.argv[2]), home = join(out, "home"), lanes = ["one", "two", ...process.env.ONE ? ["esc"] : []], only = (process.env.ONLY ?? lanes.join(" ")).split(" ")
/** so many ms are between the two, a round for each */
const APART = (process.env.APART ?? "0 20 40 60 100 150 20 60").split(" ").map(Number)
let failed = 0
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok ? "" : `\n${typeof more === "string" ? more : JSON.stringify(more)}`.slice(0, 2500)}`); if (!ok) failed++ }
const until = async (f: () => boolean | Promise<boolean>, ms = 12000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(80) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }

// ── a home in which the first questions of a new one are answered, and nothing of the person who runs this ──
const free = () => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p }, port = free()
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|OC_NEXT)/.test(k)))
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${home}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, OC_NEXT_CONTACTS: join(out, "none"), TERM: "xterm-256color" }
const folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`), bin = join(home, ".local/bin"), herdrs = Bun.which("herdr")!
for (const d of [bin, join(home, ".claude"), join(home, ".config/herdr"), ...lanes.flatMap(w => [join(folder(w), ".claude"), join(out, w)])]) mkdirSync(d, { recursive: true })
// (SLOW=0.3: as on a busy computer. What an app is told of the screen is so many seconds old by then)
if (process.env.SLOW) writeFileSync(join(bin, "herdr"), `#!/bin/bash\n${herdrs} "$@"; c=$?; case "$*" in *"pane read "*|*"agent get "*) sleep ${process.env.SLOW};; esac; exit $c\n`, { mode: 0o755 }); else symlinkSync(herdrs, join(bin, "herdr"))
symlinkSync(realpathSync(process.env.CLAUDE!), join(bin, "claude")); writeFileSync(join(bin, "security"), "#!/bin/sh\nexit 44\n", { mode: 0o755 })
// (a new herdr would fetch its newest rules from herdr.dev: nothing leaves this computer)
writeFileSync(join(home, ".config/herdr/config.toml"), "onboarding = false\n[update]\nmanifest_check = false\nversion_check = false\n")
writeFileSync(join(home, ".claude.json"), JSON.stringify({ hasCompletedOnboarding: true, lastOnboardingVersion: "9.9.9", theme: "dark", bypassPermissionsModeAccepted: true, numStartups: 5, projects: Object.fromEntries(lanes.map(w => [folder(w), { hasTrustDialogAccepted: true, hasCompletedProjectOnboarding: true }])) }))
writeFileSync(join(home, ".claude/settings.json"), JSON.stringify({ skipDangerousModePermissionPrompt: true }))

// ── between Claude Code and its stand-in ──
/** Each question gets a number ("Red 3"), so that one sees which one an app shows. Not so in the third chat: there the very same is asked again and again, and the work after an answer takes a while, so that
 *  an Esc that comes too late has something to stop */
const nth: Record<string, number> = {}
const front = Bun.serve({ port: 0, hostname: "127.0.0.1", idleTimeout: 60, async fetch(r) {
  const u = new URL(r.url), [, w, ...path] = u.pathname.split("/"), b = await r.text(); let last: any; try { last = JSON.parse(b).messages.at(-1).content } catch {}
  if (w === "esc" && Array.isArray(last) && last.some(x => x.type === "tool_result")) await Bun.sleep(2500)
  const got = await fetch(`http://127.0.0.1:${port}/${path.join("/")}${u.search}`, { method: r.method, headers: { "Content-Type": "application/json" }, body: b || undefined }), t = await got.text(), asks = t.includes('"tool_use"')
  if (asks) nth[w] = (nth[w] ?? 0) + 1
  return new Response(asks && w !== "esc" ? t.replaceAll("Red", `Red ${nth[w]}`).replaceAll("Apple", `Apple ${nth[w]}`) : t, { headers: { "Content-Type": got.headers.get("Content-Type") ?? "application/json" } })
} })
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ " ANTHROPIC_BASE_URL=http://127.0.0.1:${front.port}/$(basename "$PWD" -oracle) ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=false DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1\n`)
const brain = Bun.spawn(["python3", "-I", join(here, "asks.py"), String(port), join(out, "seen")], { stdin: "ignore", stdout: "ignore", stderr: "ignore" })
/** what herdr says, and nothing at all when it says no */
const herdr = async (...a: string[]) => { const p = Bun.spawn([herdrs, "--session", "half", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "ignore" }), t = await new Response(p.stdout).text(); return await p.exited ? "" : t || " " }
await herdr("integration", "install", "claude")
const server = Bun.spawn([herdrs, "--session", "half", "server"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }), pane: Record<string, string> = {}, id: Record<string, string> = {}

// ── what stands in that terminal, and what was written down of it ──
const screen = async (w: string) => (await herdr("pane", "read", pane[w], "--source", "visible")).split("\n").map(l => l.trimEnd())
const field = async (w: string) => { const l = await screen(w), at = l.flatMap((x, i) => /^─{10,}/.test(x) ? [i] : []); return at.length < 2 ? "(no field)" : l.slice(at.at(-2)! + 1, at.at(-1)!).join("\n").replace(/\u00a0/g, " ").replace(/^❯ ?/, "").trim() }
/** (what was asked before stands further up, and further in) */
const stands = async (w: string, line: string) => (await screen(w)).some(l => l.startsWith(`  ${line}`))
const keys = (w: string, ...k: string[]) => herdr("pane", "send-keys", pane[w], ...k)
/** one line for each thing, in their order: "user tool_result …" is what came back for a question */
const told = (w: string) => { const d = join(home, ".claude/projects", folder(w).replace(/[^A-Za-z0-9]/g, "-")), all: string[] = []; try { for (const f of readdirSync(d)) if (f.endsWith(".jsonl")) for (const l of text(join(d, f)).split("\n")) if (/"type":"(user|assistant)"/.test(l)) try { const x = JSON.parse(l), c = x.message.content; if (!x.isMeta) for (const y of typeof c === "string" ? [{ type: "text", text: c }] : c) all.push(`${x.type} ${y.type} ${y.text ?? (Array.isArray(y.content) ? y.content.map((z: any) => z.text).join(" ") : y.content) ?? ""}`) } catch {} } catch {} return all }

// ── the apps, two beside each Claude Code, and their steps one by one ──
/** desk: Oracle Desk on this Mac. one: Oracle One. far: Oracle Desk as an iPad has it: it comes in through the door of an Oracle One, and hears from that one alone */
type App = { at: string, kind: "desk" | "one" | "far" }
const apps: Bun.Subprocess[] = [], pair: Record<string, App[]> = {}
const begin = async (w: string, name: string, kind: App["kind"]): Promise<App> => {
  const run = (exe: string, name: string, first: string, ...more: string[]) => {
    const at = join(out, w, name), data = join(at, "data"); mkdirSync(data, { recursive: true }); writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(join(data, "door.json"), '{"key":"stage","isOn":true}'); writeFileSync(join(at, "steps"), "")
    apps.push(Bun.spawn([exe, ...more, "--lang", "en", "--size", "900x800", "--limit", "290", "--do", `${first};note=READY;follow=${join(at, "steps")}`], { env: { ...env, OC_NEXT_DATA: data }, stdin: "ignore", stdout: Bun.file(join(at, "app.txt")), stderr: "ignore" })); return at
  }
  const { EXE, ONE } = process.env as Record<string, string>
  if (kind === "one") return { kind, at: run(ONE, name, `until=listed;open=s:${id[w]};wait=1;only=s:${id[w]}`, "--live") }
  if (kind === "desk") return { kind, at: run(EXE, name, `settled;watch=${w}`, "--live") }
  const p = free(), url = `http://127.0.0.1:${p}`; run(ONE, "door", "until=listed", "--live", "--door", String(p)); await until(() => fetch(`${url}/one/hello`).then(() => true, () => false), 20000)
  return { kind, at: run(EXE, name, `settled;watch=${w}`, "--far", url) }
}
const said = (a: App) => text(join(a.at, "app.txt")), times = (a: App, word: string) => said(a).split(word).length, step = (a: App, ...s: string[]) => appendFileSync(join(a.at, "steps"), s.join("\n") + "\n")
/** What it shows of this chat: the choices that stand there, once it knows that it is asked, and why its last answer did not go in. (Oracle One says that in its own words behind the notice) */
const card = async (a: App, w: string) => {
  const isOne = a.kind === "one", word = isOne ? "DUMP " : "WATCH ", n = times(a, word); step(a, ...isOne ? ["dump"] : ["desk", "talk"]); await until(() => times(a, word) > n, 9000); await Bun.sleep(20); const all = said(a), t = all.split(word).at(-1)!, l = t.split("\n")[0]
  if (!isOne) return { asks: new RegExp(`\\b${w}/needs`, "i").test(all.split("DESK ").at(-1)!) ? / ASKS (.*)/.exec(l)?.[1] ?? "" : "", no: / PROBLEM (.*?)( ASKS .*)?$/.exec(l)?.[1] ?? "" }
  return { asks: /^  ASK .*/m.exec(t)?.[0] ?? "", no: / problem=(?!-$)(.*)/.exec(l)?.[1] ?? "" }
}
const NOTHING = /Your answer was not sent|This answer changed nothing|^another question$|^answered already$/
/** Two steps so many ms apart (less than none: the second one begins), and how many it were. An app looks into its file ten times a second, and nobody knows when: so each says that it is there and waits, what
 *  it shall do is written meanwhile, and one of them waits so much longer */
const atOnce = async (all: [App, string][], ms: number) => {
  const sees = async (word: string, go: () => void) => { const n = all.map(([a]) => times(a, word)), at: number[] = []; go(); while (!at[0] || !at[1]) { all.forEach(([a], i) => { if (!at[i] && times(a, word) > n[i]) at[i] = performance.now() }); await Bun.sleep(1) } return at }
  const there = await sees("NOTE THERE", () => all.forEach(([a]) => step(a, "note=THERE", "wait=0.4"))), on = Math.max(...there) + 430 + Math.max(0, -ms)
  const went = await sees("NOTE WENT", () => all.forEach(([a, s], i) => step(a, `wait=${((on + i * ms - there[i] - 400) / 1000).toFixed(3)}`, s, "note=WENT"))); return Math.round(went[1] - went[0])
}

// ── one question, and two answers ──
/** heard: what Claude Code took for the answer. no: why that one's did not go in, as its app says it */
type Round = { ms: number, heard: string, all: { chose: string, no: string }[], then?: string }
/** It is asked, and both apps show it. (herdr takes no words for one that is not through yet. And a question that has come just now nobody can have read: Watch.reply) */
const asks = async (w: string, words: string) => {
  const n = nth[w] ?? 0; await until(async () => !!await herdr("agent", "prompt", pane[w], words) && await until(() => (nth[w] ?? 0) > n, 9000)); const it = w === "esc" ? /Red/ : new RegExp(`(Red|Apple) ${nth[w]}\\b`)
  const ok = await Promise.all(pair[w].map(a => until(async () => it.test((await card(a, w)).asks), 20000))); await Bun.sleep(700); return ok.every(Boolean)
}
/** Both answer, and what each was told, once that is sure: one of them was refused, and it is over. (Where herdr is slow, so is the refusal) */
const LONG = 5000 + Number(process.env.SLOW ?? 0) * 20000
const both = async (w: string, steps: string[], ms: number, over: () => boolean | Promise<boolean>) => {
  const apart = await atOnce(steps.map((s, i) => [pair[w][i], s]), ms), from = Date.now(); let no: string[]
  for (;;) { no = (await Promise.all(pair[w].map(a => card(a, w)))).map(c => c.no); const n = no.filter(Boolean).length; if (Date.now() - from > LONG || n === 2 || n && await over()) break; await Bun.sleep(100) }
  // (in Oracle One the notice stays until somebody closes it)
  pair[w].forEach((a, i) => { if (a.kind === "one" && no[i]) step(a, "press=Close") }); return { ms: apart, no }
}
const words = (all: Round[]) => all.map(r => `      ${r.ms} ms apart: heard ${r.heard || "nobody"}. ${r.all.map(x => `${x.chose}: ${x.no ? `told "${x.no}"` : "believes it"}`).join(", ")}${r.then ? `. Then ${r.then}` : ""}`).join("\n")
const judge = (what: string, all: Round[]) => {
  const n = (f: (r: Round) => boolean) => all.filter(r => !f(r)), wrong = n(r => r.all.some(x => !x.no && x.chose === r.heard)), silent = n(r => r.all.filter(x => NOTHING.test(x.no)).length === 1)
  check(`${what}, ${all.length} times: it hears one of them each time, and that one was not told of a failure`, all.length >= 1 && !wrong.length, words(wrong)); check("  the other one is told that nothing was sent", !silent.length, words(silent))
  console.log(`      (${Math.min(...all.map(r => r.ms))} to ${Math.max(...all.map(r => r.ms))} ms apart; ${[0, 1].map(i => all.filter(r => r.all[i].no).length).join(" times the first of them was refused, ")} times the second)`)
}
const life: Record<string, (w: string) => Promise<void>> = {
  // Whoever takes the third has two arrows to go, and those the other one's Return can meet: so that one begins
  async one(w) {
    const all: Round[] = [], odd: Round[] = []
    const round = async (into: Round[], q: string, steps: string[], chose: string[], ms: number) => {
      const n = told(w).length, heard = () => /"Which (?:colour|fruits) do you like\?"="([^"]*)"/.exec(told(w).slice(n).join("\n"))?.[1].replace(/ \d+/g, "") ?? ""
      await asks(w, q); const r = await both(w, steps, ms, () => !!heard()); if (!heard()) { await keys(w, "esc"); await Bun.sleep(500) }
      let left = ""
      await until(async () => (left = await field(w)) !== "(no field)", 3000); if (left) await keys(w, ...Array(8).fill("ctrl+u")); into.push({ ms: r.ms, heard: heard(), all: chose.map((c, i) => ({ chose: c, no: r.no[i] })), then: left })
    }
    for (const ms of APART) await round(all, "ASK-ONE", ["pick=3", "pick=1"], ["Blue", "Red"], ms)
    judge("one takes the third and the other the first", all); check("  no arrow of theirs is left over: its field is empty", all.every(r => !r.then), words(all.filter(r => r.then)))
    for (const ms of [0, 40]) { await round(odd, "ASK-MANY", ["pick=2", "pick=1"], ["Mango", "Apple"], ms); await round(odd, "ASK-ONE", ["reply=Orange", "pick=1"], ["Orange", "Red"], ms) }
    judge("boxes, and words of one's own", odd)
    // whoever presses is alone with this chat (Scripts.alone). A script that was killed cannot say that it is through
    await asks(w, "ASK-ONE"); const shut = join(home, ".cache/oc-next", `keys-${id[w]}`), n = told(w).length, from = Date.now(); mkdirSync(shut); step(pair[w][0], "pick=2")
    const isIn = await until(() => told(w).slice(n).some(x => x.includes('?"="Green"')), 9000); check("what a killed script left behind holds up nobody for longer than a few seconds", isIn && await until(() => !existsSync(shut), 3000), `heard: ${isIn}, after ${Date.now() - from} ms`)
  },
  // A Mac and an iPad both say yes, and right behind that question comes the next one, which nobody has read yet. (The iPad begins: its way is longer)
  async two(w) {
    const all: Round[] = []
    for (const ms of APART) {
      const n = told(w).length, heard = (q: string) => new RegExp(`"Which ${q} do you like\\?"="([A-Za-z]*)`).exec(told(w).slice(n).join("\n"))?.[1] ?? "", Q1 = "Which colour do you like?", Q2 = "Which fruit do you like?", END = "❯ 1. Submit answers"
      await asks(w, "ASK-TWO"); const r = await both(w, ["pick=1", "pick=1"], ms, async () => !await stands(w, Q1)); await Bun.sleep(300)
      // (then this check takes the Mango. An Apple is somebody's Return)
      if (await stands(w, Q1)) { await keys(w, "Enter"); await until(() => stands(w, Q2), 3000) }
      if (await stands(w, Q2)) { await keys(w, "Down"); await until(() => stands(w, "❯ 2. Mango"), 2000); await keys(w, "Enter"); await until(() => stands(w, END), 3000) }
      if (await stands(w, END)) await keys(w, "Enter"); await until(() => !!heard("fruit"), 3000)
      all.push({ ms: r.ms, heard: heard("colour"), all: r.no.map(no => ({ chose: "Red", no })), then: heard("fruit") })
    }
    judge(`${pair[w][0].kind === "far" ? "an iPad and a Mac" : "two of them"} say yes to the first of two questions`, all); check("  nobody's Return answers the second one, which nobody has read", all.every(r => r.then === "Mango"), words(all.filter(r => r.then !== "Mango")))
  },
  // Oracle Desk says yes and Oracle One cancels: in Oracle Desk a question has no button for that. (Every third time the Esc begins)
  async esc(w) {
    const all: Round[] = []; let shown = 0
    for (const ms of APART.map((x, i) => i % 3 === 2 ? -x : x)) {
      const n = told(w).length, now = () => told(w).slice(n), back = () => now().find(x => x.startsWith("user tool_result")) ?? "", isShut = () => /doesn't want to proceed/.test(back())
      if (!await asks(w, "ASK-ONE")) { await keys(w, "esc"); await Bun.sleep(500); continue }
      shown++; const r = await both(w, ["pick=1", "deny"], ms, () => !!back()); if (back() && !isShut()) await until(() => now().some(x => /^assistant text HEARD|interrupted by user\]/.test(x)), 6000); if (!back()) { await keys(w, "esc"); await Bun.sleep(500) }
      all.push({ ms: r.ms, heard: isShut() ? "Esc" : back() ? "Red" : "", all: [{ chose: "Red", no: r.no[0] }, { chose: "Esc", no: r.no[1] }], then: now().some(x => x.includes("interrupted by user]")) ? "stopped" : "" })
    }
    judge("one says yes and the other cancels", all); check("  no Esc that comes too late stops the work that has begun", all.every(r => !r.then), words(all.filter(r => r.then)))
    check("  and the very same question, asked again, stands on both cards again", shown === APART.length, `${shown} of ${APART.length} times`)
  },
}

// ── all of them at the same time ──
const end = async () => { for (const a of Object.values(pair).flat()) step(a, "quit"); await Bun.sleep(300); for (const a of apps) a.kill(9); await herdr("session", "stop", "half"); server.kill(); brain.kill(); front.stop(true) }
for (const s of ["SIGINT", "SIGTERM", "SIGHUP"]) process.on(s, async () => { await end(); process.exit(1) })
setTimeout(async () => { check("it is through in 280 seconds", false); await end(); process.exit(failed) }, 280_000).unref()
await until(async () => (await herdr("pane", "list")).includes("panes"))
console.log(`Claude Code ${Bun.spawnSync([join(bin, "claude"), "--version"], { env }).stdout.toString().trim()}, ${Bun.spawnSync([herdrs, "--version"]).stdout.toString().trim().split("\n")[0]}`)
if (!process.env.ONE) console.log("      (no Oracle One beside it: nobody comes through its door, and nobody cancels: that part is left out)")
await Promise.all(lanes.filter(w => only.includes(w)).map(async w => {
  pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id
  await herdr("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", "--dangerously-skip-permissions")
  if (!await until(async () => { try { id[w] = JSON.parse(await herdr("agent", "get", pane[w])).result.agent.agent_session.value } catch {} return !!id[w] && (await field(w)) !== "(no field)" }, 40000)) return check(`${w}: Claude Code is there`, false, await screen(w))
  // (a chat without a word in it has no transcript yet)
  await herdr("agent", "prompt", pane[w], "Good evening"); await until(() => told(w).some(x => x.startsWith("assistant")))
  pair[w] = await Promise.all([begin(w, "first", w === "two" && process.env.ONE ? "far" : "desk"), begin(w, "second", w === "esc" ? "one" : "desk")])
  if (!await until(() => pair[w].every(a => said(a).includes("NOTE READY")), 40000)) return check(`${w}: both apps show that chat`, false, pair[w].map(said))
  await life[w](w)
}))
await end(); console.log(`${failed} failed`); process.exit(failed)
