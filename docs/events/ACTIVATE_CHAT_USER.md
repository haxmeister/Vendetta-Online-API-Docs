# ACTIVATE_CHAT_USER

**Status:** Observed and invoked successfully from ordinary plugin Lua
on December 30, 2026, using ChatProbe.

## Arguments

**Observed:** one string containing the registered local command name.

For the controlled command `chatprobe_input`, the native
`/prompt chatprobe_input` command produced the exact string
`chatprobe_input` with no trailing spaces.

The public Lua function `ProcessEvent("ACTIVATE_CHAT_USER", "chatprobe_input")`
also opened the game's native chat editor. The editor gained focus,
displayed the local command label and delivered the fixed test text
to its registered Lua command handler on submission. This was tested
from a timer callback after the previous command input closed.

Separate color-prefixed local command names also opened the native
editor, displayed distinct colored labels, and routed submission to
their separate command handlers. Exact input fixture matching for the
colored tests remains unverified.

The event is observable by `RegisterEvent`. The game may run its
handler before or after another observer, so callback-time visibility
should not be treated as the final editor state.

## Sources

- [Native chat research, phases 2–4](../research/native-chat.md).
- [Historical event candidates](../../plugin/APIProbe/events.lua)
  (compiled from the March 2024 Eventtype reference).
