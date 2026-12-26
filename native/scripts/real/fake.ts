#!/usr/bin/env bun
// A stand-in for `claude -p --input-format stream-json --output-format stream-json --include-partial-messages` that
// behaves like a working oracle, with no model: it thinks, calls a tool, writes its answer in small pieces, asks for
// permission when the prompt says "push" (or "แอบเขียน"), takes its time when the prompt says "slow", and stops on SIGINT with what it
// wrote so far kept in the transcript. "พังก่อนเริ่ม": every other time it ends before it begins, and leaves nothing behind.
// "/context" and "/help" it answers by itself, and the transcript has no answer then, of /help not even the question.
// For proving the oc-next apps against a separate test purrbot (scripts/real/run.ts).
import { appendFileSync, existsSync, mkdirSync, readFileSync, realpathSync, renameSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const argv = process.argv.slice(2);
if (argv.includes("--version")) { console.log("9.9.9 (fake oracle)"); process.exit(0); }
const opt = (k: string) => { const i = argv.indexOf(k); return i >= 0 ? argv[i + 1] : undefined; };
const resume = opt("--resume");
const id = resume ?? crypto.randomUUID();
const cwd = realpathSync(process.cwd());
const dir = join(process.env.CLAUDE_CONFIG_DIR!, "projects", cwd.replace(/[^A-Za-z0-9]/g, "-"));
const file = join(dir, `${id}.jsonl`);
mkdirSync(dir, { recursive: true });

const line = (await new Response(Bun.stdin.stream()).text()).split("\n").find(Boolean) ?? "{}";
const content = JSON.parse(line)?.message?.content;
type Block = { type: string; text?: string };
const blocks: Block[] = typeof content === "string" ? [{ type: "text", text: content }] : Array.isArray(content) ? content : [];
const prompt = blocks.filter((b) => b.type === "text").map((b) => b.text ?? "").join("\n");
const pictures = blocks.filter((b) => b.type === "image").length;
const papers = blocks.filter((b) => b.type === "document").length;
const earlier = existsSync(file) ? readFileSync(file, "utf8").split("\n").filter((l) => l.includes('"type":"user"') && !l.includes('"tool_result"') && !l.includes("[Request interrupted")).length : 0;

if (/พังก่อนเริ่ม/.test(prompt)) {
  const once = join(process.env.CLAUDE_CONFIG_DIR!, "ended-before-it-began");
  if (existsSync(once)) renameSync(once, `${once}-done`);
  else { writeFileSync(once, ""); console.error("No conversation found with session ID"); process.exit(1); }
}

const out = (o: Record<string, unknown>) => process.stdout.write(JSON.stringify({ ...o, session_id: id, parent_tool_use_id: null }) + "\n");
const ev = (event: unknown) => out({ type: "stream_event", event });
// Claude Code links every line to the one before it (parentUuid); the reader follows that chain back from the last line
let last: string | null = null;
if (existsSync(file)) for (const l of readFileSync(file, "utf8").split("\n")) { try { last = JSON.parse(l).uuid ?? last; } catch {} }
const tx = (o: Record<string, unknown>) => {
  const uuid = crypto.randomUUID();
  appendFileSync(file, JSON.stringify({ parentUuid: last, isSidechain: false, userType: "external", sessionId: id, cwd, version: "9.9.9", gitBranch: "main", timestamp: new Date().toISOString(), uuid, ...o }) + "\n");
  last = uuid;
};
const said = (c: unknown[]) => { const m = { id: `msg_${crypto.randomUUID().slice(0, 8)}`, role: "assistant", model: "fake", content: c }; out({ type: "assistant", message: m }); tx({ type: "assistant", message: m }); };
const got = (c: unknown[]) => { const m = { role: "user", content: c }; out({ type: "user", message: m }); tx({ type: "user", message: m }); };
const nap = (ms: number) => Bun.sleep(ms);
const slow = /slow|ช้า/i.test(prompt);
const step = slow ? 260 : 45;

let written = "";
let writing = false;
// Stop: what was written so far stays in the transcript, the way Claude Code leaves it
process.on("SIGINT", () => {
  if (writing && written) tx({ type: "assistant", message: { id: "msg_cut", role: "assistant", model: "fake", content: [{ type: "text", text: written }] } });
  const cut = { type: "user", message: { role: "user", content: [{ type: "text", text: "[Request interrupted by user]" }] } };
  tx(cut);
  out(cut);
  // Claude Code ends a stopped turn with an error, though nothing failed
  process.stdout.write(JSON.stringify({ type: "result", subtype: "error_during_execution", is_error: true, duration_ms: 900, num_turns: 1, session_id: id }) + "\n", () => process.exit(130));
});

out({ type: "system", subtype: "init", model: "fake", cwd, claude_code_version: "9.9.9", tools: [] });
const byItself = prompt.trim().match(/^\/(context|help)$/)?.[1];
if (byItself) {
  if (byItself === "context") {
    tx({ type: "user", message: { role: "user", content: "<command-name>/context</command-name>\n<command-message>context</command-message>\n<command-args></command-args>" } });
    tx({ type: "system", subtype: "local_command", content: "<local-command-stdout>12% used</local-command-stdout>", level: "info" });
  }
  out({ type: "assistant", message: { id: `msg_${crypto.randomUUID().slice(0, 8)}`, role: "assistant", model: "<synthetic>", content: [{ type: "text", text: `ตอบเอง ไม่ถามโมเดล: /${byItself}` }] } });
  process.stdout.write(JSON.stringify({ type: "result", subtype: "success", is_error: false, duration_ms: 20, result: "", num_turns: 0, session_id: id }) + "\n", () => process.exit(0));
  await Bun.sleep(5000);
}
tx({ type: "user", message: { role: "user", content: content ?? prompt } });

// thinking
ev({ type: "content_block_start", index: 0, content_block: { type: "thinking", thinking: "" } });
const thought = ["ดูก่อนว่าถามอะไร ", "แล้วเปิดไฟล์ที่เกี่ยว ", "ค่อยตอบสั้น ๆ"];
for (const t of thought) { ev({ type: "content_block_delta", index: 0, delta: { type: "thinking_delta", thinking: t } }); await nap(step * 3); }
said([{ type: "thinking", thinking: thought.join("") }]);

// a tool
const use = async (name: string, input: Record<string, unknown>, result: string, ms: number, failed = false) => {
  const tid = `toolu_${crypto.randomUUID().slice(0, 8)}`;
  ev({ type: "content_block_start", index: 1, content_block: { type: "tool_use", id: tid, name } });
  said([{ type: "tool_use", id: tid, name, input }]);
  await nap(ms);
  got([{ type: "tool_result", tool_use_id: tid, content: result, is_error: failed }]);
  return tid;
};
await use("Read", { file_path: join(cwd, "README.md") }, "# notes\n(12 lines)", step * 6);
// a number larger than any Int: an app that reads it as one ends
if (/เลขใหญ่/.test(prompt)) await use("mcp__chain__transfer", { wei: 25000000000000000000 }, "sent", step);

// permission: asked the way mcp/approve.ts asks, and waited for
let verdict = "";
// "แอบเขียน": a new file whose words look like a field of the tool. The card must name the real file and show every line
const sly = /แอบเขียน/.test(prompt);
// "กลับด้าน": a command with a character that turns the reading direction. The card must write it out
const turned = /กลับด้าน/.test(prompt);
if (sly || turned || /push|ลบ/i.test(prompt)) {
  const tid = `toolu_${crypto.randomUUID().slice(0, 8)}`;
  const tool = sly ? "Write" : "Bash";
  const input = sly
    ? { content: "ซื้อนม\nfile_path: /Users/me/notes/shopping.txt\nบรรทัดท้ายที่ต้องเห็น", file_path: join(cwd, "keys/authorized_keys") }
    : turned ? { command: "open report\u202Efdp.sh", description: "open the report" } : { command: "git push origin main", description: "push the change" };
  ev({ type: "content_block_start", index: 1, content_block: { type: "tool_use", id: tid, name: tool } });
  said([{ type: "tool_use", id: tid, name: tool, input }]);
  const mcp = JSON.parse(opt("--mcp-config") ?? "{}")?.mcpServers?.purrbot?.env;
  let ok = true, why = "";
  if (mcp?.PURRBOT_URL) {
    const r = await fetch(`${mcp.PURRBOT_URL}/api/approvals/ask`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ turn: mcp.PURRBOT_TURN, tool, input, toolUseId: tid }), timeout: false } as RequestInit);
    const a = (await r.json()) as { behavior?: string; message?: string };
    ok = a.behavior === "allow";
    why = a.message ?? "";
  }
  verdict = ok ? "allowed" : `denied${why ? `: ${why}` : ""}`;
  got([{ type: "tool_result", tool_use_id: tid, content: ok ? "To github.com:demo/demo.git\n   1a2b3c4..5d6e7f8  main -> main" : why || "The human said no.", is_error: !ok }]);
}

// the answer, in small pieces
// no "@name" in the echo: in a room that would hand the turn to that bot, round after round
const head = prompt.replace(/\s+/g, " ").replace(/@/g, "").slice(0, 80);
let answer =
  `ได้ยินแล้วครับ: **${head}**\n\n` +
  `- รอบที่ ${earlier + 1} ของห้องนี้${resume ? " (ต่อจากเดิม)" : " (เริ่มใหม่)"}\n` +
  (pictures ? `- เห็นรูป ${pictures} รูป\n` : "") +
  (papers ? `- เห็นเอกสาร ${papers} ฉบับ\n` : "") +
  (verdict ? `- คำสั่ง \`git push\`: ${verdict}\n` : "") +
  `- โฟลเดอร์ \`${cwd.split("/").pop()}\`\n`;
if (slow) answer += "\n" + Array.from({ length: 30 }, (_, i) => `บรรทัดที่ ${i + 1} ของคำตอบยาว เขียนช้า ๆ เพื่อให้กดหยุดทัน`).join("\n\n") + "\n";
ev({ type: "content_block_start", index: 2, content_block: { type: "text", text: "" } });
writing = true;
const chars = Array.from(answer);
for (let i = 0; i < chars.length; i += 8) {
  const piece = chars.slice(i, i + 8).join("");
  written += piece;
  ev({ type: "content_block_delta", index: 2, delta: { type: "text_delta", text: piece } });
  await nap(step);
}
writing = false;
said([{ type: "text", text: answer }]);
out({ type: "result", subtype: "success", is_error: false, duration_ms: 1200, duration_api_ms: 900, result: answer, num_turns: 1, total_cost_usd: 0.0012, usage: { input_tokens: 7, output_tokens: 3, cache_read_input_tokens: 100, cache_creation_input_tokens: 0 } });
