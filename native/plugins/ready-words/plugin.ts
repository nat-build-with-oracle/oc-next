// Ready words: the person's own short sentences, in the menu of every oracle. One press on a line sends it; that is the app's own button, and nothing of it is heard here. It sees nobody, and
// it learns nothing by itself: a sentence comes when the person writes it, and goes when they take it away.
import { J, K, read } from "./json"
export function alloc(n: i32): usize { return heap.alloc(n) }
export function call(p: usize, n: i32): u64 {
  const b = String.UTF8.encode(answer(read(String.UTF8.decodeUnsafe(p, n))).text())
  return (u64(changetype<usize>(b)) << 32) | b.byteLength
}

/// so many there may be, as many as a menu has room for. And so long "Edit" stays on by itself, seconds
const MOST = 12, WHILE: f64 = 180

function first(th: bool): J[] {
  return th ? [J.str("ทำต่อเลย"), J.str("commit แล้ว push ที่มีอยู่เลย"), J.str("ต้องการอะไรจากเราบ้าง")] : [J.str("Go on"), J.str("Commit and push what you have"), J.str("What do you need from me?")]
}
function answer(q: J): J {
  const th = q.at("lang").s == "th", kept = q.at("store"), own = kept.at("all"), isOwn = own.k == K.List, all = isOwn ? own.all : first(th), edits = q.at("now").n - kept.at("edit").n < WHILE && kept.at("edit").k == K.Num
  if (q.at("call").s == "press") {
    const what = q.at("press").s, v = q.at("value").s, store = J.obj(), next: J[] = []
    for (let i = 0; i < all.length; i++) if (what != "drop" || i.toString() != v) next.push(all[i])
    if (what == "add" && v.length > 0 && next.length < MOST) next.push(J.str(v))
    // (the first three are in the language of the person until they change something)
    if (isOwn || what == "add" || what == "drop") store.set("all", J.list(next))
    if (what == "edit" || what == "drop") store.set("edit", q.at("now"))
    return J.obj().set("store", store)
  }
  // it has no word at the right of its line
  if (q.at("size").s == "row") return J.obj().set("view", new J())
  const parts: J[] = [], buttons: J[] = []
  if (edits) {
    const rows: J[] = []
    for (let i = 0; i < all.length; i++) rows.push(J.obj().put("title", all[i].s).put("icon", "minus.circle.fill").put("ink", "danger").set("button", J.obj().put("press", "drop").put("value", i.toString())))
    parts.push(text(all.length == 0 ? (th ? "ไม่เหลือสักประโยค" : "There is none left") : th ? "กดประโยคที่จะเอาออก" : "Press the one that shall go"))
    if (rows.length > 0) parts.push(J.obj().put("part", "rows").set("all", J.list(rows)))
    buttons.push(J.obj().put("words", th ? "เสร็จ" : "Done").put("press", "done"))
  } else {
    if (all.length > 0) parts.push(J.obj().put("part", "say").set("all", J.list(all)))
    else parts.push(text(th ? "ยังไม่มีประโยค เขียนของคุณเองได้" : "There is none yet. Write one of your own"))
    if (all.length < MOST) buttons.push(J.obj().put("words", th ? "เพิ่มประโยค" : "Add a sentence").put("press", "add").put("ask", "words"))
    if (all.length > 0) buttons.push(J.obj().put("words", th ? "แก้ไข" : "Edit").put("press", "edit"))
  }
  parts.push(J.obj().put("part", "buttons").set("all", J.list(buttons)))
  return J.obj().set("view", J.obj().set("parts", J.list(parts)))
}
function text(words: string): J { return J.obj().put("part", "text").put("look", "small").put("text", words) }
