// Who may speak to a bot. The rules and the file (access.json) are those of Claude Code's official Discord plugin
// (anthropics/claude-plugins-official, Apache-2.0, see ../NOTICE), so a bot brings its own file along; `guilds` and `deny` come from our fork of it.
// What cannot be read lets nobody in. Pairing by a code is not here: a person writes the list.
import { readFileSync } from "fs"

export type Policy = { requireMention?: boolean; allowFrom?: string[]; deny?: boolean; threadOnMention?: boolean }
export type Access = { dmPolicy?: string; allowFrom: string[]; groups: Record<string, Policy>; guilds: Record<string, Policy>; mentionPatterns: string[] }
/** what is known of a chat: the room a thread belongs to, and its server. No server: a direct message, and with whom */
export type Room = {
  parent?: string | null; guild?: string | null; with?: string | null
  /** a thread it opened, or was called into: it hears everything there without being addressed */
  joined?: number | null
  /** `!thread on` (1) and `!thread off` (0); null: as access.json says */
  threads?: number | null
}

const list = (x: unknown): string[] => Array.isArray(x) ? x.map(String) : []
const map = (x: unknown): any => x && typeof x === "object" && !Array.isArray(x) ? x : {}
export function access(file: string): Access {
  let a: any = {}
  try { a = map(JSON.parse(readFileSync(file, "utf8"))) } catch {}
  return { dmPolicy: a.dmPolicy, allowFrom: list(a.allowFrom), groups: map(a.groups), guilds: map(a.guilds), mentionPatterns: list(a.mentionPatterns) }
}
export function policy(a: Access, chat: string, r: Room): Policy | null {
  const all = [a.groups[chat], r.parent ? a.groups[r.parent] : undefined, a.groups["*"], r.guild ? a.guilds[r.guild] : undefined].filter(Boolean) as Policy[]
  return all.length && !all[0].deny && !(r.parent && a.groups[r.parent]?.deny) ? all[0] : null
}
export function mentions(m: any, me: string, a: Access): boolean {
  if (m.mentions?.some((u: any) => u.id === me) || (m.message_reference?.type !== 1 && m.referenced_message?.author?.id === me)) return true
  return a.mentionPatterns.some(p => { try { return new RegExp(p, "i").test(m.content ?? "") } catch { return false } })
}
/** null: it may come in. Else why not */
export function closed(m: any, a: Access, r: Room, me: string): string | null {
  if (a.dmPolicy === "disabled") return "closed"
  if (!m.author?.id || m.author.bot || m.webhook_id || m.author.id === me) return "not a person"
  if (m.type && m.type !== 19) return "a note of Discord's own"
  if (!r.guild) return a.allowFrom.includes(m.author.id) ? null : "not on the list"
  const p = policy(a, m.channel_id, r)
  if (!p) return "not this room"
  if (p.allowFrom?.length && !list(p.allowFrom).includes(m.author.id)) return "not on the room's list"
  if ((p.requireMention ?? true) && !r.joined && !mentions(m, me, a)) return "not addressed"
  return null
}
/** a bot writes only where it may also be spoken to */
export const mayWrite = (chat: string, a: Access, r: Room | null) => !!r && a.dmPolicy !== "disabled" && (r.guild ? !!policy(a, chat, r) : !!r.with && a.allowFrom.includes(r.with))
/** who may answer whether something may run: only those on the bot's own list, never everybody in a room */
export const mayDecide = (person: string | undefined, a: Access) => !!person && a.dmPolicy !== "disabled" && a.allowFrom.includes(person)
