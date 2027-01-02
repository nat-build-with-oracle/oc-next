// The real omx and the real omp, and Oracle One that reads them and writes to them. Run by ../agents.sh, which says what it proves: bun agents.ts FOLDER
import { appendFileSync, cpSync, existsSync, mkdirSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { dirname, join } from "path"
const here = import.meta.dir, out = realpathSync(process.argv[2]), home = join(out, "home"), omp = process.env.OMP ?? ""
// The lanes, side by side: each has a terminal, a folder and an app of its own. What runs there, and what is tried with it. (omx can be set up for one project alone: then its settings and its
// conversations lie in there)
const hasOmx = !!Bun.which("omx") && !!Bun.which("codex") && !!Bun.which("node"), isThere: Record<string, boolean> = { omp: !!omp, omx: hasOmx, codex: !!Bun.which("codex") }
const all: Record<string, string> = { omp: "life", "omp-asks": "asks", "omp-rest": "rest", omx: "life", "omx-asks": "asks", "omx-rest": "rest", "omx-project": "life", codex: "life", "codex-rest": "rest",
  "omp-new": "fresh", "omx-new": "fresh", "codex-new": "fresh" }, kind = (w: string) => w.split("-")[0]!
const wanted = (process.env.ONLY ?? "omp omx codex").split(" "), only = Object.keys(all).filter(w => wanted.includes(w) || wanted.includes(kind(w)) && !wanted.some(x => x.startsWith(kind(w) + "-")))
// (a new one is opened on the page of Oracle Desk, by Oracle Desk. The others are there already, and Oracle One finds them)
const desk = process.env.DESK || join(dirname(process.env.EXE!), "OracleDesk"), isNew = (w: string) => all[w] === "fresh", lanes = only.filter(w => isThere[kind(w)] && (!isNew(w) || existsSync(desk)))
if (!existsSync(desk) && only.some(isNew)) console.log("      OracleDesk is not built: opening a new one is left out")
for (const k of ["omp", "omx", "codex"]) if (!isThere[k] && only.some(w => kind(w) === k)) console.log(`      ${k} is not on this computer: left out`)
let failed = 0
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok ? "" : `\n${typeof more === "string" ? more : JSON.stringify(more)}`.slice(0, 1800)}`); if (!ok) failed++; return ok }
const until = async (f: () => boolean | Promise<boolean>, ms = 12000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(80) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }

// ── a home in which the first questions of a new one are answered, and nothing of the person who runs this ──
const port = (() => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p })()
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|OC_NEXT|CODEX|OMX|OMP|PI_|OPENAI|TMUX)/.test(k)))
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${home}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, OC_NEXT_CONTACTS: join(out, "none"), TERM: "xterm-256color" }
const folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`), bin = join(home, ".local/bin"), herdrs = process.env.HERDR || Bun.which("herdr")!
for (const d of [bin, join(home, ".codex"), join(home, ".omp/agent/extensions"), join(home, ".config/herdr"), ...lanes.flatMap(w => [folder(w), join(out, w)])]) mkdirSync(d, { recursive: true })
for (const w of lanes) { writeFileSync(join(folder(w), "README.md"), `# ${w}\n`); Bun.spawnSync(["git", "init", "-q", folder(w)]) }
for (const x of ["codex", "omx", "node", "tmux"]) if (Bun.which(x)) symlinkSync(realpathSync(Bun.which(x)!), join(bin, x))
symlinkSync(herdrs, join(bin, "herdr")); if (omp) writeFileSync(join(bin, "omp"), `#!/bin/bash\nexec ${existsSync(join(dirname(omp), "bun")) ? join(dirname(omp), "bun") : Bun.which("bun")} ${omp} "$@"\n`, { mode: 0o755 })
// (herdr fetches its newest rules from herdr.dev. Here nothing leaves this computer: it gets those that the herdr of whoever runs this has)
const rules = join(process.env.HOME!, ".local/state/herdr/agent-detection"); if (existsSync(rules)) cpSync(rules, join(home, ".local/state/herdr/agent-detection"), { recursive: true })
writeFileSync(join(home, ".config/herdr/config.toml"), "onboarding = false\n[update]\nmanifest_check = false\nversion_check = false\n")
const settings = `model = "gpt-5.5"\nmodel_provider = "fake"\nmodel_reasoning_effort = "low"\napproval_policy = "on-request"\nsandbox_mode = "workspace-write"\ncheck_for_update_on_startup = false
[model_providers.fake]\nname = "fake"\nbase_url = "http://127.0.0.1:${port}/v1"\nwire_api = "responses"\nrequires_openai_auth = false\n[features]\ndefault_mode_request_user_input = true\n[tui]\nscreen_reader_detection_done = true
[notice.model_migrations]\n"gpt-5.5" = "gpt-6-sol"\n${lanes.filter(w => !isNew(w)).map(w => `[projects."${folder(w)}"]\ntrust_level = "trusted"\n`).join("")}`
for (const d of [home, ...lanes.filter(w => w === "omx-project").map(folder)]) { mkdirSync(join(d, ".codex"), { recursive: true }); writeFileSync(join(d, ".codex/config.toml"), settings) }
writeFileSync(join(home, ".omp/agent/models.yml"), `providers:\n  stub:\n    baseUrl: http://127.0.0.1:${port}/v1\n    api: openai-completions\n    auth: none\n    models:\n      - id: stub-model\n        reasoning: true\n      - id: stub-other\n        reasoning: true\n`)
// (a hook of the project's own: whoever comes up in there for the first time asks about it)
for (const w of lanes) if (isNew(w) && kind(w) !== "omp") { mkdirSync(join(folder(w), ".codex"), { recursive: true }); writeFileSync(join(folder(w), ".codex/hooks.json"), '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"true"}]}]}}') }
writeFileSync(join(home, ".omp/agent/config.yml"), "modelRoles:\n  default: stub/stub-model\ndisabledProviders: [ollama, lm-studio, llama.cpp]\nstartup:\n  setupWizard: false\n  checkUpdate: false\n")
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ " OMP_SKIP_SETUP=1 PI_NO_TITLE=1 OMX_AUTO_UPDATE=0\n`)
const brain = Bun.spawn([process.execPath, join(here, "model.ts"), String(port), join(out, "asked")], { stdin: "ignore", stdout: "ignore", stderr: "ignore" })
const herdr = async (...a: string[]) => { const p = Bun.spawn([herdrs, "--session", "kinds", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "pipe" }), t = await new Response(p.stdout).text(); await p.exited; return t }
// (omx tells herdr itself how it is, through its own hooks: without "omx setup" it would be at work for ever)
if (hasOmx) for (const [scope, cwd] of [["user", home], ...lanes.filter(w => w === "omx-project").map(w => ["project", folder(w)])]) {
  const p = Bun.spawnSync([join(bin, "omx"), "setup", "--scope", scope, "--install-mode", "legacy", "--mcp=none"], { env, cwd, stdin: "ignore" }); if (p.exitCode) check(`omx sets itself up: ${scope}`, false, p.stdout.toString() + p.stderr.toString())
}
if (isThere.codex) await herdr("integration", "install", "codex")
if (isThere.omp) await herdr("integration", "install", "omp")
const server = Bun.spawn([herdrs, "--session", "kinds", "server"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }), pane: Record<string, string> = {}, id: Record<string, string> = {}, told: Record<string, boolean> = {}

// ── what a person does in that terminal, and what stands there ──
const keys = async (w: string, ...k: string[]) => { await herdr("pane", "send-keys", pane[w], ...k); await Bun.sleep(350) }
const types = async (w: string, t: string) => { await herdr("pane", "send-text", pane[w], t); await Bun.sleep(450) }
const screen = async (w: string) => (await herdr("pane", "read", pane[w], "--source", "visible")).split("\n").map(l => l.trimEnd())
const shows = async (w: string, x: RegExp, ms = 15000) => await until(async () => x.test((await screen(w)).join("\n")), ms)
const agent = async (w: string) => { try { return JSON.parse(await herdr("agent", "get", pane[w])).result.agent } catch { return null } }
/** its field: behind "╰─" in omp, behind "›" in Codex. Codex' own grey words do not count */
const field = async (w: string) => { const l = (await screen(w)).findLast(l => (kind(w) === "omp" ? /^╰─( |$)/ : /^›/).test(l)); return l === undefined ? "(no field)" : l.replace(/^(╰─|›) ?/, "").replace(/^Ask Codex to do anything$/, "") }
const walk = (d: string): string[] => existsSync(d) ? readdirSync(d, { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(join(d, e.name)) : [join(d, e.name)]) : []
/** its conversation, as the agent itself wrote it down: in the folder of its project, or with that in its first line */
const talks = (w: string): string => {
  const isOmp = kind(w) === "omp", files = walk(join(w === "omx-project" ? folder(w) : home, isOmp ? ".omp/agent/sessions" : ".codex/sessions")).filter(f => f.endsWith(".jsonl"))
  return files.filter(f => isOmp ? f.includes(`-${w}-oracle`) : text(f).slice(0, 4000).includes(`${w}-oracle"`)).map(text).join("\n")
}
/** all that a person said there, as the agent itself wrote it down */
const sent = (w: string) => talks(w).split("\n").filter(Boolean).flatMap(l => { let o: any; try { o = JSON.parse(l) } catch { return [] } const m = o.type === "message" ? o.message : o.payload?.type === "message" ? o.payload : null
  return m?.role === "user" ? [(typeof m.content === "string" ? m.content : m.content.map((c: any) => c.text ?? `[${c.type}]`).join("")).trim()] : [] })

// ── the app: one for each of them, and its steps one by one ──
const step = (w: string, ...s: string[]) => appendFileSync(join(out, w, "steps"), s.join("\n") + "\n"), said = (w: string) => text(join(out, w, "app.txt"))
const says = (w: string, t: string, ...files: string[]) => step(w, ...files.map(f => `file=${f}`), ...files.length ? ["wait=1"] : [], `draft=${t}`, "send")
const goes = async (w: string, what: string, t: string, ms?: number) => { const ok = await until(() => sent(w).includes(t), ms); return check(`${w}: ${what}`, ok, { sent: sent(w).slice(-3), field: await field(w), app: said(w).slice(-500) }) }
const tell = async (w: string, s: string, mark: string, ms = 5000) => { const n = said(w).split(mark).length; step(w, s); const came = await until(() => said(w).split(mark).length > n, ms); await Bun.sleep(60); return came || mark === "DUMP " ? said(w).split(mark).at(-1)! : "(no answer)" }
const dump = (w: string) => tell(w, "dump", "DUMP "), HALF = "half-written words stand in its field"
/** until the app shows it */
const seen = async (w: string, what: string, x: RegExp, ms = 12000) => { let d = ""; const ok = await until(async () => { d = await dump(w); return x.test(d) }, ms); return check(`${w}: ${what}`, ok, { app: d.slice(0, 900), herdr: await agent(w) }) }
const waits = async (w: string, what: string, t: string, why: string) => { let d = ""; const ok = await until(async () => (d = await dump(w)).includes(`queue=1 problem=${why}`), 15000); check(`${w}: ${what}`, ok && !sent(w).some(x => x.includes(t)), { app: d.slice(0, 400), sent: sent(w).slice(-2), field: await field(w) }) }

/** step 1: in the list, read, written to, also at work, and a draft is left alone */
const life = async (w: string) => {
  const isOmp = kind(w) === "omp"
  console.log(`      ${w}: herdr ${told[w] ? "says which conversation it has" : "does not say which conversation it has, and its open files do"}`)
  await seen(w, `it is in the list${isOmp ? "" : ", before anything was said to it,"} and rests`, new RegExp(`^${"s:" + id[w]} .*state=awake.*problem=-`), 8000)
  says(w, "hello from the app"); if (!await goes(w, "a message arrives", "hello from the app")) return
  await seen(w, "  its answer is read, and nothing of its own notes", /me sent .* hello from the app[\s\S]*oracle sent .*You said: hello from the app/)
  says(w, "work 4"); await seen(w, "at work it says so", /busy=true|state=work/); says(w, "and this meanwhile"); await goes(w, "a message arrives while it works", "and this meanwhile", 20000)
  await until(async () => (await agent(w))?.agent_status !== "working", 15000)
  await types(w, "please do not delete "); says(w, "Beside half a sentence"); await waits(w, "half a sentence stands there: nothing is sent, and the app says why", "Beside half", HALF)
  check(`${w}:   and it stands there as it was`, (await field(w)).startsWith("please do not delete"), await field(w)); await keys(w, "ctrl+c"); await goes(w, "  it is gone, and ours goes by itself", "Beside half a sentence", 40000)
  for (const t of ["see @README.md", isOmp ? `look at ${join(folder(w), "README.md")}` : "please use $skill-creator"]) { says(w, t); await goes(w, `a last word that opens a list goes out, too: ${t.split(" ").at(-1)!.split("/").at(-1)}`, t) }
  await until(async () => (await agent(w))?.agent_status !== "working", 15000)
  if (w === "omx-project") check(`${w}: it is not let sleep, for omx could not bring it back: the app says so, and it is there as before`, (await tell(w, "sleep", "SLEPT", 30000)).trim().startsWith("trouble: omx could not take up this conversation again") && !!(await agent(w)), { app: said(w).slice(-300), agent: await agent(w) })
}

/** step 3: what it asks stands in the app, and is answered there */
const asks = async (w: string) => {
  const isOmp = kind(w) === "omp", yes = isOmp ? "Approve" : "Yes, proceed", no = isOmp ? "Deny" : "No, and tell", own = isOmp ? "Other" : "None of the above", file = (n: string) => join(out, `outside-${w}-${n}`)
  const back = async (what: string, x: RegExp) => await seen(w, what, new RegExp(`oracle sent [^\\n]*Came back: [^\\n]*${x.source}`), 15000)
  // (an answer that comes in the moment in which a question appears is not taken for one: a person reads first)
  const reads = () => Bun.sleep(900)
  const rests = async () => { await until(async () => (await agent(w))?.agent_status !== "working" && !/ASK /.test(await dump(w)), 15000); await Bun.sleep(300) }
  // (the same words stand further up by now, and the last ones count)
  const last = async (what: string, x: RegExp) => { let t = ""; const ok = await until(async () => { t = talks(w).split("\n").filter(l => /"(function_call_output|toolResult)"/.test(l)).at(-1) ?? ""; return x.test(t) }, 15000); check(`${w}: ${what}`, ok, { last: t.slice(0, 600), screen: (await screen(w)).slice(-24), app: said(w).slice(-300) }) }
  says(w, `run touch ${file("yes")}`); await seen(w, "it wants to run something: the command and the ways to answer stand in the app", new RegExp(`ASK .*touch[\\s\\S]*`))
  step(w, `choose=${yes}`); check(`${w}:   a yes, and it is done`, await until(() => existsSync(file("yes")), 12000), { screen: (await screen(w)).slice(-24), app: said(w).slice(-400) }); await rests()
  says(w, `run touch ${file("no")}`); await seen(w, "it asks again", /ASK .*touch/); step(w, `choose=${no}`); await rests(); check(`${w}:   a no, and it is not`, !existsSync(file("no")), (await screen(w)).slice(-24))
  says(w, "ask one"); await seen(w, "a question with two answers", /ASK .*Which colour.*Red/); step(w, "choose=Blue"); await last("  the second one arrives as the answer", /Blue/); await rests()
  says(w, "ask one"); await seen(w, "the same question again", /ASK .*Which colour/); step(w, `choose=${own}+green as in spring`); await last("  words of one's own arrive, too", /green as in spring/); await rests()
  says(w, "ask two"); await seen(w, "two questions: the first one", /ASK .*Which colour/); step(w, "choose=Red"); await seen(w, "  then the second one", /ASK .*Which sizes/); await reads()
  step(w, isOmp ? "boxes=Large+tiny" : "choose=Large"); await last("  both answers arrive", isOmp ? /(?=.*Red)(?=.*Large)(?=.*tiny)/ : /(?=.*Red)(?=.*Large)/); await rests()
  if (isOmp) { says(w, "ask many"); await seen(w, "one with boxes", /ASK .*Which sizes/); await reads(); step(w, "boxes=Small,Large"); await last("  what was ticked arrives", /Small[\s\S]*Large/); await rests() }
  if (isOmp) { says(w, "ask one"); await seen(w, "a question that a person leaves with an Esc", /ASK .*Which colour/); await keys(w, "Escape"); await seen(w, "  still stands in the app", /ASK .*Which colour/); await reads(); step(w, "choose=Blue"); await last("  and can be answered there", /Blue/); await rests() }
  says(w, "ask one"); await seen(w, "one that nobody wants to answer", /ASK .*Which colour/); step(w, "cancel")
  check(`${w}:   it is gone`, await until(async () => !/Which colour\?[\s\S]*(Red|Blue).*\n.*(Blue|Other)/.test((await screen(w)).slice(-14).join("\n")) && !/ASK /.test(await dump(w)), 10000), (await screen(w)).slice(-24)); await rests()
  says(w, "and it listens again"); await goes(w, "  and it hears the next message", "and it listens again")
}

/** step 5: it ends, is told as asleep, and comes back in the same conversation, the way it was started */
const rest = async (w: string) => {
  const isOmp = kind(w) === "omp", first = (t: string) => t.split("\n")[0]!.trim(), mine = async () => JSON.parse(await herdr("agent", "list")).result.agents.find((a: any) => a.cwd?.endsWith(`/${w}-oracle`))
  const calm = async () => { await until(async () => /busy=false[\s\S]*oracle sent/.test(await dump(w)) && !/ASK /.test(await dump(w)), 15000); await Bun.sleep(400) }
  const sleeps = async (how = "") => first(await tell(w, how ? `sleep=${how}` : "sleep", "SLEPT", 50000)), asleep = async (what: string, got: string) => {
    const was = pane[w]!, gone = await until(async () => (await herdr("pane", "get", was)).includes("pane_not_found") || !(await herdr("pane", "get", was)).includes(was), 6000); let d = ""; await until(async () => /state=asleep/.test(d = await dump(w)), 4000)
    return check(`${w}: ${what}`, got === "" && gone && !(await mine()) && /state=asleep.*busy=false/.test(d) && /remember the word pine/.test(d), { got, gone, agent: await mine(), app: d.slice(0, 500), screen: (await screen(w)).slice(-12) }) }
  const wakes = async (what: string) => { const got = first(await tell(w, "wake", "WOKE", 70000)), a = await mine(); pane[w] = a?.pane_id ?? pane[w]!; return check(`${w}: ${what}`, got === id[w], { got, id: id[w], a, screen: (await screen(w)).slice(-16), app: said(w).slice(-300) }) }
  const runs = async () => { try { return JSON.parse(await herdr("pane", "process-info", "--pane", pane[w]!)).result.process_info.foreground_processes.map((p: any) => (p.argv ?? [p.name]).join(" ")).join("\n") } catch { return "" } }
  const files = () => walk(join(home, isOmp ? ".omp/agent/sessions" : ".codex/sessions")).filter(f => f.endsWith(".jsonl") && (isOmp ? f.includes(`-${w}-oracle`) : text(f).slice(0, 4000).includes(`${w}-oracle"`)))
  says(w, "remember the word pine"); if (!await goes(w, "something to remember", "remember the word pine")) return; await calm()
  await types(w, "\u001b[200~half a sentence\nin two rows\u001b[201~"); if (!await asleep("it ends, its terminal goes, and the app shows it asleep and can read it", await sleeps())) return
  if (!await wakes("it comes up again in the same conversation")) return
  const r = await runs(), want = kind(w) === "omx" ? /omx resume --direct \S+ --high/ : isOmp ? /omp .*--approval-mode always-ask/ : /codex resume \S+ --no-daemon -m gpt-5\.5/
  check(`${w}:   the way it was started, and under its name`, want.test(r) && (await mine())?.name === w, { r, name: (await mine())?.name })
  check(`${w}:   and the half sentence stands in its field again`, await until(async () => /^(╰─|›) half a sentence\n {2,3}in two rows$/m.test((await screen(w)).join("\n")), 8000), (await screen(w)).slice(-10)); await keys(w, "ctrl+c")
  says(w, "recall"); await seen(w, "  and it knows what was said before it slept", /oracle sent .*You told me: remember the word pine/); await calm()
  says(w, "work 25"); await seen(w, "at work", /busy=true|state=work/); check(`${w}:   it is not let sleep by accident`, /it stirs: works/.test(await sleeps()), said(w).slice(-200))
  await types(w, "and then we"); await asleep("  and sleeps when the person means it", await sleeps("anyway"))
  says(w, "good morning"); await goes(w, "a word to it wakes it, and arrives", "good morning", 60000); pane[w] = (await mine())?.pane_id ?? pane[w]!; await calm()
  check(`${w}:   alone: what stood in the field while it worked stands there again`, await until(async () => await field(w) === "and then we", 9000) && !sent(w).some(x => x.includes("and then we")), { field: await field(w), sent: sent(w).slice(-2) }); await keys(w, "ctrl+c")
  check(`${w}:   still in the one conversation that it had`, files().length === 1, files())
  says(w, "ask one"); await seen(w, "it asks something", /ASK .*Which colour/); await Bun.sleep(900); check(`${w}:   then it is not let sleep by accident either`, /it stirs: asks/.test(await sleeps()), said(w).slice(-200)); await asleep("  and sleeps when the person means it", await sleeps("anyway")); await wakes("  and wakes from that"); await calm()
  await types(w, `\u001b[200~${"word ".repeat(420).trim()}\u001b[201~`); const before = await field(w), got = await sleeps(); let d = ""; check(`${w}: something pasted that the screen does not show: it stays awake, and the app says why`, got === `trouble: ${HALF}, it stays awake` && before.length > 2 && await field(w) === before, { got, before, field: await field(w) })
  if (isOmp) return
  await keys(w, "ctrl+c"); if (!await asleep("and asleep once more", await sleeps())) return
  const talk = files()[0]!, all = text(talk); writeFileSync(talk, "{}\n"); const woke = first(await tell(w, "wake", "WOKE", 70000)); d = await dump(w)
  check(`${w}: its conversation cannot be read any more: the app says what its program said, no terminal stays, and it sleeps on`, /^trouble: its program ended again: \S/.test(woke) && !(await herdr("pane", "list")).includes(`/${w}-oracle`) && /state=asleep/.test(d), { woke, panes: await herdr("pane", "list"), app: d.slice(0, 300) })
  writeFileSync(talk, all); await wakes("  and with its conversation back it wakes as ever")
}

/** step 6: opened on the page of Oracle Desk. With what it runs, what it asks first, and its first task */
const fresh = async (w: string) => {
  const way = kind(w), isOmp = way === "omp", name = { omp: "omp", omx: "omx", codex: "Codex" }[way]!, tree = join(out, w, "tree"), mine = async () => JSON.parse(await herdr("agent", "list")).result.agents.filter((a: any) => a.cwd?.endsWith(`/${w}-oracle`))
  const state = async (...s: string[]) => { step(w, ...s); const l = (await tell(w, "desk", "DESK ", 90000)).split("\n")[0]!; return l.includes(" STEP ") ? l.replace(/^.* STEP /, "STEP ") : /FRESH (\S+)/.exec(l)?.[1] ?? l }, begins = [`runs=${way}`, `oracle=${w}`]
  step(w, "new", "wait=1", ...begins, `tree=${tree}`); await until(() => text(tree).includes("Its first task"), 15000); await Bun.sleep(300)
  check(`${w}: the page offers what is on this computer, and ${name} is chosen`, ["Claude Code", ...isThere.omx ? ["omx"] : [], ...isThere.codex ? ["Codex"] : [], ...isThere.omp ? ["omp"] : []].every(x => text(tree).includes(`Button "${x}"`)) && !said(w).includes("is not there"), { tree: text(tree).slice(0, 1500), app: said(w).slice(-300) })
  let s = await state(...isOmp ? ["first=hello from the page"] : [], "go")
  if (!isOmp) {
    check(`${w}: it was never in this folder: the page asks whether the files there are trusted`, /^STEP trust/.test(s), { s, screen: await screenOf(w) })
    s = await state("no"); await Bun.sleep(600); check(`${w}:   after a no nothing stays`, /^STEP choosing/.test(s) && !(await herdr("pane", "list")).includes(`/${w}-oracle`), { s, panes: await herdr("pane", "list") })
    s = await state("leave", "new", "wait=1", ...begins, "first=hello from the page", "go"); check(`${w}:   asked again the next time`, /^STEP trust/.test(s), { s, screen: await screenOf(w) })
    s = await state("yes"); check(`${w}:   after a yes its next question stands on the page, too: about the hooks`, /^STEP asks\(.*Hooks need review/.test(s), { s, screen: await screenOf(w) })
    s = await state("says=Trust all and continue")
  }
  if (!check(`${w}: it is there`, /^[0-9a-f-]{36}$/.test(s), { s, screen: await screenOf(w), app: said(w).slice(-400) })) return
  await goes(w, "  its first task arrives", "hello from the page", 20000); const a = (await mine())[0], run = JSON.parse(await herdr("pane", "process-info", "--pane", a?.pane_id ?? "-"))?.result?.process_info?.foreground_processes?.map((p: any) => (p.argv ?? [p.name]).join(" ")).join("\n") ?? ""
  check(`${w}:   under its own name, in its own space, and started as it should be`, a?.name === w && (isOmp ? /omp/ : way === "omx" ? /omx --direct/ : /codex --no-daemon/).test(run), { a, run })
  if (way !== "omx") return
  s = await state("new", "wait=1", ...begins, "go"); check(`${w}: a second one in the same folder does not come up: the page says why, and nothing stays of it`, /^STEP failed\(.*omx lets only one run in a folder/.test(s) && (await herdr("pane", "list")).split(`/${w}-oracle"`).length <= (await herdr("pane", "get", a.pane_id)).split(`/${w}-oracle"`).length, { s, panes: await herdr("pane", "list") })
}
/** what stands in the terminal that the app has opened in that folder */
const screenOf = async (w: string) => { const p = JSON.parse(await herdr("pane", "list")).result.panes.find((p: any) => p.cwd?.endsWith(`/${w}-oracle`)); pane[w] = p?.pane_id ?? "-"; return p ? (await screen(w)).slice(-24) : "no terminal" }

const apps: Bun.Subprocess[] = [], uuid = /([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})(?:\.jsonl)?$/
/** which conversations Codex has open, and the one that omp has noted for its terminal */
const locks = (w: string) => walk(w === "omx-project" ? join(folder(w), ".omx/runtime") : join(home, ".codex/thread-writer-locks")).filter(f => f.includes("/thread-writer-locks/")).map(f => f.replace(/\.lock$/, "")).filter(f => uuid.test(f))
const noted = (w: string) => walk(join(home, ".omp/agent/terminal-sessions")).map(f => text(f).split("\n")).find(l => l[0]?.endsWith(`/${w}-oracle`))?.[1] ?? ""
/** Codex asks first whether it may run the hooks of omx and herdr. Yes; true: its field stands there. (On a busy computer the question comes seconds after the field) */
const greets = async (w: string) => {
  const t = (await screen(w)).join("\n")
  if (/Lifecycle hooks from/.test(t)) await keys(w, "Escape"); else if (/› 2\. Trust all/.test(t)) await keys(w, "Enter"); else if (/› 1\. Review hooks/.test(t)) await keys(w, "2")
  return /^› Ask Codex to do/m.test(t)
}
let starting: Promise<void> = Promise.resolve()
const end = async () => { for (const w of lanes) step(w, "quit"); await Bun.sleep(300); for (const a of apps) a.kill(9); await herdr("server", "stop"); server.kill(); brain.kill() }
setTimeout(async () => { check("it is through in three minutes and a half", false); await end(); process.exit(failed) }, 210_000).unref()
await until(async () => (await herdr("pane", "list")).includes("panes"))
const version = (x: string) => (Bun.spawnSync([join(bin, x), "--version"], { env }).stdout.toString().trim().split("\n")[0] ?? "").slice(0, 40)
console.log(`      ${[...lanes.some(w => kind(w) === "omp") ? [version("omp")] : [], ...lanes.some(w => kind(w) === "omx") ? [version("omx")] : [], ...lanes.some(w => kind(w) !== "omp") ? [version("codex")] : [], version("herdr")].join(", ")}`)
await Promise.all(lanes.map(async w => {
  const data = join(out, w, "data"); mkdirSync(data); writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(join(out, w, "steps"), "")
  const runs = (exe: string, size: string, steps: string) => apps.push(Bun.spawn([exe, "--live", "--lang", "en", "--size", size, "--limit", "230", "--do", `${steps};note=READY;follow=${join(out, w, "steps")}`], { env: { ...env, OC_NEXT_DATA: data }, stdin: "ignore", stdout: Bun.file(join(out, w, "app.txt")), stderr: "ignore" }))
  if (isNew(w)) {
    // (a Codex that comes up in the moment in which another one does would take its lock for its own, see below)
    let next = () => {}; if (kind(w) !== "omp") { const last = starting; starting = new Promise<void>(r => next = r); await last }
    runs(desk, "1000x1000", "settled"); if (await until(() => said(w).includes("NOTE READY"), 40000)) await fresh(w); else check(`${w}: Oracle Desk is there`, false, said(w))
    return next()
  }
  pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id; await shows(w, /\$ $/)
  // (two Codex in one home at the same moment: which lock is whose? One after the other)
  let next = () => {}; if (kind(w) !== "omp" && w !== "omx-project") { const last = starting; starting = new Promise<void>(r => next = r); await last }
  const before = locks(w)
  if (kind(w) === "omp") await herdr("agent", "start", w, "--kind", "omp", "--pane", pane[w], "--timeout", "30000", "--", "--model", "stub/stub-model", "--approval-mode", "always-ask")
  else {
    // (plain Codex without the server that it would set up beside it: that one is 400 MB in each new home, and looks for a newer one of itself)
    await herdr("pane", "run", pane[w], kind(w) === "codex" ? "codex --no-daemon -m gpt-5.5" : w === "omx-rest" ? "omx --direct --high" : "omx --direct")
    // (a new home: Codex asks first whether it may run herdr's hook. It draws its field, then the question over it, and listens to keys a moment later: a Return that comes too early takes the first line)
    for (let calm = 0, i = 0; i < 60 && calm < 3; i++) { await Bun.sleep(400); calm = await greets(w) ? calm + 1 : 0 }
    // (nothing is said to it here: Codex tells herdr which conversation it has with its first message, and that one shall come from the app)
    await Bun.sleep(600)
  }
  // (which conversation it is: what herdr says of it, or else what the program itself has laid down)
  const isThere = await until(async () => { if (kind(w) !== "omp") await greets(w); const v = (await agent(w))?.agent_session?.value ?? ""; told[w] = !!v; id[w] = uuid.exec(v || (kind(w) === "omp" ? noted(w) : locks(w).find(f => !before.includes(f)) ?? ""))?.[1] ?? ""; return !!id[w] }, 20000)
  next(); if (!isThere) return check(`${w}: it is there`, false, { agent: await herdr("agent", "get", pane[w]), screen: await screen(w) })
  if (kind(w) === "omp") { await Bun.sleep(1500); told[w] = !!(await agent(w))?.agent_session }
  runs(process.env.EXE!, "900x760", `until=listed;open=s:${id[w]};wait=1;only=s:${id[w]}`)
  if (!await until(() => said(w).includes("NOTE READY"), 40000)) return check(`${w}: the app shows that chat`, false, said(w))
  const parts: Record<string, (w: string) => Promise<unknown>> = { life, asks, rest }
  await parts[all[w]!]!(w)
}))
await end(); console.log(`${failed} failed`); process.exit(failed)
