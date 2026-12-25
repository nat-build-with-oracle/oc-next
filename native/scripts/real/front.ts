// Stands where `tailscale serve` stands: a phone's request comes through it, so purrbot sees somebody who is not this
// computer and asks for the pairing key.   bun scripts/real/front.ts PORT TO   (both on 127.0.0.1; for real-ios.sh)
const [port, to] = process.argv.slice(2).map(Number);
Bun.serve({
  hostname: "127.0.0.1",
  port,
  idleTimeout: 0,
  async fetch(req) {
    const url = new URL(req.url);
    const headers = new Headers(req.headers);
    headers.set("x-forwarded-for", "100.64.0.9");
    headers.delete("host");
    try {
      return await fetch(`http://127.0.0.1:${to}${url.pathname}${url.search}`, { method: req.method, headers, body: req.body, redirect: "manual", signal: req.signal, decompress: false });
    } catch {
      return new Response("nobody behind", { status: 502 });
    }
  },
});
console.log(`front on ${port}, purrbot on ${to}`);
