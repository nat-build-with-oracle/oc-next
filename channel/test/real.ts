// The same way through, with the Claude Code that is installed here, in a herdr session of its own. Run by ../check-real.sh, which says what it needs
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "fs"
import { join } from "path"
import { FakeDiscord } from "./discord"
const out = realpathSync(mkdtempSync("/tmp/oc-channel-real.")), here = import.meta.dir, state = join(out, "state"), PERSON = "100", FERN = "9001", DM = "700", name = "oc-channel"
// (always the same folder: Claude Code remembers every folder it was told to trust)
const home = "/private/tmp/oc-channel-fern"; mkdirSync(home, { recursive: true }); mkdirSync(join(out, "no-discord"))
const discord = new FakeDiscord({ "token-fern": { id: FERN, name: "fern" } }, { id: "1", channels: [], threads: [] })
let failed = 0
const check = (what: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${what}${ok || more === undefined ? "" : `   ${JSON.stringify(more)}`}`); if (!ok) failed++ }
const until = async (f: () => boolean, ms = 15000) => { const end = Date.now() + ms; while (!f()) { if (Date.now() > end) return false; await Bun.sleep(50) } return true }
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|DISCORD)/.test(k))) as Record<string, string>
const herdr = (...a: string[]) => { const r = Bun.spawnSync(["herdr", "--session", name, ...a], { env: clean, stdin: "ignore" }); return r.stdout.toString() }
const port = (() => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }); const p = s.port!; s.stop(true); return p })()
const model = Bun.spawn(["python3", "-I", join(here, "../../native/scripts/real/asks.py"), String(port), join(out, "model")], { stdout: "ignore", stderr: "ignore" })
const team = Bun.spawn(["herdr", "--session", name, "server"], { env: clean, stdin: "ignore", stdout: "ignore", stderr: "ignore" })
const session = crypto.randomUUID()
// None of the person's plugins, servers and hooks: --setting-sources project. An installed Discord plugin would find no token either: its folder is an empty one.
writeFileSync(join(out, "claude.sh"), `cd ${home}
export ANTHROPIC_BASE_URL=http://127.0.0.1:${port} ANTHROPIC_AUTH_TOKEN=none DISCORD_STATE_DIR=${out}/no-discord ORACLE_GATEWAY=${state} DISABLE_AUTOUPDATER=1
unset DISCORD_BOT_TOKEN CLAUDE_CODE_OAUTH_TOKEN ANTHROPIC_API_KEY
command claude --setting-sources project --plugin-dir ${realpathSync(join(here, "../plugin"))} --permission-mode default --allowedTools mcp__plugin_gateway_discord__reply --dangerously-load-development-channels plugin:gateway@inline "$@"
`)
const pane = () => readFileSync(join(out, "pane"), "utf8").trim(), screen = () => herdr("pane", "read", pane(), "--source", "visible")
// What wakes it here. The question about development channels is answered by this script, because it is ours and nobody's oracle; with a real one a person has to decide that (../DESIGN.md)
writeFileSync(join(out, "wake.sh"), `#!/bin/sh\necho woken >> ${out}/woken\nherdr --session ${name} pane run "$(cat ${out}/pane)" "clear; bash ${out}/claude.sh --resume ${session}" > /dev/null\n`); chmodSync(join(out, "wake.sh"), 0o700)
let asked = 0
const answers = setInterval(() => {
  if (!existsSync(join(out, "pane"))) return
  const s = screen()
  if (/❯ .*No, exit/.test(s)) herdr("pane", "send-keys", pane(), "Down")
  else if (/❯ .*Yes, I trust this folder/.test(s)) herdr("pane", "send-keys", pane(), "Enter")
  else if (/❯ .*I am using this for local development/.test(s)) { asked++; herdr("pane", "send-keys", pane(), "Enter") }
}, 700)
writeFileSync(join(out, "fern.token"), "token-fern", { mode: 0o600 }); writeFileSync(join(out, "fern.json"), JSON.stringify({ allowFrom: [PERSON] }))
writeFileSync(join(out, "config.json"), JSON.stringify({ state, discord: discord.api, wake: [join(out, "wake.sh")], wakeSeconds: 40, bots: { fern: { folder: home, token: join(out, "fern.token"), access: join(out, "fern.json") } } }))
const gateway = Bun.spawn([process.execPath, join(here, "../gateway/main.ts"), join(out, "config.json")], { env: { ...clean, GATEWAY_REAL_DISCORD: "" }, stdout: Bun.file(join(out, "gateway.log")), stderr: Bun.file(join(out, "gateway.err")) })
const log = () => readFileSync(join(out, "gateway.log"), "utf8"), heard = (id: string) => log().split(`heard ${id}`).length - 1
const says = (t: string) => discord.says(DM, PERSON, t, {}, FERN), said = (id: string) => discord.said(DM).filter(x => x.includes(id)).length
/** what the conversation itself has: a message that was taken up stands in it as a message, or as one that came in the middle of a turn */
const inTalk = (id: string) => { const f = [...new Bun.Glob(`*/${session}.jsonl`).scanSync(join(process.env.HOME!, ".claude/projects"))][0]; if (!f) return 0
  return readFileSync(join(process.env.HOME!, ".claude/projects", f), "utf8").split("\n").filter(Boolean).map(l => JSON.parse(l)).filter(x => (x.type === "user" && x.origin?.kind === "channel" && JSON.stringify(x.message).includes(id)) || (x.attachment?.type === "queued_command" && JSON.stringify(x.attachment.prompt).includes(id))).length }
const end = () => { clearInterval(answers); gateway.kill(); model.kill(); Bun.spawnSync(["herdr", "session", "stop", name], { env: clean, stdin: "ignore" }); team.kill(); discord.server.stop(true) }
for (const s of ["SIGINT", "SIGTERM"]) process.on(s, () => { end(); process.exit(1) })
setTimeout(() => { console.log("FAIL  it took longer than 100 seconds"); end(); process.exit(1) }, 100_000).unref()
try {
  console.log(Bun.spawnSync(["claude", "--version"]).stdout.toString().trim())
  await until(() => herdr("pane", "list").includes("result"))
  writeFileSync(join(out, "pane"), JSON.parse(herdr("workspace", "create", "--cwd", home, "--label", "fern", "--no-focus")).result.root_pane.pane_id)
  await Bun.sleep(1500)
  herdr("pane", "run", pane(), `clear; bash ${out}/claude.sh --session-id ${session}`)
  check("the real Claude Code starts the plugin, and the gateway knows whose it is", await until(() => log().includes("fern is there"), 25000), screen().split("\n").filter(l => l.trim()).slice(-12))
  const a = says("good evening")
  check("awake: it hears a message and answers with the tool", await until(() => said(a) === 1) && await until(() => heard(a) === 1), screen().split("\n").filter(l => l.trim()).slice(-12))
  const b = says("SLOW one"); await until(() => heard(b) === 1); await Bun.sleep(800)
  const c = says("two"), d = says("three"), early = Date.now(); await until(() => heard(c) === 1); const took = Date.now() - early
  check("at work: what comes meanwhile is heard, once each", await until(() => said(d) >= 1) && [b, c, d].every(x => heard(x) === 1 && inTalk(x) === 1), [b, c, d].map(x => [heard(x), inTalk(x)]))
  console.log(`      (the receipt of a message that came at work: after ${took} ms)`)
  const file = join(home, "asked-first.txt"); if (existsSync(file)) Bun.spawnSync(["/bin/mv", file, join(out, "old")])
  says("ASK-RUN please"); const q = () => [...discord.messages.values()].flat().find(m => m.components)
  await until(() => !!q()); const button = q()?.components[0].components[0].custom_id
  check("its question goes to Discord, with the command", !!q()?.content.includes("touch asked-first.txt") && !existsSync(file), q()?.content)
  discord.press(FERN, PERSON, button ?? "")
  check("a yes there lets it run", await until(() => existsSync(file)))
  await Bun.sleep(1500); herdr("pane", "send-text", pane(), "/exit"); await Bun.sleep(600); herdr("pane", "send-keys", pane(), "Enter")
  check("it ends as a person ends it; the bot stays online", await until(() => log().includes("fern is gone")) && !log().includes("fern away"))
  await Bun.sleep(2500); const before = asked, e = says("wake up"), f = says("it is spring")
  check("asleep: a message wakes it, in the same conversation, and it answers", await until(() => said(e) >= 1 && said(f) >= 1, 40000) && inTalk(a) === 1, screen().split("\n").filter(l => l.trim()).slice(-14))
  await Bun.sleep(1500)
  check("it heard each once, and was woken once", [e, f].every(x => heard(x) === 1 && inTalk(x) === 1) && readFileSync(join(out, "woken"), "utf8") === "woken\n", [e, f].map(x => [heard(x), inTalk(x)]))
  console.log(`      (questions about development channels: ${before} at the first start, ${asked - before} when it was woken)`)
} finally { end() }
console.log(`${failed} failed, ${out}`)
process.exit(failed ? 1 : 0)
