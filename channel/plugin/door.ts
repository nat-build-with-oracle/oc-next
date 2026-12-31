// where the gateway of this account listens, and the key to it. The file is the gateway's, and only this account can read it
import { readFileSync } from "fs"
import { homedir } from "os"
import { join } from "path"
export function door(): { port: number; key: string } | null {
  try { return JSON.parse(readFileSync(join(process.env.ORACLE_GATEWAY ?? join(homedir(), ".claude", "channels", "gateway"), "door.json"), "utf8")) } catch { return null }
}
