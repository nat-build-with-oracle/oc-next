// The real Claude Code as an oracle of Oracle Discord, in a home of its own. Run by ../discord-real.sh, which says what it proves and what it needs: bun real.ts FOLDER
import { appendFileSync, existsSync, mkdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
import { FakeDiscord } from "../../../channel/test/discord"
const here = import.meta.dir, exe = process.env.EXE!, claude = realpathSync(process.env.CLAUDE!), only = (process.env.ONLY ?? "fern otter moth wren").split(" ")
const out = realpathSync(process.argv[2]), home = join(out, "home"), data = join(out, "data"), steps = join(out, "steps"), said = join(out, "app.txt"), model = join(out, "model.txt"), command = join(data, "discord", "discord")
const PERSON = "100", names = ["fern", "otter", "moth", "wren"], bots = Object.fromEntries(names.map((w, i) => [w, { id: String(9001 + i), dm: String(701 + i) }]))
const discord = new FakeDiscord(Object.fromEntries(names.map(w => [`token-${w}`, { id: bots[w].id, name: w }])), { id: "1", channels: [], threads: [] })
let failed = 0
const check = (w: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${w}${ok || more === undefined ? "" : `\n${typeof more === "string" ? more : JSON.stringify(more)}`.slice(0, 3500)}`); if (!ok) failed++ }
const until = async (f: () => boolean | Promise<boolean>, ms = 15000) => { const end = Date.now() + ms; while (!(await f())) { if (Date.now() > end) return false; await Bun.sleep(80) } return true }
const text = (f: string) => { try { return readFileSync(f, "utf8") } catch { return "" } }

// ── a home in which the first questions of a new one (theme, trust, bypass) are answered, and nothing of the person who runs this ──
const port = (() => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }); const p = s.port!; s.stop(true); return p })()
const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(HERDR|CLAUDE|ANTHROPIC|XDG|DISCORD|GATEWAY|OC_NEXT)/.test(k)))
const env: any = { ...clean, HOME: home, CFFIXED_USER_HOME: home, SHELL: "/bin/bash", PATH: `${home}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`, OC_NEXT_DATA: data, OC_NEXT_CONTACTS: join(out, "none"), OC_NEXT_BUN: process.execPath, OC_NEXT_GATEWAY: join(here, "../../../channel/gateway/main.ts"), OC_NEXT_DISCORD_API: discord.api, OC_NEXT_DISCORD_TOKENS: names.map(w => `${w}=token-${w}`).join(",") }
const folder = (w: string) => join(home, "Code/github.com/demo-co", `${w}-oracle`)
for (const d of [join(home, ".local/bin"), join(home, ".claude"), join(home, ".config/purrbot"), data, join(out, "screens"), ...names.map(w => join(folder(w), ".claude"))]) mkdirSync(d, { recursive: true })
symlinkSync(Bun.which("herdr")!, join(home, ".local/bin/herdr")); symlinkSync(claude, join(home, ".local/bin/claude"))
// (it looks for an account in the key chain of the person)
writeFileSync(join(home, ".local/bin/security"), "#!/bin/sh\nexit 44\n", { mode: 0o755 })
writeFileSync(join(home, ".claude.json"), JSON.stringify({ hasCompletedOnboarding: true, lastOnboardingVersion: "9.9.9", theme: "dark", bypassPermissionsModeAccepted: true, numStartups: 5, projects: Object.fromEntries(names.map(w => [folder(w), { hasTrustDialogAccepted: true, hasCompletedProjectOnboarding: true }])) }))
writeFileSync(join(home, ".claude/settings.json"), JSON.stringify({ skipDangerousModePermissionPrompt: true }))
// (a new herdr would fetch its newest rules from herdr.dev: nothing leaves this computer)
mkdirSync(join(home, ".config/herdr"), { recursive: true }); writeFileSync(join(home, ".config/herdr/config.toml"), "onboarding = false\n[update]\nmanifest_check = false\nversion_check = false\n")
// (the shell of a Mac is zsh, and that is the one in which Claude Code runs a command)
writeFileSync(join(home, ".bash_profile"), `export PATH="$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin" BASH_SILENCE_DEPRECATION_WARNING=1 PS1="$ " SHELL=/bin/zsh ANTHROPIC_BASE_URL=http://127.0.0.1:${port} ANTHROPIC_AUTH_TOKEN=none CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=true DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1\n`)
writeFileSync(join(data, "places.json"), '{"accounts":[],"purrbots":[],"asksHerdr":false}'); writeFileSync(steps, "")
const line = `Bash(${command}:*)`
writeFileSync(join(folder("otter"), ".claude/settings.local.json"), JSON.stringify({ permissions: { allow: [line] } }))
Bun.spawnSync([join(home, ".local/bin/herdr"), "integration", "install", "claude"], { env, stdin: "ignore" })
const brain = Bun.spawn(["python3", "-I", join(here, "model.py"), String(port), model], { stdin: "ignore", stdout: "ignore", stderr: Bun.file(join(out, "model.err")) })
const herdr = async (...a: string[]) => { const p = Bun.spawn([join(home, ".local/bin/herdr"), "--session", "fern", ...a], { env, stdin: "ignore", stdout: "pipe", stderr: "pipe" }); const t = await new Response(p.stdout).text(); await p.exited; return t }
const server = Bun.spawn([join(home, ".local/bin/herdr"), "--session", "fern", "server"], { env, stdin: "ignore", stdout: Bun.file(join(out, "herdr.log")), stderr: "ignore" })
const pane: Record<string, string> = {}
const screen = async (w: string) => (await herdr("pane", "read", pane[w], "--source", "visible")).split("\n").filter(l => l.trim()).join("\n")
const keys = (w: string, ...k: string[]) => herdr("pane", "send-keys", pane[w], ...k)
const types = async (w: string, t: string) => { await herdr("pane", "send-text", pane[w], t); await Bun.sleep(500) }
const tells = async (w: string, t: string) => { await types(w, t); await keys(w, "Enter") }
async function lives(w: string, ...how: string[]) {
  pane[w] = JSON.parse(await herdr("workspace", "create", "--cwd", folder(w), "--label", w, "--no-focus")).result.root_pane.pane_id
  await herdr("agent", "start", w, "--kind", "claude", "--pane", pane[w], "--timeout", "30000", "--", ...how)
  return until(async () => /^❯/m.test(await screen(w)), 20000)
}

// ── the app ──
const step = (s: string) => appendFileSync(steps, s + "\n"), tolds = () => text(said).split("TOLD\n")
const told = async () => { const n = tolds().length; step("told"); await until(() => tolds().length > n, 6000); return tolds().at(-2) ?? "" }
const doing = (t: string, w: string) => new RegExp(`^BOT ${w} \\w+ (.*)$`, "m").exec(t)?.[1] ?? "?"
const waits = (t: string, w: string) => [...t.matchAll(new RegExp(`^MAIL ${w} waits \\d+ (.*)$`, "gm"))].map(m => m[1])
/** what the app says of an oracle, and beside it the picture of that terminal at the same time */
async function sees(what: string, w: string, right: (doing: string, why: string[]) => boolean, ms = 9000) {
  let t = ""; const ok = await until(async () => { t = await told(); return right(doing(t, w), waits(t, w)) }, ms), s = await screen(w)
  const f = join(out, "screens", what.replace(/\W+/g, "-")); writeFileSync(`${f}.txt`, `${t}\n${s}\n`); writeFileSync(`${f}.ansi`, await herdr("pane", "read", pane[w], "--source", "visible", "--format", "ansi"))
  check(what, ok, `the app: ${doing(t, w)} ${JSON.stringify(waits(t, w))}, the screen:\n${s.split("\n").slice(-14).join("\n")}`)
  return ok
}
// (the end of the words has a new line behind it, which the real Discord cuts off)
const says = (w: string, t: string) => discord.says(bots[w].dm, PERSON, t, {}, bots[w].id), answers = (w: string) => discord.said(bots[w].dm).map(x => x.replace(/\n$/, ""))
const wanted = (...all: string[]) => `I heard ${all.length}: ${all.join(" + ")}\nEND\n\`date\` $(date) "$HOME" it's`
const turns = () => text(model).split("\n").filter(Boolean).map(l => JSON.parse(l)) as { said: string; result: boolean; hosts: boolean; pictures: number }[]
const mail = (t: string, w: string, stand: string) => t.split("\n").filter(l => l.startsWith(`MAIL ${w} ${stand}`)).length


let app: Bun.Subprocess | null = null
const end = async () => {
  step("quit"); await Promise.race([app?.exited, Bun.sleep(2000)]); app?.kill(9)
  const g = Number(text(join(data, "discord/gateway.pid"))); if (g > 1 && Bun.spawnSync(["ps", "-o", "command=", "-p", String(g)]).stdout.toString().includes(out)) process.kill(g)
  await herdr("server", "stop"); Bun.spawnSync([join(home, ".local/bin/herdr"), "session", "stop", "fern"], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" }); server.kill(); brain.kill(); discord.server.stop(true)
}
setTimeout(async () => { check("it is through in 150 seconds", false); await end(); process.exit(failed) }, 150_000).unref()
const bypass = "--dangerously-skip-permissions", asks = ["--permission-mode", "default"]
const answered = (w: string, n: number, ms = 20000) => until(() => answers(w).length >= n, ms)

/** It is looked at when something waits for it, and only then. So something waits, held by the person; and let go it has to come */
async function isFree(what: string, w: string) {
  const n = answers(w).length; step(`holds=${w}`); await told(); says(w, what)
  await sees(what, w, (d, why) => d.startsWith("free") && why[0] === "held"); step(`frees=${w}`)
  check(`${what}: and it is brought`, await answered(w, n + 1) && answers(w)[n] === wanted(what), `${await told()}\n${await screen(w)}`)
}
/** something is there that must not be written into: the message waits, and comes when it is over */
async function waitsFor(what: string, w: string, why: string, ms: number, over: () => Promise<unknown>) {
  const n = answers(w).length; says(w, what); await sees(what, w, (d, all) => d === why && all[0] === why, 5000)
  await Bun.sleep(ms); check(`${what}: nothing went in`, answers(w).length === n && waits(await told(), w).length === 1, await screen(w))
  await over(); check(`${what}: it is over, and it is brought`, await answered(w, n + 1) && answers(w)[n] === wanted(what), await screen(w)); await Bun.sleep(800)
}
const shell = async (w: string) => { const s = await screen(w); return /1 shell/.test(s) && !/esc to interrupt/.test(s) }

const WINDOW = `
import fcntl, os, pty, select, struct, subprocess, sys, termios, time
pid, fd = pty.fork()
if pid == 0: os.execv(sys.argv[1], ["herdr", "--session", "fern"])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 80, 0, 0)); time.sleep(0.5); subprocess.run([sys.argv[1], "--session", "fern", "workspace", "focus", sys.argv[2]], capture_output=True)
while True:
    if select.select([fd], [], [], 1)[0]:
        try: os.read(fd, 65536)
        except OSError: break
`
/** 1 and 2: what arrives, and what the app sees in its terminal */
async function fern() {
  await isFree("a new one with grey words in its field", "fern")
  check("its field had some", /Try "/.test(text(join(out, "screens/a-new-one-with-grey-words-in-its-field.txt"))))
  await until(async () => /❯.run the tests/.test(await screen("fern")), 6000)
  await isFree("after a turn, with a proposal in grey", "fern")
  check("there was one", /❯.run the tests/.test(text(join(out, "screens/after-a-turn-with-a-proposal-in-grey.txt"))))
  step("holds=fern"); await told(); const n = answers("fern").length, five = ["one SLOW", "two /exit", "three `date`", "four $(date)", "five"]; for (const x of five) says("fern", x)
  await until(async () => waits(await told(), "fern").length === 5); step("frees=fern")
  check("five in one letter count as heard while it thinks", await until(async () => mail(await told(), "fern", "heard") === 5, 7000), await told())
  check("and they are answered, word for word, and no shell ran any of it", await answered("fern", n + 1) && answers("fern")[n] === wanted(...five), answers("fern"))
  await Bun.sleep(800); await types("fern", "please do not")
  await waitsFor("half-written words", "fern", "typing", 2500, async () => { check("they stand there as before", /❯.please do not/.test(await screen("fern")), await screen("fern")); await keys("fern", "ctrl+u") })
  check("and they were not sent", !turns().some(t => t.said.includes("please do not")))
  await tells("fern", "SLOW please"); await waitsFor("a running turn", "fern", "works", 0, async () => {})
  await tells("fern", "ASK-ONE"); await until(async () => (await screen("fern")).includes("Which colour"))
  await waitsFor("a question for the person", "fern", "asks", 2500, () => keys("fern", "Enter"))
  await tells("fern", "BACK please"); await until(() => shell("fern"))
  await isFree("its turn is over and a shell runs on", "fern")
  await tells("fern", "SLOW please"); await waitsFor("a turn beside a shell in the background", "fern", "works", 0, async () => {})
  // narrow, as a person has it in a small window: what stands under the field is cut off somewhere. (herdr gives a terminal another width only where a window shows it)
  const wide = async () => /^─+/m.exec(await screen("fern"))?.[0].length ?? 0, before = await wide()
  const small = Bun.spawn(["python3", "-I", "-c", WINDOW, join(home, ".local/bin/herdr"), pane.fern.split(":")[0]], { env, stdin: "ignore", stdout: "ignore", stderr: "ignore" })
  check("the terminal is narrow now", await until(async () => { const w = await wide(); return w > 30 && w < 70 }, 9000), `${before} columns before, ${await wide()} now`)
  await isFree("narrow, and a shell runs on", "fern")
  await Bun.sleep(800); await tells("fern", "SLOW please"); await waitsFor("narrow, a turn beside a shell", "fern", "works", 0, async () => {})
  console.log(`      (${await wide()} columns wide, before it ${before})`); small.kill(); await small.exited
}
/** 3: with the line in its settings, and without */
async function otter() {
  says("otter", "good evening")
  check(`"${line.replace(command, "PATH/discord")}" in permissions.allow: our command runs without a question`, await answered("otter", 1) && answers("otter")[0] === wanted("good evening"), await screen("otter"))
  await Bun.sleep(800); await tells("otter", "ASK-RUN"); await until(async () => /proceed\?/.test(await screen("otter")))
  await waitsFor("a question for permission", "otter", "asks", 1500, () => keys("otter", "Escape"))
  // a letter so long that its words are folded up in the field
  const long = Array.from({ length: 30 }, (_, i) => `line ${i} ${"word ".repeat(12)}`).join("\n"), n = answers("otter").length; says("otter", long)
  check("a letter of thirty lines arrives, too", await answered("otter", n + 1) && turns().some(t => t.said.includes("line 29")), await screen("otter"))
  await Bun.sleep(1000); await herdr("pane", "send-text", pane.otter, `[Discord #LNG222] nobody pressed Return\nperson100: ${long}`); await Bun.sleep(900)
  const s = await screen("otter"); writeFileSync(join(out, "screens/long-in-the-field.txt"), s)
  // (as Glance.isOurs takes it: folded up in one or several parts, and what is left is the end of the letter. In a wide field a short one stands there as it is)
  const flat = (x: string) => x.replace(/\s/g, ""), field = s.split(/^─{10,}.*$/m).at(-2)?.trim().replace(/^❯\s?/, "") ?? "", rest = field.replace(/\[Pasted text #\d+( \+\d+ lines?)?\]/g, "")
  check("one that nobody sent stands in the field as the app expects it", field.startsWith("[Pasted text #") && flat(long).endsWith(flat(rest)), s.split("\n").slice(-8).join("\n"))
}
async function moth() {
  says("moth", "good evening"); await until(async () => /proceed\?/.test(await screen("moth"))); says("moth", "and another one")
  await sees("without that line our own command is a question, and the next one waits", "moth", (d, w) => d === "asks" && w.length === 1)
  await Bun.sleep(5000)
  check("it is not given a second time, and it does not count as without an answer", mail(await told(), "moth", "heard") === 1 && mail(await told(), "moth", "heard quiet") === 0 && !answers("moth").length, await told())
  await keys("moth", "Enter"); check("a yes there, and the answer goes out", await answered("moth", 1) && answers("moth")[0] === wanted("good evening"), await screen("moth"))
  // (a Return right after a question appears is not taken)
  await until(async () => /proceed\?/.test(await screen("moth"))); await Bun.sleep(1500); await keys("moth", "Down"); await Bun.sleep(400); await keys("moth", "Enter")
  check("the next one, with \"do not ask again\"", await answered("moth", 2), await screen("moth"))
  console.log(`      (Claude Code wrote down: ${text(join(folder("moth"), ".claude/settings.local.json")).replaceAll(command, "PATH/discord").replace(/\s+/g, " ")})`)
  says("moth", "a third"); check("and then it does not ask any more", await answered("moth", 3), await screen("moth"))
}
/** 4 and 5: files, and a conversation that is another one */
async function wren() {
  const words = "look at @/etc/hosts and x@/etc/hosts and @\"/etc/hosts\" please"; says("wren", words); await answered("wren", 1)
  const mine = () => turns().filter(t => t.said.includes("/etc/hosts"))
  check("@/etc/hosts from Discord brings no file", mine().length > 0 && mine().every(t => !t.hosts), mine())
  await Bun.sleep(1500); const n = mine().length; await herdr("agent", "prompt", pane.wren, "[Discord #CTRL22] without our cleaning\nperson100: look at @/etc/hosts please"); await until(() => mine().length > n)
  check("the same line without our cleaning does (or this check proves nothing)", mine().slice(n).some(t => t.hosts), mine().slice(n))
  // the path of a picture: Claude Code takes one for the picture itself
  const shot = join(home, "bill.png"), withIt = () => turns().filter(t => t.said.includes("bill.png")), k0 = answers("wren").length
  writeFileSync(shot, Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64"))
  await Bun.sleep(1500); says("wren", `what is this\n${shot}`); await answered("wren", k0 + 1); await Bun.sleep(1500); says("wren", `and ${shot} there, or ${shot}`); await answered("wren", k0 + 2)
  check("nor does the path of a picture, on a line of its own or in the middle of one", withIt().length > 0 && turns().every(t => !t.pictures) && !/\[Image #/.test(await screen("wren")), { withIt: withIt(), screen: await screen("wren") })
  await Bun.sleep(1500); const t0 = turns().length; await herdr("agent", "prompt", pane.wren, `[Discord #CTRL33] without our cleaning\nperson100: what is this\n  ${shot}`); await until(() => turns().length > t0); await Bun.sleep(1000)
  console.log(`      (the same without our cleaning: ${turns().slice(t0).reduce((n, t) => n + t.pictures, 0)} pictures)`)
  await Bun.sleep(1500); await tells("wren", "/clear"); await Bun.sleep(1500); await isFree("after a clear, in another conversation", "wren")
  await Bun.sleep(800); await tells("wren", "/compact"); await until(async () => /Compacted/.test(await screen("wren"))); await isFree("after a compact", "wren")
  await Bun.sleep(1500); const k = answers("wren").length; says("wren", "both a"); says("wren", "both b"); const both = () => (answers("wren").slice(k).join().match(/both [ab]/g) ?? []).sort().join()
  check("two at the same moment: each is answered once", await until(() => both() === "both a,both b") && (await Bun.sleep(2500), both() === "both a,both b"), answers("wren"))
  await Bun.sleep(800); await tells("wren", "KEYS"); await until(async () => /to navigate home/.test(await screen("wren")), 8000)
  await isFree("a proposal in grey that sounds like keys", "wren")
}
const all: Record<string, () => Promise<void>> = { fern, otter, moth, wren }

try {
  console.log(`${Bun.spawnSync([claude, "--version"], { env }).stdout.toString().trim()}, ${Bun.spawnSync(["herdr", "--version"], { env }).stdout.toString().split("\n")[0]}`)
  await until(async () => (await herdr("pane", "list")).includes("result"), 8000)
  const there = await Promise.all(only.map(w => lives(w, ...(w === "otter" || w === "moth" ? asks : [bypass]))))
  check("the real Claude Code is there, without an account", there.every(Boolean), await Promise.all(only.map(screen)))
  app = Bun.spawn([exe, "--live", "--lang", "en", "--size", "860x820", "--limit", "160", "--do", `follow=${steps}`], { env, stdin: "ignore", stdout: Bun.file(said), stderr: Bun.file(join(out, "app.err")) })
  for (const w of only) { step(`register=${w},${folder(w)},token-${w},${PERSON}`); await until(() => text(said).includes(`REGISTER ${w} `), 20000) }
  check("their bots are online", await until(async () => { const t = await told(); return only.every(w => t.includes(`BOT ${w} live`)) }, 20000), text(said).slice(-900))
  await Promise.all(only.map(w => all[w]().catch(e => check(`${w} broke: ${e.stack}`, false))))
} catch (e: any) { check(`it broke: ${e.stack}`, false) } finally { await end() }
process.exit(failed)
