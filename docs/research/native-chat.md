# Native chat research

**Status:** Phase 2 confirmed that native channels and the `prompt`
command use the same native chat editor and callback. Phase 3 tests
direct activation from ordinary plugin Lua with a harmless local command.
Direct activation and custom destination routing remain unverified.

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

## Phase 1 findings — December 30, 2026

Ordinary plugin Lua accessed these named objects in the live client:

- `GeneralChatPanel.chatentry`, `chattext` and `chattitle`: userdata.
- `GeneralChatPanel.reset` and `update_cb`: functions.
- `HUD.chatcontainer.chatentry`: userdata.
- `chatinfo` and `chatreceiver`: tables.

The event watcher registered all 15 candidates without an error and
observed `ACTIVATE_CHAT_CHANNEL`, `ACTIVATE_CHAT_GUILD` and
`ACTIVATE_CHAT_GROUP` with no arguments. Native channel and guild
cancellation emitted `CHAT_CANCELLED`. `CHAT_DONE` was also observed.
No `CHAT_ENTERED` event appeared in this particular trace.

The old widget paths reported hidden (`visible=NO`) even during
activation. This does not establish whether the actual editor was
visible: the paths may point to the wrong controls, or our observer
may run before the native handler.

The user command registry returned `say`, `say_channel`, `say_group`,
`say_guild`, `say_sector` and `say_station`. Numeric registry slots
are not established engine command IDs. For example, native channel
activation was followed by COMMAND ID 15, but `say_channel` appeared
at registry slot 73. The separate command registry returned 240
entries with no recognized names in its first-level shape.

These observations come from the two live logs supplied by the
researcher; neither log contains proof of an extensible destination API.

## Phase 2 findings — December 30, 2026

The third live log contains two traces. Native group, guild and channel
chat each made the named editor visible, active and focused. The HUD and
general chat entry handles compared equal. The observed action callback
was the same function for every activation within a trace. The editor
label changed to group, guild or channel, and became blank at CHAT_DONE.

The controlled `/prompt echo` test generated `ACTIVATE_CHAT_USER` with
one string argument, followed by COMMAND ID 19. It opened exactly the
same named editor, with the same action callback and an echo label.
The 120 ms samples confirmed the active state. CHAT_CANCELLED occurred
while the echo label and editor were still visible, so an event's
observer-time state is not necessarily the post-handler state.

No widget replacement is needed to get native editor appearance and
focus. The remaining question is whether a plugin can activate the
editor directly for a registered local command without using the
`prompt` command. The argument's exact contents were not recorded in
Phase 2, and no entered test message was submitted then.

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
  selected callback and control properties, including the live-discovered
  named editor and label handles. It does not invoke any handler or
  read a chat field's text.
- `commands` calls only the two historical command registry getters.
  It lists recognized chat-related command tokens and numeric registry
  slots where available. It does not run those commands.

A type of `unavailable` means the read raised an ordinary Lua error.
A type of `nil` means it returned nil, not that access was denied.
Neither is proof of a privilege requirement: an object could be absent
on that screen, renamed or removed.

## 2. Compare real chat activations

In space, using your existing native key bindings:

1. Enter `/chatprobe start`.
2. Open the game's normal channel chat input with its configured key.
   Leave it open for at least one second, then press Escape without sending anything.
3. Open native sector chat and cancel it in the same way.
4. If available, open and cancel native guild and group chat.
5. Enter `/chatprobe stop` to print the trace.

For a separate comparison with the old prompt mechanism:

1. Enter `/chatprobe start`.
2. Enter `/prompt echo`, leave the prompt open for one second, then cancel with Escape.
3. Repeat the echo prompt and submit a harmless test string if desired.
   Echo is a local console command, not an outgoing chat message.
4. Enter `/chatprobe stop`.

Native chat key bindings and prompt behavior are historical research
leads. Do not send any private information while testing. Do not change
existing bindings for this test. If echo prompt behaves unexpectedly,
cancel it and stop the capture.

The trace includes activation events, submission/cancellation, numeric
command IDs where supplied, and argument types. Immediately at each
activation, and again after 120 ms, it samples:

- `general` and `hud`: visibility/active flags of the named chat entries
  (Y = yes, N = no, ? = unknown).
- `same`: whether the two handles are the same object.
- `focus`: whether the optional native `iup.GetFocus()` getter
  identifies either editor.
- `label`: fixed category of each native title (e.g. channel or guild).
  Any text that does not match a known label is reported as other.
  The actual title, private recipient name and entered text are never
  printed.
- `action` and `k_any`: callback types; fn1, fn2, etc. identify equal
  function objects within this trace, not their source, address or
  behavior.

The observer changes no UI property, and invokes no widget callback. The delayed
sample is bounded to 16 activations, canceled when recording stops,
and only runs if the standard Timer API is available. If unavailable,
the synchronous observation remains. A callback or timer observation
is not proof of a valid extension point.

The trace is local, capped at 80 events. The start and stop commands
themselves can contribute chat/command events. `/chatprobe report`
prints the most recent trace again. No arbitrary messages or command
arguments are recorded. Phase 3 only identifies the fixed test fixture.
Capture stops on logout or interface unload.

## 3. Test direct activation

This test is deliberately limited to a new local command,
`chatprobe_input`, which has no network transport. It discards everything
except recording whether the typed text matched a fixed, harmless token.
No actual public or alliance chat messages are sent by ChatProbe.

In space, start a fresh trace:

~~~text
/chatprobe start
/prompt chatprobe_input
~~~

Wait for the prompt. If it clearly displays the expected
`chatprobe_input` label, type exactly the following (without a slash)
and press Enter:

~~~text
chatprobe-test
~~~

If the label is not correct, cancel instead. The token is harmless,
but do not enter private information during these tests.

Now run:

~~~text
/chatprobe open
~~~

The probe requires a recognized `ACTIVATE_CHAT_USER` argument for the
baseline test command and a successful local fixture callback in this
trace. It then waits 120 ms for the command input to close and calls
the accessible `ProcessEvent("ACTIVATE_CHAT_USER", argument)` with
only the exact known test-command string (including any observed
trailing ASCII spaces). It never calls the chat sender or alters an
editor callback. If a matching local prompt opens, enter the same
harmless token again. Otherwise cancel.

~~~text
/chatprobe stop
~~~

Look for these records:

- `probe_argument=match ... source=baseline`
- `local test callback fixture=match source=baseline`
- `direct activation request`
- `probe_argument=match ... source=direct`
- `direct activation call=returned`
- `local test callback fixture=match source=direct`

A returned activation call alone does not establish routing. The final
local callback is essential. If available, compare the native editor,
focus and callback fields in both traces. Do not submit confidential
messages. The direct test runs at most once per trace and pending timers
are canceled when the trace stops.

## Report results

Copy the lines starting with `[ChatProbe]` from the console or the game
log (if your client records them there), and include the game screen
and the keys/actions used. Review the report before sharing it: although
message text is not captured, table field names and chat-related command
names may vary across installations.

We will compare the output with historical Racecar references and
prior live observations, then decide what narrowly scoped test is
needed next. The only active experiment invokes the observed activation
event with a known local test command. Do not synthesize native incoming
or submission events to intercept or relay messages, and do not bypass
the plugin sandbox.

## Local mock test

From the repository root:

~~~sh
lua5.1 t/mock-chatprobe.lua
lua5.4 t/mock-chatprobe.lua
~~~

The mock simulates accessible and inaccessible globals, widget reads,
command enumeration, event registration, cancellation, redaction,
bounded collection, cleanup, safe fixture matching, direct activation
gating and canceled activation timers. It does not establish behavior
in VO.
