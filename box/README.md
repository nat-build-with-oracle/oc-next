# oracle-box: a computer for oracles, in Docker

One container with Claude Code, [herdr](https://herdr.dev) and a way in by ssh, and in it one oracle or a whole team. Oracle One and Oracle Desk show it like any other
computer: who works in it, what they say, what they ask. You need Linux with Docker (Compose 2), and the Mac with Oracle One reaches it over [Tailscale](https://tailscale.com),
or on the same computer.

```bash
git clone https://github.com/nat-build-with-oracle/oc-next.git && cd oc-next
box/setup.sh                                                  # a bare Ubuntu: brings git, just and Docker. Log out and in again when it says so
just up garden box/teams/garden.yaml your-mac.pub             # a box with everybody in the charter; a few minutes the first time
```

It ends with three lines:

```
CONNECT oracle@100.64.0.7:2230
HOSTKEY SHA256:…
ORACLE demo-co/river-oracle
```

One oracle and no team: `box/box.sh up garden --oracle demo-co/river-oracle --key your-mac.pub`.

**On the Mac:** `ssh -p 2230 oracle@100.64.0.7` once, compare the fingerprint it shows with `HOSTKEY`, say yes, leave again. Then Oracle One → Settings → Places → type
`oracle@100.64.0.7:2230` (or the computer's tailnet name with `:2230`) → *Add*. The iPad needs nothing: it asks the Mac.

**Sign Claude Code in**, once, on the computer with Docker: `./box.sh login garden` (in a terminal, a person does that), or `claude setup-token` anywhere and then
`./box.sh token garden`, which reads the token from standard input and never shows it.

| | |
|---|---|
| `box.sh status [NAME]`, `logs NAME` | what runs, and the three lines again |
| `box.sh stop NAME`, `start NAME` | everybody comes back, with the conversation when there was one |
| `box.sh team NAME [FILE]` | who is new in the charter moves in |
| `box.sh backup NAME FILE.tgz` | the whole home without the sign-in |
| `box.sh up NAME …` once more | another key, port or size; the home stays |
| `box.sh down NAME` | takes the container away. The home stays in the volume `oracle-box-NAME_home` |

herdr and Claude Code lie in the home, so a new image does not bring newer ones into a box that exists: `herdr update` and `claude update` in the box do.

## The team charter

A small file says who is in the team; [teams/garden.yaml](teams/garden.yaml) is one to copy.

| line | |
|---|---|
| `repo: demo-co/garden-team` | needed. The part before the `/` is the owner: the members live in `demo-co/<name>` |
| `lead:` | needed. The one who leads, and the first in the list |
| `members:` with `name:` and `role:` | needed (the role may wait). Each gets a folder, a `CLAUDE.md` that says who it is and who the others are, and a Claude Code of its own |
| `name:`, `purpose:`, `rules:` | go into everybody's `CLAUDE.md` |

`just charter FILE` reads it and says who would be there (it needs Python with PyYAML, which `setup.sh` brings). `just up` and `just team` read it the same way first: with a wrong charter nothing is built or written. Somebody new: write the name into the file, `just team garden FILE`. A `CLAUDE.md` that exists is never
written over, and nobody is taken away: who leaves the charter stays until a person closes the pane. When the box starts, everybody in the charter runs again.

Other repositories are cloned in the box: `ssh` in, or open a session with Oracle Desk.

## Does it work from nothing?

```bash
just fresh docker      # a new box from an image built without the cache, looked at from outside, then taken away
just fresh vm          # first a bare Ubuntu 24.04 in a virtual machine, setup.sh in it, then the same test in there (x86_64, /dev/kvm, qemu)
```

Both say `ok` or `FAIL` line by line and end with a count. What they made is taken away by name; the folder with their files stays, and the last line says where.

## What it may do

- The only port is ssh, by key, for the account `oracle` alone, and only on the address given with `--bind`: the tailnet's when there is one, else `127.0.0.1`. `0.0.0.0` is refused.
- Nothing of the computer is in the box: no folder, no Docker socket, no sudo, all rights dropped but those sshd needs. 2 processors and 4 GB unless you say otherwise.
- An agent in the box can reach the internet and, as far as the computer lets it, the network around. It is a container, not a wall against somebody who means harm.
- No key and no token is in the image. A sign-in lies in the box's own volume.
