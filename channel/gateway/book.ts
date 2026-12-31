// What the gateway must not forget: every message until somebody has heard it, every answer until Discord has it, and where it stood in Discord's events.
import { Database } from "bun:sqlite"
import { chmodSync } from "fs"
import type { Place } from "./discord"
import type { Room } from "./gate"

export type Mail = { bot: string; id: string; chat: string; text: string; meta: Record<string, string>; state: "waiting" | "passed" | "heard"; life: string | null; at: number }
export type Out = { n: number; bot: string; method: string; path: string; body: any }

export class Book {
  private db: Database
  constructor(file: string) {
    this.db = new Database(file, { create: true })
    chmodSync(file, 0o600)
    this.db.exec(`pragma journal_mode = wal; pragma busy_timeout = 3000;
      create table if not exists mail (bot text, id text, chat text, text text, meta text, state text, life text, at integer, primary key (bot, id));
      create table if not exists out (n integer primary key autoincrement, bot text, method text, path text, body text, state text, at integer);
      create table if not exists place (bot text primary key, session text, url text, seq integer, me text);
      create table if not exists holder (bot text primary key, life text);
      create table if not exists room (bot text, id text, parent text, guild text, name text, person text, last text, joined integer, threads integer, deaf integer, instead text, primary key (bot, id));
      create table if not exists ask (bot text, id text, life text, tool text, about text, input text, state text, primary key (bot, id, life));`)
  }
  /** all of it or nothing: a message and the number of its event belong together */
  together(what: () => void) { this.db.transaction(what)() }
  close() { this.db.close() }

  place(bot: string): Place | null { return this.db.query("select session, url, seq, me from place where bot = ?").get(bot) as Place | null }
  setPlace(bot: string, p: Place) { this.db.query("insert or replace into place values (?, ?, ?, ?, ?)").run(bot, p.session, p.url, p.seq, p.me) }

  /** the Claude Code that hears and speaks for the bot */
  holder(bot: string) { return (this.db.query("select life from holder where bot = ?").get(bot) as any)?.life as string | undefined }
  setHolder(bot: string, life: string) { this.db.query("insert or replace into holder values (?, ?)").run(bot, life) }

  /** false: it is there already. Discord may send an event twice, and a message fetched afterwards may have come by itself, too */
  add(bot: string, id: string, chat: string, text: string, meta: Record<string, string>) {
    return this.db.query("insert or ignore into mail values (?, ?, ?, ?, ?, 'waiting', null, ?)").run(bot, id, chat, text, JSON.stringify(meta), Date.now()).changes > 0
  }
  private mails(where: string, ...a: any[]): Mail[] { return (this.db.query(`select * from mail where ${where} order by length(id), id`).all(...a) as any[]).map(m => ({ ...m, meta: JSON.parse(m.meta) })) }
  waiting(bot: string) { return this.mails("bot = ? and state = 'waiting'", bot) }
  passed(bot: string) { return this.mails("bot = ? and state = 'passed'", bot) }
  pass(bot: string, id: string, life: string) { this.db.query("update mail set state = 'passed', life = ? where bot = ? and id = ? and state = 'waiting'").run(life, bot, id) }
  heard(bot: string, id: string, life: string) { return this.db.query("update mail set state = 'heard' where bot = ? and id = ? and life = ? and state = 'passed'").run(bot, id, life).changes > 0 }
  /** the Claude Code it was given to has ended without having heard it */
  back(bot: string, life: string) { return this.db.query("update mail set state = 'waiting', life = null where bot = ? and life = ? and state = 'passed'").run(bot, life).changes }

  room(bot: string, id: string): (Room & { name: string | null }) | null { return this.db.query("select parent, guild, name, person as 'with', joined, threads from room where bot = ? and id = ?").get(bot, id) as any }
  rooms(bot: string) { return this.db.query("select id, last from room where bot = ? and last is not null").all(bot) as { id: string; last: string }[] }
  setRoom(bot: string, id: string, r: Room & { name?: string | null }) {
    this.db.query(`insert into room (bot, id, parent, guild, name, person) values (?1, ?2, ?3, ?4, ?5, ?6) on conflict do update set parent = coalesce(?3, parent), guild = coalesce(?4, guild), name = coalesce(?5, name), person = coalesce(?6, person)`)
      .run(bot, id, r.parent ?? null, r.guild ?? null, r.name ?? null, r.with ?? null)
  }
  /** one thing that is remembered of a room. deaf: `!ears off`; instead: the thread could not be opened, and what is meant for it goes here */
  mark(bot: string, id: string, what: "joined" | "threads" | "deaf" | "instead", value: number | string | null) { this.db.query(`insert into room (bot, id, ${what}) values (?1, ?2, ?3) on conflict do update set ${what} = ?3`).run(bot, id, value) }
  isDeaf(bot: string, id: string) { return !!(this.db.query("select deaf from room where bot = ? and id = ?").get(bot, id) as any)?.deaf }
  instead(bot: string, id: string) { return (this.db.query("select instead from room where bot = ? and id = ?").get(bot, id) as any)?.instead as string | null | undefined }
  /** (numbers of 64 bits, as words: the longer one is the larger one) */
  setLast(bot: string, id: string, last: string) { this.db.query("update room set last = ?3 where bot = ?1 and id = ?2 and (last is null or length(last) < length(?3) or (length(last) = length(?3) and last < ?3))").run(bot, id, last) }

  setFirst(bot: string, id: string, last: string) { this.db.query("update room set last = ?3 where bot = ?1 and id = ?2 and last is null").run(bot, id, last) }

  send(bot: string, method: string, path: string, body: any) { return Number(this.db.query("insert into out (bot, method, path, body, state, at) values (?, ?, ?, ?, 'waiting', ?)").run(bot, method, path, JSON.stringify(body ?? null), Date.now()).lastInsertRowid) }
  next(bot: string): Out | null { const o = this.db.query("select * from out where bot = ? and state = 'waiting' order by n limit 1").get(bot) as any; return o && { ...o, body: JSON.parse(o.body) } }
  sent(n: number, state: "sent" | "refused") { this.db.query("update out set state = ?, body = 'null' where n = ?").run(state, n) }
  unsent(bot: string) { return (this.db.query("select count(*) as c from out where bot = ? and state = 'waiting'").get(bot) as any).c as number }

  ask(bot: string, id: string, life: string, tool: string, about: string, input: string) { this.db.query("insert or replace into ask values (?, ?, ?, ?, ?, ?, 'open')").run(bot, id, life, tool, about, input) }
  asked(bot: string, id: string) { return this.db.query("select * from ask where bot = ? and id = ? order by rowid desc limit 1").get(bot, id) as { life: string; tool: string; about: string; input: string; state: string } | null }
  /** true for the first answer alone */
  decide(bot: string, id: string, life: string) { return this.db.query("update ask set state = 'answered' where bot = ? and id = ? and life = ? and state = 'open'").run(bot, id, life).changes > 0 }

  /** what was heard and sent goes after a week */
  tidy() { const old = Date.now() - 7 * 86_400_000; this.db.query("delete from mail where state = 'heard' and at < ?").run(old); this.db.query("delete from out where state != 'waiting' and at < ?").run(old) }
}
