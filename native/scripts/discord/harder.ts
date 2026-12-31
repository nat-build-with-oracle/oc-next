// The harder cases of ../discord.sh: bun harder.ts field|buttons|lines FOLDER
import { existsSync, mkdirSync, writeFileSync } from "fs"
import { join } from "path"
import { DM, DM2, FERN, OTTER, PERSON, WREN, app, check, count, data, discord, five, folder, h, hands, heard, hears, holding, home, hour, look, number, online, out, own, pane, pieces, play, press, reason, register, runs, said, same, screen, stands, start, step, talk, text, typed, until, words } from "./stage"

const says = (words: string, chat = DM, bot = FERN) => discord.says(chat, PERSON, words, {}, bot)
/** the row of the field, as one sees it */
const field = async (w: string) => (await screen(w)).split("\n").filter(l => l.startsWith("❯")).at(-1)?.replace(/\u00a0/g, " ").trim() ?? ""
const starts = (w: string, words: string) => h("agent", "prompt", pane[w], words)
const works = (w: string) => until(async () => (await screen(w)).includes("esc to interrupt"))
const times = (words: string) => pieces().filter(l => l.includes(words)).length
/** nobody answers this one, whatever comes later */
const leaves = (words: string) => hands.answered.set(number(words), "left")
const isLine = (l: string, stand: string, id: string) => l.includes(`MAIL fern ${stand} ${id} `)

await play({
  // ── what stands in the terminal of the oracle at the moment in which a message comes ──
  field: { live: ["fern"], bots: ["fern"], async run() {
    // The app has seen it free, and nothing has waited since: it has no reason to look again, and what it knows is old
    check("it was seen free", await until(async () => /BOT fern live free/.test(await look())), await look())
    await Bun.sleep(1500); await starts("fern", "LONG a moment ago"); const began = await works("fern"), one = says("came a moment later")
    check("it has begun to work a moment ago, and a message comes: it waits", began && await reason("fern", /works/), await look())
    await Bun.sleep(4000)
    check("nothing goes into its terminal until it is through", typed() === 0 && await stands("fern", "waits") === 1, { typed: text(join(out, "typed")), now: await look() })
    await press("fern", "Escape")
    check("then it goes, once", await hears("came a moment later") && await until(() => discord.said(DM).includes("answer to came a moment later")) && typed() === 1, await look())

    await h("pane", "send-text", pane.fern, "half a thought of"); await until(async () => (await field("fern")).includes("half a thought"))
    says("while somebody writes")
    check("half-written words stand in the field: the message waits for them", await reason("fern", /typing/), await look())
    await Bun.sleep(5000)
    check("they stay as they are, and nobody sends them", await field("fern") === "❯ half a thought of" && !text(heard).includes("half a thought") && typed() === 1, { field: await field("fern"), typed: typed() })
    await press("fern", "ctrl+u")
    check("the field is empty: it goes", await hears("while somebody writes") && await until(() => discord.said(DM).length === 2) && !text(heard).includes("half a thought"), await look())

    await starts("fern", "ASK me"); await until(async () => (await screen("fern")).includes("Which colour"))
    says("while it asks")
    check("a question stands there: it waits", await reason("fern", /asks/) && (await Bun.sleep(3000), typed() === 2) && (await screen("fern")).includes("Which colour"), await look())
    await press("fern", "Enter")
    check("it is answered: it goes", await hears("while it asks", 25000) && text(talk("fern")).includes("You like Red") && await until(() => discord.said(DM).length === 3), await look())

    says("see @/etc/hosts and tell"); await hears("etc/hosts")
    check("no @ that would read a file", number("see @ /etc/hosts and tell") !== "" && !pieces().some(l => l.includes("@/etc")), pieces().at(-1))
    await until(() => discord.said(DM).length === 4)

    // a usage limit
    own("fern", `You've hit your session limit · resets ${hour(2)}`); const l = says("at its limit")
    check("a usage limit whose end is to come: it waits", await reason("fern", /limit/), await look())
    step("now=fern"); await Bun.sleep(4000)
    check("also with \"send now\"", typed() === 4 && await stands("fern", "waits") === 1, { l, typed: typed(), now: await look() })
    own("fern", `You've hit your session limit · resets ${hour(-2)}`, 3 * 3600); step("now=fern")
    check("its end is over: it goes", await hears("at its limit") && await until(() => discord.said(DM).length === 5), await look())
    // the limit is what it says to the piece
    hands.isAwake = false; says("runs into the limit"); await hears("runs into the limit"); own("fern", `You've hit your session limit · resets ${hour(2)}`); leaves("runs into the limit"); hands.isAwake = true
    const again = await reason("fern", /limit/)
    await Bun.sleep(3500)
    check("a limit that comes as the answer to a piece: the piece waits again", again && await stands("fern", "waits") === 1 && await stands("fern", "heard") === 0 && times("runs into the limit") === 1, await look())
    own("fern", `You've hit your session limit · resets ${hour(-2)}`, 3 * 3600); step("now=fern")
    check("and goes when the limit is over, and is answered", await until(() => times("runs into the limit") === 2) && await until(() => discord.said(DM).includes("answer to runs into the limit")), await look())

    own("fern", "Please run /login · API Error: 401"); const before = typed(); says("nobody is signed in")
    check("not signed in: it waits", await reason("fern", /signedOut/) && (await Bun.sleep(4000), typed() === before) && await stands("fern", "waits") === 1, await look())
    { // (the time in the line itself counts, not that of the file)
      const f = talk("fern"), l = text(f).trimEnd().split("\n"), x = JSON.parse(l.pop()!); x.timestamp = new Date(Date.now() - 700_000).toISOString(); writeFileSync(f, [...l, JSON.stringify(x)].join("\n") + "\n") }
    check("some time later it is tried by itself", await hears("nobody is signed in"), await look())
    await until(() => discord.said(DM).length === 7)

    await starts("fern", "BACK one"); await until(async () => (await screen("fern")).includes("to manage"))
    says("something runs behind")
    check("only something in the background runs: it goes", await hears("something runs behind") && await until(() => discord.said(DM).includes("answer to something runs behind")), await look())
    check("in all of this every message was given once, but for the one that met the limit", typed() === 9 && discord.said(DM).length === 8, { typed: text(join(out, "typed")), said: discord.said(DM) })
  } },

  // ── what a person can press, and what an oracle can say ──
  buttons: { live: ["fern"], bots: ["fern"], async run() {
    // (a message may be faster than the press: one looks whether it is held before one goes on)
    step("holds=fern"); await look(); says("held at first")
    check("held: it waits", await reason("fern", /held/) && (await Bun.sleep(2500), typed() === 0), await look())
    step("frees=fern")
    check("let go: it goes", await hears("held at first") && await until(() => discord.said(DM).length === 1), await look())

    step("holds=fern"); await look(); await starts("fern", "LONG work of its own"); await works("fern"); says("this is urgent"); await reason("fern", /held/)
    step("now=fern"); const isNow = await reason("fern", /works/); await Bun.sleep(3500)
    check("send now does not go into work", isNow && typed() === 1 && await stands("fern", "waits") === 1, await look())
    await press("fern", "Escape")
    check("but over a hold", await hears("this is urgent") && await until(() => discord.said(DM).length === 2), await look())

    const out1 = says("this one is taken out"), stays = says("this one stays"); await until(async () => await stands("fern", "waits") === 2)
    step(`takesOut=fern,${out1}`); await until(async () => await stands("fern", "waits") === 1); step("frees=fern")
    check("taken out while it waited: it never goes, and the one beside it does", await hears("this one stays") && await until(() => discord.said(DM).length === 3) && (await Bun.sleep(2500), times("this one is taken out") === 0) && !(await look()).includes(out1), { stays, now: await look() })

    hands.isAwake = false; const quiet = says("nobody answered this"); await hears("nobody answered this")
    const isQuiet = await until(async () => isLine(await look(), "heard quiet", quiet), 15000); leaves("nobody answered this"); hands.isAwake = true
    step(`again=fern,${quiet}`)
    check("heard without an answer, and sent again: given once more, and answered", isQuiet && await until(() => times("nobody answered this") === 2) && await until(() => discord.said(DM).includes("answer to nobody answered this")) && (await Bun.sleep(2500), times("nobody answered this") === 2), await look())

    step("holds=fern"); await look(); const old = says("this one gets old"); await until(async () => await stands("fern", "waits") === 1); step("hours=fern,0.0005")
    const isOld = await until(async () => isLine(await look(), "givenUp", old)), sign = () => discord.calls.some(c => c.method === "PUT" && c.path === `/channels/${DM}/messages/${old}/reactions/${encodeURIComponent("⌛")}/@me`)
    step("frees=fern")
    check("given up: the sign stands in Discord, and it is not given", isOld && await until(sign) && (await Bun.sleep(2500), times("this one gets old") === 0), { isOld, sign: sign(), now: await look() })
    step("hours=fern,24"); step(`again=fern,${old}`)
    check("sent again: it goes", await hears("this one gets old") && await until(() => discord.said(DM).includes("answer to this one gets old")), await look())

    // what an oracle can do with its command
    const cmd = join(data, "discord/discord"), n = number("this one gets old"), had = discord.said(DM).length, twice = await runs(`${cmd} answer ${n} "once more"`)
    check("the answer given twice: Discord has it once, and the command says so", twice.code !== 0 && twice.said.includes("answered already") && discord.said(DM).length === had, twice)
    const more = await runs(`${cmd} more ${n} "one thing to add"`)
    check("\"more\" adds one", more.code === 0 && await until(() => discord.said(DM).at(-1) === "one thing to add") && discord.said(DM).length === had + 1, more)
    const nobody = await runs(`${cmd} answer ZZZZZZ "hello"`)
    check("a number that is not known is refused", nobody.code !== 0 && nobody.said.includes("no message #ZZZZZZ"), nobody)

    hands.isAwake = false; says("a long one please"); await hears("a long one please"); const m = number("a long one please"), long = await runs(`${cmd} answer ${m} - <<'${m}'\n${"x".repeat(9000)}\n${m}\n`)
    check("an answer of 9000 letters is refused, and nothing of it goes out", long.code !== 0 && long.said.includes("too long") && discord.said(DM).length === had + 1, long)
    // the command exactly as it stands in the letter
    const line = /with: (.+? - <<'(\w+)') then your words/.exec(pieces().at(-1) ?? ""), answer = "first line\nEND\n`date` and $(date) and $HOME \"quoted\" 'single' \\n\nlast line"
    const r = await runs(`${line?.[1]}\n${answer}\n${line?.[2]}\necho AFTER\n`)
    check("an answer with END, `date` and $(date) in it arrives word for word", line?.[2] === m && r.code === 0 && r.said.endsWith("AFTER") && await until(() => discord.said(DM).length === had + 2) && discord.said(DM).at(-1)?.trimEnd() === answer, { r, line: line?.[1], got: discord.said(DM).at(-1) })

    says("asked before it was closed"); await hears("asked before it was closed"); const k = number("asked before it was closed")
    app!.kill(9); await app!.exited
    const late = await runs(`${cmd} answer ${k} "said while it was closed"`), none = discord.said(DM).length
    start()
    check("the app is closed and the oracle answers: it is written down", late.said.includes("written down") && none === had + 2, late)
    const isOut = await until(() => discord.said(DM).includes("said while it was closed"), 30000); await Bun.sleep(3000)
    check("and goes out after the next start, once", isOut && discord.said(DM).filter(x => x === "said while it was closed").length === 1 && await until(async () => await stands("fern", "answered") >= 1), discord.said(DM).slice(-3))
  } },

  // ── the gateway, tokens, two with one name, and those that sleep ──
  lines: { live: ["fern", "otter"], bots: ["fern", "otter"], async run() {
    await starts("fern", "LONG work of its own"); await works("fern")
    const all = five("before"); await until(async () => await stands("fern", "waits") === 5)
    const pid = () => Number(text(join(data, "discord/gateway.pid"))), first = pid(); process.kill(first, "SIGKILL")
    all.push(...five("after"))
    check("the gateway is killed: it is started again by itself", await until(() => pid() > 1 && pid() !== first, 20000) && await online("fern") && await online("otter"), { first, now: pid() })
    check("five waited and five more came: all ten wait", await until(async () => await stands("fern", "waits") === 10, 40000), await look())
    await press("fern", "Escape"); await until(() => pieces().flatMap(words).length >= 10, 20000); await Bun.sleep(1500)
    check("all ten come, once each and in order", same(pieces().flatMap(words), all) && await until(async () => await stands("fern", "answered") === 10), pieces().map(words))

    // tokens
    const bad = "token-mo\u200bth"; mkdirSync(folder("moth"), { recursive: true })
    step("token=fern,token-otter"); step(`token=fern,${bad}`); step(`register=moth,${folder("moth")},token-otter,${PERSON}`)
    await until(() => count(text(said), "TOKEN ") === 2 && text(said).includes("REGISTER moth"))
    check("a token that another bot has is refused, and one with a letter that nobody sees", same(text(said).split("\n").filter(l => l.startsWith("TOKEN")), ["TOKEN twice", "TOKEN token"]) && text(said).includes("REGISTER moth twice"), text(said).split("\n").filter(l => /^(TOKEN|REGISTER)/.test(l)))
    check("and neither stands in any file", !holding(out, [bad, "token-otter"]).length, holding(out, [bad, "token-otter"]))

    // what a person wrote into the rules by hand
    const rules = join(data, "discord/access-fern.json"), a = JSON.parse(text(rules)); a.groups["500"] = { requireMention: false }; a.mentionPatterns = ["^fern,"]; writeFileSync(rules, JSON.stringify(a))
    step("token=fern,token-fern"); await until(() => count(text(said), "TOKEN ok") === 1); await register("fern"); const b = JSON.parse(text(rules))
    check("a new token, and registered again: what a person added to the rules stays", b.groups["500"]?.requireMention === false && same(b.mentionPatterns ?? [], ["^fern,"]) && same(b.allowFrom, [PERSON]) && await online("fern"), b)

    // two folders of the same last name
    const twin = join(home, "Code/github.com/other-co/otter-oracle"); mkdirSync(twin, { recursive: true })
    pane.wren = (await h("workspace", "create", "--cwd", twin, "--label", "wren", "--no-focus")).result.root_pane.pane_id
    await h("agent", "start", "wren", "--kind", "claude", "--pane", pane.wren, "--timeout", "30000", "--", "--dangerously-skip-permissions")
    step(`register=,${twin},token-wren,${PERSON}`); await until(() => text(said).includes("REGISTER otter-oracle"), 20000); await online("otter-oracle")
    says("for the first of two", DM2, OTTER); says("for the second of two", "702", WREN)
    const both = await until(() => discord.said(DM2).length === 1 && discord.said("702").length === 1, 20000), who = (w: string) => /^SAID (\w+)/.exec(pieces().find(l => l.includes(w)) ?? "")?.[1]
    check("two oracles whose folders have the same last name: two bots, and each hears its own", both && !!who("the first of two") && who("the first of two") !== who("the second of two") && text(heard).includes(`in ${twin}`), { both, a: who("the first of two"), b: who("the second of two"), now: await look() })

    const third = join(home, "Code/github.com/third-co/otter-oracle"); mkdirSync(third, { recursive: true })
    step(`register=,${third},token-nobody,${PERSON}`); await until(() => text(said).includes("REGISTER third-co"), 20000)
    check("and the app itself gives each a name of its own", text(said).includes("REGISTER otter-oracle ok") && text(said).includes("REGISTER third-co-otter-oracle ok"), text(said).split("\n").filter(l => l.startsWith("REGISTER")))

    // it sleeps with half a sentence in its field
    const other = (await h("agent", "list")).result?.agents?.length
    await h("pane", "send-text", pane.otter, "half a thought of"); await Bun.sleep(300); step("nap=otter"); await until(() => count(text(said), "NAP ") === 1, 25000)
    step("wakes=otter"); await until(async () => /BOT otter live asleep/.test(await look())); says("wakes you", DM2, OTTER)
    check("a message wakes one that sleeps, and it answers", text(said).includes("NAP ok") && await until(() => discord.said(DM2).includes("answer to wakes you"), 40000), { other, now: await look() })
    const panes = async () => ((await h("pane", "list")).result?.panes ?? []).filter((p: any) => p.cwd === folder("otter")).map((p: any) => p.pane_id) as string[]
    pane.otter = (await panes())[0] ?? pane.otter
    check("the half-written words stand in its field again, and were not sent", await until(async () => await field("otter") === "❯ half a thought of", 8000) && !text(heard).includes("half a thought"), await screen("otter"))

    // it is to be woken, and stops at a question
    await press("otter", "ctrl+u"); step("nap=otter"); await until(() => count(text(said), "NAP ") === 2, 25000); await until(async () => /BOT otter live asleep/.test(await look()))
    writeFileSync(join(folder("otter"), ".trust"), ""); says("before the question", DM2, OTTER)
    const stops = await until(async () => { pane.otter = (await panes())[0] ?? pane.otter; return (await screen("otter")).includes("Trust this folder") }, 40000)
    const isSaid = await reason("otter", /asks|trust/, 60000), now = await look()
    check("one that stops at a question: the app lives, says so, and has the message still", stops && app!.exitCode === null && isSaid && count(now, "MAIL otter waits") === 1 && times("before the question") === 0, { stops, now })
    console.log("     it says:", now.split("\n").filter(l => l.startsWith("MAIL otter waits") || l.startsWith("BOT otter")).join(" / "))
    await press("otter", "Down"); await Bun.sleep(200); await press("otter", "Enter"); await until(() => !existsSync(join(folder("otter"), ".trust")))
    // (who is there is looked up once a minute at the least, and nobody presses anything here)
    check("the question is answered: the message goes by itself, once", await until(() => discord.said(DM2).includes("answer to before the question"), 75000) && times("before the question") === 1, { now: await look(), screen: await screen("otter") })
  } },
})
