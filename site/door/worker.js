// https://desk.buildwithoracle.com is this small door: the pages themselves are on GitHub Pages (.github/workflows/site.yml), and so is every change to them.
const from = "https://nat-build-with-oracle.github.io/oc-next"
export default {
  async fetch(q) {
    if (q.method !== "GET" && q.method !== "HEAD") return new Response("only to read", { status: 405, headers: { allow: "GET, HEAD" } })
    const u = new URL(q.url), h = new Headers()
    // (a film is read in pieces, and what a browser has already is not sent again)
    for (const k of ["range", "if-range", "if-none-match", "if-modified-since", "accept"]) if (q.headers.has(k)) h.set(k, q.headers.get(k))
    // (kept at Cloudflare for five minutes, the pages, too: by itself it keeps only pictures and the like)
    const r = await fetch(from + u.pathname, { method: q.method, headers: h, redirect: "manual", cf: { cacheEverything: true, cacheTtlByStatus: { "200-299": 300, "404": 10 } } })
    const to = r.headers.get("location"), out = new Response(r.body, r)
    // "/th" goes to "/th/", here and not at GitHub
    if (to) out.headers.set("location", to.replace(/^https?:\/\/nat-build-with-oracle\.github\.io\/oc-next/, u.origin))
    return out
  },
}
