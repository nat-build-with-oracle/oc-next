# signal: where two people meet who share a chat

A chat of Oracle Desk can be shared with one friend by a link. The two apps know nothing of each other but that link, so there has to be a place where they find each other: this
small server. It introduces them, carries their words sealed until they have a line of their own from device to device, and goes on carrying them where there can be no such line.
One file, `signal.ts`, without a library. It runs in [Bun](https://bun.sh) on one computer, or as a Cloudflare Worker with a Durable Object for each room.

**What it sees:** the addresses of the two (the network brings them), when they come and go, how much they send, and the name of a room that was made out of the link and leads back to
nothing. **What it does not see:** the link, the names, the chat, a word of it, the six figures. **What it writes down:** when a room ends, whether it is over, and as a Worker whether its host has been alone. No log. An address is kept
with a line only as a sum that cannot be turned round, for as long as the line is open. To count how often somebody knocks, the address itself is used, shortened to its home network: in
memory for about a minute, or given to Cloudflare's own counter. **What a bad one could do:** refuse, delay, count. Whoever swaps the key in a link shows other figures on the friend's
screen than the Mac expects. They may hope for the right ones, twice: after that the friend's app stops, and says to ask for a new link by another way. The app that shares trusts the
server with nothing (native/Sources/OracleShare).

## Try it

```bash
bun test                     # here, on 127.0.0.1
HOME_=worker bun test        # the same checks as a Worker, on this computer (npm i -g wrangler). Nothing goes to the internet
../native/scripts/share.sh   # two processes of the app's own code over it: the whole way of a share
```

## One of your own

In your own private network, for you and whom you let in there. (`tailscale serve status` says which ports are taken: a second one on the same takes its place.) The page of the link comes from it, too:

```bash
mkdir -p ~/oc-page && cp -R ../site/pub/. ../site/wait/. ~/oc-page/      # the page waits in site/wait until our own server is open
PAGE=~/oc-page FROM=x-forwarded-for bun signal.ts 47968
tailscale serve --bg --https=8468 http://127.0.0.1:47968
defaults write com.buildwithoracle.ocnext.desk shareSite https://NAME.TAILNET.ts.net:8468      # then open Oracle Desk anew
```

The link names your server, so a friend has nothing to set. It has to be `https`, and your friend has to reach it. `defaults delete … shareSite` goes back to the usual one.
`FROM` names the header in which whoever stands in front says whence somebody comes; without it everybody comes from one address, and no more than two stand at a door.

## How it goes over a line that is really far

Nobody has measured that yet. Whoever shares runs this in `native/`, sends the friend the link, and types `code` with the figures they read out; the friend opens it in Oracle Desk. Every line has its time in front (`TYPED`, `HERE server`, `HERE direct`); `say hello` and `stop` go the same way. It needs a server that both reach.

```bash
swift build --product ShareTry && OC_NEXT_SHARE=https://desk.buildwithoracle.com .build/debug/ShareTry --host 2>&1 >/dev/null
```

## On the internet

`npx wrangler deploy` in this folder, by the owner alone. It makes the Worker, the class for the rooms and two routes, `desk.buildwithoracle.com/meet/*` and `/line/*`. They come before the
site's own Worker on that name (site/door), which stays as it is. Afterwards `curl -i https://desk.buildwithoracle.com/meet/x` says 404 with `x-share: oc-share.1`. If it says 403 without that
line, Bot Fight Mode is on for the domain: it takes apps for robots, and has to be off. Only for holders of a key: `npx wrangler secret put HOST_KEYS` with the SHA-256 sums of their keys (with commas), and on their Mac `defaults write … shareKey KEY`. A friend never needs one.

**What it costs:** nothing for up to some thousand shares a day. A share is about 25 requests to Durable Objects of 100,000 that are free each day, and ten written rows of 100,000; on a paid plan a million
requests a month are in the five dollars. Twenty messages count as one request, and most go from device to device; twelve hours over the server alone, with the question every half minute whether the other one is there, are about 150. The pings that keep a line open cost nothing and wake nobody, so a Mac that waits a whole day for its friend costs two requests
([prices](https://developers.cloudflare.com/durable-objects/platform/pricing/); that a room sleeps meanwhile is one of the checks).

**How it is switched off:** `npx wrangler delete` in this folder, or take the two routes away in the dashboard. Links open nothing then, and both apps say that the server is not there. Two who have a line of their own stay together until one of them leaves.
