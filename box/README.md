# oracle-box: a computer for oracles, in Docker

One container with Claude Code, [herdr](https://herdr.dev) and a way in by ssh. Oracle One and Oracle Desk show it like any other computer: who works in it, what they say,
what they ask. You need Linux with Docker (Compose 2), and the Mac with Oracle One reaches it over [Tailscale](https://tailscale.com), or on the same computer.

```bash
git clone https://github.com/nat-build-with-oracle/oc-next.git && cd oc-next/box
./box.sh up garden --oracle demo-co/river-oracle --key "$(cat your-mac.pub)"     # two minutes the first time
```

It ends with three lines:

```
CONNECT oracle@100.64.0.7:2230
HOSTKEY SHA256:…
ORACLE demo-co/river-oracle
```

**On the Mac:** `ssh -p 2230 oracle@100.64.0.7` once, compare the fingerprint it shows with `HOSTKEY`, say yes, leave again. Then Oracle One → Settings → Places → type
`oracle@100.64.0.7:2230` (or the computer's tailnet name with `:2230`) → *Add*. The iPad needs nothing: it asks the Mac.

**Sign Claude Code in**, once, on the computer with Docker: `./box.sh login garden` (in a terminal, a person does that), or `claude setup-token` anywhere and then
`./box.sh token garden`, which reads the token from standard input and never shows it.

| | |
|---|---|
| `box.sh status [NAME]`, `logs NAME` | what runs, and the three lines again |
| `box.sh stop NAME`, `start NAME` | the oracle comes back with its conversation |
| `box.sh backup NAME FILE.tgz` | the whole home without the sign-in |
| `box.sh up NAME …` once more | another key, port or size; the home stays |
| `box.sh down NAME` | takes the container away. The home stays in the volume `oracle-box-NAME_home` |

More oracles in one box: open a session in it with Oracle Desk, or `ssh` in and use herdr. The folder of the first one is made for you, other repositories are cloned in the box.

## What it may do

- The only port is ssh, by key, for the account `oracle` alone, and only on the address given with `--bind`: the tailnet's when there is one, else `127.0.0.1`. `0.0.0.0` is refused.
- Nothing of the computer is in the box: no folder, no Docker socket, no sudo, all rights dropped but those sshd needs. 2 processors and 4 GB unless you say otherwise.
- An agent in the box can reach the internet and, as far as the computer lets it, the network around. It is a container, not a wall against somebody who means harm.
- No key and no token is in the image. A sign-in lies in the box's own volume.
