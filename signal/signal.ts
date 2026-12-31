// Introduces two apps that share only a link, and carries sealed words for them where no direct line can be had. Several may knock at once, so that a stranger who found the link cannot stand in
// the friend's way, and a knock is so small that nobody can carry anything else in it. One file, two homes:
//   bun signal.ts [port]      on 127.0.0.1
//   npx wrangler dev          as a Worker with one Durable Object for each room
// It cannot read what it carries, and writes nothing down but when a room ends and whether it is over. README.md says how it is run, by us and by anybody for themselves.
//
// GET /meet/ROOM?as=host|guest  (WebSocket)  the door: one day, one host, up to eight who knock, two from one address. Frames of 200 bytes at most
//     guest to host: the server puts one byte in front, the number of the seat. host to guest: the first byte says to which seat
// GET /line/ROOM?as=host|guest  (WebSocket)  afterwards, for the two alone
//   from here: {"t":"room","peer":bool,"left":ms} {"t":"came","n":3} {"t":"went","n":3}      to here: "ping" ("pong" comes back), "end" (host only)
// GET /join/ and /a/FILE  only in Bun, and only with PAGE=…/site/pub: the page of the link. (Ours lies on another site)

export type Kind = "meet" | "line";
export type Role = "host" | "guest";
export type Limits = { life: number; frame: number; burst: number; each: number; bytesBurst: number; bytesEach: number; total: number };
const DAY = 24 * 3_600_000;
/** life in ms; frame, bytes and total in bytes; each: per second. All but life and frame count for each end, for as long as it is there. */
export const LIMITS: Record<Kind | "opens", Limits> = {
  // (a knock is two frames, 130 bytes, and is said again whenever the host has come back)
  meet: { life: DAY, frame: 200, burst: 20, each: 1, bytesBurst: 4 << 10, bytesEach: 200, total: 16 << 10 },
  // The host at the door answers everybody who stands there, all day long: as much as eight may ask. With the limits of one, two strangers who knock without a pause would throw it out
  opens: { life: DAY, frame: 200, burst: 200, each: 10, bytesBurst: 32 << 10, bytesEach: 2000, total: 4 << 20 },
  // (words alone: 300 messages are 180 kB)
  line: { life: 13 * 3_600_000, frame: 20 << 10, burst: 200, each: 20, bytesBurst: 2 << 20, bytesEach: 128 << 10, total: 64 << 20 },
};
/** life: shorter for a test, never longer */
const limits = (kind: Kind, role: Role, life?: number): Limits => { const l = LIMITS[kind === "meet" && role === "host" ? "opens" : kind]; return life ? { ...l, life: Math.min(life, l.life) } : l; };
/** Why a socket was closed */
export const GONE = { big: 4002, fast: 4003, over: 4004, moved: 4005, much: 4006, word: 4007, alone: 4008, taken: 4009 } as const;

/** alone: so long the line waits for its host */
export type State = { ends: number; over?: true; alone?: number };
/** A line whose host is gone: an app that was ended, a Mac that was put away. It goes after this time, long before its thirteen hours, and says of nobody that they ended it: a host that comes back opens it anew */
const ALONE = 2 * 3_600_000;
/** What is remembered of an end: it stays with its socket and goes with it. from: whence it comes, as nobody can read it (place, below) */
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
/** Every no of ours has this name on it: the apps believe no other one. Something else may stand under this address one day, or before it: a bot check, a proxy, the pages of the site */
const said = (why: string, status: number) => new Response(why, { status, headers: { "cache-control": "no-store", "x-share": "oc-share.1" } });
const hex = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join(""), sum = async (s: string) => hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)));
/** One home counts as one: with IPv6 it has 2^64 addresses. */
export function home(ip: string): string {
  const four = /(?:^|:)(\d+\.\d+\.\d+\.\d+)$/.exec(ip);
  if (four || !ip.includes(":")) return four?.[1] ?? ip;
  // ("2001:db8::7" is short for eight groups: the first four are the home, whether they are written or not)
  const [a = "", b] = ip.toLowerCase().split("%")[0]!.split("::"), left = a.split(":").filter(Boolean), right = (b ?? "").split(":").filter(Boolean);
  return [...left, ...(b === undefined ? [] : Array<string>(Math.max(0, 8 - left.length - right.length)).fill("0")), ...right].slice(0, 4).map((g) => parseInt(g, 16).toString(16)).join(":");
}
/** Whence somebody comes: enough to know two from one home, and no more. The name of the room is in it, that nobody writes down and nobody can guess: whoever finds this sum finds no address with it, and the same home is another sum in every room */
export const place = async (room: string, ip: string) => (await sum(`${room} ${home(ip)}`)).slice(0, 16);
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
  return a.role !== "host" || !s.HOST_KEYS || s.HOST_KEYS.split(",").includes(await sum(a.key ?? ""));
}
// ---- as a Worker

type WS = WebSocket & { serializeAttachment(v: unknown): void; deserializeAttachment(): unknown };
interface Ctx { storage: { get<T>(k: string): Promise<T | undefined>; put(k: string, v: unknown): Promise<void>; setAlarm(at: number): Promise<void>; deleteAll(): Promise<void> }; acceptWebSocket(ws: WS): void; getWebSockets(): WS[]; setWebSocketAutoResponse(p: unknown): void }
type Env = Settings & { ROOM: { idFromName(n: string): unknown; get(id: unknown): { fetch(r: Request): Promise<Response> } }; KNOCK?: { limit(o: { key: string }): Promise<{ success: boolean }> }; LIFE_MS?: string; ALONE_MS?: string };

/** One room. It sleeps while nobody speaks (WebSocket hibernation) and its sockets stay open; an alarm ends it. The pings with which the apps keep their lines alive (ShareLines.swift, frames of the protocol) are answered without it, and cost nothing. */
export class Room {
  private state?: State;
  constructor(private ctx: Ctx, private env: Env) {
    const Pair = (globalThis as unknown as { WebSocketRequestResponsePair: new (a: string, b: string) => unknown }).WebSocketRequestResponsePair;
    ctx.setWebSocketAutoResponse(new Pair("ping", "pong"));                                          // without waking it
  }
  private seat(ws: WS): Seat {
    const meter = ws.deserializeAttachment() as Meter;
    return { meter, send: (m) => { try { ws.send(m as ArrayBuffer); } catch { /* it is closing */ } }, close: (c, w) => { try { ws.close(c, w); } catch { /* closed */ } }, keep: () => ws.serializeAttachment(meter) };
  }
  private seats(but?: WS) { return this.ctx.getWebSockets().filter((w) => w !== but && w.readyState === 1).map((w) => this.seat(w)); }
  async fetch(req: Request): Promise<Response> {
    const a = ask(req);
    if (a instanceof Response) return a;
    // (first what lets others in between, then what must not)
    const from = await place(a.room, req.headers.get("cf-connecting-ip") ?? ""), l = limits(a.kind, a.role, Number(this.env.LIFE_MS));
    this.state ??= await this.ctx.storage.get<State>("state");
    const now = Date.now(), seats = this.seats(), got = admit(l, this.state, seats, a.role, a.me, now, a.kind, from);
    if ("status" in got) return said(got.why, got.status);
    if (got.fresh) { this.state = got.state; await this.ctx.storage.put("state", got.state); await this.ctx.storage.setAlarm(got.state.ends); }
    else if (a.role === "host" && got.state.alone) { const { alone: _, ...s } = got.state; this.state = s; await this.ctx.storage.put("state", s); await this.ctx.storage.setAlarm(s.ends); }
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
    const from = this.seat(ws), { kind } = ws.deserializeAttachment() as { kind: Kind };
    if (hear(limits(kind, from.meter.role), this.state, [from, ...this.seats(ws)], from, frame, Date.now(), kind) === "end") {
      await this.ctx.storage.put("state", (this.state = { ...this.state!, over: true }));
      for (const s of this.seats()) s.close(GONE.over, "over");
    }
  }
  async webSocketClose(ws: WS, code: number) {
    try { ws.close(code === 1005 || code === 1006 ? 1000 : code); } catch { /* closed on both sides */ }
    const { role, n, kind } = ws.deserializeAttachment() as Meter & { kind: Kind }, left = this.seats(ws);
    if (left.some((s) => s.meter.role === role && s.meter.n === n)) return;
    for (const s of left) if (s.meter.role !== role) s.send(JSON.stringify({ t: "went", n }));
    if (kind !== "line" || role !== "host") return;
    const s = (this.state ??= await this.ctx.storage.get<State>("state"));
    if (!s || s.over || this.seats(ws).some((x) => x.meter.role === "host")) return;
    s.alone = Math.min(s.ends, Date.now() + Math.min(Number(this.env.ALONE_MS) || ALONE, ALONE)); await this.ctx.storage.put("state", s); await this.ctx.storage.setAlarm(s.alone);
  }
  webSocketError(ws: WS) { return this.webSocketClose(ws, 1006); }
  async alarm() {
    const s = (this.state ??= await this.ctx.storage.get<State>("state")), isLate = !s || s.ends <= Date.now();
    this.state = undefined; for (const x of this.seats()) x.close(isLate ? GONE.over : GONE.alone, isLate ? "over" : "nobody waits here"); await this.ctx.storage.deleteAll();
  }
}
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

type Bunnish = { serve(o: object): { port: number; stop(now: boolean): void; upgrade(r: Request, o: object): boolean; requestIP(r: Request): { address: string } | null }; file(p: string): Blob & { exists(): Promise<boolean> } };
const BUN = (globalThis as unknown as { Bun?: Bunnish }).Bun;
type Data = { kind: Kind; name: string; meter: Meter; seat?: Seat };
type BunSocket = { data: Data; send(m: string | ArrayBuffer | Uint8Array): number; close(c: number, w: string): void };
type Here = { state: State; seats: Seat[]; timer: ReturnType<typeof setTimeout>; alone?: ReturnType<typeof setTimeout> };
const TYPES: Record<string, string> = { html: "text/html; charset=utf-8", js: "text/javascript; charset=utf-8", css: "text/css; charset=utf-8", webp: "image/webp", png: "image/png", jpg: "image/jpeg", woff2: "font/woff2" };
/** The page of the link out of site/pub, for who runs this for themselves: /join/, its script, and what it takes from /a/. One plain name in one of two folders: from here no way leads to another file, and there is no list of them */
async function page(dir: string, path: string): Promise<Response> {
  const name = path === "/join/" ? "/join/index.html" : /^\/(?:join|a)\/[a-z0-9-]+\.[a-z0-9]+$/.test(path) ? path : "", type = TYPES[name.split(".").at(-1)!], file = BUN!.file(dir + name);
  if (!type || !(await file.exists())) return said("no such thing", 404);
  return new Response(file, { headers: { "content-type": type, "cache-control": "no-cache", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer", "x-frame-options": "DENY" } });
}
/** page: the folder site/pub, or nothing is handed out. from: the header in which whoever stands in front of this says whence somebody comes ("x-forwarded-for" behind `tailscale serve`): without it no header is believed */
export function serve(o: Settings & { port?: number; life?: number; alone?: number; rooms?: number; knocks?: number; page?: string; from?: string } = {}) {
  const rooms = new Map<string, Here>(), knocks = new Map<string, number>();
  const minute = setInterval(() => knocks.clear(), 60_000);
  const server = BUN!.serve({
    hostname: "127.0.0.1", port: o.port ?? 0,
    async fetch(req: Request, srv: ReturnType<Bunnish["serve"]>) {
      const path = new URL(req.url).pathname;
      if (o.page && /^\/(join|a)\//.test(path) && (req.method === "GET" || req.method === "HEAD")) return page(o.page, path);
      // (the last one in that header is what the one in front has written; what stands before it anybody may have said)
      const who = home((o.from && req.headers.get(o.from)?.split(",").at(-1)?.trim()) || (srv.requestIP(req)?.address ?? "")), n = (knocks.get(who) ?? 0) + 1;
      knocks.set(who, n);
      if (n > (o.knocks ?? 60)) return said("too often", 429);
      if (path === "/health") return said("ok", 200);
      const a = ask(req);
      if (a instanceof Response) return a;
      if (!(await mayHost(a, o))) return said("not a host here", 403);
      const from = await place(a.room, who), l = limits(a.kind, a.role, o.life), name = `${a.kind}/${a.room}`, now = Date.now(), here = rooms.get(name), got = admit(l, here?.state, here?.seats ?? [], a.role, a.me, now, a.kind, from);
      if ("status" in got) return said(got.why, got.status);
      // (a room lives for a day, also when everybody has left it: where there is no place for another one, one in which nobody is gives way)
      if (got.fresh && rooms.size >= (o.rooms ?? 1000)) { const e = [...rooms].find(([, r]) => !r.seats.length); if (!e) return said("full", 503); clearTimeout(e[1].timer); rooms.delete(e[0]); }
      const room: Here = here && !got.fresh ? here : { state: got.state, seats: [], timer: setTimeout(() => { for (const s of room.seats.splice(0)) s.close(GONE.over, "over"); if (rooms.get(name) === room) rooms.delete(name); }, l.life) };
      rooms.set(name, room);
      const meter = sit(l, a.role, a.me, now, got.old?.meter.total, got.n, from);
      if (srv.upgrade(req, { data: { kind: a.kind, name, meter } satisfies Data, headers: { "sec-websocket-protocol": "oc-share.1" } })) return;
      return said("a WebSocket belongs here", 426);
    },
    websocket: {
      // (the apps send a ping every 25 seconds. Who says nothing for two minutes is gone, and nobody told us: a Mac that sleeps)
      maxPayloadLength: LIMITS.line.frame * 2, idleTimeout: 120, perMessageDeflate: false,
      open(ws: BunSocket) {
        const d = ws.data, room = rooms.get(d.name), rival = room?.seats.find((s) => s.meter.role === d.meter.role && (d.kind === "line" || d.meter.role === "host" || s.meter.me === d.meter.me || s.meter.n === d.meter.n));
        if (!room || (rival && rival.meter.me !== d.meter.me)) return ws.close(GONE.taken, "taken");   // two came at the same moment (over would say that it is closed for good)
        if (rival) { room.seats.splice(room.seats.indexOf(rival), 1); rival.close(GONE.moved, "moved"); }
        const seat: Seat = { meter: d.meter, send: (m) => void ws.send(m), close: (c, w) => ws.close(c, w), keep: () => {} };
        d.seat = seat; room.seats.push(seat);
        if (d.meter.role === "host") clearTimeout(room.alone);
        greet(room.state, room.seats, seat, Date.now());
      },
      message(ws: BunSocket, frame: string | Uint8Array) {
        const room = rooms.get(ws.data.name), from = ws.data.seat;
        if (!from) return;
        if (hear(limits(ws.data.kind, from.meter.role), room?.state, room?.seats ?? [], from, frame, Date.now(), ws.data.kind) === "end") { room!.state.over = true; for (const s of room!.seats.splice(0)) s.close(GONE.over, "over"); }
      },
      close(ws: BunSocket) {
        const room = rooms.get(ws.data.name), i = room && ws.data.seat ? room.seats.indexOf(ws.data.seat) : -1;
        if (!room || i < 0) return;
        room.seats.splice(i, 1);
        for (const s of room.seats) if (s.meter.role !== ws.data.meter.role) s.send(JSON.stringify({ t: "went", n: ws.data.meter.n }));
        if (ws.data.kind === "line" && ws.data.meter.role === "host" && !room.state.over) { clearTimeout(room.alone); room.alone = setTimeout(() => { if (rooms.get(ws.data.name) !== room) return; clearTimeout(room.timer); rooms.delete(ws.data.name); for (const s of room.seats.splice(0)) s.close(GONE.alone, "nobody waits here"); }, Math.min(o.alone || ALONE, ALONE)); }
      },
    },
  });
  return { port: server.port, rooms: () => rooms.size, stop() { clearInterval(minute); for (const r of rooms.values()) { clearTimeout(r.timer); clearTimeout(r.alone); } server.stop(true); } };
}
if ((import.meta as { main?: boolean }).main) { const e = process.env, s = serve({ port: Number(process.argv[2] ?? 47911), HOST_KEYS: e.HOST_KEYS, page: e.PAGE, from: e.FROM, life: Number(e.LIFE_MS) || undefined, alone: Number(e.ALONE_MS) || undefined, knocks: Number(e.KNOCKS) || undefined }); process.stdout.write(`ws://127.0.0.1:${s.port}\n`); }
