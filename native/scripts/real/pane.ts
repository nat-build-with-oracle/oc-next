// A stand-in for the `herdr` command with one pane, for the test purrbot of run.ts: pane.ts BOX <herdr arguments>.
// The pane exists while the box holds pane.json ({ session, cwd }): purrbot then takes that session for one that is open
// in herdr, the way an awake oracle's is. Words typed into it are answered in the transcript, as Claude Code in a
// terminal does it; words with "ให้เลือก" stop at a menu until a key picks a choice. The real herdr is never called.
import { appendFileSync, existsSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { join } from "node:path";

interface Pane { session: string; cwd: string; status?: "idle" | "working" | "blocked"; cursor?: number; tool?: string; nth?: number; more?: boolean }
const PANE = "w1:p1";
const ASKS = [
  { question: "เอาแบบไหนดี", choices: [{ label: "แบบแรก", description: "สั้นกว่า" }, { label: "แบบที่สอง", description: "ละเอียดกว่า" }] },
  { question: "แล้วส่งให้ใคร", choices: [{ label: "ทีมบ้าน", description: "ทุกคนในบ้าน" }, { label: "ทีมสื่อ", description: "คนทำหนังสือ" }] },
];

const [box = "", ...all] = process.argv.slice(2);
const argv = all[0] === "--session" ? all.slice(2) : all;
const at = join(box, "pane.json");
const pane = (): Pane | null => (existsSync(at) ? (JSON.parse(readFileSync(at, "utf8")) as Pane) : null);
const keep = (p: Partial<Pane>) => { const now = pane(); if (now) writeFileSync(at, JSON.stringify({ ...now, ...p })); };
const result = (r: unknown) => console.log(JSON.stringify({ result: r }));
const later = (...args: string[]) => Bun.spawn([process.execPath, import.meta.path, box, ...args], { detached: true, stdin: "ignore", stdout: "ignore", stderr: "ignore" }).unref();

/** one more line of the session's transcript, linked to the line before it */
function line(o: Record<string, unknown>) {
  const p = pane();
  if (!p) return;
  const cwd = realpathSync(p.cwd);
  const file = join(box, "claude/projects", cwd.replace(/[^A-Za-z0-9]/g, "-"), `${p.session}.jsonl`);
  let last: string | null = null;
  if (existsSync(file)) for (const l of readFileSync(file, "utf8").split("\n")) { try { last = JSON.parse(l).uuid ?? last; } catch {} }
  appendFileSync(file, JSON.stringify({ parentUuid: last, isSidechain: false, userType: "external", sessionId: p.session, cwd, version: "9.9.9", gitBranch: "main", timestamp: new Date().toISOString(), uuid: crypto.randomUUID(), ...o }) + "\n");
}
const said = (content: unknown[]) => line({ type: "assistant", message: { id: `msg_${crypto.randomUUID().slice(0, 8)}`, role: "assistant", model: "fake", content } });
const got = (content: unknown) => line({ type: "user", message: { role: "user", content } });
const text = (t: string) => [{ type: "text", text: t }];
/** stops at a question, as Claude Code does. Nothing in between when one follows another: herdr says "blocked" before and after */
function ask(nth: number, more: boolean) {
  const tool = `toolu_${crypto.randomUUID().slice(0, 8)}`, q = ASKS[nth]!;
  said([{ type: "tool_use", id: tool, name: "AskUserQuestion", input: { questions: [{ question: q.question, header: "แบบ", options: q.choices, multiSelect: false }] } }]);
  keep({ status: "blocked", cursor: 1, tool, nth, more });
}

const [a, b, c = "", ...rest] = argv;
switch (`${a} ${b}`) {
  case "session list": console.log("NAME STATUS" + (pane() ? "\ndefault running" : "")); break;
  case "workspace list": result({ workspaces: [{ workspace_id: "w1", label: "demo" }] }); break;
  case "pane list": { const p = pane(); result({ panes: p ? [{ pane_id: PANE, cwd: p.cwd }] : [] }); break; }
  case "agent list": {
    const p = pane();
    result({ agents: p ? [{ agent: "claude", agent_session: { kind: "id", value: p.session }, pane_id: PANE, agent_status: p.status ?? "idle", terminal_title_stripped: "demo", cwd: p.cwd }] : [] });
    break;
  }
  case "pane read": {
    const p = pane(), cursor = p?.cursor ?? 1, q = ASKS[p?.nth ?? 0]!;
    if (p?.status !== "blocked") { console.log("❯ "); break; }
    const choices = q.choices.map((o, i) => `${cursor === i + 1 ? "❯" : " "} ${i + 1}. ${o.label}\n     ${o.description}`).join("\n");
    console.log(`${"─".repeat(60)}\n${q.question}\n\n${choices}\n\nEnter to select · ↑/↓ to navigate · Esc to cancel`);
    break;
  }
  case "agent prompt": later("then", "answer", rest.join(" ")); break;
  case "pane send-keys": {
    const choices = ASKS[pane()?.nth ?? 0]!.choices;
    let cursor = pane()?.cursor ?? 1;
    for (const k of rest) {
      if (k === "Down") cursor++;
      else if (k === "Up") cursor--;
      else if (pane()?.status === "blocked") later("then", "picked", k === "Enter" ? choices[cursor - 1]?.label ?? "" : "");
    }
    keep({ cursor });
    break;
  }
  // what the oracle in the pane does with the words that were typed into it
  case "then answer":
    keep({ status: "working" });
    got(c);
    await Bun.sleep(c.includes("ช้า") ? 7000 : 1500);
    if (c.includes("ให้เลือก")) { ask(0, c.includes("สองข้อ")); break; }
    said(text(`จาก pane ใน herdr ครับ: **${c.slice(0, 80)}**`));
    keep({ status: "idle" });
    break;
  case "then picked": {
    const { tool, nth = 0, more = false } = pane() ?? {};
    if (!more) keep({ status: "working" });
    got([{ type: "tool_result", tool_use_id: tool, content: c ? `User has answered your questions: "${ASKS[nth]!.question}"="${c}"` : "The user doesn't want to proceed with this tool use.", is_error: !c }]);
    if (more) { ask(nth + 1, false); break; }
    await Bun.sleep(1000);
    said(text(c ? `ได้ครับ เลือก **${c}**` : "ไม่เลือกก็ได้ครับ"));
    keep({ status: "idle" });
    break;
  }
  default: result({});
}
