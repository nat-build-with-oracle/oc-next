// The invitation stands behind # in the address: v1.KEY.CARD (native/Sources/OracleShare/ShareSeal.swift). The CARD says who invites whom, for the eyes. All of it goes from here into the app and nowhere else.
const words = {
  en: { h: c => `${c.h} invites you to a chat with ${c.c}`, h0: "A friend invites you to a chat", p: c => `${c.c} is an AI that works on ${c.h}'s computer. You see the two of them talk, live, in the app Oracle Desk.`, p0: "You see your friend talk with their AI, live, in the app Oracle Desk.",
    get: "Get Oracle Desk", get_mac: "Free, for a Mac with Apple silicon and macOS 26 or later. Open it once. The first time the Mac stops it: go to System Settings, Privacy & Security, and press Open Anyway. Then come back here.",
    get_touch: "On an iPad or iPhone (from version 26 on) ask your friend to invite you through TestFlight. Install it, then come back here.",
    open: "Open the chat", open_p: "You have the app already? Then press here at once.", no: "Nothing happened? The app is not on this device yet, or it is an older one. Do 1 first, or copy the link and paste it into the app.",
    until: t => `This link is for you alone, until ${t}. Please do not pass it on.`, alone: "This link is for you alone. Please do not pass it on.",
    over: "This invitation is closed", over_p: "Its time is over. Ask your friend for a new link.", cut: "This link is not complete", cut_p: "Copy all of it out of your friend's message, or ask for it once more.", newer: "This invitation needs a newer app", newer_p: "Update Oracle Desk first, then press 2.",
    other: "Open it on a Mac, an iPad or an iPhone", other_p: "Oracle Desk runs on those. Send this link to yourself and open it there: it stays good.", inside: "Open this page in Safari first", inside_p: "The browser inside this app does not let the button through. Copy the link and paste it into Safari.", copy: "Copy the link", copied: "Copied", lang: "ไทย" },
  th: { h: c => `${c.h} ชวนคุณเข้าแชทกับ ${c.c}`, h0: "เพื่อนชวนคุณเข้าแชท", p: c => `${c.c} เป็น AI ที่ทำงานอยู่บนคอมของ ${c.h} คุณจะเห็นทั้งสองคุยกันสด ๆ ในแอป Oracle Desk`, p0: "คุณจะเห็นเพื่อนคุยกับ AI ของเขาสด ๆ ในแอป Oracle Desk",
    get: "โหลด Oracle Desk", get_mac: "ฟรี ใช้กับ Mac ชิป Apple ที่เป็น macOS 26 ขึ้นไป โหลดแล้วเปิดหนึ่งครั้ง ครั้งแรก Mac จะไม่ให้เปิด ไปที่ System Settings, Privacy & Security กด Open Anyway แล้วกลับมาหน้านี้",
    get_touch: "ถ้าใช้ iPad หรือ iPhone (รุ่น 26 ขึ้นไป) ให้เพื่อนเชิญผ่าน TestFlight ลงเสร็จแล้วกลับมาหน้านี้",
    open: "เปิดแชท", open_p: "มีแอปอยู่แล้วกดตรงนี้ได้เลย", no: "ไม่มีอะไรเกิดขึ้นใช่ไหม แอปยังไม่อยู่ในเครื่อง หรือเป็นรุ่นเก่า ทำข้อ 1 ก่อน หรือคัดลอกลิงก์ไปวางในแอป",
    until: t => `ลิงก์นี้ของคุณคนเดียว ใช้ได้ถึง ${t} อย่าส่งต่อ`, alone: "ลิงก์นี้ของคุณคนเดียว อย่าส่งต่อ",
    over: "คำเชิญนี้ปิดไปแล้ว", over_p: "หมดเวลาแล้ว ขอลิงก์ใหม่จากเพื่อนได้เลย", cut: "ลิงก์นี้มาไม่ครบ", cut_p: "คัดลอกจากข้อความของเพื่อนมาให้ครบทั้งเส้น หรือให้ส่งมาอีกครั้ง", newer: "คำเชิญนี้ต้องใช้แอปรุ่นใหม่กว่า", newer_p: "อัปเดต Oracle Desk ก่อน แล้วกดข้อ 2",
    other: "เปิดบน Mac, iPad หรือ iPhone", other_p: "Oracle Desk มีบนเครื่องเหล่านั้น ส่งลิงก์นี้ให้ตัวเองแล้วไปเปิดที่นั่น ลิงก์ยังใช้ได้", inside: "เปิดหน้านี้ใน Safari ก่อน", inside_p: "เบราว์เซอร์ในแอปนี้กดปุ่มไม่ผ่าน คัดลอกลิงก์แล้วไปวางใน Safari", copy: "คัดลอกลิงก์", copied: "คัดลอกแล้ว", lang: "English" },
}
const $ = id => document.getElementById(id), ua = navigator.userAgent
// (an iPad calls itself a Mac)
const kind = /iPhone|iPad/.test(ua) || /Macintosh/.test(ua) && navigator.maxTouchPoints > 1 ? "touch" : /Macintosh/.test(ua) ? "mac" : "other", isInside = /FBAN|FBAV|FB_IAB|Instagram|Messenger|\bLine\//.test(ua)
const said = location.hash.slice(1) || history.state?.said || "", whole = `${location.origin}${location.pathname}#${said}`
// (out of the address, so that it does not lie in the history that a browser may carry to other devices; this tab still knows it after a reload)
if (location.hash) history.replaceState({ said }, "", location.pathname)

// whoever made the link up may have written anything: short, nothing that turns a line round, and text it stays
const plain = s => typeof s === "string" ? s.replace(/[\u0000-\u001f\u007f-\u009f\u061c\u200e\u200f\u2028-\u202e\u2060-\u206f\ufeff]/g, "").trim().slice(0, 40) : ""
function read() {
  const [v, key, card, more] = said.split(".")
  if (/^v\d+$/.test(v) && Number(v.slice(1)) > 1) return { stand: "newer" }
  if (v !== "v1" || !/^[\w-]{43}$/.test(key ?? "") || more !== undefined) return { stand: "cut" }
  if (card === undefined) return { stand: "good" }
  try {
    const c = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(Uint8Array.from(atob(card.replace(/-/g, "+").replace(/_/g, "/")), x => x.charCodeAt(0)))), h = plain(c.h), a = plain(c.c), u = Number.isFinite(c.u) && c.u < 1e11 ? c.u * 1000 : 0
    return { stand: u && u < Date.now() ? "over" : "good", card: h && a ? { h, c: a } : undefined, until: u }
  } catch { return { stand: "cut" } }
}
const { stand, card, until } = read()
let lang = (navigator.language || "").startsWith("th") ? "th" : "en", missed = false, copied = false
function say() {
  const w = words[lang], set = (id, s) => { $(id).textContent = s }, isGood = stand === "good" || stand === "newer", isHere = isGood && kind !== "other" && !isInside
  document.documentElement.lang = lang; document.body.dataset.stand = !isGood ? stand : kind === "other" ? "other" : isInside ? "inside" : missed ? "missed" : stand
  const [h, p] = !isGood ? [w[stand], w[stand + "_p"]] : kind === "other" ? [w.other, w.other_p] : isInside ? [w.inside, w.inside_p] : stand === "newer" ? [w.newer, w.newer_p] : card ? [w.h(card), w.p(card)] : [w.h0, w.p0]
  if (!isGood) $("cat").src = "../a/sit.webp"
  set("lang", w.lang); set("h", h); set("p", p)
  $("way").hidden = !isHere; $("get").hidden = kind !== "mac"; $("get_h").hidden = kind === "mac"; set("get", w.get); set("get_h", w.get); set("get_p", kind === "mac" ? w.get_mac : w.get_touch)
  if (lang === "th") $("get").href = "https://desk.buildwithoracle.com/th/"; else $("get").href = "https://desk.buildwithoracle.com/"
  set("open", w.open); $("open").href = `oracle-desk://join/#${said}`; set("open_p", missed ? w.no : w.open_p); $("open_p").className = missed ? "odd" : ""
  $("copy").hidden = !isGood || isHere && !missed; set("copy", copied ? w.copied : w.copy)
  set("foot", !isGood ? "" : until ? w.until(new Date(until).toLocaleString(lang === "th" ? "th-TH-u-ca-gregory" : "en-GB", { weekday: "short", hour: "2-digit", minute: "2-digit" })) : w.alone)
}
$("lang").onclick = () => { lang = lang === "th" ? "en" : "th"; say() }
$("copy").onclick = async () => { try { await navigator.clipboard.writeText(whole); copied = true; say() } catch { prompt("", whole) } }
// (no page can know whether an app is there. Is this one still in front after a moment, nothing has opened)
$("open").onclick = () => { let went = false; const goes = () => { went = true }; addEventListener("blur", goes, { once: true }); document.addEventListener("visibilitychange", goes, { once: true }); setTimeout(() => { if (!went) { missed = true; say() } }, 2500) }
say()
