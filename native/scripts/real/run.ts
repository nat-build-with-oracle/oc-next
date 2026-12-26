// A separate purrbot for proving the oc-next apps against the real thing: own port, own HOME, own data and Claude Code
// folders, all under one box folder (BOX, default /tmp/oc-next-real); `claude` is fake.ts (REAL=1: the real one); no keeper, no hosted sites,
// and no real herdr on its PATH, so it cannot see or touch any pane. Never this machine's ~/.config/purrbot, ~/.claude
// or the live server on :4747.   bun scripts/real/run.ts   (PORT=4990, PURRBOT_SRC=<purrbot checkout>, HERDR=stub)
import { chmodSync, existsSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";

const HERE = import.meta.dir;
const ghq = Bun.which("ghq") ? join(Bun.spawnSync(["ghq", "root"]).stdout.toString().trim(), "github.com/nat-build-with-oracle/purrbot") : "";
const PURR = process.env.PURRBOT_SRC ?? ghq;
if (!existsSync(join(PURR || "/nowhere", "server.ts"))) { console.error("set PURRBOT_SRC to your purrbot folder (git clone https://github.com/nat-build-with-oracle/purrbot, then bun install)"); process.exit(2); }
const box = process.env.BOX ?? "/tmp/oc-next-real";
const port = Number(process.env.PORT ?? 4990);
for (const d of ["home", "config/workspaces", "claude/projects", "bin", "purrbot-home", "uploads", "contacts", "data", "folders/solis", "folders/argus", "folders/alpha", "folders/beta"]) mkdirSync(join(box, d), { recursive: true });
for (const f of ["solis", "argus", "alpha", "beta"]) writeFileSync(join(box, "folders", f, "README.md"), `# ${f}\n`);
const folder = (f: string) => join(box, "folders", f);
// a team of three: solis is also in the contact list (one chat, not two), alpha leads
writeFileSync(join(box, "config/workspaces/demo-team.json"), JSON.stringify({
  id: "demo-team", name: "Demo team", kind: "team", source: { type: "fleet", path: join(box, "team.yaml") }, importedAt: "2026-12-25T00:00:00.000Z", teams: [{ name: "demo", brief: "a team for a test" }],
  bots: [{ id: "alpha", name: "alpha-oracle", title: "lead", chief: true, cwd: folder("alpha") }, { id: "beta", name: "beta-oracle", title: "writer", cwd: folder("beta") }, { id: "solis", name: "solis-oracle", title: "solar", cwd: folder("solis") }],
}));
writeFileSync(join(box, "contacts/oracles.json"), JSON.stringify([
  { id: "solis", name: "Solis Oracle", emoji: "☀️", color: "#C9A227", cwd: folder("solis"), blurb: "solar" },
  { id: "argus", name: "Argus Oracle", emoji: "👁", color: "#4A6FD0", cwd: folder("argus"), blurb: "watch" },
]));
const bun = process.execPath;
// PATH has no herdr unless HERDR=stub: then a stand-in (pane.ts) that has no pane until the box holds pane.json
if (process.env.HERDR === "stub") { writeFileSync(join(box, "bin/herdr"), `#!/bin/sh\nexec "${bun}" "${join(HERE, "pane.ts")}" "${box}" "$@"\n`); chmodSync(join(box, "bin/herdr"), 0o755); }
const proc = Bun.spawn([bun, join(PURR, "server.ts")], {
  cwd: PURR,
  env: {
    PATH: `${join(box, "bin")}:${dirname(bun)}:/usr/bin:/bin`,
    HOME: join(box, "home"), PURRBOT_DATA_DIR: join(box, "config"), CLAUDE_CONFIG_DIR: join(box, "claude"), PURRBOT_HOME: join(box, "purrbot-home"), PURRBOT_UPLOADS: join(box, "uploads"),
    PURRBOT_PORT: String(port), PURRBOT_KEEPER: "0", PURRBOT_SITES: "", PURRBOT_PAIR_BASE: "https://purrbot.test.example", PURRBOT_TAILNET_USERS: "owner@example.com",
    // REAL=1: the real `claude`, still with its own folders under the box; it signs in with the token of the environment
    ...(process.env.REAL === "1" ? { PURRBOT_CLAUDE: Bun.which("claude") ?? "claude", CLAUDE_CODE_OAUTH_TOKEN: process.env.CLAUDE_CODE_OAUTH_TOKEN ?? "" } : { PURRBOT_CLAUDE: join(HERE, "fake.ts") }),
  },
  stdout: Bun.file(join(box, "server.log")), stderr: Bun.file(join(box, "server.log")),
});
writeFileSync(join(box, "pid"), String(proc.pid));
console.log(`purrbot test server pid ${proc.pid} on http://127.0.0.1:${port}, box ${box}`);
process.on("SIGTERM", () => { proc.kill(); process.exit(0); });
process.on("SIGINT", () => { proc.kill(); process.exit(0); });
await proc.exited;
console.log("server ended", proc.exitCode);
