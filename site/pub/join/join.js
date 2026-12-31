// The key of a shared chat stands behind # in the address: v1.ROOM.KEY (native/Sources/OracleCore/Share/ShareSeal.swift). It goes from here into the app and nowhere else.
const words = {
  en: { h: "A friend invites you to a chat", p: "Open it in Oracle Desk. You see the chat live and work on it together.", open: "Open in Oracle Desk", copy: "Copy the link", copied: "Copied", key: "This link is a key. Please do not pass it on.",
    no: "You do not have the app yet?", no_p: "Get Oracle Desk for your Mac, open it once, then come back here. You need nothing else: no account, no server. On an iPad or iPhone ask your friend for an invitation in TestFlight.", get: "Get Oracle Desk", bad: "This link is not complete", bad_p: "Ask your friend for a new one, and copy all of it.", other: "ไทย" },
  th: { h: "เพื่อนชวนคุณเข้าแชท", p: "เปิดใน Oracle Desk แล้วเห็นแชทสด ๆ ทำงานด้วยกันได้เลย", open: "เปิดใน Oracle Desk", copy: "คัดลอกลิงก์", copied: "คัดลอกแล้ว", key: "ลิงก์นี้เป็นกุญแจ อย่าส่งต่อให้คนอื่น",
    no: "ยังไม่มีแอปใช่ไหม", no_p: "โหลด Oracle Desk ลง Mac เปิดหนึ่งครั้ง แล้วกลับมาที่หน้านี้ ไม่ต้องสมัคร ไม่ต้องตั้งเซิร์ฟเวอร์ ถ้าใช้ iPad หรือ iPhone ให้เพื่อนเชิญผ่าน TestFlight", get: "โหลด Oracle Desk", bad: "ลิงก์นี้ไม่ครบ", bad_p: "ขอเพื่อนส่งใหม่ แล้วคัดลอกมาให้ครบทั้งเส้น", other: "English" },
}
const $ = id => document.getElementById(id), key = location.hash.slice(1) || history.state?.key || "", whole = `${location.origin}${location.pathname}#${key}`, isGood = /^v1\.[0-9a-f]{32}\.[A-Za-z0-9_-]{43}$/.test(key)
// (out of the address, so that it does not lie in the history that a browser may carry to other devices; this tab still knows it after a reload)
if (isGood) history.replaceState({ key }, "", location.pathname)
let lang = (navigator.language || "").startsWith("th") ? "th" : "en"
function say() {
  document.documentElement.lang = lang
  for (const e of document.querySelectorAll("[data-w]")) e.textContent = words[lang][e.dataset.w]
  $("lang").textContent = words[lang].other
  $("good").hidden = !isGood; $("bad").hidden = isGood
  if (isGood) $("open").href = `oracle-desk://join#${key}`
}
$("lang").onclick = () => { lang = lang === "th" ? "en" : "th"; say() }
$("copy").onclick = async () => { try { await navigator.clipboard.writeText(whole); $("copy").textContent = words[lang].copied } catch { prompt("", whole) } }
say()
