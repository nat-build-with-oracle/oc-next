// The first three cases of ../discord.sh: bun check.ts work|restart|sleep FOLDER
import { join } from "path"
import { DM, DM2, FERN, OTTER, PERSON, ROOM, app, check, count, data, discord, five, h, hands, heard, look, online, out, pane, pieces, play, register, said, same, stands, start, step, text, until, words } from "./stage"

await play({
  work: { live: ["fern"], bots: ["fern"], async run() {
    await h("agent", "prompt", pane.fern, "LONG work of its own"); await until(async () => /BOT fern live works/.test(await look()))
    const all = five("busy")
    check("five come at once for one who works: all five wait, and the reason is its work", await until(async () => /MAIL fern waits \d+ works/.test(await look()) && await stands("fern", "waits") === 5), await look())
    await Bun.sleep(5000)
    check("five seconds later nothing has gone into its terminal", pieces().length === 0 && await stands("fern", "waits") === 5, pieces())
    await h("pane", "send-keys", pane.fern, "Escape")
    check("it is through: they are brought", await until(() => pieces().length > 0))
    check("the answer stands in Discord", await until(() => discord.said(DM).length > 0), text(said).slice(-800))
    await Bun.sleep(3000)
    check("once each, in order, in one piece", pieces().length === 1 && same(pieces().flatMap(words), all), pieces())
    check("one answer, and all five are answered", discord.said(DM).length === 1 && same([discord.said(DM)[0]], [`answer to ${all.join(" + ")}`]) && await stands("fern", "answered") === 5, discord.said(DM))
    // two rooms
    const tag = { guild_id: "1", mentions: [{ id: FERN }] }
    step("holds=fern"); await look()
    discord.says(DM, PERSON, "here a", {}, FERN); discord.says(ROOM, PERSON, "room b", tag); discord.says(DM, PERSON, "here c", {}, FERN)
    check("held by a person: they wait, though it is free", await until(async () => ((await look()).match(/MAIL fern waits \d+ held/g) ?? []).length === 3) && (await Bun.sleep(2500), pieces().length === 1), await look())
    step("frees=fern"); await until(() => pieces().length === 3 && discord.said(ROOM).length === 1, 20000)
    check("let go: each room is a piece of its own, and each answer lands in its own room", same(pieces().slice(1).map(l => words(l).join("+")), ["here a+here c", "room b"]) && same(discord.said(ROOM), ["answer to room b"]) && discord.said(DM).at(-1) === "answer to here a + here c", { p: pieces().slice(1), r: discord.said(ROOM) })
    // nobody answers
    hands.isAwake = false; discord.says(DM, PERSON, "nobody answers this", {}, FERN)
    check("heard and never answered: it says so, and it is not given again", await until(async () => await stands("fern", "heard quiet") === 1, 20000) && (await Bun.sleep(2500), count(text(heard), "nobody answers this") === 1), await look())
    discord.says(DM, PERSON, "/exit\n!ls \u001b[31mred", {}, FERN); await until(() => text(heard).includes("red"))
    check("words that look like commands are words", text(heard).includes("person100: /exit\\n  !ls [31mred") && !text(heard).includes("END "), pieces().at(-1))
  } },
  restart: { live: ["fern", "otter"], bots: ["fern"], async run() {
    await h("agent", "prompt", pane.fern, "LONG work of its own"); await until(async () => /BOT fern live works/.test(await look()))
    const all = five("before"); await until(async () => await stands("fern", "waits") === 5)
    const signed = discord.identified
    app!.kill(9); await app!.exited
    const away = five("while away")
    start()
    check("the app is killed and starts again: all ten wait", await until(async () => await stands("fern", "waits") === 10, 25000), await look())
    check("only one gateway runs, and nobody signed in anew", discord.identified === signed && count(Bun.spawnSync(["ps", "-axww", "-o", "command="]).stdout.toString(), join(data, "discord/gateway.json")) === 1, { signed, now: discord.identified })
    // another bot, while the first has some that wait and more come
    const during = five("meanwhile"), more = register("otter"); during.push(...five("still")); const isIn = await more
    check("another bot is registered meanwhile: both are online", isIn && await online("otter") && await online("fern"), text(said).slice(-500))
    check("and the first one lost nothing", await until(async () => await stands("fern", "waits") === 20, 15000), await look())
    const o = five("river", DM2, OTTER)
    check("the other one gets its own, and only those", await until(() => discord.said(DM2).length > 0) && same(pieces().flatMap(words), o), pieces())
    await h("pane", "send-keys", pane.fern, "Escape")
    await until(() => pieces().flatMap(words).length === 25, 25000); await Bun.sleep(1500)
    const mine = pieces().flatMap(words).filter(w => !w.startsWith("river"))
    check("then all twenty are brought, once each and in order, ten in a piece", same(mine, [...all, ...away, ...during]) && pieces().length === 3, pieces().map(l => words(l).length))
    check("all answered", await until(async () => await stands("fern", "answered") === 20), await look())
    // killed right when something was given
    hands.isAwake = false; discord.says(DM, PERSON, "given and killed", {}, FERN); await until(() => text(heard).includes("given and killed")); app!.kill(9); await app!.exited; start()
    await until(async () => /BOT fern live free/.test(await look()), 20000); await Bun.sleep(4000)
    check("killed with one in the oracle's hands: it is not given a second time", count(text(heard), "given and killed") === 1, await look())
    hands.isAwake = true
    check("and its answer still finds the way", await until(() => discord.said(DM).includes("answer to given and killed")), await look())
  } },
  sleep: { live: ["fern"], bots: ["fern"], async run() {
    await h("agent", "prompt", pane.fern, "Good evening"); await until(() => text(heard).includes("Good evening")); await Bun.sleep(500)
    step("nap=fern"); await until(() => /NAP (.*)\n/.test(text(said)), 20000)
    check("it sleeps", text(said).includes("NAP ok") && await until(async () => /BOT fern live asleep/.test(await look())) && text(heard).includes("END "), text(said).slice(-400))
    const all = five("night")
    check("five come for one who sleeps: they wait, its bot stays online, and nobody wakes it", await until(async () => await stands("fern", "waits") === 5 && (await look()).includes("asleep")) && (await Bun.sleep(3000), count(text(heard), "START ") === 1), await look())
    step("wakes=fern")
    check("the person allows it to be woken: it hears them", await until(() => pieces().length > 0, 40000), text(said).slice(-600) + text(join(out, "app.err")).slice(-300))
    await until(() => discord.said(DM).length > 0); await Bun.sleep(3000)
    check("woken once, in its own conversation", count(text(heard), "START ") === 2 && /START [\s\S]*START .*--resume/.test(text(heard)), text(heard))
    check("once each, in order, and answered", pieces().length === 1 && same(pieces().flatMap(words), all) && same(discord.said(DM), [`answer to ${all.join(" + ")}`]), pieces())
  } },
})
