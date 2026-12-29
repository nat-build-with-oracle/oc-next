import CoreTransferable
import OracleCore
import OracleKit
import UniformTypeIdentifiers

/// The board as one still page: a file that needs nothing beside it, asks nobody for anything, and is only written, never sent anywhere. What somebody wrote stands in it as
/// text alone. privates: false leaves out every card that is not of a repository everybody can see, and the notes, which are nobody else's
@MainActor enum BoardFile {
  static func cards(_ desk: Desk, privates: Bool, without: String?) -> [BoardCard] {
    let b = desk.board, words = (without ?? "").lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    return b.cards.filter { c in
      let all = [c.job.repo, c.job.title, b.of[c.owner]?.name, c.who].compactMap { $0?.lowercased() }
      return (privates || isPublic(c)) && !words.contains { w in all.contains { $0.contains(w) } }
    }
  }
  static func isPublic(_ c: BoardCard) -> Bool { c.job.issue?.isPrivate == false }
  static func page(_ desk: Desk, privates: Bool, without: String? = nil) -> (html: String, cards: Int, privates: Int) {
    struct C: Encodable { var c, t, o, r: String; var u, w: String?; var n, pr: Int?; var sub: [Int]?; var at: Double }
    struct Column_: Encodable { var k, n, z: String }
    struct B: Encodable { var at: Double; var lang: String; var cols: [Column_]; var cards: [C]; var words: [String: String] }
    let all = cards(desk, privates: privates, without: without), of = desk.board.of
    let rows = all.map { c in
      let i = c.job.issue, repo = c.job.repo ?? ""
      // (what an oracle is called here, and to whom something was given, is nobody else's either)
      return C(c: c.column.rawValue, t: String(c.job.title.prefix(300)), o: privates ? of[c.owner]?.name ?? repo : Soul.plainName(repo), r: repo, u: c.job.url?.absoluteString, w: privates ? c.who : i?.taker ?? i?.who?.joined(separator: ", "),
        n: c.job.name.flatMap { $0.split(separator: "#").last.flatMap { Int($0) } }, pr: i?.pr, sub: i?.sub, at: c.at)
    }
    let words = ["title": L("บอร์ดงานของ oracle", "What the oracles do"), "open": L("งานค้าง", "open"), "in": L("จาก", "in"), "repos": "repo", "at": L("ภาพนิ่งเมื่อ", "a still picture of"), "public": privates ? "" : L("เฉพาะ repo ที่เปิดสาธารณะ", "public repositories only"), "sub": L("งานย่อย", "sub-issues"), "more": L("อีก", "more:"),
      "min": L("นาที", "min"), "h": L("ชม.", "h"), "d": L("วัน", "d")]
    let data = B(at: Note.now, lang: Prefs.shared.lang.rawValue, cols: Column.allCases.map { Column_(k: $0.rawValue, n: $0.words, z: $0.empty) }, cards: rows, words: words)
    // no title can end the script it stands in
    let json = String(decoding: (try? JSONEncoder().encode(data)) ?? Data("null".utf8), as: UTF8.self).replacingOccurrences(of: "<", with: "\\u003c")
    return (template.replacingOccurrences(of: "/*DATA*/null", with: json), all.count, all.count { !isPublic($0) })
  }
  static var name: String { "oracle-board-\(Date.now.formatted(.iso8601.year().month().day())).html" }
  private static let template = #"""
  <!doctype html><html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'"><title>Oracle board</title>
  <style>
  :root{--bg:#f4f3f0;--card:#fff;--ink:#0b0b0c;--dim:#636364;--line:#e2e2e2;--waiting:#d9480f;--todo:#a9a7a1;--doing:#e0a12c;--review:#126fd4;--done:#2c9aa6}
  @media(prefers-color-scheme:dark){:root{--bg:#171717;--card:#1f1f1f;--ink:#f5f5f5;--dim:#aaa;--line:#2e2e2e;--waiting:#ff7a2f;--todo:#6b6b6b;--doing:#e5b454;--review:#1084fe;--done:#5cc3ce}}
  *{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 system-ui,"Sukhumvit Set","Noto Sans Thai",sans-serif}
  header,.who,.cols{max-width:1680px;margin:0 auto;padding:0 24px}header{padding-top:24px;display:flex;flex-wrap:wrap;gap:6px 20px;align-items:baseline}h1{font-size:28px;margin:0}header p{margin:0;color:var(--dim)}
  .who{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:4px 16px;padding-block:18px}
  .who button{all:unset;box-sizing:border-box;cursor:pointer;display:grid;grid-template-columns:30px 1fr auto;gap:2px 9px;align-items:center;padding:6px 8px;border-radius:10px}.who button:hover{background:var(--card)}.who button:focus-visible,summary:focus-visible,a:focus-visible{outline:2px solid var(--review)}
  .who button[aria-pressed=true]{background:var(--card);box-shadow:0 0 0 2px var(--ink)}.who b{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-weight:600}.who em{font-style:normal;color:var(--dim);font-variant-numeric:tabular-nums}
  .bar{grid-column:2/4;display:flex;gap:2px;height:7px}.bar i{border-radius:2px;min-width:3px}
  .f{border-radius:50%;display:inline-grid;place-items:center;color:#fff;font-weight:700;width:30px;height:30px;font-size:12px;grid-row:1/3}
  .cols{display:grid;grid-template-columns:repeat(5,minmax(230px,1fr));gap:14px;align-items:start;padding-bottom:50px;overflow-x:auto}
  section{min-width:0}h2{font-size:17px;margin:0 2px 8px;display:flex;gap:8px;align-items:center}h2 i{width:11px;height:11px;border-radius:50%}h2 span{color:var(--dim);font-weight:500;margin-left:auto;font-variant-numeric:tabular-nums}
  .card{display:block;background:var(--card);border:1px solid var(--line);border-radius:12px;padding:10px 12px;margin-bottom:8px;color:inherit;text-decoration:none;overflow-wrap:anywhere}a.card:hover{border-color:var(--dim)}
  .card p{margin:0 0 7px;line-height:1.42;display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}.m{display:flex;flex-wrap:wrap;gap:3px 8px;align-items:center;font-size:13.5px;color:var(--dim)}.m .f{width:20px;height:20px;font-size:8.5px}
  .none{color:var(--dim);border:1px dashed var(--line);border-radius:12px;padding:14px;font-size:15px}summary{cursor:pointer;color:var(--dim);padding:8px 4px}
  @media(max-width:700px){header,.who,.cols{padding-inline:14px}.who{grid-template-columns:1fr 1fr}.cols{grid-template-columns:repeat(5,82vw);scroll-snap-type:x proximity}section{scroll-snap-align:start}}
  </style>
  <header><h1 id="title"></h1><p id="sum"></p></header><div class="who" id="who"></div><main class="cols" id="cols"></main>
  <script>
  const B=/*DATA*/null,W=B.words,C=B.cols,$=i=>document.getElementById(i),H=(t,c,x)=>{const e=document.createElement(t);if(c)e.className=c;if(x!=null)e.textContent=x;return e}
  const hue=s=>[...s].reduce((a,c)=>(a*31+c.codePointAt(0))%360,7),face=o=>{const f=H('span','f',[...o].slice(0,2).join(''));f.style.background=`hsl(${hue(o)} 42% 38%)`;return f}
  const ago=t=>{const s=(B.at-t)/1000;return s<3600?Math.max(1,s/60|0)+' '+W.min:s<86400?(s/3600|0)+' '+W.h:(s/86400|0)+' '+W.d}
  let only=null
  const card=c=>{const a=H(c.u?'a':'div','card');if(c.u){a.href=c.u;a.target='_blank';a.rel='noopener noreferrer'}a.append(H('p','',c.t));const m=H('div','m');m.append(face(c.o),H('span','',c.o+(c.n?' #'+c.n:'')));if(c.pr)m.append(H('span','','PR #'+c.pr));if(c.sub)m.append(H('span','',`${W.sub} ${c.sub[0]}/${c.sub[1]}`));if(c.w)m.append(H('span','',c.w));m.append(H('span','',ago(c.at)));a.append(m);return a}
  function draw(){const by=new Map;B.cards.forEach(c=>by.set(c.o,[...(by.get(c.o)||[]),c]));const most=Math.max(1,...[...by.values()].map(l=>l.length));$('who').replaceChildren(...[...by].sort((a,b)=>b[1].length-a[1].length).map(([o,l])=>{const b=H('button');b.setAttribute('aria-pressed',only===o);b.append(face(o),H('b','',o),H('em','',l.filter(c=>c.c!='done').length));const r=H('span','bar');C.forEach(({k,n})=>{const q=l.filter(c=>c.c==k).length;if(q){const i=H('i');i.style.cssText=`flex:${q};background:var(--${k})`;i.title=n+' '+q;r.append(i)}});r.style.width=Math.max(12,100*l.length/most)+'%';b.append(r);b.onclick=()=>{only=only===o?null:o;draw()};return b}))
  $('cols').replaceChildren(...C.map(({k,n,z})=>{const s=H('section'),l=B.cards.filter(c=>c.c==k&&(!only||c.o===only)),h=H('h2'),d=H('i');d.style.background=`var(--${k})`;h.append(d,n,H('span','',l.length));s.append(h);if(!l.length)s.append(H('div','none',z));s.append(...l.slice(0,8).map(card));if(l.length>8){const e=H('details');e.append(H('summary','',`${W.more} ${l.length-8}`),...l.slice(8).map(card));s.append(e)}return s}))}
  document.documentElement.lang=B.lang;document.title=$('title').textContent=W.title
  $('sum').textContent=[`${B.cards.filter(c=>c.c!='done').length} ${W.open} ${W.in} ${new Set(B.cards.map(c=>c.r).filter(r=>r)).size} ${W.repos}`,W.at+' '+new Date(B.at).toLocaleString(B.lang=='th'?'th-TH':'en-GB',{dateStyle:'medium',timeStyle:'short'}),W.public].filter(x=>x).join(' · ')
  draw()
  </script></html>
  """#
}

/// what the share sheet of an iPad gets: the file is made when somebody has chosen where it goes
struct BoardPicture: Transferable, Sendable {
  let make: @MainActor @Sendable () -> String
  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(exportedContentType: .html) { p in
      let to = await FileManager.default.temporaryDirectory.appending(path: BoardFile.name)
      try Data(await p.make().utf8).write(to: to, options: .atomic)
      return SentTransferredFile(to)
    }
  }
}
extension Soul { static func plainName(_ id: String) -> String { (id as NSString).lastPathComponent.replacingOccurrences(of: "-oracle", with: "").replacingOccurrences(of: "-", with: " ").capitalized } }
