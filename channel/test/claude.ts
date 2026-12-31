// Stands in for Claude Code's side of a channel, without an account: it starts the plugin as Claude Code does, runs its hook, and answers with its tool. How the real one does these
// things was looked at first (2.1.358): a message is dropped without a word when the channel was not asked for; the hook runs for each message when it is taken up; what comes in the
// middle of a turn is taken up together after it. That the real one still does so is what check-real.sh is for, not this.
//   bun test/claude.ts FOLDER TALK --dangerously-load-development-channels plugin:gateway@oc-next [--resume]
// FILE:/path sends that file along, FETCH fetches what came with the message and tells what is in it.
// In a message: SLOW takes two seconds, ASK wants to run something and asks first. TALK is its conversation, kept in a file.
import { appendFileSync, readFileSync } from "fs"
import { join } from "path"
const [folder, talk] = process.argv.slice(2), root = join(import.meta.dir, "..", "plugin")
const hasChannel = process.argv.includes("--dangerously-load-development-channels")
const fill = (s: string) => s.replaceAll("${CLAUDE_PLUGIN_ROOT}", root)
const env = { ...process.env, CLAUDE_PLUGIN_ROOT: root, CLAUDE_PROJECT_DIR: folder }
const keep = (line: string) => appendFileSync(talk, line + "\n")
keep(process.argv.includes("--resume") ? `RESUME ${process.pid}` : `START ${process.pid}`)

const server = JSON.parse(readFileSync(join(root, ".mcp.json"), "utf8")).mcpServers.discord
const p = Bun.spawn([server.command, ...server.args.map(fill)], { cwd: folder, env, stdin: "pipe", stdout: "pipe", stderr: "inherit" })
const send = (m: any) => { p.stdin.write(JSON.stringify({ jsonrpc: "2.0", ...m }) + "\n"); p.stdin.flush() }
let n = 0
const open = new Map<number, (r: any) => void>(), call = (method: string, params: any) => new Promise<any>(r => { open.set(++n, r); send({ id: n, method, params }) })
const queue: any[] = []
let wakeUp = () => {}, verdict = (_: any) => {}
void (async () => {
  let rest = ""
  for await (const c of p.stdout) {
    rest += new TextDecoder().decode(c)
    for (let i; (i = rest.indexOf("\n")) >= 0;) {
      const m = JSON.parse(rest.slice(0, i)); rest = rest.slice(i + 1)
      if (m.id !== undefined) { open.get(m.id)?.(m.result ?? { error: m.error }); open.delete(m.id) }
      else if (m.method === "notifications/claude/channel" && hasChannel) { queue.push(m.params); wakeUp() }
      else if (m.method === "notifications/claude/channel/permission") verdict(m.params)
    }
  }
  keep("PLUGIN ENDED")
})()
await call("initialize", { protocolVersion: "2025-11-25", capabilities: {}, clientInfo: { name: "stand-in", version: "0" } })
send({ method: "notifications/initialized" })
const { tools } = await call("tools/list", {})
keep(`TOOLS ${tools.map((t: any) => t.name).join(" ")}`)

const hook = JSON.parse(readFileSync(join(root, "hooks", "hooks.json"), "utf8")).hooks.UserPromptSubmit[0].hooks[0].command
for (;;) {
  if (!queue.length) await new Promise<void>(r => { wakeUp = r })
  const turn = queue.splice(0)
  for (const m of turn) {
    const tag = `<channel source="plugin:gateway:discord" ${Object.entries(m.meta).map(([k, v]) => `${k}="${String(v).replaceAll('"', "&quot;")}"`).join(" ")}>\n${m.content}\n</channel>`
    const h = Bun.spawn(["/bin/sh", "-c", fill(hook)], { env, stdin: new Blob([JSON.stringify({ hook_event_name: "UserPromptSubmit", prompt: tag })]), stdout: "pipe" })
    const printed = await new Response(h.stdout).text()
    keep(`HEARD ${m.meta.message_id} ${m.content}${printed ? ` HOOK SAID ${printed}` : ""}`)
  }
  const words = turn.map(m => m.content).join(" "), last = turn[turn.length - 1].meta
  if (words.includes("SLOW")) await Bun.sleep(2000)
  let more = ""
  if (words.includes("ASK")) {
    const id = [..."xxxxx"].map(() => "abcdefghijkmnopqrstuvwxyz"[Math.floor(Math.random() * 25)]).join("")
    const v = new Promise<any>(r => { verdict = r }); send({ method: "notifications/claude/channel/permission_request", params: { request_id: id, tool_name: "Bash", description: "Make a file", input_preview: '{ "command": "touch it" }' } })
    keep(`ASKED ${id}`); const a = await v; more = ` and may I? ${a.request_id === id ? a.behavior : "wrong id"}`
  }
  if (words.includes("FETCH")) { const f = await call("tools/call", { name: "download_attachment", arguments: { chat_id: last.chat_id, message_id: last.message_id } }), at = f.content[0].text; more += at.startsWith("/") ? ` and in it: ${readFileSync(at, "utf8")}` : ` but ${at}` }
  const files = [...words.matchAll(/FILE:(\S+)/g)].map(m => m[1])
  const r = await call("tools/call", { name: "reply", arguments: { chat_id: last.chat_id, text: `I heard ${turn.map(m => m.content).join(" + ")}${more}`, ...(files.length ? { files } : {}) } })
  keep(`REPLIED ${r.isError ? "NO " : ""}${r.content?.[0]?.text}`)
}
