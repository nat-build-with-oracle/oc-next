#!/bin/bash
# Proves the gateway and the plugin without Discord and without an account: messages, answers, permission questions, sleeping and waking, breaks of every line.
# Discord and Claude Code's side of the channel are stand-ins (test/discord.ts, test/claude.ts). What it does not prove, and what does: DESIGN.md
#   channel/check.sh          about a minute; ends with 0 when nothing failed. What happened lies in the folder it names at the end
exec bun "$(dirname "$0")/test/check.ts"
