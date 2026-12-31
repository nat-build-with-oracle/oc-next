// One bot's line to Discord: the websocket on which events come, and the REST calls that go out. No library.
// It keeps its place (session, sequence number) outside of this process, so that a new start of the gateway goes on where the old one stopped.
export type Place = { session: string; url: string; seq: number; me: string }
export type Line = {
  token: string
  api: string
  /** may this address be used? The stand-in lies on this computer, the real Discord does not */
  allows: (url: string) => boolean
  place: Place | null
  /** an event. seq is written down together with what the event brought */
  event: (type: string, data: any, place: Place) => void
  /** a new session: what came while nobody listened was not replayed */
  fresh: (place: Place) => void
  lost: () => void
  state: (s: "connecting" | "live" | "away" | "refused", why?: string) => void
}

const intents = (1 << 0) | (1 << 9) | (1 << 12) | (1 << 15) // guilds, their messages, direct messages, what is written in them
/** trying again does not help: wrong token, wrong intents */
const final = new Set([4004, 4010, 4011, 4012, 4013, 4014])
/** the session is over, sign in anew */
const over = new Set([4007, 4009])

export class Discord {
  private ws: WebSocket | null = null
  private beat: Timer | null = null
  private again: Timer | null = null
  private acked = true
  private tries = 0
  private stopped = false
  place: Place | null
  live = false
  constructor(private o: Line) { this.place = o.place }

  async open() {
    if (this.stopped) return
    this.o.state("connecting")
    const resuming = !!this.place?.session
    let url = this.place?.session ? this.place.url : ""
    try {
      if (!url) {
        const r = await fetch(`${this.o.api}/gateway/bot`, { headers: { authorization: `Bot ${this.o.token}` }, signal: AbortSignal.timeout(10_000) })
        if (r.status === 401) { this.stopped = true; return this.o.state("refused", "the token is not accepted") }
        if (!r.ok) throw new Error(`gateway/bot says ${r.status}`)
        url = ((await r.json()) as any).url
      }
      if (!this.o.allows(url)) throw new Error("this address is not allowed")
    } catch (e: any) { if (resuming) this.place = this.place && { ...this.place, session: "" }; return this.later(e.message) }
    if (this.stopped) return
    const ws = new WebSocket(`${url.replace(/\/$/, "")}/?v=10&encoding=json`)
    this.ws = ws
    this.acked = true
    ws.onmessage = e => { if (this.ws === ws) this.take(JSON.parse(String(e.data)), resuming) }
    ws.onclose = e => {
      if (this.ws !== ws) return
      this.gone()
      if (final.has(e.code)) { this.stopped = true; return this.o.state("refused", `${e.code} ${e.reason}`) }
      if (over.has(e.code)) this.forget()
      this.later(`closed ${e.code}`)
    }
  }
  /** 4000 and not 1000: 1000 would end the session at Discord, and with it what it keeps for us */
  close() { this.stopped = true; if (this.again) clearTimeout(this.again); const ws = this.ws; this.gone(); ws?.close(4000, "back soon") }

  private gone() { this.ws = null; if (this.beat) clearTimeout(this.beat); this.beat = null; if (this.live) { this.live = false; this.o.lost() } }
  private forget() { if (this.place) this.place = { ...this.place, session: "", url: "", seq: 0 } }
  private later(why: string, wait?: number) {
    if (this.stopped) return
    this.o.state("away", why)
    if (this.again) clearTimeout(this.again)
    this.again = setTimeout(() => this.open(), wait ?? Math.min(30_000, 500 * 2 ** this.tries++) + Math.random() * 250)
  }
  private drop(wait: number, why: string) { const ws = this.ws; this.gone(); ws?.close(4000, why); this.later(why, wait) }
  private send(op: number, d: unknown) { if (this.ws?.readyState === 1) this.ws.send(JSON.stringify({ op, d })) }

  private take(p: any, resuming: boolean) {
    switch (p.op) {
      case 10: {
        const every = p.d.heartbeat_interval
        const tick = () => {
          // (no answer to the last one: the line is dead, though nobody closed it)
          if (!this.acked) return this.drop(0, "no heartbeat")
          this.acked = false; this.send(1, this.place?.seq || null); this.beat = setTimeout(tick, every)
        }
        this.beat = setTimeout(tick, every * Math.random())
        if (resuming) this.send(6, { token: this.o.token, session_id: this.place!.session, seq: this.place!.seq })
        else this.send(2, { token: this.o.token, intents, properties: { os: process.platform, browser: "oc-next", device: "oc-next" } })
        return
      }
      case 11: this.acked = true; return
      case 1: this.send(1, this.place?.seq || null); return
      case 7: return this.drop(0, "asked to connect again")
      case 9: if (p.d !== true) this.forget(); return this.drop(1000 + Math.random() * 4000, "the session is not valid any more")
      case 0: {
        const isReady = p.t === "READY"
        if (isReady) this.place = { session: p.d.session_id, url: p.d.resume_gateway_url, seq: p.s, me: p.d.user.id }
        else if (this.place) this.place = { ...this.place, seq: p.s }
        this.o.event(p.t, p.d, this.place!)
        if (isReady || p.t === "RESUMED") { this.tries = 0; this.live = true; this.o.state("live", isReady ? "signed in" : "resumed"); if (isReady) this.o.fresh(this.place!) }
      }
    }
  }

  /** A call. It throws Away when Discord did not answer or asks for patience (then it is worth another try), and Refused when it said no */
  async call(method: string, path: string, body?: unknown, files: { name: string; at: string }[] = []): Promise<any> {
    let r: Response
    let form: FormData | null = null
    if (files.length) {
      form = new FormData(); form.set("payload_json", JSON.stringify(body))
      files.forEach((f, i) => form!.set(`files[${i}]`, Bun.file(f.at), f.name))
    }
    try {
      r = await fetch(this.o.api + path, { method, signal: AbortSignal.timeout(files.length ? 120_000 : 15_000), headers: { authorization: `Bot ${this.o.token}`, "user-agent": "DiscordBot (https://github.com/nat-build-with-oracle/oc-next, 0.1)", ...(form || body === undefined ? {} : { "content-type": "application/json" }) }, body: form ?? (body === undefined ? undefined : JSON.stringify(body)) })
    } catch { throw new Away(0) }
    if (r.status === 429) throw new Away(Number(((await r.json().catch(() => ({}))) as any).retry_after ?? 1) * 1000)
    if (r.status >= 500) throw new Away(0)
    if (!r.ok) { const why = (await r.json().catch(() => ({}))) as any; throw new Refused(r.status, String(why.message ?? ""), why.code) }
    return r.status === 204 ? null : await r.json().catch(() => null)
  }
}
export class Away extends Error { constructor(public wait: number) { super("Discord does not answer") } }
export class Refused extends Error { constructor(public status: number, why: string, public code?: number) { super(`Discord says no: ${status} ${why}`) } }
