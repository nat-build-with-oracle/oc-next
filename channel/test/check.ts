// The cases of ../DESIGN.md, one after the other, against stand-ins for Discord and for Claude Code's side. Run by ../check.sh
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "fs"
import { join } from "path"
import { FakeDiscord } from "./discord"
const out = realpathSync(mkdtempSync("/tmp/oc-channel.")), here = import.meta.dir, state = join(out, "state")
const PERSON = "100", STRANGER = "666", FERN = "9001", OTTER = "9002", ROOM = "500", THREAD = "501", SHUT = "502", QUIET = "503", DM = "700", DM2 = "701"
const discord = new FakeDiscord({ "token-fern": { id: FERN, name: "fern" }, "token-otter": { id: OTTER, name: "otter" } }, { id: "1", channels: [{ id: ROOM, type: 0, name: "garden" }, { id: SHUT, type: 0, name: "cellar" }, { id: QUIET, type: 0, name: "shed", last_message_id: "1300000000000000000" }], threads: [{ id: THREAD, type: 11, parent_id: ROOM, name: "roses" }] })
let failed = 0
const check = (what: string, ok: boolean, more?: unknown) => { console.log(`${ok ? "ok   " : "FAIL "} ${what}${ok || more === undefined ? "" : `   ${JSON.stringify(more)}`}`); if (!ok) failed++ }
const until = async (f: () => boolean, ms = 8000) => { const end = Date.now() + ms; while (!f()) { if (Date.now() > end) return false; await Bun.sleep(20) } return true }
const talk = (who: string) => { try { return readFileSync(join(out, `${who}.talk`), "utf8") } catch { return "" } }
const count = (s: string, w: string) => s.split(w).length - 1
const heard = (who: string, id: string) => count(talk(who), `HEARD ${id} `)

for (const who of ["fern", "otter"]) {
  mkdirSync(join(out, who)); writeFileSync(join(out, `${who}.token`), `token-${who}\n`, { mode: 0o600 })
  writeFileSync(join(out, `${who}.json`), JSON.stringify({ dmPolicy: "allowlist", allowFrom: [PERSON], groups: { [ROOM]: { requireMention: true, allowFrom: [PERSON] }, [QUIET]: {} } }))
}
// what wakes somebody here: the same conversation in a new process, as `desk wake NAME` does it with the real one
writeFileSync(join(out, "wake.sh"), `#!/bin/sh\necho "$1" >> ${out}/woken\n[ -f ${out}/sleeps-well ] && exit 1\ncd ${out}/$1 && nohup ${process.execPath} ${here}/claude.ts ${out}/$1 ${out}/$1.talk --dangerously-load-development-channels plugin:gateway@inline --resume > ${out}/$1.log 2>&1 &\n`); chmodSync(join(out, "wake.sh"), 0o700)
const woken = () => existsSync(join(out, "woken")) ? readFileSync(join(out, "woken"), "utf8") : ""
const config = join(out, "config.json")
writeFileSync(config, JSON.stringify({ state, discord: discord.api, wake: [join(out, "wake.sh"), "{name}"], wakeSeconds: 6, bots: Object.fromEntries(["fern", "otter"].map(w => [w, { folder: join(out, w), token: join(out, `${w}.token`), access: join(out, `${w}.json`) }])) }))
const env = { ...process.env, ORACLE_GATEWAY: state, GATEWAY_REAL_DISCORD: "" }
const log = Bun.file(join(out, "gateway.log")).writer()
let gateway: Bun.Subprocess
async function start() {
  const p = Bun.spawn([process.execPath, join(here, "../gateway/main.ts"), config], { env, stdout: "pipe", stderr: "pipe" }); gateway = p
  for (const s of [p.stdout, p.stderr]) void (async () => { for await (const c of s) { log.write(c); log.flush() } })()
}
const door = () => JSON.parse(readFileSync(join(state, "door.json"), "utf8"))
const look = async () => { const d = door(); return (await (await fetch(`http://127.0.0.1:${d.port}/state`, { headers: { authorization: `Bearer ${d.key}` } })).json()) as any }
const settled = async (f: (s: any) => boolean, ms = 8000) => { const end = Date.now() + ms; for (;;) { try { if (f(await look())) return true } catch {} if (Date.now() > end) return false; await Bun.sleep(40) } }
const claude = (who: string, more: string[] = ["--dangerously-load-development-channels", "plugin:gateway@inline"], as = who) => Bun.spawn([process.execPath, join(here, "claude.ts"), join(out, who), join(out, `${as}.talk`), ...more], { env, stdout: "ignore", stderr: Bun.file(join(out, `${as}.err`)) })
const running = () => Number(/(?:START|RESUME) (\d+)\n(?![\s\S]*(?:START|RESUME))/.exec(talk("fern"))?.[1])
const stop = async (pid: number) => { try { process.kill(pid) } catch {} await until(() => { try { process.kill(pid, 0); return false } catch { return true } }) }

try {
  const refused = Bun.spawnSync([process.execPath, join(here, "../gateway/main.ts"), config.replace("config", "real")], { env })
  writeFileSync(join(out, "real.json"), JSON.stringify({ state: join(out, "real"), bots: {} }))
  const real = Bun.spawnSync([process.execPath, join(here, "../gateway/main.ts"), join(out, "real.json")], { env })
  check("the real Discord is refused while its switch is off", real.exitCode === 2 && refused.exitCode !== 0, real.stderr.toString())
  await start()
  check("both bots are online, nobody is awake", await settled(s => s.fern.discord && s.otter.discord && !s.fern.bodies.length))
  const noKey = await fetch(`http://127.0.0.1:${door().port}/state`), page = await fetch(`http://127.0.0.1:${door().port}/state`, { headers: { authorization: `Bearer ${door().key}`, origin: "http://evil.example" } })
  check("the door is shut without the key, and for a web page", noKey.status === 403 && page.status === 403)

  // awake
  let p = claude("fern"); const deaf = claude("otter", [], "otter-deaf")
  check("awake: the plugin finds its bot by the folder it is in", await settled(s => s.fern.bodies.length === 1))
  const a = discord.says(DM, PERSON, "good evening", {}, FERN)
  check("awake: a direct message is heard and answered", await until(() => discord.said(DM).includes("I heard good evening")) && heard("fern", a) === 1, talk("fern"))
  check("the receipt came, and the hook said nothing into the conversation", await settled(s => s.fern.passed === 0) && !talk("fern").includes("HOOK SAID"))
  check("one that was started without the channel gets no seat, and nothing is lost in it", !(await look()).otter.bodies.length && await until(() => talk("otter-deaf").includes("TOOLS \n")), talk("otter-deaf"))

  // who may
  const no = [discord.says(DM2, STRANGER, "let me in", {}, FERN), discord.says(ROOM, PERSON, "nobody in particular", { guild_id: "1" }), discord.says(SHUT, PERSON, "in the cellar", { guild_id: "1", mentions: [{ id: FERN }] }), discord.says(ROOM, STRANGER, "stranger", { guild_id: "1", mentions: [{ id: FERN }] }), discord.says(DM, "9003", "a bot", { author: { id: PERSON, bot: true } }, FERN)]
  const t = discord.says(THREAD, PERSON, "in the thread", { guild_id: "1", mentions: [{ id: FERN }] })
  check("a thread follows the rules of its room", await until(() => discord.said(THREAD).includes("I heard in the thread")))
  check("strangers, bots, other rooms and what is not for it stay outside", no.every(i => !heard("fern", i)) && heard("fern", t) === 1)

  // threads
  const tag = { guild_id: "1", mentions: [{ id: FERN }] }, opened = (m: string) => discord.calls.filter(c => c.path.endsWith(`/messages/${m}/threads`))
  const on = discord.says(ROOM, PERSON, `<@${FERN}> !thread on`, tag); await until(() => discord.calls.some(c => c.path.includes(`${on}/reactions/`)))
  const r1 = discord.says(ROOM, PERSON, `<@${FERN}> how are the roses`, tag)
  check("a tag in a room with threads: a thread is opened on it, named after it, and the answer stands in it", await until(() => discord.said(r1).length === 1) && opened(r1)[0].body.name === "how are the roses" && !heard("fern", on))
  const r2 = discord.says(r1, PERSON, "and the tulips", { guild_id: "1" }), r3 = discord.says(ROOM, PERSON, "not for it", { guild_id: "1" })
  check("in there it needs no tag, in the room it still does", await until(() => discord.said(r1).length === 2) && !heard("fern", r3) && heard("fern", r2) === 1)
  const bye = discord.says(r1, PERSON, "!leave", { guild_id: "1" }); await until(() => discord.calls.some(c => c.path.includes(`${bye}/reactions/`))); const r4 = discord.says(r1, PERSON, "still there?", { guild_id: "1" }); await Bun.sleep(300)
  check("after !leave it does not hear the thread any more", !heard("fern", r4) && !heard("fern", bye))
  discord.shut.add(ROOM); discord.says(ROOM, PERSON, `<@${FERN}> no thread here`, tag)
  check("where it may not open one, the answer stands in the room", await until(() => discord.said(ROOM).some(x => x.includes("no thread here"))), discord.said(ROOM)); discord.shut.delete(ROOM)
  const off = discord.says(ROOM, PERSON, `<@${FERN}> !thread off`, tag); await until(() => discord.calls.some(c => c.path.includes(`${off}/reactions/`)))
  const r5 = discord.says(ROOM, PERSON, `<@${FERN}> !thread water plan`, tag), r6 = discord.says(ROOM, PERSON, `<@${FERN}> plain`, tag)
  check("switched off it answers in the room; !thread NAME opens one all the same", await until(() => discord.said(r5).length === 1 && discord.said(ROOM).some(x => x.includes("plain"))) && opened(r5)[0].body.name === "water plan" && !opened(r6).length)

  // ears
  const deafen = discord.says(ROOM, STRANGER, `<@${FERN}> !ears off`, tag), e1 = discord.says(ROOM, PERSON, `<@${FERN}> one`, tag); await until(() => heard("fern", e1) === 1)
  const e2 = discord.says(ROOM, PERSON, `<@${FERN}> !ears off`, tag); await until(() => discord.calls.some(c => c.path.includes(`${e2}/reactions/`))); const e3 = [discord.says(ROOM, PERSON, `<@${FERN}> two`, tag), discord.says(THREAD, PERSON, `<@${FERN}> three`, tag)]
  await Bun.sleep(300); const e4 = discord.says(ROOM, PERSON, "!ears on", { guild_id: "1" }); await until(() => discord.calls.some(c => c.path.includes(`${e4}/reactions/`))); const e5 = discord.says(ROOM, PERSON, `<@${FERN}> four`, tag)
  check("!ears off closes the room and its threads, !ears on opens them, and a stranger cannot do either", await until(() => heard("fern", e5) === 1) && e3.every(x => !heard("fern", x)) && !discord.calls.some(c => c.path.includes(`${deafen}/reactions/`)))

  // files
  writeFileSync(join(out, "plan.txt"), "water at six"); discord.says(DM, PERSON, `FILE:${join(out, "plan.txt")}`, {}, FERN)
  check("a file goes along with an answer, and no copy stays behind", await until(() => discord.uploads.some(u => u.name === "plan.txt" && u.text === "water at six" && u.channel === DM)) && await settled(s => !s.fern.unsent) && !readdirSync(join(state, "out")).length, discord.uploads)
  symlinkSync(join(state, "door.json"), join(out, "innocent.txt")); const refusedFiles = [join(out, "fern.token"), join(state, "door.json"), join(out, "innocent.txt"), join(out, "fern.json"), "plan.txt"]
  for (const f of refusedFiles) { const x = discord.says(DM, PERSON, `FILE:${f}`, {}, FERN); await until(() => heard("fern", x) === 1) }
  check("the gateway's own files and the tokens are not sent, whatever they are called", await until(() => count(talk("fern"), "belongs to the gateway") === 4 && talk("fern").includes("is not an absolute path")) && discord.uploads.length === 1, discord.uploads.map(u => u.name))
  discord.files.set("a1", "a picture of a rose"); const file = (url: string) => ({ attachments: [{ id: "77", filename: "../ro se.txt", size: 19, content_type: "text/plain", url }] })
  discord.says(DM, PERSON, "FETCH it", file(discord.api.replace("/api/v10", "/files/a1")), FERN)
  check("a file that came is fetched, under a harmless name", await until(() => discord.said(DM).some(x => x.includes("and in it: a picture of a rose"))) && readdirSync(join(state, "in")).join() === "77-_ro_se.txt", readdirSync(join(state, "in")))
  discord.says(DM, PERSON, "FETCH that", file("https://evil.example/a1"), FERN)
  check("nothing is fetched from anywhere but Discord", await until(() => discord.said(DM).some(x => x.includes("not from Discord"))))
  const r7 = discord.says(ROOM, PERSON, `<@${FERN}> !thread FETCH here`, { ...tag, ...file(discord.api.replace("/api/v10", "/files/a1")) })
  check("also when a thread was opened on its message", await until(() => discord.said(r7).some(x => x.includes("a picture of a rose"))), discord.said(r7))

  // at work
  const w = [discord.says(DM, PERSON, "SLOW one", {}, FERN)]; await until(() => heard("fern", w[0]) === 1)
  w.push(discord.says(DM, PERSON, "two", {}, FERN), discord.says(DM, PERSON, "three", {}, FERN))
  check("at work: what comes meanwhile is heard after it, once each, in its order", await until(() => discord.said(DM).includes("I heard two + three")) && w.every(i => heard("fern", i) === 1), discord.said(DM))

  // may it?
  const asks = () => [...discord.messages.values()].flat().filter(m => m.components), newest = () => /ASKED (\w+)\n(?![\s\S]*ASKED)/.exec(talk("fern"))?.[1]
  discord.says(DM, PERSON, "ASK first", {}, FERN); await until(() => asks().length === 1)
  check("a question goes to the person on the list, with what it wants to run", asks()[0]?.content.includes("touch it") && discord.calls.filter(c => c.path === "/users/@me/channels").every(c => c.body.recipient_id === PERSON))
  discord.press(FERN, STRANGER, `perm:allow:${newest()}`); await Bun.sleep(300)
  check("a stranger's press changes nothing", !discord.said(DM).some(x => x.includes("may I? ")))
  discord.press(FERN, PERSON, `perm:allow:${newest()}`)
  check("the person's yes reaches it", await until(() => discord.said(DM).includes("I heard ASK first and may I? allow")))
  discord.says(DM, PERSON, "ASK again", {}, FERN); await until(() => asks().length === 2); await until(() => count(talk("fern"), "ASKED") === 2)
  const typed = discord.says(DM, PERSON, `no ${newest()}`, {}, FERN)
  check("so does a no in words, and those words are not a message", await until(() => discord.said(DM).includes("I heard ASK again and may I? deny")) && !heard("fern", typed))

  // two of them
  const second = claude("fern", undefined, "fern-two"); await settled(s => s.fern.bodies.length === 2)
  const b = discord.says(DM, PERSON, "one of you", {}, FERN); await until(() => discord.said(DM).includes("I heard one of you")); await Bun.sleep(300)
  check("awake in two places: only the first one hears it and answers", heard("fern", b) === 1 && !heard("fern-two", b) && count(discord.said(DM).join("\n"), "I heard one of you") === 1)
  await stop(p.pid)
  const c = discord.says(DM, PERSON, "and now", {}, FERN)
  check("the first one ends: the second one has the word, and nobody is woken", await until(() => heard("fern-two", c) === 1) && !woken().includes("fern"))

  // the gateway starts anew
  await Bun.sleep(200); const before = discord.identified
  gateway!.kill(9); await gateway!.exited
  const d = discord.says(DM, PERSON, "while the gateway is away", {}, FERN)
  await start()
  check("the gateway is killed and starts anew: Discord replays, nothing is lost, nothing comes twice", await until(() => heard("fern-two", d) === 1) && discord.identified === before && discord.resumed >= 1 && heard("fern-two", c) === 1, { identified: discord.identified - before, talk: talk("fern-two") })
  const e = discord.says(DM, PERSON, "SLOW and killed", {}, FERN); await until(() => heard("fern-two", e) === 1); discord.says(DM, PERSON, "given, not heard yet", {}, FERN); await settled(s => s.fern.passed === 1)
  gateway!.kill(9); await gateway!.exited; await start()
  check("the same with one in its hands: it is not given a second time", await until(() => count(talk("fern-two"), "given, not heard yet") >= 1) && await settled(s => s.fern.passed === 0) && (await Bun.sleep(1200), count(talk("fern-two"), " given, not heard yet\n")) === 1, talk("fern-two"))

  // Discord
  await settled(s => s.fern.discord && !s.fern.unsent); discord.isUp = false; discord.breaks(); await settled(s => !s.fern.discord)
  const f = discord.says(DM, PERSON, "Discord is away", {}, FERN); await Bun.sleep(700); discord.isUp = true
  check("the line to Discord breaks: afterwards the message comes, once", await until(() => heard("fern-two", f) === 1, 12000))
  const g = discord.says(DM, PERSON, "SLOW answer", {}, FERN); await until(() => heard("fern-two", g) === 1); discord.isUp = false; await until(() => talk("fern-two").includes("It is written down"), 6000); const told = talk("fern-two").includes("It is written down"); discord.isUp = true
  check("Discord does not take an answer: it says so, keeps it, and it goes out later", told && await until(() => discord.said(DM).includes("I heard SLOW answer"), 9000))
  discord.swallows = 1; discord.says(DM, PERSON, "lost receipt", {}, FERN); await until(() => discord.said(DM).includes("I heard lost receipt")); await settled(s => !s.fern.unsent)
  check("an answer whose receipt got lost goes out again and stands there once", count(discord.said(DM).join("\n"), "I heard lost receipt") === 1 && discord.calls.filter(x => x.body?.content === "I heard lost receipt").length === 2)
  await settled(s => s.fern.discord); discord.isUp = false; discord.breaks(true); await settled(s => !s.fern.discord)
  const h = discord.says(DM, PERSON, "nobody replays this", {}, FERN), hh = discord.says(QUIET, PERSON, "nor this", { guild_id: "1", mentions: [{ id: FERN }] }); discord.isUp = true
  check("Discord has forgotten the session: what was written meanwhile is fetched, also in a room that was quiet until then", await until(() => heard("fern-two", h) === 1 && heard("fern-two", hh) === 1, 14000) && discord.identified > before)

  // asleep
  await stop(second.pid); await settled(s => !s.fern.bodies.length)
  const i = discord.says(DM, PERSON, "wake up", {}, FERN), k = discord.says(DM, PERSON, "it is spring", {}, FERN)
  check("asleep: a message wakes it, in its own conversation", await until(() => heard("fern", i) === 1 && heard("fern", k) === 1, 12000) && /START[\s\S]*good evening[\s\S]*RESUME[\s\S]*wake up/.test(talk("fern")), talk("fern"))
  check("it answers as its own bot", await until(() => discord.said(DM).some(x => x.startsWith("I heard wake up"))) && discord.messages.get(DM)!.at(-1)!.author.id === FERN)
  await Bun.sleep(1500)
  check("it was woken once for both, and heard each once", woken() === "fern\n" && heard("fern", i) === 1 && heard("fern", k) === 1, woken())
  // it ends with something in its hands
  const l = discord.says(DM, PERSON, "SLOW then it ends", {}, FERN); await until(() => heard("fern", l) === 1); const m = discord.says(DM, PERSON, "never heard there", {}, FERN); await settled(s => s.fern.passed === 1); await stop(running())
  check("it ends before it heard one: that one wakes it again, and is heard once", await until(() => heard("fern", m) === 1, 12000) && heard("fern", l) === 1 && count(woken(), "fern") === 2)
  // nobody can be woken
  writeFileSync(join(out, "sleeps-well"), ""); await stop(deaf.pid)
  await settled(s => s.otter.discord)
  const o = discord.says(DM2, PERSON, "otter?", {}, OTTER)
  check("it cannot be woken: a sign on the message, and the message waits", await until(() => discord.calls.some(x => x.path.includes(`${o}/reactions/`) && x.bot === "otter")) && (await look()).otter.waiting === 1)
  claude("otter")
  check("and is heard when it comes by itself", await until(() => heard("otter", o) === 1))
  await until(() => discord.said(DM2).length > 0)
  check("nobody answered for the other bot", discord.messages.get(DM)!.every(x => x.author.id !== OTTER) && discord.said(DM2).join() === "I heard otter?", discord.said(DM2))
  await settled(s => !s.otter.unsent)
  const secrets = ["token-fern", "token-otter"].filter(x => [readFileSync(join(out, "gateway.log"), "utf8"), talk("fern"), talk("otter"), readFileSync(join(state, "book.sqlite"), "latin1")].join("").includes(x))
  check("no token in the log, in the book or in a conversation", !secrets.length, secrets)
} finally {
  for (const who of ["fern", "fern-two", "otter", "otter-deaf"]) for (const [, pid] of talk(who).matchAll(/(?:START|RESUME) (\d+)/g)) try { process.kill(Number(pid)) } catch {}
  gateway!?.kill(); discord.server.stop(true)
}
console.log(`${failed} failed, ${out}`)
process.exit(failed ? 1 : 0)
