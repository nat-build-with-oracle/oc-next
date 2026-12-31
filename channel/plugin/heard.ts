// Claude Code never says whether a channel's message arrived. But it runs this hook for each one at the moment it takes it up, also in the middle of its work: that is the receipt.
// It prints nothing (that would go into the conversation) and never holds anything up.
import { door } from "./door"
try {
  const { prompt } = JSON.parse(await Bun.stdin.text()), id = /^<channel source="plugin:gateway:discord" message_id="(\d+)"/.exec(prompt ?? "")?.[1], d = door()
  if (id && d) {
    // (a hook runs in a shell of its own: its Claude Code is a few steps further up)
    const up = (p: number) => Number(Bun.spawnSync(["ps", "-o", "ppid=", "-p", String(p)]).stdout.toString())
    for (let p = process.ppid, n = 0; p > 1 && n < 5; p = up(p), n++) {
      const r = await fetch(`http://127.0.0.1:${d.port}/heard`, { method: "POST", headers: { authorization: `Bearer ${d.key}`, "content-type": "application/json" }, body: JSON.stringify({ message_id: id, pid: p }), signal: AbortSignal.timeout(1500) })
      if (r.ok) break
    }
  }
} catch {}
process.exit(0)
