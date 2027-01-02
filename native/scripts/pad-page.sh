#!/bin/bash
# A page of our own from which an iPad installs the finished apps over the air, wherever it is, as long as its Tailscale is on. Only devices of the tailnet reach it, and only a device whose UDID is in the
# signature can install.     scripts/pad-page.sh APP.app[=PICTURE] …      (AS=user@host in ~/.config/oc-next/ipad.env: who may read the apps)
# It says the address. PORT=8817
set -euo pipefail
[ $# -gt 0 ] || { sed -n '2,4p' "$0" | cut -c3- >&2; exit 2; }
port="${PORT:-8817}"; AS=""; conf="$HOME/.config/oc-next/ipad.env"; [ ! -f "$conf" ] || . "$conf"
ts="$(command -v tailscale || echo /Applications/Tailscale.app/Contents/MacOS/Tailscale)"
host="$("$ts" status --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["Self"]["DNSName"].rstrip("."))')"; base="https://$host:$port"
to="$HOME/.local/share/oc-next/pad-page"; new="$to.new.$$"; mkdir -p "$new"; chmod 700 "$new"
r() { if [ -n "$AS" ]; then ssh -n -o BatchMode=yes "$AS" "$1"; else bash -c "$1"; fi; }
i=0
for one in "$@"; do
  a="${one%%=*}"; pic="${one#*=}"; [ "$pic" != "$one" ] || pic=""; i=$((i + 1))
  r "d=\$(mktemp -d); mkdir \$d/Payload && ditto '$a' \"\$d/Payload/$(basename "$a")\" && cd \$d && ditto -c -k --keepParent Payload a.ipa >&2 && cat a.ipa" > "$new/$i.ipa"
  r "plutil -convert xml1 -o - '$a/Info.plist'" > "$new/$i.info"
  [ -z "$pic" ] || sips -s format png -Z 180 "$pic" --out "$new/$i.png" > /dev/null
done
BASE="$base" python3 - "$new" <<'P'
import glob,html,os,plistlib,sys,urllib.parse
d,b=sys.argv[1],os.environ['BASE']; rows=''; v=''
for f in sorted(glob.glob(d+'/*.info')):
    i=os.path.basename(f)[:-5]; p=plistlib.load(open(f,'rb')); os.remove(f); name=p.get('CFBundleDisplayName') or p['CFBundleName']; v=p.get('CalVer') or p['CFBundleVersion']
    plistlib.dump({'items':[{'assets':[{'kind':'software-package','url':f'{b}/{i}.ipa'}],'metadata':{'bundle-identifier':p['CFBundleIdentifier'],'bundle-version':p['CFBundleShortVersionString'],'kind':'software','title':name}}]},open(f'{d}/{i}.plist','wb'))
    u='itms-services://?action=download-manifest&url='+urllib.parse.quote(f'{b}/{i}.plist',safe='')
    pic=f'<img src="{i}.png" alt="">' if os.path.exists(f'{d}/{i}.png') else '<i></i>'
    rows+=f'<li>{pic}<div><b>{html.escape(name)}</b><small>{html.escape(str(v))} · {os.path.getsize(f"{d}/{i}.ipa")/1e6:.0f} MB</small></div><a href="{html.escape(u)}">ติดตั้ง</a></li>'
open(d+'/index.html','w').write('''<!doctype html><html lang="th"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>ติดตั้งแอปบน iPad</title><style>
:root{color-scheme:light dark;--p:#fff;--c:#f1f0ec;--t:#0b0b0c;--s:#636364}@media(prefers-color-scheme:dark){:root{--p:#171717;--c:#1f1f1f;--t:#f5f5f5;--s:#aaa}}
body{margin:0;background:var(--p);color:var(--t);font:17px/1.5 -apple-system,system-ui,sans-serif}main{max-width:620px;margin:0 auto;padding:56px 24px}h1{font-size:30px;line-height:1.3;margin:0 0 8px}p{color:var(--s);margin:0 0 28px}
ul{list-style:none;margin:0;padding:0;display:grid;gap:12px}li{display:flex;align-items:center;gap:16px;background:var(--c);border-radius:26px;padding:14px 18px 14px 14px}img,i{width:64px;height:64px;border-radius:15px;object-fit:cover;background:#8884;flex:none}div{flex:1;min-width:0}b,small{display:block}small{color:var(--s);font-size:14px}
a{background:var(--t);color:var(--p);text-decoration:none;font-weight:600;padding:0 22px;line-height:46px;border-radius:23px;white-space:nowrap}</style><main><h1>ติดตั้งแอปบน iPad</h1><p>กดติดตั้ง แล้วกด Install อีกครั้ง จากนั้นดูที่หน้า Home เปิด Tailscale ไว้จนเสร็จ</p><ul>'''+rows+'</ul></main></html>')
P
[ ! -d "$to" ] || mv "$to" "${TMPDIR:-/tmp}/pad-page-$(date +%s)"; mv "$new" "$to"
if ! lsof -nP -iTCP:"$port" -sTCP:LISTEN > /dev/null 2>&1; then
  # (the folder is another one each time, and the server goes by its name)
  nohup python3 -c 'import http.server,sys,os
class H(http.server.SimpleHTTPRequestHandler):
    extensions_map={**http.server.SimpleHTTPRequestHandler.extensions_map,".plist":"text/xml",".ipa":"application/octet-stream"}
    def __init__(s,*a): super().__init__(*a,directory=sys.argv[2])
    def list_directory(s,p): s.send_error(404)
    def end_headers(s): s.send_header("Cache-Control","no-store"); super().end_headers()
http.server.ThreadingHTTPServer(("127.0.0.1",int(sys.argv[1])),H).serve_forever()' "$port" "$to" > "$HOME/.local/share/oc-next/pad-page.log" 2>&1 < /dev/null &
  sleep 1
fi
"$ts" serve --bg --https="$port" "http://127.0.0.1:$port" > /dev/null
for f in "" 1.plist 1.ipa; do [ "$(curl -s -o /dev/null -w '%{http_code}' -I "$base/$f")" = 200 ] || { echo "pad-page.sh: $base/$f does not answer" >&2; exit 1; }; done
echo "$base/"
