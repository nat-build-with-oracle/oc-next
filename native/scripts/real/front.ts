// Stands where `tailscale serve` stands: a phone's request comes through it, so purrbot sees somebody who is not this
// computer and asks for the pairing key.   bun scripts/real/front.ts PORT TO   (both on 127.0.0.1; for real-ios.sh)
// A message with "ตัดสาย" in it loses its line, once, before purrbot's first word; purrbot goes on with the work.
const [port, to] = process.argv.slice(2).map(Number);
let cut = false;
Bun.serve({
  hostname: "127.0.0.1",
  port,
  idleTimeout: 0,
  async fetch(req) {
    const url = new URL(req.url);
    const headers = new Headers(req.headers);
    headers.set("x-forwarded-for", "100.64.0.9");
    headers.delete("host");
    const there = `http://127.0.0.1:${to}${url.pathname}${url.search}`;
    try {
      const turn = req.method === "POST" && url.pathname === "/api/turn" ? await req.text() : undefined;
      if (turn?.includes("ตัดสาย") && !cut) {
        cut = true;
        fetch(there, { method: "POST", headers, body: turn }).then((r) => r.text()).catch(() => {});
        await Bun.sleep(300);
        return new Response("the line broke", { status: 502 });
      }
      return await fetch(there, { method: req.method, headers, body: turn ?? req.body, redirect: "manual", signal: req.signal, decompress: false });
    } catch {
      return new Response("nobody behind", { status: 502 });
    }
  },
});
console.log(`front on ${port}, purrbot on ${to}`);
