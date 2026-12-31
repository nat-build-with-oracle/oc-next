#!/usr/bin/env bun
// The gateway: it alone holds the bots' tokens and their connections to Discord. Claude Code gets the messages through the plugin beside it (../plugin), which talks to
// this program and never to Discord. So an oracle can sleep while its bot stays online. How it all works: ../DESIGN.md
//   bun channel/gateway/main.ts CONFIG.json
// { "state": "/folder", "discord": "http://127.0.0.1:4599/api/v10", "wake": ["desk", "wake", "{name}"], "bots": { "fern": { "folder": "/where/fern/lives", "token": "/file/with/token", "access": "/access.json" } } }
// The real Discord is refused unless GATEWAY_REAL_DISCORD=on stands in the environment.
import { chmodSync, copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, realpathSync, renameSync, rmSync, statSync, writeFileSync } from "fs"
import { basename, isAbsolute, join, sep } from "path"
import { timingSafeEqual } from "crypto"
import type { ServerWebSocket } from "bun"
import { Away, Discord, Refused } from "./discord"
import { Book, type Mail } from "./book"
import { access, closed, mayDecide, mayWrite, mentions, policy, type Access, type Room } from "./gate"

type Config = { state: string; discord?: string; port?: number; wake?: string[]; wakeSeconds?: number; bots: Record<string, { folder: string; token: string; access: string; name?: string }> }
const config = JSON.parse(readFileSync(process.argv[2] ?? "", "utf8")) as Config
const real = process.env.GATEWAY_REAL_DISCORD === "on"
const api = config.discord ?? "https://discord.com/api/v10"
const isHere = (u: string) => ["127.0.0.1", "[::1]"].includes(new URL(u).hostname)
const allows = (u: string) => isHere(u) || (real && /^(https|wss):\/\/([a-z0-9-]+\.)*discord\.(com|gg)([:/]|$)/.test(u))
if (!allows(api)) { console.error("the real Discord is switched off (GATEWAY_REAL_DISCORD=on switches it on)"); process.exit(2) }
mkdirSync(config.state, { recursive: true, mode: 0o700 }); chmodSync(config.state, 0o700)
const kept = { out: join(config.state, "out"), in: join(config.state, "in") }
for (const d of Object.values(kept)) mkdirSync(d, { recursive: true, mode: 0o700 })
const book = new Book(join(config.state, "book.sqlite"))
const log = (...a: unknown[]) => console.log(new Date().toISOString().slice(11, 23), ...a)

// ── who is there ──
/** a Claude Code that has the plugin. life: this very process, whatever becomes of the line to it */
type Body = { ws: ServerWebSocket<Seat>; life: string; pid: number; since: number }
type Seat = { bot: string | null; body: Body | null }
class Bot {
  /** the first one hears and speaks, the others wait behind it */
  bodies: Body[] = []
  discord!: Discord
  sending = false
  wakes: Promise<void> | null = null
  woke = 0
  /** how often somebody has come: whoever was woken may be gone again before one looks */
  came = 0
  /** messages that have a sign on them: nobody could be woken for these */
  signs = new Set<string>()
  constructor(public name: string, public folder: string, public accessFile: string) {}
}
const bots = new Map<string, Bot>()
/** when that process began: a number can come again, both together cannot */
function began(pid: number): string | null {
  const r = Bun.spawnSync(["ps", "-o", "lstart=", "-p", String(pid)], { env: { LC_ALL: "C", PATH: "/usr/bin:/bin" } })
  return r.stdout.toString().trim() || null
}
const isAlive = (life: string) => { const [pid, ...at] = life.split("|"); return began(Number(pid)) === at.join("|") }

// ── in: from Discord to the book ──
function room(b: Bot, m: any): Room { const r = book.room(b.name, m.channel_id); return { parent: r?.parent, guild: m.guild_id ?? r?.guild, with: r?.with, joined: r?.joined, threads: r?.threads } }
function note(b: Bot, list: any[] | undefined, guild?: string) {
  for (const c of list ?? []) if (c?.id) {
    book.setRoom(b.name, c.id, { guild: c.guild_id ?? guild, name: c.name, parent: [10, 11, 12].includes(c.type) ? c.parent_id : null })
    // (where nobody has written yet since we know the room, this is from where on it is caught up)
    if (c.last_message_id) book.setFirst(b.name, c.id, c.last_message_id)
  }
}
function take(b: Bot, m: any, me: string) {
  if (!m?.id || !m.channel_id) return
  if (!m.guild_id && m.author && m.author.id !== me && !book.room(b.name, m.channel_id)?.guild) book.setRoom(b.name, m.channel_id, { with: m.author.id })
  else if (m.guild_id) book.setRoom(b.name, m.channel_id, { guild: m.guild_id })
  const a = access(b.accessFile), r = room(b, m)
  book.setLast(b.name, m.channel_id, m.id)
  if (ears(b, m, a, r, me) || isDeaf(b, m.channel_id, r) || closed(m, a, r, me)) return
  const yes = /^\s*(y|yes|n|no)\s+([a-km-z]{5})\s*$/i.exec(m.content ?? "")
  if (yes && mayDecide(m.author.id, a) && book.asked(b.name, yes[2].toLowerCase())) return void decide(b, yes[2].toLowerCase(), yes[1][0].toLowerCase() === "y")
  const chat = thread(b, m, a, r, me)
  if (!chat) return
  const known = book.room(b.name, chat), names = (m.attachments ?? []).map((x: any) => `${String(x.filename).replace(/[\[\]\r\n;]/g, "_")} (${x.content_type ?? "?"}, ${x.size})`)
  // (message_id is the first one: the receipt looks for it at the beginning, where no words of a person can stand)
  const meta: Record<string, string> = { message_id: m.id, chat_id: chat, user: m.author.username ?? "", user_id: m.author.id, ts: m.timestamp ?? "" }
  if (known?.name) meta.channel = known.name
  if (names.length) { meta.attachment_count = String(names.length); meta.attachments = names.join("; ") }
  if (chat !== m.channel_id) meta.opened_thread = "true"
  if (book.add(b.name, m.id, chat, m.content || (names.length ? "(attachment)" : ""), meta)) log(b.name, "message", m.id)
}
// ── what a person can say to the bot itself, in a room (they never reach the oracle) ──
const bare = (m: any) => String(m.content ?? "").replace(/<@[!&]?\d+>/g, " ").replace(/\s+/g, " ").trim()
const sign = (b: Bot, m: any, emoji: string) => void out(b, "PUT", `/channels/${m.channel_id}/messages/${m.id}/reactions/${encodeURIComponent(emoji)}/@me`, null)
const isDeaf = (b: Bot, chat: string, r: Room) => book.isDeaf(b.name, chat) || (!!r.parent && book.isDeaf(b.name, r.parent))
/** `!ears off` and `!ears on`: only somebody on the bot's own list, and only less than access.json allows, never more. Whoever is addressed does it; without a name, off is for those
 *  who would have heard it, on for those who are deaf there. It comes before the gate, or a deaf one would never hear "on" */
function ears(b: Bot, m: any, a: Access, r: Room, me: string): boolean {
  const word = /^!ears (on|off)$/i.exec(bare(m))?.[1].toLowerCase()
  if (!word || !r.guild) return false
  if (m.author?.bot || !mayDecide(m.author?.id, a)) return true
  const deaf = isDeaf(b, m.channel_id, r), named = !!m.mentions?.length || !!m.mention_roles?.length
  if (named ? !mentions(m, me, a) : word === "on" ? !deaf : deaf || !!closed(m, a, r, me)) return true
  if (!policy(a, m.channel_id, r)) return true
  if (word === "off") book.mark(b.name, m.channel_id, "deaf", 1)
  // (in a thread it opens the room of the thread, too: that is what has closed it)
  else for (const id of [m.channel_id, r.parent]) if (id && book.isDeaf(b.name, id)) book.mark(b.name, id, "deaf", null)
  sign(b, m, word === "off" ? "🙉" : "👂")
  return true
}
/** Where the message goes on: in its room, or in a thread that is opened on it. null: it was a word for the bot alone.
 *  A thread on a message has the number of that message. So two bots that are addressed in one message meet in one thread, and nobody has to wait for Discord's answer */
function thread(b: Bot, m: any, a: Access, r: Room, me: string): string | null {
  if (!r.guild) return m.channel_id
  const said = bare(m), own = mayDecide(m.author.id, a), named = /^!thread(?: (.+))?$/i.exec(said)
  if (own && r.parent && /^!leave$/i.test(said)) { book.mark(b.name, m.channel_id, "joined", null); sign(b, m, "👋"); return null }
  if (own && !r.parent && named && /^(on|off)$/i.test(named[1] ?? "")) { const on = named[1].toLowerCase() === "on"; book.mark(b.name, m.channel_id, "threads", on ? 1 : 0); sign(b, m, on ? "🧵" : "💬"); return null }
  if (r.parent) { if (!r.joined && own && mentions(m, me, a)) book.mark(b.name, m.channel_id, "joined", 1); return m.channel_id }
  const always = r.threads ?? (policy(a, m.channel_id, r)?.threadOnMention ? 1 : 0)
  if (!named && !(always && mentions(m, me, a))) return m.channel_id
  const name = [...(named ? named[1] ?? "" : said).replace(/\s+/g, " ").trim()].slice(0, 90).join("") || "new thread"
  book.setRoom(b.name, m.id, { parent: m.channel_id, guild: r.guild, name }); book.mark(b.name, m.id, "joined", 1)
  out(b, "POST", `/channels/${m.channel_id}/messages/${m.id}/threads`, { name, auto_archive_duration: 1440 })
  return m.id
}
function event(b: Bot, type: string, d: any, me: string) {
  switch (type) {
    case "MESSAGE_CREATE": return take(b, d, me)
    case "GUILD_CREATE": note(b, d.channels, d.id); return note(b, d.threads, d.id)
    case "THREAD_LIST_SYNC": return note(b, d.threads, d.guild_id)
    case "CHANNEL_CREATE": case "CHANNEL_UPDATE": case "THREAD_CREATE": case "THREAD_UPDATE": return note(b, [d])
    case "INTERACTION_CREATE": return void press(b, d)
  }
}
/** after a break that Discord did not replay: what was written since, room by room */
async function catchUp(b: Bot, me: string) {
  for (const { id, last } of book.rooms(b.name)) try {
    const known = book.room(b.name, id)
    if (!mayWrite(id, access(b.accessFile), known)) continue
    const all = (await b.discord.call("GET", `/channels/${id}/messages?after=${last}&limit=100`)) as any[]
    for (const m of all.reverse()) take(b, { ...m, guild_id: known?.guild ?? undefined }, me)
    if (all.length) log(b.name, "caught up", id, all.length)
  } catch (e: any) { log(b.name, "could not catch up", id, e.message) }
  pump(b)
}

// ── on: from the book to a Claude Code ──
const early = Date.now()
/** Who has the word: the one that had it, as long as it is there; else the next one. Right after a new start of the gateway the old one gets some seconds to come back */
function speaker(b: Bot): Body | null {
  const had = book.holder(b.name), it = b.bodies.find(x => x.life === had)
  if (it) return it
  if (!b.bodies.length || (had && Date.now() - early < 5000 && isAlive(had))) return null
  book.setHolder(b.name, b.bodies[0].life)
  log(b.name, "has the word:", b.bodies[0].pid)
  return b.bodies[0]
}
function pump(b: Bot) {
  const first = speaker(b), all = book.waiting(b.name)
  if (!all.length) return
  if (!first) return b.bodies.length ? undefined : void wake(b)
  for (const m of all) { book.pass(b.name, m.id, first.life); give(first, m) }
}
const give = (to: Body, m: Mail) => to.ws.send(JSON.stringify({ t: "message", content: m.text, meta: m.meta }))
/** What was given to a Claude Code that has ended, and that it never heard, waits again. While it lives, nothing is given a second time: it may hear it yet */
function recall(b: Bot) {
  for (const life of new Set(book.passed(b.name).map(m => m.life!))) if (!b.bodies.some(x => x.life === life) && !isAlive(life)) { const n = book.back(b.name, life); if (n) log(b.name, "not heard, waits again:", n) }
}
/** its Claude Code runs, and the plugin in it does not: waking would open a second one beside it */
const isCutOff = (b: Bot) => { const h = book.holder(b.name); return !b.bodies.length && !!h && isAlive(h) }

function wake(b: Bot) {
  if (b.wakes || !config.wake?.length || isCutOff(b) || Date.now() < b.woke) return
  const words = config.wake.map(w => w.replaceAll("{name}", b.name).replaceAll("{folder}", b.folder)), wait = (config.wakeSeconds ?? 120) * 1000
  log(b.name, "wakes")
  b.wakes = (async () => {
    const until = Date.now() + wait, came = b.came
    try {
      const p = Bun.spawn(words, { stdin: "ignore", stdout: "ignore", stderr: "pipe", timeout: wait, env: { ...process.env, GATEWAY_REAL_DISCORD: undefined } as any })
      // (what it started may hold its output open as long as it lives: that is not waited for)
      const said = new Response(p.stderr).text(), code = await p.exited
      if (code) log(b.name, "the command to wake it says", code, (await Promise.race([said, Bun.sleep(300).then(() => "")])).trim().slice(0, 200))
      else while (b.came === came && Date.now() < until) await Bun.sleep(100)
    } catch (e: any) { log(b.name, "cannot be woken:", e.message) }
    b.wakes = null
    if (b.came !== came) return pump(b)
    // it stays in the book. The person sees a sign on their message, and it is tried again now and then
    b.woke = Date.now() + 60_000; setTimeout(() => pump(b), 60_100).unref()
    for (const m of book.waiting(b.name)) if (!b.signs.has(m.id)) { b.signs.add(m.id); out(b, "PUT", `/channels/${where(b, m.chat, m.id)}/messages/${m.id}/reactions/${encodeURIComponent("💤")}/@me`, null) }
  })()
}

// ── out: to Discord ──
/** Written down first, then sent, in the order it was said. nonce: when an answer got lost on the way and it goes out again, Discord makes no second message of it */
const answers = new Map<number, (r: { ok: boolean; text: string }) => void>()
function out(b: Bot, method: string, path: string, body: any) { const n = book.send(b.name, method, path, body); void send(b); return n }
async function send(b: Bot) {
  if (b.sending) return
  b.sending = true
  let pause = 500
  for (let o; (o = book.next(b.name));) {
    try {
      // (a thread that could not be opened: what was meant for it goes into its room)
      const to = /^\/channels\/(\d+)\//.exec(o.path)?.[1], path = to && book.instead(b.name, to) ? o.path.replace(to, book.instead(b.name, to)!) : o.path
      const { files, ...body } = o.body ?? {}, r = await b.discord.call(o.method, path, o.method === "POST" && path.endsWith("/messages") ? { ...body, nonce: `oc${o.n}`, enforce_nonce: true } : o.body ?? undefined, files)
      book.sent(o.n, "sent"); pause = 500; for (const f of files ?? []) rmSync(f.at, { force: true })
      answers.get(o.n)?.({ ok: true, text: r?.id ? `sent (id: ${r.id})` : "done" }); answers.delete(o.n)
    } catch (e) {
      const opens = /^\/channels\/(\d+)\/messages\/(\d+)\/threads$/.exec(o.path)
      // (another bot has opened it on the same message already: that is the one we mean)
      if (e instanceof Refused && opens && e.code === 160004) { book.sent(o.n, "sent"); continue }
      if (e instanceof Refused && opens) book.mark(b.name, opens[2], "instead", opens[1])
      if (e instanceof Refused) { book.sent(o.n, "refused"); for (const f of o.body?.files ?? []) rmSync(f.at, { force: true }); log(b.name, e.message); answers.get(o.n)?.({ ok: false, text: e.message }); answers.delete(o.n); continue }
      answers.get(o.n)?.({ ok: true, text: "Discord does not answer now. It is written down and goes out as soon as it does; do not send it again" }); answers.delete(o.n)
      await Bun.sleep(e instanceof Away && e.wait ? Math.min(e.wait, 60_000) : pause); pause = Math.min(pause * 2, 30_000)
    }
  }
  b.sending = false
}
/** the message on which a thread was opened stands in the room, not in the thread */
const where = (b: Bot, chat: string, id: unknown) => String(id) === chat ? book.room(b.name, chat)?.parent ?? chat : chat
const cut = (s: string) => { const all: string[] = []; let rest = [...s].length ? s : ""; while (rest.length > 2000) { const nl = rest.lastIndexOf("\n", 2000); let at = nl > 1000 ? nl : 2000; if (/[\ud800-\udbff]/.test(rest[at - 1])) at--; all.push(rest.slice(0, at)); rest = rest.slice(at).replace(/^\n/, "") } if (rest) all.push(rest); return all }
// ── files ──
const largest = 20 * 1024 * 1024
/** A copy is kept until Discord has it: the oracle may tidy up behind itself. Never anything of the gateway's own, and no token, whatever way leads there */
function keep(all: unknown): { name: string; at: string }[] {
  if (all === undefined) return []
  if (!Array.isArray(all) || all.length > 10) throw new Error("files is a list of at most 10 paths")
  const own = realpathSync(config.state), tokens = Object.values(config.bots).map(c => { try { return realpathSync(c.token) } catch { return c.token } })
  const real = all.map(f => {
    if (typeof f !== "string" || !isAbsolute(f)) throw new Error(`${f} is not an absolute path`)
    let at = ""; try { at = realpathSync(f) } catch { throw new Error(`${f} is not there`) }
    const isTaken = at.startsWith(join(own, "in") + sep)
    if ((at.startsWith(own + sep) && !isTaken) || tokens.includes(at) || Object.values(config.bots).some(c => c.access === at)) throw new Error(`${f} belongs to the gateway and is not sent`)
    const s = statSync(at)
    if (!s.isFile()) throw new Error(`${f} is not a file`)
    if (s.size > largest) throw new Error(`${f} is larger than 20 MB`)
    return { name: basename(f), from: at }
  })
  return real.map(({ name, from }) => { const at = join(kept.out, crypto.randomUUID()); copyFileSync(from, at); chmodSync(at, 0o600); return { name, at } })
}
/** The files of a message. It is asked for anew, because the addresses of files run out: an oracle that slept may come days later */
async function fetchFiles(b: Bot, chat: string, id: string): Promise<string> {
  const m = await b.discord.call("GET", `/channels/${where(b, chat, id)}/messages/${id}`), said: string[] = []
  for (const x of m.attachments ?? []) {
    const u = new URL(x.url), name = String(x.filename ?? "file").replace(/[^\p{L}\p{N}._-]/gu, "_").replace(/^\.+/, "").slice(-80) || "file"
    if (!(isHere(x.url) && isHere(api)) && !(u.protocol === "https:" && ["cdn.discordapp.com", "media.discordapp.net"].includes(u.hostname))) { said.push(`${name}: not from Discord, not fetched`); continue }
    if (Number(x.size) > 25 * 1024 * 1024) { said.push(`${name}: larger than 25 MB, not fetched`); continue }
    const r = await fetch(u, { redirect: "error", signal: AbortSignal.timeout(60_000) })
    if (!r.ok) { said.push(`${name}: Discord says ${r.status}`); continue }
    const at = join(kept.in, `${x.id}-${name}`)
    writeFileSync(at, Buffer.from(await r.arrayBuffer()), { mode: 0o600 }); said.push(at)
  }
  return said.join("\n") || "this message has no files"
}
async function tool(b: Bot, name: string, a: any): Promise<{ ok: boolean; text: string }> {
  const chat = String(a?.chat_id ?? ""), no = (text: string) => ({ ok: false, text })
  if (!/^\d+$/.test(chat) || !mayWrite(chat, access(b.accessFile), book.room(b.name, chat))) return no(`this bot may not write in ${chat || "(no chat_id)"}`)
  for (const k of ["message_id", "reply_to"]) if (a[k] !== undefined && !/^\d+$/.test(String(a[k]))) return no(`${k} is not the id of a message`)
  const done = (n: number) => new Promise<{ ok: boolean; text: string }>(r => { answers.set(n, r) })
  switch (name) {
    case "reply": {
      const parts = cut(String(a.text ?? ""))
      let files: { name: string; at: string }[] = []
      try { files = keep(a.files) } catch (e: any) { return no(e.message) }
      if (!parts.length && files.length) parts.push("")
      if (!parts.length) return no("there is no text")
      const all = await Promise.all(parts.map((content, i) => done(out(b, "POST", `/channels/${chat}/messages`, { content, allowed_mentions: { parse: ["users"] }, ...(i === 0 && a.reply_to && String(a.reply_to) !== chat ? { message_reference: { message_id: String(a.reply_to), fail_if_not_exists: false } } : {}), ...(i === 0 && files.length ? { files } : {}) }))))
      return all.find(x => !x.ok) ?? all[all.length - 1]
    }
    case "download_attachment": if (!a.message_id) return no("message_id is missing"); try { return { ok: true, text: await fetchFiles(b, chat, String(a.message_id)) } } catch (e: any) { return no(e.message) }
    case "rename_thread": {
      if (!book.room(b.name, chat)?.parent) return no("this is not a thread")
      const name = [...String(a.name ?? "").trim()].slice(0, 100).join("")
      return name ? done(out(b, "PATCH", `/channels/${chat}`, { name })) : no("there is no name")
    }
    case "react": return done(out(b, "PUT", `/channels/${where(b, chat, a.message_id)}/messages/${a.message_id}/reactions/${encodeURIComponent(String(a.emoji ?? ""))}/@me`, null))
    case "edit_message": return done(out(b, "PATCH", `/channels/${chat}/messages/${a.message_id}`, { content: String(a.text ?? "").slice(0, 2000) }))
    case "fetch_messages": try {
      const all = (await b.discord.call("GET", `/channels/${chat}/messages?limit=${Math.min(100, Math.max(1, Number(a.limit) || 20))}`)) as any[]
      return { ok: true, text: all.reverse().map(m => `[${m.timestamp}] ${m.author?.username}: ${String(m.content).replace(/[\r\n]+/g, " ⏎ ")} (id: ${m.id})`).join("\n") || "(nothing)" }
    } catch (e: any) { return no(e.message) }
  }
  return no(`there is no tool ${name}`)
}

// ── may it run? ──
const buttons = (id: string) => [{ type: 1, components: [{ type: 2, style: 3, label: "Allow", custom_id: `perm:allow:${id}` }, { type: 2, style: 4, label: "Deny", custom_id: `perm:deny:${id}` }] }]
async function ask(b: Bot, from: Body, q: any) {
  // (one that only stands behind does not speak for the bot: its question is answered at the computer)
  if (speaker(b) !== from || !/^[a-km-z]{5}$/.test(String(q.request_id))) return
  book.ask(b.name, q.request_id, from.life, String(q.tool_name), String(q.description), String(q.input_preview))
  const text = `🔐 ${b.name} wants to use ${q.tool_name}\n${q.description}\n\`\`\`\n${String(q.input_preview).replaceAll("```", "'''").slice(0, 1400)}\n\`\`\`\n"yes ${q.request_id}" or "no ${q.request_id}" does it, too`
  for (const person of access(b.accessFile).allowFrom) try {
    const dm = await b.discord.call("POST", "/users/@me/channels", { recipient_id: person })
    book.setRoom(b.name, dm.id, { with: person })
    out(b, "POST", `/channels/${dm.id}/messages`, { content: text, components: buttons(q.request_id) })
  } catch (e: any) { log(b.name, "the question did not go out:", e.message) }
}
/** the first answer counts, and only for the Claude Code that asked */
function decide(b: Bot, id: string, allow: boolean): string {
  const q = book.asked(b.name, id), to = b.bodies.find(x => x.life === q?.life)
  if (!q || !to) return "That one is not there any more"
  if (!book.decide(b.name, id, q.life)) return "It was answered already"
  to.ws.send(JSON.stringify({ t: "verdict", request_id: id, behavior: allow ? "allow" : "deny" }))
  return allow ? "✅ Allowed" : "❌ Denied"
}
async function press(b: Bot, i: any) {
  const m = /^perm:(allow|deny):([a-km-z]{5})$/.exec(i?.data?.custom_id ?? "")
  if (!m) return
  const person = i.member?.user?.id ?? i.user?.id, may = mayDecide(person, access(b.accessFile))
  const said = may ? decide(b, m[2], m[1] === "allow") : "You may not answer this"
  // (Discord waits three seconds for this and no longer, so it does not go through the book)
  await b.discord.call("POST", `/interactions/${i.id}/${i.token}/callback`, may ? { type: 7, data: { content: `${i.message?.content ?? ""}\n\n${said}`.slice(-2000), components: [] } } : { type: 4, data: { content: said, flags: 64 } }).catch(() => {})
}

// ── the door for the plugin ──
const doorFile = join(config.state, "door.json")
const key = (() => { try { return JSON.parse(readFileSync(doorFile, "utf8")).key as string } catch { return Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString("hex") } })()
const isKey = (r: Request) => { const a = Buffer.from(r.headers.get("authorization") ?? ""), b = Buffer.from(`Bearer ${key}`); return a.length === b.length && timingSafeEqual(a, b) }
const server = Bun.serve<Seat>({
  hostname: "127.0.0.1", port: config.port ?? 0, idleTimeout: 30,
  async fetch(r, s) {
    // (a page in a browser on this computer reaches this port, too; and so does every other account of it: that is what the key is for)
    if (r.headers.has("origin") || !/^127\.0\.0\.1:\d+$/.test(r.headers.get("host") ?? "") || !isKey(r)) return new Response("no", { status: 403 })
    const path = new URL(r.url).pathname
    if (path === "/body" && s.upgrade(r, { data: { bot: null, body: null } })) return
    if (path === "/heard" && r.method === "POST") {
      const { message_id, pid } = (await r.json()) as any, at = began(Number(pid))
      for (const b of bots.values()) if (book.heard(b.name, String(message_id), `${pid}|${at}`)) { log(b.name, "heard", message_id); return new Response("ok") }
      return new Response("not known", { status: 404 })
    }
    if (path === "/state") return Response.json(Object.fromEntries([...bots.values()].map(b => [b.name, { discord: b.discord.live, bodies: b.bodies.map(x => x.pid), speaks: b.bodies.find(x => x.life === book.holder(b.name))?.pid ?? null, cutOff: isCutOff(b), waking: !!b.wakes, waiting: book.waiting(b.name).length, passed: book.passed(b.name).length, unsent: book.unsent(b.name) }])))
    return new Response("not found", { status: 404 })
  },
  websocket: {
    async message(ws, raw) {
      const w = JSON.parse(String(raw)), b = ws.data.bot ? bots.get(ws.data.bot) : undefined
      if (w.t === "here") {
        let folder = ""; try { folder = realpathSync(String(w.folder)) } catch {}
        const mine = [...bots.values()].find(x => x.folder === folder), at = began(Number(w.pid))
        // (one that was started without the channel would get the words and drop them: it has no seat)
        if (!mine || !at || !w.ears) return void ws.send(JSON.stringify({ t: "you", bot: null, why: mine ? "this Claude Code was started without the channel" : "no bot lives in this folder" }))
        const body: Body = { ws, life: `${w.pid}|${at}`, pid: Number(w.pid), since: Date.now() }
        mine.bodies = mine.bodies.filter(x => x.life !== body.life)
        mine.bodies.push(body); mine.came++
        ws.data = { bot: mine.name, body }
        ws.send(JSON.stringify({ t: "you", bot: mine.name }))
        log(mine.name, "is there", w.pid)
        recall(mine); return pump(mine)
      }
      if (!b || !ws.data.body) return void (w.t === "call" && ws.send(JSON.stringify({ t: "answer", n: w.n, ok: false, text: "no bot lives here" })))
      if (w.t === "ask") return ask(b, ws.data.body, w)
      if (w.t === "call") {
        const r = speaker(b) === ws.data.body ? await tool(b, w.name, w.args) : { ok: false, text: `another Claude Code of ${b.name} speaks for this bot; this one only stands behind it` }
        ws.send(JSON.stringify({ t: "answer", n: w.n, ...r }))
      }
    },
    close(ws) {
      const b = ws.data.bot ? bots.get(ws.data.bot) : undefined
      if (!b) return
      b.bodies = b.bodies.filter(x => x.ws !== ws)
      log(b.name, "is gone", ws.data.body?.pid)
      // (the plugin ends a moment before its Claude Code does)
      for (const s of [300, 1500, 5000]) setTimeout(() => { recall(b); pump(b) }, s)
    },
  },
})
writeFileSync(doorFile + ".new", JSON.stringify({ port: server.port, key }), { mode: 0o600 }); renameSync(doorFile + ".new", doorFile)

for (const [name, c] of Object.entries(config.bots)) {
  if (!/^[\w-]+$/.test(name)) throw new Error(`${name}: letters, digits and - only`)
  if (statSync(c.token).mode & 0o077) throw new Error(`${name}: others can read the file with its token (chmod 600)`)
  const b = new Bot(name, existsSync(c.folder) ? realpathSync(c.folder) : c.folder, c.access)
  bots.set(name, b)
  b.discord = new Discord({
    token: readFileSync(c.token, "utf8").trim(), api, allows, place: book.place(name),
    event: (type, d, p) => { book.together(() => { event(b, type, d, p.me); book.setPlace(name, p) }); if (b.discord.live) pump(b) },
    fresh: p => void catchUp(b, p.me), lost: () => log(name, "the line to Discord broke"),
    state: (s, why) => { log(name, s, why ?? ""); if (s === "live") { recall(b); setTimeout(() => pump(b), 0); void send(b) } },
  })
  void b.discord.open()
}
// (after a new start, those who are awake come back within a second or two: nobody is woken before that)
for (const b of bots.values()) b.woke = early + 3000
setTimeout(() => { for (const b of bots.values()) { recall(b); pump(b) } }, 3100)
setInterval(() => { for (const b of bots.values()) { recall(b); pump(b) } }, 15_000).unref()
const tidy = () => { book.tidy(); for (const f of readdirSync(kept.in)) if (Date.now() - statSync(join(kept.in, f)).mtimeMs > 7 * 86_400_000) rmSync(join(kept.in, f)) }
setInterval(tidy, 3_600_000).unref(); tidy()
const end = () => { for (const b of bots.values()) b.discord.close(); server.stop(true); book.close(); process.exit(0) }
process.on("SIGTERM", end); process.on("SIGINT", end)
log("listens", server.port)
