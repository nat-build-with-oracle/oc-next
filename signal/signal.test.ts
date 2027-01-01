// The same checks for both homes:  bun test   and   HOME_=worker bun test   (the second needs wrangler; nothing is put on the internet)
import { afterAll, beforeAll, expect, test } from "bun:test";
import { connect } from "node:net";
import { cpSync, existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { LIMITS, admit, home, place, serve } from "./signal.ts";

const WORKER = process.env.HOME_ === "worker", DIR = import.meta.dir, KEY = "a-host-key-for-the-test", KEYSUM = new Bun.CryptoHasher("sha256").update(KEY).digest("hex");
type Home = { port: number; out: () => string; stop: () => void };
async function starts(port: number, vars: Record<string, string>, main = "signal.ts"): Promise<Home> {
  let said = "";
  const p = Bun.spawn(WORKER
    ? ["wrangler", "dev", main, "--local", "--ip", "127.0.0.1", "--port", String(port), "--inspector-port", String(free()), "--show-interactive-dev-session=false", "--log-level", "error", "--persist-to", `${DIR}/.wrangler/${port}`, ...Object.entries(vars).flatMap(([k, v]) => ["--var", `${k}:${v}`])]
    : ["bun", "signal.ts", String(port)], { cwd: DIR, env: { ...process.env, ...vars, WRANGLER_SEND_METRICS: "false", CLOUDFLARE_API_TOKEN: "", WRANGLER_LOG_PATH: `${DIR}/.wrangler/logs` }, stdout: "pipe", stderr: "pipe" });
  for (const s of [p.stdout, p.stderr]) void (async () => { for await (const c of s) said += new TextDecoder().decode(c); })();
  for (let i = 0; ; i++) { try { if ((await fetch(`http://127.0.0.1:${port}/health`, { signal: AbortSignal.timeout(2000) })).ok) break; } catch { /* not yet */ } if (i > 200) throw new Error(`no server: ${said}`); await Bun.sleep(250); }
  return { port, out: () => said, stop: () => p.kill() };
}
// (ports that nobody has now: another run may be going on beside this one)
const free = () => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p; };
// wide: the one in which the tests say whence they come. closed: with keys for hosts, as it is by itself. short: a room lives four seconds
// the page of the link waits in site/wait until the public server is open (site/wait/README.md): laid over what is published, as it will be then
const SITE = join(DIR, "../site"), PAGE = (() => { const d = mkdtempSync(join(tmpdir(), "oc-page-")); for (const f of ["pub", "wait"]) if (existsSync(join(SITE, f))) cpSync(join(SITE, f), d, { recursive: true }); return d; })();
let wide: Home, short: Home, closed: Home;
beforeAll(async () => { [wide, short, closed] = await Promise.all([starts(free(), { KNOCKS: "1000", FROM: "x-test-from" }, "sleeps.ts"), starts(free(), { LIFE_MS: "4000", ALONE_MS: "1500", KNOCKS: "1000" }), starts(free(), { HOST_KEYS: KEYSUM, PAGE })]); }, 60_000);
afterAll(() => { for (const h of [wide, short, closed]) h?.stop(); });

const rnd = (n = 16) => [...crypto.getRandomValues(new Uint8Array(n))].map((b) => b.toString(16).padStart(2, "0")).join("");
/** whence a test says it comes. (As a Worker by the header that Cloudflare writes; there is none here, and it goes through as it is) */
const whence = (from?: string): Record<string, string> => from === undefined ? {} : { [WORKER ? "cf-connecting-ip" : "x-test-from"]: from };
/** An end, with everything it heard. */
async function end(h: Home, path: string, o: { me?: string; from?: string; more?: string[] } = {}) {
  const me = o.me ?? rnd(), ws = new WebSocket(`ws://127.0.0.1:${h.port}${path}`, { protocols: ["oc-share.1", `me.${me}`, ...(o.more ?? [])], headers: whence(o.from) } as never) as WebSocket & { ping(): void }, got: (string | Uint8Array)[] = [], wake = new Set<() => void>();
  let code: number | undefined; const ring = () => { for (const w of [...wake]) w(); };
  ws.binaryType = "arraybuffer";
  ws.onmessage = (e) => { got.push(typeof e.data === "string" ? e.data : new Uint8Array(e.data as ArrayBuffer)); ring(); };
  ws.onclose = (e) => { code = e.code; ring(); };
  const until = <T>(f: () => T | undefined, ms = 8000) => new Promise<T>((ok, no) => { const t = setTimeout(() => { wake.delete(look); no(new Error(`waited in vain; heard ${JSON.stringify(got.map((g) => typeof g === "string" ? g : g.length))} code ${code}`)); }, ms), look = () => { const v = f(); if (v !== undefined) { clearTimeout(t); wake.delete(look); ok(v); } }; wake.add(look); look(); });
  await new Promise<void>((ok, no) => { ws.onopen = () => ok(); ws.onerror = () => no(new Error("refused")); });
  const next = (f: (m: string | Uint8Array) => boolean) => until(() => { const i = got.findIndex(f); return i < 0 ? undefined : got.splice(i, 1)[0]!; });
  return { ws, me, got, next, text: (t: string) => next((m) => typeof m === "string" && m !== "pong" && JSON.parse(m).t === t).then((m) => JSON.parse(m as string)), bytes: () => next((m) => typeof m !== "string").then((m) => [...m as Uint8Array]), code: () => until(() => code), frames: () => got.filter((m) => typeof m !== "string").length };
}
/** The answer to an upgrade in HTTP: a WebSocket client does not show it. */
const knock = (h: Home, path: string, head: Record<string, string> = {}, words = `oc-share.1, me.${rnd()}`) => new Promise<{ status: number; why: string }>((ok, no) => {
  let s = ""; const c = connect(h.port, "127.0.0.1", () => c.write(`GET ${path} HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: websocket\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: ${btoa("0123456789abcdef")}\r\nSec-WebSocket-Protocol: ${words}\r\n${Object.entries(head).map(([k, v]) => `${k}: ${v}\r\n`).join("")}\r\n`));
  c.on("data", (d) => { s += d; if (s.includes("\r\n\r\n")) setTimeout(() => { c.destroy(); ok({ status: Number(s.split(" ")[1]), why: s.split("\r\n\r\n")[1] ?? "" }); }, 60); }); c.on("error", no);
});
const bytes = (n: number) => crypto.getRandomValues(new Uint8Array(n));

test("a stranger who found the link knocks first, and does not stand in the friend's way", async () => {
  const room = rnd(), path = `/meet/${room}`;
  expect(await knock(wide, `${path}?as=guest`)).toMatchObject({ status: 404 });                // nobody opened it yet
  const h = await end(wide, `${path}?as=host`, { from: "mac" }), r = await h.text("room");
  expect(r.peer).toBe(false); expect(r.left).toBeGreaterThan(23 * 3_600_000); expect(r.left).toBeLessThanOrEqual(24 * 3_600_000);
  const s = await end(wide, `${path}?as=guest`, { from: "stranger" }); expect((await s.text("room")).peer).toBe(true); expect((await h.text("came")).n).toBe(1);
  const f = await end(wide, `${path}?as=guest`, { from: "friend" }); expect((await h.text("came")).n).toBe(2);
  s.ws.send(new Uint8Array([1, 7])); expect(await h.bytes()).toEqual([1, 1, 7]);
  f.ws.send(new Uint8Array([1, 9])); expect(await h.bytes()).toEqual([2, 1, 9]);
  h.ws.send(new Uint8Array([2, 4, 4])); expect(await f.bytes()).toEqual([4, 4]);
  h.ws.send(new Uint8Array([6, 4, 4])); h.ws.send(new Uint8Array([])); h.ws.send(new Uint8Array([2]));  // to nobody, to nobody, and nothing at all: no harm
  expect(await f.bytes()).toEqual([]);
  expect(s.frames()).toBe(0); expect(s.got.filter((m) => String(m).includes("came"))).toEqual([]);        // the stranger hears nothing of it, and not that somebody else is there
  s.ws.close(); expect((await h.text("went")).n).toBe(1);
  // the host ends the introduction: the link is used up, for everybody
  h.ws.send("end"); expect(await f.code()).toBe(4004); expect(await h.code()).toBe(4004);
  for (const as of ["guest", "host"]) expect((await knock(wide, `${path}?as=${as}`)).status).toBe(410);
}, 20_000);

test("the two have a room for themselves, and what is said goes across as it is", async () => {
  const path = `/line/${rnd()}`; expect((await knock(wide, `${path}?as=guest`)).status).toBe(404);
  const x = await end(wide, `${path}?as=host`, { from: "a" }), y = await end(wide, `${path}?as=guest`, { from: "b" }); expect((await x.text("room")).left).toBeGreaterThan(12.9 * 3_600_000); expect((await x.text("came")).n).toBe(1);
  for (const as of ["guest", "host"]) expect((await knock(wide, `${path}?as=${as}`, whence("c"))).status).toBe(409);
  await expect(end(wide, `${path}?as=guest`, { from: "c" })).rejects.toThrow("refused");
  const one = bytes(16_384); x.ws.send(one); expect(await y.bytes()).toEqual([...one]); y.ws.send(new Uint8Array([5])); expect(await x.bytes()).toEqual([5]);
  // the same device comes again, from somewhere else: the old place gives way, and nobody has left
  const again = await end(wide, `${path}?as=guest`, { from: "elsewhere", me: y.me }); expect(await y.code()).toBe(4005); expect((await again.text("room")).peer).toBe(true); await x.text("came");
  x.ws.send(new Uint8Array([6])); expect(await again.bytes()).toEqual([6]); await Bun.sleep(150); expect(x.got.filter((m) => String(m).includes("went"))).toEqual([]);
  again.ws.close(); await x.text("went"); x.ws.send("end"); expect(await x.code()).toBe(4004); expect((await knock(wide, `${path}?as=guest`)).status).toBe(410);
}, 20_000);

test("two from one home, eight in all, and a seat that is free is given again", async () => {
  const path = `/meet/${rnd()}`, h = await end(wide, `${path}?as=host`, { from: "mac" });
  const a = await end(wide, `${path}?as=guest`, { from: "2001:db8:1:2::1" }); await end(wide, `${path}?as=guest`, { from: "2001:db8:1:2:ffff::9" });
  expect(await knock(wide, `${path}?as=guest`, whence("2001:db8:1:2:3:4:5:6"))).toMatchObject({ status: 409, why: "too many stand there" });
  for (const w of ["y", "y", "z", "z", "v", "v"]) await end(wide, `${path}?as=guest`, { from: w });
  expect((await knock(wide, `${path}?as=guest`, whence("u"))).status).toBe(409);
  a.ws.close(); await h.text("went"); await end(wide, `${path}?as=guest`, { from: "u" }); await Bun.sleep(80);
  expect(h.got.filter((m) => String(m).includes("came")).map((m) => JSON.parse(m as string).n)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 1]);
}, 20_000);

test("where nobody stands in front of it no header says whence somebody comes, and an address is not kept", async () => {
  // (a Worker always has Cloudflare in front)
  if (!WORKER) {
    const path = `/meet/${rnd()}`, own = await end(short, `${path}?as=host`); for (const from of ["a", "b"]) await end(short, `${path}?as=guest`, { from });
    expect((await knock(short, `${path}?as=guest`, { "x-test-from": "c", "x-forwarded-for": "9.9.9.9" })).status).toBe(409); own.ws.send("end");
    // behind `tailscale serve` the last one in the header counts, and not what somebody has put before it
    const s = serve({ from: "x-forwarded-for", knocks: 1000 }), at = { port: s.port, out: () => "", stop: s.stop }, p = `/meet/${rnd()}`; await end(at, `${p}?as=host`);
    const said = [];
    for (const f of ["100.64.0.7", "8.8.8.8, 100.64.0.7", "9.9.9.9,100.64.0.7", "100.64.0.7, 100.64.0.8"]) { const ws = new WebSocket(`ws://127.0.0.1:${s.port}${p}?as=guest`, { protocols: ["oc-share.1", `me.${rnd()}`], headers: { "x-forwarded-for": f } } as never); said.push(await new Promise((ok) => { ws.onopen = () => ok("in"); ws.onerror = () => ok("no"); })); }
    expect(said).toEqual(["in", "in", "no", "in"]); s.stop();
  }
  expect(["2001:db8::1", "2001:db8::a:b:c:d", "2001:DB8:0:0:1::"].map(home)).toEqual(["2001:db8:0:0", "2001:db8:0:0", "2001:db8:0:0"]);
  expect(["2001:db8:1:2:3:4:5:6", "fe80::1%en0", "::ffff:203.0.113.7", "203.0.113.7", "::1", ""].map(home)).toEqual(["2001:db8:1:2", "fe80:0:0:0", "203.0.113.7", "203.0.113.7", "0:0:0:0", ""]);
  const [a, b, c, d] = await Promise.all([place("aa", "203.0.113.7"), place("aa", "203.0.113.7"), place("bb", "203.0.113.7"), place("aa", "203.0.113.8")]);
  expect(a).toBe(b); expect(new Set([a, c, d]).size).toBe(3); expect(a).toMatch(/^[0-9a-f]{16}$/);
  expect(readFileSync(`${DIR}/signal.ts`, "utf8").match(/x-test-from/g)).toBe(null);
}, 20_000);

test("of ten that come at the same moment one opens a room, one has the line, and two stand at the door", async () => {
  for (const [kind, as, n] of [["meet", "host", 1], ["line", "host", 1], ["line", "guest", 1], ["meet", "guest", 2]] as const) {
    const p = `/${kind}/${rnd()}`; if (as === "guest") await end(wide, `${p}?as=host`);
    const all = (await Promise.allSettled(Array.from({ length: 10 }, () => end(wide, `${p}?as=${as}`, { from: "one" })))).flatMap((r) => r.status === "fulfilled" ? [r.value] : []);
    await Bun.sleep(400); expect(all.filter((e) => e.ws.readyState === WebSocket.OPEN).length).toBe(n);
  }
}, 20_000);

test("wrong questions end at the door", async () => {
  const ok = `/meet/${rnd()}?as=host`;
  expect((await knock(wide, ok, { Origin: "https://a.example" })).status).toBe(403);
  expect((await knock(wide, ok, {}, "oc-share.1")).status).toBe(400); expect((await knock(wide, ok, {}, `oc-share.9, me.${rnd()}`)).status).toBe(400);
  for (const p of ["/meet/short?as=host", `/meet/${rnd()}`, `/meet/${rnd()}?as=boss`, `/other/${rnd()}?as=host`, "/", "/join/"]) expect((await knock(wide, p)).status).toBe(404);
  const no = await fetch(`http://127.0.0.1:${wide.port}${ok}`); expect(no.status).toBe(426); expect(no.headers.get("x-share")).toBe("oc-share.1");
}, 20_000);

test("only who has a host's key opens rooms where keys are asked for; a friend needs none", async () => {
  const p = `/meet/${rnd()}`;
  expect((await knock(closed, `${p}?as=host`)).status).toBe(403); expect((await knock(closed, `${p}?as=host`, {}, `oc-share.1, me.${rnd()}, key.wrong`)).status).toBe(403);
  const h = await end(closed, `${p}?as=host`, { more: [`key.${KEY}`] }); await end(closed, `${p}?as=guest`); await h.text("came");
}, 20_000);

test("a frame that is too big, too many frames, too many bytes, and words that are not ours close the socket", async () => {
  const both = async (kind = "meet") => { const p = `/${kind}/${rnd()}`; const h = await end(wide, `${p}?as=host`), g = await end(wide, `${p}?as=guest`); await h.text("came"); return { h, g }; };
  { const { h, g } = await both(); g.ws.send(bytes(200)); expect((await h.bytes()).length).toBe(201); g.ws.send(bytes(201)); expect(await g.code()).toBe(4002); await h.text("went"); expect(h.frames()).toBe(0); }                        // nothing but a knock fits through the door
  { const { h, g } = await both(); for (let i = 0; i < 60; i++) g.ws.send(new Uint8Array([i])); expect(await g.code()).toBe(4003); await h.text("went"); expect(h.frames()).toBeGreaterThanOrEqual(LIMITS.meet.burst); expect(h.frames()).toBeLessThan(LIMITS.meet.burst + 8); }
  { const { h, g } = await both("line"); h.ws.send(bytes(LIMITS.line.frame)); expect((await g.bytes()).length).toBe(LIMITS.line.frame); h.ws.send("ping"); await h.next((m) => m === "pong"); h.ws.send(bytes(LIMITS.line.frame + 1)); expect(await h.code()).toBe(4002); await g.text("went"); }
  { const { h } = await both("line"); for (let i = 0; i < 160; i++) h.ws.send(bytes(16 << 10)); expect(await h.code()).toBe(4003); }                                   // two and a half megabytes at once
  { const { g } = await both(); g.ws.send("end"); expect(await g.code()).toBe(4007); }                        // a guest cannot end it
  { const { h, g } = await both(); h.ws.send('{"t":"came"}'); expect(await h.code()).toBe(4007); await g.text("went"); expect(g.got.filter((m) => String(m).includes("came"))).toEqual([]); }   // nor does anybody speak for the server
}, 40_000);

test("a whole day at the door: the host answers everybody, and nobody who knocks can wear it out", async () => {
  const path = `/meet/${rnd()}`, h = await end(wide, `${path}?as=host`, { from: "mac" }); let heard = 0;
  h.ws.addEventListener("message", (e) => { if (typeof e.data === "string") return; heard++; const seat = new Uint8Array(e.data as ArrayBuffer)[0]!, a = new Uint8Array(34); a[0] = seat; h.ws.send(a); });
  // eight strangers, each as fast as it is let
  const eight = await Promise.all(Array.from({ length: 8 }, (_, i) => end(wide, `${path}?as=guest`, { from: `s${i >> 1}` })));
  for (const e of eight) for (let i = 0; i < 19; i++) e.ws.send(bytes(81));
  for (let i = 0; i < 4; i++) { await Bun.sleep(1050); for (const e of eight) e.ws.send(bytes(81)); }
  await Bun.sleep(300); expect(heard).toBe(8 * 23); expect(h.ws.readyState).toBe(WebSocket.OPEN); expect(eight.map((e) => e.frames())).toEqual(Array(8).fill(23));
  // by the sums alone: a friend's telephone that comes back every minute of the day, and the host's answer each time
  const day = 24 * 60; expect(day * (34 + 20)).toBeLessThan(LIMITS.opens.total); expect(8 * LIMITS.meet.burst).toBeLessThanOrEqual(LIMITS.opens.burst); expect(8 * LIMITS.meet.each).toBeLessThanOrEqual(LIMITS.opens.each); expect(LIMITS.meet.total / 130).toBeGreaterThan(100);
}, 30_000);

test("while only pings come nothing is woken, and the lines stay", async () => {
  const p = `/line/${rnd()}`, h = await end(wide, `${p}?as=host`), g = await end(wide, `${p}?as=guest`); await h.text("came");
  const count = async () => WORKER ? (await (await fetch(`http://127.0.0.1:${wide.port}/built`)).text()).split(" ").map(Number) : [0, 0], before = await count();
  for (let i = 0; i < 13; i++) { h.ws.ping(); g.ws.ping(); await Bun.sleep(1000); }
  const quiet = await count(); h.ws.send(new Uint8Array([7])); expect(await g.bytes()).toEqual([7]);
  // (built once more for that one frame: it had been put away in the meantime)
  expect(quiet).toEqual(before); if (WORKER) expect(await count()).toEqual([before[0]! + 1, before[1]! + 1]);
}, 30_000);

test("a room ends when its time is over, and nothing of it is left", async () => {
  expect(LIMITS.meet.life).toBe(24 * 3_600_000); expect(LIMITS.line.life).toBe(13 * 3_600_000);
  const p = `/meet/${rnd()}`, h = await end(short, `${p}?as=host`), t = performance.now(), left = (await h.text("room")).left, g = await end(short, `${p}?as=guest`);
  expect(left).toBeLessThanOrEqual(4000);
  expect(await h.code()).toBe(4004); expect(await g.code()).toBe(4004); expect(Math.abs(performance.now() - t - 4000)).toBeLessThan(1500);
  expect((await knock(short, `${p}?as=guest`)).status).toBe(404);
  // by the clock alone, without waiting a day
  const s = { ends: 86_400_000 }; expect(admit(LIMITS.meet, s, [], "guest", "a", 86_399_999)).toMatchObject({ state: s }); expect(admit(LIMITS.meet, s, [], "guest", "a", 86_400_000)).toMatchObject({ status: 404 });
  // where a thousand rooms are open, one in which nobody is gives way
  if (!WORKER) { const s = serve({ rooms: 2, knocks: 1000 }), at = { port: s.port, out: () => "", stop: s.stop }, a = await end(at, `/meet/${rnd()}?as=host`), b = await end(at, `/meet/${rnd()}?as=host`); expect((await knock(at, `/meet/${rnd()}?as=host`)).status).toBe(503); a.ws.close(); await a.code(); await end(at, `/meet/${rnd()}?as=host`); expect(s.rooms()).toBe(2); expect(b.ws.readyState).toBe(WebSocket.OPEN); s.stop(); }
}, 20_000);

test("a line whose host is gone does not live on, and is nobody's end; one whose host comes back does", async () => {
  const p = `/line/${rnd()}`, h = await end(short, `${p}?as=host`), g = await end(short, `${p}?as=guest`); h.ws.close(); await g.text("went"); await Bun.sleep(500);
  const again = await end(short, `${p}?as=host`, { me: h.me }); await g.text("came"); await Bun.sleep(1500); again.ws.send(new Uint8Array([7])); expect(await g.bytes()).toEqual([7]);      // back in time: it stays
  const q = `/line/${rnd()}`, x = await end(short, `${q}?as=host`), y = await end(short, `${q}?as=guest`), t = performance.now(); x.ws.close();
  expect(await y.code()).toBe(4008); expect(performance.now() - t).toBeLessThan(3500); expect((await knock(short, `${q}?as=guest`)).status).toBe(404);
  const back = await end(short, `${q}?as=host`, { me: x.me }); expect((await back.text("room")).peer).toBe(false); back.ws.close();                                            // it was put away and comes back after all: a room again
}, 20_000);

test("the page of the link: from one's own server in Bun, and nothing else out of that folder", async () => {
  const at = (p: string, o: RequestInit = {}) => fetch(`http://127.0.0.1:${closed.port}${p}`, { redirect: "manual", ...o }), raw = (p: string) => knock(closed, p).then((r) => r.status);
  if (WORKER) { for (const p of ["/join/", "/join/join.js", "/a/site.css"]) expect((await at(p)).status).toBe(404); return; }
  const r = await at("/join/"), t = await r.text(); expect(r.status).toBe(200); expect(r.headers.get("content-type")).toContain("text/html"); expect(t).toContain("<title>");
  // (everything that page and its styles ask for from here is there)
  const css = await (await at("/a/fonts.css")).text(), names = new Set([...t.matchAll(/(?:src|href)="(\.\.\/a\/[^"?#]+|join\.js)/g)].map((m) => m[1]!.replace("..", "").replace(/^join\.js/, "/join/join.js")).concat([...css.matchAll(/url\(["']?([^"')?]+)/g)].map((m) => `/a/${m[1]}`)));
  expect(names.size).toBeGreaterThan(5); for (const n of names) { const a = await at(n); expect([n, a.status]).toEqual([n, 200]); expect(a.headers.get("x-content-type-options")).toBe("nosniff"); }
  for (const p of ["/", "/index.html", "/join", "/join/index", "/a/", "/a", "/a/..", "/a/../CNAME", "/a/%2e%2e/CNAME", "/a/..%2fCNAME", "/a/%2e%2e%2fCNAME", "/a//etc/passwd", "/CNAME", "/.nojekyll", "/a/.hidden", "/a/nothing.png", "/a/site.css.map", "/th/", "/th/index.html", "/join/../../../signal/signal.ts", "/a/start.mp4"]) expect([p, await raw(p)]).toEqual([p, 404]);
  expect((await at("/join/", { method: "POST" })).status).toBe(404); expect((await at("/join/", { method: "HEAD" })).status).toBe(200);
  expect((await fetch(`http://127.0.0.1:${wide.port}/join/`)).status).toBe(404);                              // (one that was not told of a page has none)
}, 20_000);

test("too many knocks from one address, and at last: nothing was logged", async () => {
  // (all at once: on a busy computer ninety, one after the other, take longer than the minute in which they are counted)
  const seen = await Promise.all(Array.from({ length: 90 }, () => fetch(`http://127.0.0.1:${closed.port}/meet/${rnd()}?as=guest`).then((r) => r.status))); expect(seen).toContain(429); expect(seen.filter((x) => x !== 429 && x !== 426)).toEqual([]);
  const src = readFileSync(`${DIR}/signal.ts`, "utf8"); expect(src).not.toMatch(/console\.|writeFile|appendFile/);
  for (const h of [wide, short, closed]) { const o = h.out(); if (WORKER) expect(o).not.toMatch(/[0-9a-f]{32}|friend/); else expect(o).toBe(`ws://127.0.0.1:${h.port}\n`); }
}, 40_000);
