---
name: setup
description: Set up Oracle Desk on this Mac together with the person, from nothing to the first answer. Looks at what is there (herdr, its Claude Code hook, agents, the app), and does only what is missing. Use when somebody says "set up Oracle Desk", "install Oracle Desk", "ติดตั้ง Oracle Desk", "ช่วย setup ให้หน่อย", or asks why Oracle Desk is empty, says "asking" for ever, or does not show an agent. Not for building the apps from source or for the iPad app.
---

# Set up Oracle Desk

Done means: **the person wrote to an agent in Oracle Desk and its answer came up there.** An installed app is not done.

Speak the person's language, in plain words; they may never have used a terminal. One step at a time: say what it does, do it, look again.

## Look first, and after every step

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/desk.sh" look
```

It changes nothing. Each line is `ok`, `TODO` or `note`. Do the first `TODO`, then look again. Skip what is `ok`.

## The steps

Ask before each step that installs something. A yes to one is not a yes to the next.

| TODO | what to do |
|---|---|
| `mac` | Oracle Desk needs Apple silicon and macOS 26 or later. Say so and stop. |
| `herdr` | herdr is the window the agents run in. After a yes: `curl -fsSL https://herdr.dev/install.sh \| sh` |
| `claude` | Claude Code is not found. Send them to https://claude.com/product/claude-code; signing in is theirs to do. |
| `hook` | Without it Oracle Desk cannot see a Claude Code. It adds a hook to their Claude Code settings, so ask. Then: `herdr integration install claude` (if herdr is not found: `~/.local/bin/herdr …`) |
| `agent` | The person does this, in the Terminal app. See below. |
| `app` | After a yes: `bash "${CLAUDE_SKILL_DIR}/scripts/desk.sh" get`. It downloads the newest release into Downloads, compares its checksum and shows it in Finder. The person opens the zip and drags Oracle Desk into Applications. If an older one is there, Finder asks them whether to replace it. |

**A first agent.** Give them these lines, with a folder of their own in place of `~/my-project`:

```
PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH" herdr
```

and in the window that opens:

```
cd ~/my-project
claude
```

They say hello to it there. It has to be started **inside herdr** and **after the hook**: one that was open before stays unseen until it is closed and started again (`claude --continue` goes on with the same conversation).

**Opening the app the first time.** The Mac asks once whether to open something from the internet: the person presses *Open*. From v27.1.2-alpha.1620 on Apple has checked the download. An older one is stopped: then take the newer one. Never take the quarantine mark off or switch Gatekeeper off for them.

**The first answer.** The agent stands on the page, called after its folder. They press its face, write something and send. Ask them what they see; that is the proof.

## When it looks wrong

| they see | why |
|---|---|
| "asking" for ever | herdr is missing |
| an empty page | no agent runs in herdr, or `hook` is still `TODO` |
| one agent is missing | it runs in an ordinary terminal, or was started before the hook |
| Pigment, Petkeeper and others they do not know | made-up agents: the app was opened with `--demo`. Quit it and open it from Applications |

Anything else: `look` again, tell them what it says, and offer to write it up at https://github.com/nat-build-with-oracle/oc-next/issues. That is public: show them the text first, without names, paths or chats.

## Afterwards, only if they ask

- **Tasks and the board** use the GitHub command `gh`, signed in. They then act on GitHub in the person's name.
- **Oracle One** has the whole chats: `desk.sh get one`, installed the same way.
- **Another Mac**: in the settings of Oracle One. It is read over ssh.
- **iPad or iPhone**: has to be built with their own Apple account, see the README.

It is an alpha. Say so.
