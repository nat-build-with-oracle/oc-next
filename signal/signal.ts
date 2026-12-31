// Introduces two apps that share only a link, and carries sealed words for them where no direct line can be had. Several may knock at once, so that a stranger who found the link cannot stand in
// the friend's way, and a knock is so small that nobody can carry anything else in it. One file, two homes:
//   bun signal.ts [port]      on 127.0.0.1
//   npx wrangler dev          as a Worker with one Durable Object for each room
// It cannot read what it carries, writes nothing down but when a room ends and whether it is over, and knows no link: the page of the link lies on another site.
//
// GET /meet/ROOM?as=host|guest  (WebSocket)  the door: one day, one host, up to eight who knock, two from one address. Frames of 200 bytes at most
//     guest to host: the server puts one byte in front, the number of the seat. host to guest: the first byte says to which seat
// GET /line/ROOM?as=host|guest  (WebSocket)  afterwards, for the two alone
//   from here: {"t":"room","peer":bool,"left":ms} {"t":"came","n":3} {"t":"went","n":3}      to here: "ping" ("pong" comes back), "end" (host only)

export type Kind = "meet" | "line";
export type Role = "host" | "guest";
export type Limits = { life: number; frame: number; burst: number; each: number; bytesBurst: number; bytesEach: number; total: number };
/** life in ms; frame, bytes and total in bytes; each: per second. All but life and frame count for each end. */
export const LIMITS: Record<Kind, Limits> = {
  meet: { life: 24 * 60 * 60_000, frame: 200, burst: 40, each: 2, bytesBurst: 8 << 10, bytesEach: 400, total: 16 << 10 },
  // (words alone: 300 messages are 180 kB)
  line: { life: 13 * 3_600_000, frame: 20 << 10, burst: 200, each: 20, bytesBurst: 2 << 20, bytesEach: 128 << 10, total: 64 << 20 },
};
/** Why a socket was closed */
export const GONE = { big: 4002, fast: 4003, over: 4004, moved: 4005, much: 4006, word: 4007 } as const;

export type State = { ends: number; over?: true };
/** What is remembered of an end: it stays with its socket and goes with it */
export type Meter = { role: Role; me: string; n: number; from: string; at: number; frames: number; bytes: number; total: number };
export interface Seat { meter: Meter; send(m: string | ArrayBuffer | Uint8Array): void; close(code: number, why: string): void; keep(): void }

// ---- the room: knows no clock, no socket and no store of its own

/** May this one come in? Says what the room is from now on and which old seat of the same device has to go. Changes nothing itself. */
export const DOOR = { seats: 8, each: 2 };
export function admit(l: Limits, state: State | undefined, seats: Seat[], role: Role, me: string, now: number, kind: Kind = "line", from = ""): { status: number; why: string } | { state: State; old?: Seat; fresh: boolean; n: number } {
  const live = state && state.ends > now ? state : undefined;
  if (live?.over) return { status: 410, why: "over" };
  if (!live && role === "guest") return { status: 404, why: "nobody waits here" };                   // only a host opens a room
  const theirs = seats.filter((s) => s.meter.role === role), old = theirs.find((s) => s.meter.me === me), door = kind === "meet" && role === "guest";
  if (!old && theirs.length > 0 && !door) return { status: 409, why: "taken" };
  if (!old && door && (theirs.length >= DOOR.seats || theirs.filter((s) => s.meter.from === from).length >= DOOR.each)) return { status: 409, why: "too many stand there" };
  let n = old?.meter.n ?? (role === "host" ? 0 : 1); while (!old && role === "guest" && theirs.some((s) => s.meter.n === n)) n++;
  return { state: live ?? { ends: now + l.life }, fresh: !live, n, ...(old && { old }) };
}
export const sit = (l: Limits, role: Role, me: string, now: number, total = 0, n = 0, from = ""): Meter => ({ role, me, n, from, at: now, frames: l.burst, bytes: l.bytesBurst, total });

/** Tells both that somebody came. An end that comes back counts too: what was begun with it has to begin again. */
export function greet(state: State, seats: Seat[], mine: Seat, now: number) {
  // (whoever knocks hears of the host alone, and not that others stand there, too)
  const others = seats.filter((s) => s.meter.role !== mine.meter.role);
  mine.send(JSON.stringify({ t: "room", peer: others.length > 0, left: state.ends - now }));
  for (const s of others) s.send(JSON.stringify({ t: "came", n: mine.meter.n }));
}
/** One frame. Answers what the room has to do: nothing, or end. */
export function hear(l: Limits, state: State | undefined, seats: Seat[], from: Seat, frame: string | ArrayBuffer | Uint8Array, now: number, kind: Kind = "line"): "end" | undefined {
  if (!state || state.over || state.ends <= now) return from.close(GONE.over, "over"), undefined;
  const m = from.meter, size = typeof frame === "string" ? frame.length : frame.byteLength, past = Math.max(0, now - m.at) / 1000;
  if (size > l.frame) return from.close(GONE.big, "too big"), undefined;
  m.at = now; m.total += size;
  m.frames = Math.min(l.burst, m.frames + past * l.each) - 1;
  m.bytes = Math.min(l.bytesBurst, m.bytes + past * l.bytesEach) - size;
  from.keep();
  if (m.total > l.total) return from.close(GONE.much, "too much"), undefined;
  if (m.frames < 0 || m.bytes < 0) return from.close(GONE.fast, "too fast"), undefined;
  if (typeof frame === "string") {
    if (frame === "ping") return from.send("pong"), undefined;
    if (frame === "end" && m.role === "host") return "end";
    return from.close(GONE.word, "not a word of ours"), undefined;
  }
  if (kind === "line") { for (const s of seats) if (s !== from) s.send(frame); return; }
  const b = new Uint8Array(frame instanceof Uint8Array ? frame : new Uint8Array(frame));
  if (m.role === "guest") { const out = new Uint8Array(b.length + 1); out[0] = m.n; out.set(b, 1); for (const s of seats) if (s.meter.role === "host") s.send(out); }
  else for (const s of seats) if (s.meter.role === "guest" && s.meter.n === b[0]) s.send(b.slice(1));
}

// ---- the door in front of the rooms

export type Settings = { HOST_KEYS?: string };
type Asked = { kind: Kind; room: string; role: Role; me: string; key?: string };
const said = (why: string, status: number) => new Response(why, { status, headers: { "cache-control": "no-store" } });
/** Reads the question. A wrong one ends here, before there is a room or a Durable Object for it. */
export function ask(req: Request): Asked | Response {
  const url = new URL(req.url), way = /^\/(meet|line)\/([0-9a-f]{32})$/.exec(url.pathname), role = url.searchParams.get("as");
  if (!way || (role !== "host" && role !== "guest")) return said("no such thing", 404);
  if (req.headers.get("upgrade")?.toLowerCase() !== "websocket") return said("a WebSocket belongs here", 426);
  if (req.headers.has("origin")) return said("apps only", 403);                                       // no web page uses its visitors' browsers for this
  const words = (req.headers.get("sec-websocket-protocol") ?? "").split(",").map((w) => w.trim()), after = (w: string) => words.find((x) => x.startsWith(w))?.slice(w.length);
  const me = after("me.") ?? "";
  if (!words.includes("oc-share.1") || !/^[0-9a-f]{16,64}$/.test(me)) return said("another version", 400);
  const key = after("key.");
  return { kind: way[1] as Kind, room: way[2]!, role, me, ...(key && { key }) };
}
/** Where HOST_KEYS (SHA-256 sums, with commas) is set, only their holders open rooms; a guest never needs one. */
async function mayHost(a: Asked, s: Settings) {
  if (a.role !== "host" || !s.HOST_KEYS) return true;
  const sum = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(a.key ?? ""));
  return s.HOST_KEYS.split(",").includes([...new Uint8Array(sum)].map((b) => b.toString(16).padStart(2, "0")).join(""));
}
// ---- as a Worker

type WS = WebSocket & { serializeAttachment(v: unknown): void; deserializeAttachment(): unknown };
interface Ctx { storage: { get<T>(k: string): Promise<T | undefined>; put(k: string, v: unknown): Promise<void>; setAlarm(at: number): Promise<void>; deleteAll(): Promise<void> }; acceptWebSocket(ws: WS): void; getWebSockets(): WS[]; setWebSocketAutoResponse(p: unknown): void }
type Env = Settings & { ROOM: { idFromName(n: string): unknown; get(id: unknown): { fetch(r: Request): Promise<Response> } }; KNOCK?: { limit(o: { key: string }): Promise<{ success: boolean }> }; LIFE_MS?: string };
const limitsOf = (kind: Kind, env: { LIFE_MS?: string }): Limits => ({ ...LIMITS[kind], ...(env.LIFE_MS && { life: Math.min(Number(env.LIFE_MS), LIMITS[kind].life) }) });   // shorter for a test, never longer

/** One room. It sleeps while nobody speaks (WebSocket hibernation) and its sockets stay open; an alarm ends it. */
export class Room {
  private state?: State;
  constructor(private ctx: Ctx, private env: Env) {
    const Pair = (globalThis as unknown as { WebSocketRequestResponsePair: new (a: string, b: string) => unknown }).WebSocketRequestResponsePair;
    ctx.setWebSocketAutoResponse(new Pair("ping", "pong"));                                          // without waking it
  }
  private seat(ws: WS): Seat {
    const meter = ws.deserializeAttachment() as Meter;
    return { meter, send: (m) => { try { ws.send(m); } catch { /* it is closing */ } }, close: (c, w) => { try { ws.close(c, w); } catch { /* closed */ } }, keep: () => ws.serializeAttachment(meter) };
  }
  private seats(but?: WS) { return this.ctx.getWebSockets().filter((w) => w !== but && w.readyState === 1).map((w) => this.seat(w)); }
  private kind(ws: WS) { return (ws.deserializeAttachment() as { kind: Kind }).kind; }
  async fetch(req: Request): Promise<Response> {
    const a = ask(req);
    if (a instanceof Response) return a;
    this.state ??= await this.ctx.storage.get<State>("state");
    const l = limitsOf(a.kind, this.env), now = Date.now(), seats = this.seats(), from = home(req.headers.get("cf-connecting-ip") ?? ""), got = admit(l, this.state, seats, a.role, a.me, now, a.kind, from);
    if ("status" in got) return said(got.why, got.status);
    if (got.fresh) { this.state = got.state; await this.ctx.storage.put("state", got.state); await this.ctx.storage.setAlarm(got.state.ends); }
    const two = new (globalThis as unknown as { WebSocketPair: new () => { 0: WS; 1: WS } }).WebSocketPair(), ws = two[1];
    this.ctx.acceptWebSocket(ws);
    ws.serializeAttachment({ ...sit(l, a.role, a.me, now, got.old?.meter.total, got.n, from), kind: a.kind });
    got.old?.close(GONE.moved, "moved");
    const mine = this.seat(ws);
    greet(got.state, [...seats.filter((s) => s !== got.old), mine], mine, now);
    return new Response(null, { status: 101, webSocket: two[0], headers: { "sec-websocket-protocol": "oc-share.1" } } as ResponseInit);
  }
  async webSocketMessage(ws: WS, frame: string | ArrayBuffer) {
    this.state ??= await this.ctx.storage.get<State>("state");
    const from = this.seat(ws);
    if (hear(limitsOf(this.kind(ws), this.env), this.state, [from, ...this.seats(ws)], from, frame, Date.now(), this.kind(ws)) === "end") {
      await this.ctx.storage.put("state", (this.state = { ...this.state!, over: true }));
      for (const s of this.seats()) s.close(GONE.over, "over");
    }
  }
  webSocketClose(ws: WS, code: number) {
    try { ws.close(code === 1005 || code === 1006 ? 1000 : code); } catch { /* closed on both sides */ }
    const { role, n } = ws.deserializeAttachment() as Meter, left = this.seats(ws);
    if (!left.some((s) => s.meter.role === role && s.meter.n === n)) for (const s of left) if (s.meter.role !== role) s.send(JSON.stringify({ t: "went", n }));
  }
  webSocketError(ws: WS) { this.webSocketClose(ws, 1006); }
  async alarm() { this.state = undefined; for (const s of this.seats()) s.close(GONE.over, "over"); await this.ctx.storage.deleteAll(); }
}
/** One home counts as one: with IPv6 it has 2^64 addresses. */
export const home = (ip: string) => (ip.includes(":") ? ip.split(":").slice(0, 4).join(":") : ip);
const worker = {
  async fetch(req: Request, env: Env): Promise<Response> {
    if (env.KNOCK && !(await env.KNOCK.limit({ key: home(req.headers.get("cf-connecting-ip") ?? "") })).success) return said("too often", 429);
    if (new URL(req.url).pathname === "/health") return said("ok", 200);
    const a = ask(req);
    if (a instanceof Response) return a;
    if (!(await mayHost(a, env))) return said("not a host here", 403);
    return env.ROOM.get(env.ROOM.idFromName(`${a.kind}/${a.room}`)).fetch(req);
  },
};
// Bun would start a server of its own for a default export with fetch
export default typeof (globalThis as { Bun?: unknown }).Bun === "undefined" ? worker : {};

// ---- in Bun

type Bunnish = { serve(o: object): { port: number; stop(now: boolean): void; upgrade(r: Request, o: object): boolean; requestIP(r: Request): { address: string } | null } };
type Data = { kind: Kind; name: string; meter: Meter; seat?: Seat };
type BunSocket = { data: Data; send(m: string | ArrayBuffer | Uint8Array): number; close(c: number, w: string): void };
type Here = { state: State; seats: Seat[]; timer: ReturnType<typeof setTimeout> };
export function serve(o: Settings & { port?: number; life?: number; rooms?: number; knocks?: number } = {}) {
  const rooms = new Map<string, Here>(), knocks = new Map<string, number>();
  const lim = (k: Kind): Limits => ({ ...LIMITS[k], ...(o.life && { life: Math.min(o.life, LIMITS[k].life) }) });
  const minute = setInterval(() => knocks.clear(), 60_000);
  const server = (globalThis as unknown as { Bun: Bunnish }).Bun.serve({
    hostname: "127.0.0.1", port: o.port ?? 0,
    async fetch(req: Request, srv: ReturnType<Bunnish["serve"]>) {
      const who = srv.requestIP(req)?.address ?? "", n = (knocks.get(who) ?? 0) + 1;
      knocks.set(who, n);
      if (n > (o.knocks ?? 60)) return said("too often", 429);
      if (new URL(req.url).pathname === "/health") return said("ok", 200);
      const a = ask(req);
      if (a instanceof Response) return a;
      if (!(await mayHost(a, o))) return said("not a host here", 403);
      const l = lim(a.kind), name = `${a.kind}/${a.room}`, now = Date.now(), here = rooms.get(name), from = req.headers.get("x-test-from") ?? who, got = admit(l, here?.state, here?.seats ?? [], a.role, a.me, now, a.kind, from);
      if ("status" in got) return said(got.why, got.status);
      if (got.fresh && rooms.size >= (o.rooms ?? 1000)) return said("full", 503);
      const room: Here = here && !got.fresh ? here : { state: got.state, seats: [], timer: setTimeout(() => { for (const s of room.seats.splice(0)) s.close(GONE.over, "over"); if (rooms.get(name) === room) rooms.delete(name); }, l.life) };
      rooms.set(name, room);
      const meter = sit(l, a.role, a.me, now, got.old?.meter.total, got.n, from);
      if (srv.upgrade(req, { data: { kind: a.kind, name, meter } satisfies Data, headers: { "sec-websocket-protocol": "oc-share.1" } })) return;
      return said("a WebSocket belongs here", 426);
    },
    websocket: {
      maxPayloadLength: LIMITS.line.frame * 2, idleTimeout: 960, perMessageDeflate: false,
      open(ws: BunSocket) {
        const d = ws.data, room = rooms.get(d.name), rival = room?.seats.find((s) => s.meter.role === d.meter.role && (d.kind === "line" || d.meter.role === "host" || s.meter.me === d.meter.me || s.meter.n === d.meter.n));
        if (!room || (rival && rival.meter.me !== d.meter.me)) return ws.close(GONE.over, "taken");    // two came at the same moment
        if (rival) { room.seats.splice(room.seats.indexOf(rival), 1); rival.close(GONE.moved, "moved"); }
        const seat: Seat = { meter: d.meter, send: (m) => void ws.send(m), close: (c, w) => ws.close(c, w), keep: () => {} };
        d.seat = seat; room.seats.push(seat);
        greet(room.state, room.seats, seat, Date.now());
      },
      message(ws: BunSocket, frame: string | Uint8Array) {
        const room = rooms.get(ws.data.name), from = ws.data.seat;
        if (!from) return;
        if (hear(lim(ws.data.kind), room?.state, room?.seats ?? [], from, frame, Date.now(), ws.data.kind) === "end") { room!.state.over = true; for (const s of room!.seats.splice(0)) s.close(GONE.over, "over"); }
      },
      close(ws: BunSocket) {
        const room = rooms.get(ws.data.name), i = room && ws.data.seat ? room.seats.indexOf(ws.data.seat) : -1;
        if (!room || i < 0) return;
        room.seats.splice(i, 1);
        for (const s of room.seats) if (s.meter.role !== ws.data.meter.role) s.send(JSON.stringify({ t: "went", n: ws.data.meter.n }));
      },
    },
  });
  return { port: server.port, rooms: () => rooms.size, stop() { clearInterval(minute); for (const r of rooms.values()) clearTimeout(r.timer); server.stop(true); } };
}
if ((import.meta as { main?: boolean }).main) { const s = serve({ port: Number(process.argv[2] ?? 47911), HOST_KEYS: process.env.HOST_KEYS, life: Number(process.env.LIFE_MS) || undefined, knocks: Number(process.env.KNOCKS) || undefined }); process.stdout.write(`ws://127.0.0.1:${s.port}\n`); }
