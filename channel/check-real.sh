#!/bin/bash
# The second check, by hand, before a real bot moves over and after every update of Claude Code: the one that is installed here, in a herdr session of its own, with the plugin.
# It needs an account of this Mac where Claude Code is signed in and has been used: channels hang on a switch that Claude Code fetches from Anthropic for a signed-in person.
# Nobody's account is used up: the model is a stand-in (native/scripts/real/asks.py), and so is Discord. It leaves one conversation in ~/.claude/projects. What it proves: DESIGN.md
exec bun "$(dirname "$0")/test/real.ts"
