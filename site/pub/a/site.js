// The crew on top does what the app is for: somebody waves, one answers, they go on.
const stage = document.querySelector(".stage"), crew = stage.querySelector(".crew"), W = JSON.parse(stage.dataset.words)
const poses = { works: "side", rests: "sit", needs: "wave", glad: "cheer" }
const all = ["#2F7F8C", "#F4651B", "#7A4FB0", "#C7374A", "#3E8F5C", "#2F6FD0"].map((c, i) => {
  const b = document.createElement("button"); b.type = "button"; b.style.setProperty("--c", c); b.style.setProperty("--d", -i * .37 + "s")
  b.innerHTML = '<span class="cat"></span><span class="lap"></span><span class="zz">z</span><span class="bang">!</span>'
  crew.append(b); return { b, name: W.names[i], i }
})
let talk, asked = 0
const put = (k, how) => {
  k.how = how; k.b.className = "k " + how + " " + poses[how]
  k.b.setAttribute("aria-label", k.name + ", " + (W[how] || ""))
  for (const n of ["works", "rests", "needs"]) stage.querySelector(`[data-n=${n}]`).textContent = seen().filter(k => k.how === n || n === "works" && k.how === "glad").length
}
const seen = () => all.filter(k => k.b.offsetParent !== null || !k.how)
const close = () => { talk?.remove(); talk = null }
const say = (k, words, choices) => {
  close(); talk = document.createElement("div"); talk.className = "talk"
  const p = document.createElement("p"); p.textContent = k.name + ": " + words; talk.append(p)
  if (choices) { const d = document.createElement("div"); for (const c of choices) { const b = document.createElement("button"); b.type = "button"; b.textContent = c; b.onclick = () => answered(k); d.append(b) } talk.append(d) }
  stage.append(talk)
  const s = stage.getBoundingClientRect(), r = k.b.getBoundingClientRect(), wide = talk.offsetWidth
  talk.style.left = Math.max(0, Math.min(s.width - wide, r.left - s.left + r.width / 2 - wide / 2)) + "px"
  talk.style.bottom = s.bottom - r.top + (k.how === "needs" ? 34 : 14) + "px"
  if (choices) talk.querySelector("button").focus({ preventScroll: true })
}
const answered = k => {
  close(); put(k, "glad"); k.b.focus({ preventScroll: true }); setTimeout(() => put(k, "works"), 1500)
  // somebody else needs a word after a while, as it is
  setTimeout(() => { const w = seen().filter(o => o !== k && o.how === "works"); if (w.length) put(w[Math.floor(Math.random() * w.length)], "needs") }, 5200)
}
for (const k of all) k.b.onclick = () => {
  if (k.how === "needs") { const q = W.asks[asked++ % W.asks.length]; say(k, q[0], q.slice(1)) }
  else if (k.how === "rests") { put(k, "works"); say(k, W.woke) }
  else say(k, W.does[k.i])
}
document.addEventListener("click", e => { if (talk && !talk.contains(e.target) && !crew.contains(e.target)) close() })
document.addEventListener("keydown", e => { if (e.key === "Escape") close() })
all.forEach((k, i) => put(k, i === 1 ? "needs" : i === 3 ? "rests" : "works")); all.forEach(k => put(k, k.how))
let width = innerWidth
addEventListener("resize", () => { if (innerWidth === width) return; width = innerWidth; close(); all.forEach(k => put(k, k.how)) })
const copy = document.querySelector(".paste button"), was = copy.textContent
copy.onclick = async () => {
  const pre = document.querySelector(".paste pre")
  try { await navigator.clipboard.writeText(pre.textContent); copy.textContent = copy.dataset.done; setTimeout(() => copy.textContent = was, 2500) }
  catch { getSelection().selectAllChildren(pre) }
}
for (const b of document.querySelectorAll(".type")) b.onclick = async () => {
  try { await navigator.clipboard.writeText(b.textContent); b.classList.add("did"); setTimeout(() => b.classList.remove("did"), 1200) } catch { getSelection().selectAllChildren(b) }
}
