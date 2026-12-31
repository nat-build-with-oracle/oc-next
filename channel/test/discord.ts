// Stands in for Discord on 127.0.0.1: the same websocket (hello, identify, resume with a replay, heartbeats) and the REST calls that the gateway makes. Nothing leaves this computer.
import type { ServerWebSocket } from "bun"
type Line = { bot: string; session: string }
type Session = { bot: string; seq: number; events: { s: number; t: string; d: any }[]; ws: ServerWebSocket<Line> | null }
let ids = 1_400_000_000_000_000_000n
export const id = () => String(ids += 4_194_304n)

export class FakeDiscord {
  sessions = new Map<string, Session>()
  messages = new Map<string, any[]>()
  calls: { method: string; path: string; bot: string; body: any }[] = []
  identified = 0; resumed = 0
  /** does it answer? */
  isUp = true
  /** the next message is taken, and its answer gets lost on the way */
  swallows = 0
  private nonces = new Map<string, any>()
  private dms = new Map<string, string>()
  server
  /** bots: token -> the bot's id and name */
  constructor(private bots: Record<string, { id: string; name: string }>, private guild: { id: string; channels: any[]; threads: any[] }) {
    const self = this
    this.server = Bun.serve<Line>({
      hostname: "127.0.0.1", port: 0,
      async fetch(r, s) {
        const u = new URL(r.url)
        if (!self.isUp) return new Response("down", { status: 503 })
        if (r.headers.get("upgrade")) return s.upgrade(r, { data: { bot: "", session: "" } }) ? undefined : new Response("no", { status: 400 })
        const path = u.pathname.replace("/api/v10", ""), callback = /^\/interactions\/\d+\/\w+\/callback$/.test(path), bot = self.bots[(r.headers.get("authorization") ?? "").replace("Bot ", "")]
        if (!bot) return Response.json({ message: "401: Unauthorized" }, { status: 401 })
        const body = r.method === "GET" ? null : await r.json().catch(() => null)
        self.calls.push({ method: r.method, path: path + u.search, bot: bot.name, body })
        if (path === "/gateway/bot") return Response.json({ url: `ws://127.0.0.1:${s.port}` })
        if (path === "/users/@me/channels") { const k = `${bot.id} ${body.recipient_id}`; if (!self.dms.has(k)) self.dms.set(k, id()); return Response.json({ id: self.dms.get(k), type: 1 }) }
        if (callback) return new Response(null, { status: 204 })
        const m = /^\/channels\/(\d+)\/messages(?:\/(\d+))?(\/reactions\/.*)?$/.exec(path)
        if (!m) return Response.json({ message: "404" }, { status: 404 })
        const all = self.messages.get(m[1]) ?? []
        if (r.method === "GET") { const after = u.searchParams.get("after"); return Response.json(all.filter(x => !after || BigInt(x.id) > BigInt(after)).slice(-Number(u.searchParams.get("limit") ?? 50)).reverse()) }
        if (r.method === "POST") {
          if (!body?.content || body.content.length > 2000) return Response.json({ message: "Invalid Form Body" }, { status: 400 })
          const old = body.enforce_nonce ? self.nonces.get(`${bot.id} ${body.nonce}`) : null
          if (old) return Response.json(old)
          const made = { id: id(), channel_id: m[1], content: body.content, components: body.components, author: { id: bot.id, username: bot.name, bot: true }, timestamp: new Date().toISOString(), type: 0 }
          self.nonces.set(`${bot.id} ${body.nonce}`, made); self.messages.set(m[1], [...all, made])
          if (self.swallows > 0) { self.swallows--; return new Response("lost", { status: 502 }) }
          return Response.json(made)
        }
        return new Response(null, { status: 204 })
      },
      websocket: {
        open(ws) { ws.send(JSON.stringify({ op: 10, d: { heartbeat_interval: 1500 } })) },
        message(ws, raw) {
          const p = JSON.parse(String(raw)), bot = p.d?.token ? self.bots[p.d.token] : null
          if (p.op === 1) ws.send(JSON.stringify({ op: 11 }))
          if ((p.op === 2 || p.op === 6) && !bot) return ws.close(4004, "Authentication failed.")
          if (p.op === 2) {
            self.identified++
            const session = `s${id()}`; self.sessions.set(session, { bot: bot!.id, seq: 0, events: [], ws }); ws.data = { bot: bot!.id, session }
            self.tell(session, "READY", { session_id: session, resume_gateway_url: `ws://127.0.0.1:${self.server.port}/resume`, user: { ...bot, username: bot!.name } })
            self.tell(session, "GUILD_CREATE", self.guild)
          }
          if (p.op === 6) {
            const s = self.sessions.get(p.d.session_id)
            if (!s) return void ws.send(JSON.stringify({ op: 9, d: false }))
            self.resumed++; s.ws = ws; ws.data = { bot: s.bot, session: p.d.session_id }
            for (const e of s.events) if (e.s > p.d.seq) ws.send(JSON.stringify({ op: 0, ...e }))
            self.tell(p.d.session_id, "RESUMED", {})
          }
        },
        close(ws, code) { const s = self.sessions.get(ws.data.session); if (s?.ws === ws) { s.ws = null; if (code === 1000 || code === 1001) self.sessions.delete(ws.data.session) } },
      },
    })
  }
  get api() { return `http://127.0.0.1:${this.server.port}/api/v10` }
  tell(session: string, t: string, d: any) { const s = this.sessions.get(session)!; const e = { s: ++s.seq, t, d }; s.events.push(e); s.ws?.send(JSON.stringify({ op: 0, ...e })) }
  private all(bot: string, t: string, d: any) { for (const [k, s] of this.sessions) if (s.bot === bot) this.tell(k, t, d) }
  /** a person writes. In a room every bot gets it, a direct message only the one it is for */
  says(channel: string, person: string, content: string, more: any = {}, only?: string) {
    const m = { id: id(), channel_id: channel, content, author: { id: person, username: `person${person}` }, timestamp: new Date().toISOString(), type: 0, mentions: [], attachments: [], ...more }
    this.messages.set(channel, [...(this.messages.get(channel) ?? []), m])
    for (const b of Object.values(this.bots)) if (!only || only === b.id) this.all(b.id, "MESSAGE_CREATE", m)
    return m.id as string
  }
  press(bot: string, person: string, custom_id: string) { this.all(bot, "INTERACTION_CREATE", { id: id(), token: "pressed", type: 3, user: { id: person }, message: { content: "the question" }, data: { custom_id } }) }
  /** the line breaks. forget: and the session is gone, too, so nothing is replayed */
  breaks(forget = false) { for (const [k, s] of this.sessions) { const ws = s.ws; s.ws = null; if (forget) this.sessions.delete(k); ws?.close(4000, "broken") } }
  said(channel: string) { return (this.messages.get(channel) ?? []).filter(m => m.author.bot).map(m => m.content as string) }
}
