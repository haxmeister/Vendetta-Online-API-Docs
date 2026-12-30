# Native chat research

**Status:** Diagnostic implementation ready for live testing. No modern
native chat extensions have been verified yet.

Goal: use the game's own chat editor for Skynet public and alliance chat
if ordinary plugin Lua can add destinations safely. If it cannot, keep
the supported command prompt approach. Do not bypass the sandbox.

## Install ChatProbe

ChatProbe lives in `plugin/ChatProbe/main.lua`. It needs no other plugin,
collector, socket, IUP-created window or RmlUi window.

From the root of this repository, on Linux:

~~~sh
install -D -m 644 plugin/ChatProbe/main.lua "$HOME/.vendetta/plugins/ChatProbe/main.lua"
~~~

Adjust the destination if your VO installation uses a different plugins
directory. Launch VO or reload its interface. Check that a ChatProbe
loaded message appears. If APIProbe is already recording, stop its
recording first so this test is isolated.

## 1. Inspect exposed objects and commands

While docked, run:

~~~text
/chatprobe scan
/chatprobe widgets
/chatprobe commands
~~~

Repeat the first two commands in space. If possible, try the PDA and
maximized chat too. Note which game screen was active for each result.

- `scan` prints whether selected objects and functions are accessible.
  It lists the immediate identifier-like field names and types of four
  chat/HUD tables, not their values.
- `widgets` tests known historical widget paths and lists types of
  selected callback and control properties. It does not invoke any
  handler or read a chat field's text.
- `commands` calls only the two historical command registry getters.
  It lists recognized chat-related command tokens and numeric registry
  IDs where available. It does not run those commands.

A type of `unavailable` means the read raised an ordinary Lua error.
A type of `nil` means it returned nil, not that access was denied.
Neither is proof of a privilege requirement: an object could be absent
on that screen, renamed or removed.

## 2. Compare real chat activations

In space, using your existing native key bindings:

1. Enter `/chatprobe start`.
2. Open the game's normal channel chat input with its configured key.
   Press Escape without sending anything.
3. Open native sector chat and cancel it in the same way.
4. If available, open and cancel native guild and group chat.
5. Enter `/chatprobe stop` to print the trace.

For a separate comparison with the old prompt mechanism:

1. Enter `/chatprobe start`.
2. Enter `/prompt echo`, then cancel the prompt with Escape.
3. Repeat the echo prompt and submit a harmless test string if desired.
   Echo is a local console command, not an outgoing chat message.
4. Enter `/chatprobe stop`.

Native chat key bindings and prompt behavior are historical research
leads. Do not send any private information while testing. Do not change
existing bindings for this test. If echo prompt behaves unexpectedly,
cancel it and stop the capture.

The trace includes activation events, submission/cancellation, numeric
command IDs where supplied, and argument types. For selected events it
also reads the visible/active flags of four known historical text
widget paths: Y = yes, N = no, ? = unknown. A callback may run before or
after the game's own handler; these flags are not a proof of focus.

The trace is local, capped at 80 events. The start and stop commands
themselves can contribute chat/command events. `/chatprobe report`
prints the most recent trace again. No messages or command arguments
are recorded. Capture stops on logout or interface unload.

## Report results

Copy the lines starting with `[ChatProbe]` from the console or the game
log (if your client records them there), and include the game screen
and the keys/actions used. Review the report before sharing it: although
message text is not captured, table field names and chat-related command
names may vary across installations.

We will compare the output with historical Racecar references and
prior live observations, then decide what narrowly scoped test is
needed next. A second phase may investigate invoking a public chat
activation API or installing a new destination, but only if the first
phase finds an exposed, legitimate entry point. Do not use fake native
chat events to intercept or relay messages.

## Local mock test

From the repository root:

~~~sh
lua5.1 t/mock-chatprobe.lua
lua5.4 t/mock-chatprobe.lua
~~~

The mock simulates accessible and inaccessible globals, widget reads,
command enumeration, event registration, cancellation, redaction,
bounded collection and cleanup. It does not establish behavior in VO.
