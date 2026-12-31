# ACTIVATE_CHAT_USER

**Status:** Observed and invoked successfully from ordinary plugin Lua
on December 30, 2026, using ChatProbe.

## Arguments

**Observed:** one string containing the registered local command name,
with an optional trailing separator. For the tested colored command
labels, include one trailing ASCII space when activating the editor.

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
their separate command handlers. With one trailing ASCII space in
both colored activation strings, each handler received the exact
single-token fixture as the first string in its arguments table.
The command was registered without that separator. The researcher
confirmed that the editor displayed the space automatically.

~~~lua
local command = "\12737c8abProbeAlliance:"
RegisterUserCommand(command, local_handler)
ProcessEvent("ACTIVATE_CHAT_USER", command .. " ")
~~~

This example is a local editor activation, not an outgoing VO chat
message. In the tests it was called after the previous command input
had closed. Multi-word input behavior has not yet been verified.

The event is observable by `RegisterEvent`. The game may run its
handler before or after another observer, so callback-time visibility
should not be treated as the final editor state.

## Sources

- [Native chat research, phases 2–5](../research/native-chat.md).
- [Historical event candidates](../../plugin/APIProbe/events.lua)
  (compiled from the March 2024 Eventtype reference).
