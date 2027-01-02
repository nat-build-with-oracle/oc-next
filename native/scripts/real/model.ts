// Stands in for the model of Codex (Responses) and of omp (chat completions), for ../agents.sh: bun model.ts PORT LOG. It answers by the person's last words: "work N" takes N seconds, "run CMD" wants to
// run that, "ask one" has a question with two answers, "ask many" one with boxes, "ask two" both, "fail" is a limit, "recall" tells all "remember …" that were ever said there. Else it is "You said: …". No account, and nothing leaves this computer
import { appendFileSync } from "fs"
const [port = "0", log = ""] = process.argv.slice(2)
let n = 0
const text = (i: any) => typeof i?.content === "string" ? i.content : (i?.content ?? []).map((c: any) => c.text ?? `<${c.type}>`).join("\n")
const stream = (wait: number, head: string, rest: string) => new Response(new ReadableStream({ async start(c) {
  const e = new TextEncoder(); if (head) c.enqueue(e.encode(head)); await Bun.sleep(wait); try { c.enqueue(e.encode(rest)); c.close() } catch {}
} }), { headers: { "content-type": "text/event-stream" } })
type Deed = { say: string } | { run: string } | { ask: { id: string; header: string; question: string; options: { label: string; description: string }[]; multi: boolean }[] }
const Q = (id: string, question: string, options: string[], multi = false) => ({ id, header: id, question, options: options.map(label => ({ label, description: "about " + label.toLowerCase() })), multi })
const colour = Q("colour", "Which colour?", ["Red", "Blue"]), sizes = Q("sizes", "Which sizes?", ["Small", "Large"], true)
// (omp puts what somebody said meanwhile between two tags, and the day before the first words)
const plain = (s: string) => s.replace(/<system-[a-z]+>[\s\S]*?<\/system-[a-z]+>/g, "").trim()
function deed(said: string, before: string[]): [Deed, number] {
  const s = plain(said), m = /^work (\d+)/.exec(s)
  if (m) return [{ say: "Worked." }, Number(m[1]) * 1000]
  if (s === "recall") return [{ say: "You told me: " + before.map(plain).filter(x => x.startsWith("remember ")).join(", and ") }, 300]
  if (s.startsWith("run ")) return [{ run: s.slice(4) }, 300]
  if (s.startsWith("ask two")) return [{ ask: [colour, sizes] }, 300]
  if (s.startsWith("ask many")) return [{ ask: [sizes] }, 300]
  if (s.startsWith("ask")) return [{ ask: [colour] }, 300]
  return [{ say: "You said: " + s.slice(0, 200) }, 300]
}
Bun.serve({ hostname: "127.0.0.1", port: Number(port), idleTimeout: 120, async fetch(r) {
  const path = new URL(r.url).pathname
  if (path.endsWith("/models")) return Response.json({ object: "list", data: ["stub-model", "stub-other"].map(id => ({ id, object: "model" })), models: [] })
  const b: any = await r.json().catch(() => ({})), isCodex = path.endsWith("/responses"), all: any[] = (isCodex ? b.input : b.messages) ?? [], last = all.at(-1), said = text(all.filter(i => i.role === "user").at(-1)).trim(), id = `r${++n}`
  const tools: string[] = (b.tools ?? []).map((t: any) => t.function?.name ?? t.name ?? t.type), pictures = JSON.stringify(all.at(-1) ?? "").split(isCodex ? '"input_image"' : '"image_url"').length - 1
  if (log) appendFileSync(log, JSON.stringify({ path, model: b.model, effort: b.reasoning?.effort ?? b.reasoning_effort, said: said.slice(-200), pictures }) + "\n")
  if (said === "fail") return Response.json({ error: { message: "You've hit your usage limit. Resets at 6pm", type: "usage_limit_reached" } }, { status: 429 })
  const isBack = isCodex ? String(last?.type).endsWith("_output") : last?.role === "tool"
  const [d, wait] = isBack ? [{ say: "Came back: " + (isCodex ? JSON.stringify(last.output) : text(last)).slice(0, 200) }, 300] as [Deed, number] : deed(said, all.filter(i => i.role === "user").map(text))
  if (isCodex) {
    const item = (i: any) => ({ type: "response.output_item.done", item: i }), call = (name: string, args: any) => item({ type: "function_call", id: `f${n}`, call_id: `c${n}`, name, arguments: JSON.stringify(args) })
    const sse = (...e: any[]) => e.map(x => `event: ${x.type}\ndata: ${JSON.stringify(x)}\n\n`).join("")
    const shell = ["exec_command", "shell_command", "shell"].find(x => tools.includes(x)) ?? "exec_command", up = { sandbox_permissions: "require_escalated", justification: "Shall this be written?" }
    const out = "say" in d ? item({ type: "message", role: "assistant", id: `m${n}`, content: [{ type: "output_text", text: d.say }] })
      : "run" in d ? call(shell, shell === "exec_command" ? { cmd: d.run, ...up } : { command: shell === "shell" ? ["bash", "-lc", d.run] : d.run, with_escalated_permissions: true, ...up })
      : call("request_user_input", { questions: d.ask.map(({ multi, ...q }) => q) })
    return stream(wait, sse({ type: "response.created", response: { id } }), sse(out, { type: "response.completed", response: { id, usage: { input_tokens: 1200, input_tokens_details: { cached_tokens: 1000 }, output_tokens: 20, output_tokens_details: { reasoning_tokens: 5 }, total_tokens: 1220 } } }))
  }
  const chunk = (delta: any, finish: string | null = null, more = {}) => `data: ${JSON.stringify({ id, object: "chat.completion.chunk", created: Math.floor(Date.now() / 1000), model: b.model, choices: delta ? [{ index: 0, delta, finish_reason: finish }] : [], ...more })}\n\n`
  const call = (name: string, args: any) => chunk({ role: "assistant", tool_calls: [{ index: 0, id: `call_${n}`, type: "function", function: { name, arguments: JSON.stringify(args) } }] }) + chunk({}, "tool_calls")
  const out = "say" in d ? chunk({ role: "assistant", content: d.say }) + chunk({}, "stop") : "run" in d ? call("bash", { command: d.run, _i: "Running it" }) : call("ask", { questions: d.ask.map(({ header, ...q }) => q) })
  return stream(wait, "", out + chunk(null, null, { usage: { prompt_tokens: 1200, completion_tokens: 20, total_tokens: 1220 } }) + "data: [DONE]\n\n")
} })
