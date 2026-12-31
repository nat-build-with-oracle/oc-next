// The same checks for both homes:  bun test   and   HOME_=worker bun test   (the second needs wrangler; nothing is put on the internet)
import { afterAll, beforeAll, expect, test } from "bun:test";
import { connect } from "node:net";
import { readFileSync } from "node:fs";
import { LIMITS, admit } from "./signal.ts";

const WORKER = process.env.HOME_ === "worker", DIR = import.meta.dir, KEY = "a-host-key-for-the-test", KEYSUM = new Bun.CryptoHasher("sha256").update(KEY).digest("hex");
type Home = { port: number; out: () => string; stop: () => void };
async function home(port: number, vars: Record<string, string>): Promise<Home> {
  let said = "";
  const p = Bun.spawn(WORKER
    ? ["wrangler", "dev", "--local", "--ip", "127.0.0.1", "--port", String(port), "--inspector-port", String(free()), "--show-interactive-dev-session=false", "--log-level", "error", "--persist-to", `${DIR}/.wrangler/${port}`, ...Object.entries(vars).flatMap(([k, v]) => ["--var", `${k}:${v}`])]
    : ["bun", "signal.ts", String(port)], { cwd: DIR, env: { ...process.env, ...vars, WRANGLER_SEND_METRICS: "false", CLOUDFLARE_API_TOKEN: "", WRANGLER_LOG_PATH: `${DIR}/.wrangler/logs` }, stdout: "pipe", stderr: "pipe" });
  for (const s of [p.stdout, p.stderr]) void (async () => { for await (const c of s) said += new TextDecoder().decode(c); })();
  for (let i = 0; ; i++) { try { if ((await fetch(`http://127.0.0.1:${port}/health`, { signal: AbortSignal.timeout(2000) })).ok) break; } catch { /* not yet */ } if (i > 200) throw new Error(`no server: ${said}`); await Bun.sleep(250); }
  return { port, out: () => said, stop: () => p.kill() };
}
// (ports that nobody has now: another run may be going on beside this one)
const free = () => { const s = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: () => new Response() }), p = s.port!; s.stop(true); return p; };
let main: Home, short: Home, closed: Home;
beforeAll(async () => { [main, short, closed] = await Promise.all([home(free(), { KNOCKS: "1000" }), home(free(), { LIFE_MS: "4000", KNOCKS: "1000" }), home(free(), { HOST_KEYS: KEYSUM })]); }, 60_000);
afterAll(() => { for (const h of [main, short, closed]) h?.stop(); });

const rnd = (n = 16) => [...crypto.getRandomValues(new Uint8Array(n))].map((b) => b.toString(16).padStart(2, "0")).join("");
/** An end, with everything it heard. */
async function end(h: Home, path: string, me = rnd(), more: string[] = []) {
  const ws = new WebSocket(`ws://127.0.0.1:${h.port}${path}`, ["oc-share.1", `me.${me}`, ...more]), got: (string | Uint8Array)[] = [], wake = new Set<() => void>();
  let code: number | undefined; const ring = () => { for (const w of [...wake]) w(); };
  ws.binaryType = "arraybuffer";
  ws.onmessage = (e) => { got.push(typeof e.data === "string" ? e.data : new Uint8Array(e.data as ArrayBuffer)); ring(); };
  ws.onclose = (e) => { code = e.code; ring(); };
  const until = <T>(f: () => T | undefined, ms = 8000) => new Promise<T>((ok, no) => { const t = setTimeout(() => { wake.delete(look); no(new Error(`waited in vain; heard ${JSON.stringify(got.map((g) => typeof g === "string" ? g : g.length))} code ${code}`)); }, ms), look = () => { const v = f(); if (v !== undefined) { clearTimeout(t); wake.delete(look); ok(v); } }; wake.add(look); look(); });
  await new Promise<void>((ok, no) => { ws.onopen = () => ok(); ws.onerror = () => no(new Error("refused")); });
  const next = (f: (m: string | Uint8Array) => boolean) => until(() => { const i = got.findIndex(f); return i < 0 ? undefined : got.splice(i, 1)[0]!; });
  return { ws, me, got, next, text: (t: string) => next((m) => typeof m === "string" && JSON.parse(m).t === t).then((m) => JSON.parse(m as string)), bytes: () => next((m) => typeof m !== "string") as Promise<Uint8Array<ArrayBuffer>>, code: () => until(() => code) };
}
/** The answer to an upgrade in HTTP: a WebSocket client does not show it. */
const knock = (h: Home, path: string, head: Record<string, string> = {}, words = `oc-share.1, me.${rnd()}`) => new Promise<{ status: number; why: string }>((ok, no) => {
  let s = ""; const c = connect(h.port, "127.0.0.1", () => c.write(`GET ${path} HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: websocket\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: ${btoa("0123456789abcdef")}\r\nSec-WebSocket-Protocol: ${words}\r\n${Object.entries(head).map(([k, v]) => `${k}: ${v}\r\n`).join("")}\r\n`));
  c.on("data", (d) => { s += d; if (s.includes("\r\n\r\n")) setTimeout(() => { c.destroy(); ok({ status: Number(s.split(" ")[1]), why: s.split("\r\n\r\n")[1] ?? "" }); }, 60); }); c.on("error", no);
});

test("two meet, frames go across as they are, and the host ends it", async () => {
  const room = rnd(), h = await end(main, `/meet/${room}?as=host`), r = await h.text("room");
  expect(r.peer).toBe(false); expect(r.left).toBeGreaterThan(9 * 60_000); expect(r.left).toBeLessThanOrEqual(600_000);
  const g = await end(main, `/meet/${room}?as=guest`); expect((await g.text("room")).peer).toBe(true); await h.text("came");
  const one = crypto.getRandomValues(new Uint8Array(900)), two = crypto.getRandomValues(new Uint8Array(1200));
  g.ws.send(one); expect(await h.bytes()).toEqual(one); h.ws.send(two); expect(await g.bytes()).toEqual(two);
  // the host ends the introduction: the link is used up, for everybody
  h.ws.send("end"); expect(await h.code()).toBe(4004); expect(await g.code()).toBe(4004);
  expect((await knock(main, `/meet/${room}?as=guest`)).status).toBe(410); expect((await knock(main, `/meet/${room}?as=host`)).status).toBe(410);
  // and the two go on in a room of another kind, larger and longer
  const l = rnd(), a = await end(main, `/line/${l}?as=host`), b = await end(main, `/line/${l}?as=guest`), words = crypto.getRandomValues(new Uint8Array(200 << 10).slice(0, 65536));
  a.ws.send(words); expect(await b.bytes()).toEqual(words); b.ws.send(new Uint8Array([1])); expect(await a.bytes()).toEqual(new Uint8Array([1]));
  a.ws.close(); b.ws.close();
}, 20_000);

test("a third is refused, the same device may come back, and nobody opens a room but a host", async () => {
  const room = rnd(), path = `/meet/${room}`;
  expect(await knock(main, `${path}?as=guest`)).toMatchObject({ status: 404 });
  const h = await end(main, `${path}?as=host`), g = await end(main, `${path}?as=guest`); await h.text("came");
  expect((await knock(main, `${path}?as=guest`)).status).toBe(409); expect((await knock(main, `${path}?as=host`)).status).toBe(409);
  await expect(end(main, `${path}?as=guest`)).rejects.toThrow("refused");
  const again = await end(main, `${path}?as=guest`, g.me); expect(await g.code()).toBe(4005); expect((await again.text("room")).peer).toBe(true); await h.text("came");
  h.ws.send(new Uint8Array([7])); expect(await again.bytes()).toEqual(new Uint8Array([7]));
  await Bun.sleep(150); expect(h.got.filter((m) => String(m).includes("went"))).toEqual([]);              // it came back; it did not leave
  again.ws.close(); await h.text("went"); h.ws.send("end"); await h.code();
}, 20_000);

test("of ten that come at the same moment one gets in", async () => {
  for (const as of ["host", "guest"]) {
    const p = `/meet/${rnd()}`; if (as === "guest") await end(main, `${p}?as=host`);
    const all = (await Promise.allSettled(Array.from({ length: 10 }, () => end(main, `${p}?as=${as}`)))).flatMap((r) => r.status === "fulfilled" ? [r.value] : []);
    await Bun.sleep(400); expect(all.filter((e) => e.ws.readyState === WebSocket.OPEN).length).toBe(1);
  }
}, 20_000);

test("wrong questions end at the door", async () => {
  const ok = `/meet/${rnd()}?as=host`;
  expect((await knock(main, ok, { Origin: "https://a.example" })).status).toBe(403);
  expect((await knock(main, ok, {}, "oc-share.1")).status).toBe(400); expect((await knock(main, ok, {}, `oc-share.9, me.${rnd()}`)).status).toBe(400);
  for (const p of ["/meet/short?as=host", `/meet/${rnd()}`, `/meet/${rnd()}?as=boss`, `/other/${rnd()}?as=host`, "/"]) expect((await knock(main, p)).status).toBe(404);
  expect((await fetch(`http://127.0.0.1:${main.port}${ok}`)).status).toBe(426);
}, 20_000);

test("only who has a host's key opens rooms where keys are asked for; a friend needs none", async () => {
  const p = `/meet/${rnd()}`;
  expect((await knock(closed, `${p}?as=host`)).status).toBe(403); expect((await knock(closed, `${p}?as=host`, {}, `oc-share.1, me.${rnd()}, key.wrong`)).status).toBe(403);
  const h = await end(closed, `${p}?as=host`, rnd(), [`key.${KEY}`]); await end(closed, `${p}?as=guest`); await h.text("came");
}, 20_000);

test("a frame that is too big, too many frames, too many bytes, and words that are not ours close the socket", async () => {
  const both = async (kind = "meet") => { const p = `/${kind}/${rnd()}`; const h = await end(main, `${p}?as=host`), g = await end(main, `${p}?as=guest`); await h.text("came"); return { h, g }; };
  { const { h, g } = await both(); h.ws.send(new Uint8Array(LIMITS.meet.frame)); expect((await g.bytes()).length).toBe(LIMITS.meet.frame); h.ws.send(new Uint8Array(LIMITS.meet.frame + 1)); expect(await h.code()).toBe(4002); await g.text("went"); expect(g.got.filter((m) => typeof m !== "string")).toEqual([]); }
  { const { h, g } = await both(); for (let i = 0; i < 60; i++) g.ws.send(new Uint8Array([i])); expect(await g.code()).toBe(4003); await h.text("went"); const n = h.got.length; expect(n).toBeGreaterThanOrEqual(LIMITS.meet.burst); expect(n).toBeLessThan(LIMITS.meet.burst + 8); }
  { const { h } = await both(); for (let i = 0; i < 6; i++) h.ws.send(new Uint8Array(30 << 10)); expect(await h.code()).toBe(4003); }
  { const { g } = await both(); g.ws.send("end"); expect(await g.code()).toBe(4007); }                        // a guest cannot end it
  { const { h, g } = await both(); h.ws.send('{"t":"came"}'); expect(await h.code()).toBe(4007); await g.text("went"); expect(g.got.filter((m) => String(m).includes("came"))).toEqual([]); }   // nor speak for the server
  { const { h, g } = await both("line"); h.ws.send(new Uint8Array(LIMITS.line.frame)); expect((await g.bytes()).length).toBe(LIMITS.line.frame); h.ws.send("ping"); await h.next((m) => m === "pong"); h.ws.close(); g.ws.close(); }
}, 40_000);

test("a room ends when its time is over, and nothing of it is left", async () => {
  expect(LIMITS.meet.life).toBe(600_000);
  const p = `/meet/${rnd()}`, h = await end(short, `${p}?as=host`), t = performance.now(), left = (await h.text("room")).left, g = await end(short, `${p}?as=guest`);
  expect(left).toBeLessThanOrEqual(4000);
  expect(await h.code()).toBe(4004); expect(await g.code()).toBe(4004); expect(Math.abs(performance.now() - t - 4000)).toBeLessThan(1500);
  expect((await knock(short, `${p}?as=guest`)).status).toBe(404);
  // by the clock alone, without waiting ten minutes
  const s = { ends: 600_000 }; expect(admit(LIMITS.meet, s, [], "guest", "a", 599_999)).toMatchObject({ state: s }); expect(admit(LIMITS.meet, s, [], "guest", "a", 600_000)).toMatchObject({ status: 404 });
}, 20_000);

test("too many knocks from one address, and at last: nothing was logged", async () => {
  const seen = new Set<number>(); const p = `/meet/${rnd()}?as=guest`;
  for (let i = 0; i < 90 && !seen.has(429); i++) seen.add((await knock(closed, p)).status);
  expect(seen.has(429)).toBe(true);
  const src = readFileSync(`${DIR}/signal.ts`, "utf8"); expect(src).not.toMatch(/console\.|writeFile|appendFile/);
  for (const h of [main, short, closed]) { const o = h.out(); if (WORKER) expect(o).not.toMatch(/[0-9a-f]{32}|friend/); else expect(o).toBe(`ws://127.0.0.1:${h.port}\n`); }
}, 40_000);
