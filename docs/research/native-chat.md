# Native chat research

**Status:** Verified direct native editor activation, distinct colored
prompts, separate local destination callbacks, and exact single-token
fixture routing from ordinary plugin Lua. Phase 5 verified the trailing
ASCII space for colored prompt activation. Actual key binding/menu,
other UI contexts, and multi-word message preservation remain unverified.
Phase 6 verified the native destination-selector structure and checkbox
state reads on the PDA and station screens. Phase 7 verified adding and removing one disabled native station toggle.
Phase 8 verified enabled test-toggle selection, found native styling differences,
and encountered an incomplete native reselection during cleanup. Phase 9
tested reuse of exposed appearance references on the test toggle only;
the user confirmed matching initial appearance, but no visible checked state.
Phase 10 confirmed the game's historical stationtoggle factory works,
with a visible checked state using a checkmark instead of a solid fill.
Phase 11 verified the native checked-state image references and the researcher
confirmed the resulting toggle matches visually. Phase 12 verified stable editor/action identity across station destination
changes; no destination metadata was found in the inspected fields.
Phase 13 found that direct activation updates the hidden HUD prompt while
docked, not the visible station input. Phase 14 observes the native
station/PDA action callback through a temporary pass-through wrapper.
Phase 14 verified the station action receives a numeric key code and the
complete fixture string on Enter, and original callback restoration.
Phase 15 tests a native-styled selector with a local-only submission path.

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

## Phase 3 findings — December 30, 2026

The fourth live log contains 39 events with no dropped records.
The baseline `/prompt chatprobe_input` activation passed exactly the
registered command name to ACTIVATE_CHAT_USER (zero trailing spaces).
The native editor gained focus and submitting the fixed test token
called our local handler.

The probe then called `ProcessEvent("ACTIVATE_CHAT_USER", argument)`
from an ordinary plugin timer callback. It observed the same activation
event, editor visibility, active state, focus, prompt label and action
callback as the baseline. Most importantly, the local handler received
the exact same fixed test token through the direct activation:

~~~text
local test callback fixture=match source=baseline
direct activation request
ACTIVATE_CHAT_USER ... probe_argument=match trailing_spaces=0 source=direct
direct activation call=returned
after ACTIVATE_CHAT_USER editor(v/a): general=Y/Y hud=Y/Y same=Y focus=general
local test callback fixture=match source=direct
~~~

This confirms a native editor entry point and a local destination route
without the prompt command, constructing a replacement widget, changing
game controls, or requiring privileged Lua. It does not prove that VO's
settings menu can show plugin-specific channels or that the native VO
server can carry such channels (Skynet supplies its own transport).

## Phase 4 findings — December 30, 2026 (local time)

The fifth live log contains 47 events and no dropped records. Both
color-coded destination commands and both plain opener commands
registered successfully. The plain openers appeared in the user command
registry. Direct ACTIVATE_CHAT_USER calls opened both colored labels in
the native editor, with the same focused handle and observed action
callback. The researcher confirmed that both labels visibly appeared
colored.

The trace contains these distinct local destination callbacks:

~~~text
colored_destination=alliance
after ACTIVATE_CHAT_USER ... label=probe-alliance(color)/probe-alliance(color)
colored local callback channel=alliance fixture=not-matched
colored_destination=public
after ACTIVATE_CHAT_USER ... label=probe-public(color)/probe-public(color)
colored local callback channel=public fixture=not-matched
~~~

The two destinations routed to their own callbacks. However, the
fixture comparisons did not match the expected literal tokens, and the
probe deliberately did not record arbitrary submitted text. Thus the
colored destination test confirms separate callback routing and
appearance, but not the exact submitted text or its argument layout.
Phase 3 already verified exact text through an uncolored local command.
The researcher clarified that the colored input had no space between the
label and the entered text, and that no manual separator was typed. The
legacy Skynet2 alias included a space after the colored command. Phase 5 confirmed the corrected activation with one trailing space.

The read-only description lookup returned a string for say_channel,
but nil for say_guild and both plugin opener names. This does not prove
whether custom commands appear in the controls menu. No existing key
binding or description was changed, and no manual binding was tested
in this trace.

See also [ACTIVATE_CHAT_USER](../events/ACTIVATE_CHAT_USER.md),
[ProcessEvent](../functions/ProcessEvent.md), and
[GeneralChatPanel](../tables/GeneralChatPanel.md).

## Phase 5 findings — December 30, 2026 (local time)

The sixth live log contains 41 events and no dropped records. Both
registered colored test destinations were activated with exactly one
trailing ASCII space in the event argument. The researcher confirmed
the native prompt now displayed the gap before the entered message,
without typing a space manually. The callbacks received the complete
expected single-token strings:

~~~text
colored local callback channel=alliance fixture=match args=table[1:string:18] separator=1
colored local callback channel=public fixture=match args=table[1:string:16] separator=1
~~~

The successful form for these color-coded labels is:

~~~lua
local command = "\12737c8abProbeAlliance:"
RegisterUserCommand(command, local_handler)
-- After the previous chat command input has closed:
ProcessEvent("ACTIVATE_CHAT_USER", command .. " ")
~~~

The trailing space is in the activation argument only, not the
registered command name. The earlier no-space test failed the exact
fixture comparison; the new space variant passed for both destinations.
The earlier trace did not record argument shapes, so the exact nature of
the mismatch cannot be recovered from it. There is no need to change
native widgets or invoke the prompt command to obtain these controls.

This completes the original native editor feasibility investigation.
Multi-word and punctuation handling, key bindings, and contexts outside
the observed in-flight tests should be verified during integration.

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

## 4. Test distinct colored local destinations

The fourth probe registers two test destination commands using the
native color-code prefix with two different visible names. The opener
commands have stable, plain names so the player can bind them through
VO's normal binding command without including color codes. No key is
automatically assigned or overwritten, and no command description or
native widget is modified.

Start a fresh recording:

~~~text
/chatprobe commands
/chatprobe start
/chatprobe_alliance
~~~

Wait for the native editor. If the label clearly shows a
turquoise **ProbeAlliance:** prompt, type and submit this safe token:

~~~text
chatprobe-alliance
~~~

Then repeat for the public destination:

~~~text
/chatprobe_public
~~~

The expected label is a gold **ProbePublic:** prompt. If it appears,
type and submit:

~~~text
chatprobe-public
~~~

If either label is unexpected, press Escape rather than entering
private text. The test tokens are local fixtures, not actual
Skynet messages. Try opening and canceling either prompt as well.
Afterward:

~~~text
/chatprobe stop
~~~

Note whether each label actually appeared in the expected color.
The trace reports the recognized title category and whether the
expected color escape is present, but that does not itself prove
how the game rendered it. Look for separate matching local callbacks
for alliance and public; their bodies discard arbitrary input.

If desired, inspect the controls settings and note whether the two
plain opener names are shown. The commands report also reads the
types of entries in `command_pretty_names` without editing them.
Registering a command and displaying it in the controls menu are
distinct capabilities. If the player wants a manual binding, VO's
standard `bind` command can target the plain opener; use only an
intentionally chosen unused key and remove the binding when finished.
The probe never installs a binding.

These two colors are illustrative, not a final Skynet visual design.

## 5. Test the prompt separator

The phase 5 opener now passes the exact registered colored destination
command followed by one ASCII space to ACTIVATE_CHAT_USER. The command
registration itself has no trailing space. The previous activation
behavior is available through the optional `nospace` argument.

Start a new trace and use the default openers:

~~~text
/chatprobe start
/chatprobe_alliance
~~~

Type exactly `chatprobe-alliance` without adding a space manually, then
press Enter. Note whether the editor supplies the expected visible gap.

~~~text
/chatprobe_public
~~~

Type exactly `chatprobe-public` without adding a space manually and
press Enter. If either label is unexpected, cancel.

For comparison, repeat one prompt with the prior no-space behavior:

~~~text
/chatprobe_alliance nospace
~~~

Again type the same harmless test token without inserting a separator,
then stop and provide the trace:

~~~text
/chatprobe stop
~~~

The local callback reports whether its argument matches the known
fixture, whether the first character appears to be missing, and the
types and byte lengths of up to four argument slots. Missing arguments
and unknown text are distinguished without logging the submitted text
itself. The activation and callback records also indicate separator=0
or separator=1. A mock test covers both variants, but only live testing
can establish the game's actual parsing behavior.

## Phase 6: native PDA and station chat destination selector

The navigation screen has native Sector, Channel, Group, Guild and
System checkboxes above its chat log and input. We want to find out
whether a normal plugin can extend that selector with its own destinations.
The colored prompt experiment alone does not prove that this is possible.

With navigation open, run:

~~~text
/chatprobe selector pda
~~~

Select a different native destination (for example Sector), without
sending a message, and repeat the same command. While docked, repeat
using `/chatprobe selector station`. Other roots are `capship`,
`max-space`, `max-station` and `max-capship`.

The probe reads the exposed native widget tree from the selected root.
It checks for child traversal and class inspection functions in the
game's IUP binding and falls back to numeric widget indexing when needed.
Paths use one-based child positions. It reports fixed channel labels,
toggle states, and callback types or per-scan IDs. Other labels and
values are not printed; editor and log values are not read. The walk
is bounded to 96 nodes, eight levels below the root and 16 children
per parent. The output indicates whether a limit was reached.

The probe also reports whether IUP mutation functions are exposed.
It does not call them, create widgets, change the selected destination,
invoke native callbacks, or send messages. Exposed functions do not
establish permission to modify the game's live UI. The mock covers
the standard and fallback traversal paths, redaction and unavailable
roots. A live run is still required.

### Phase 6 live findings — December 30, 2026

The PDA and station roots expose the same 17-node structure. The
native destination selector is a radio containing an hbox of five
toggles (Sector, Channel, Group, Guild and System), with a different
action callback on each. The two PDA scans showed Channel on and
then System on, and the station scan showed System on. Callback IDs
are local to each scan and do not prove equality between screens.

VO exposes `iup.GetType`, `iup.Append`, `iup.Detach`, `iup.Refresh`,
`iup.toggle` and `iup.radio`. `GetClassName`, `GetChildCount`,
`GetChild` and `Insert` were not exposed. Numeric widget indexing
worked on the existing hierarchy. Mutability of the native radio
group and any dynamic indexing updates remain unverified.

## Phase 7: temporary disabled toggle

This optional experiment uses the verified built-in IUP hierarchy.
It does not require a separate IUP library or a custom application
window. The core chat path remains independent of IUP.

While safely docked, open the station interface and run:

~~~text
/chatprobe layout station
~~~

Look for a disabled **Probe** checkbox after System. Take a screenshot
or note whether it appeared, then immediately remove it:

~~~text
/chatprobe layout remove
~~~

Only after successful removal may the experiment be repeated on the
navigation screen with `/chatprobe layout pda`.

The probe first verifies the native radio group, five expected toggle
labels, one selected destination, and exposed construction, append,
detach, destroy and refresh functions. It creates only one disabled,
off test toggle and has no chat-routing callback. If present and
attachment is confirmed, the standard Map function is tried; otherwise
only Append and Refresh are tested. These functions may differ from
modern IUP in VO's game implementation. Numeric indexing may not
reflect a dynamic append; a screenshot is required.

The native selection is checked again after append and removal. No
native action callbacks are invoked or overwritten, no input value
is read, and no text is sent. If the selection changes, the probe
attempts removal. A mock test covers the append and cleanup lifecycle
and prevents duplicate appends. It cannot establish live rendering.

Remove the test before leaving the screen, changing characters or
reloading the interface. If removal fails or the screen behaves
unexpectedly, restart the game. No persistent configuration is
written. Because this is the first opt-in mutation of a game-owned
widget tree, a native UI failure is possible. Do not test during flight
or combat. This is not a Skynet implementation.

### Phase 7 live findings — December 30, 2026

A screenshot shows the disabled Probe toggle immediately after System
in the native station chat selector. The log reports Append returning
userdata, Map returning a number, successful Refresh and unchanged
native selection. Numeric indexing did not confirm the sixth child,
despite the visible control. Removal returned successfully with the
native selection unchanged. The screenshot confirms that the default
disabled Probe control looks different from the native enabled toggles.
This is not yet evidence of a style mismatch in the enabled state.

## Phase 8: enabled toggle and style comparison

While safely docked, run:

~~~text
/chatprobe layout station select
~~~

This explicitly opts into a separate experiment using an enabled
Probe toggle. Observe its appearance before clicking it. Click it
once, then take a screenshot of the selector. Do not type into or
submit anything from the chat input while Probe is selected.
Select the original native destination again using its checkbox,
then remove the Probe toggle:

~~~text
/chatprobe layout remove
~~~

The native toggles are not replaced or patched. Only the test toggle
has a diagnostic action callback; the callback reports its own state
and the five known native toggle states, without sending a message or
changing the chat editor. The native chat destination when Probe
is selected is unknown. The selection callback might run before
all related native callbacks finish. Removal requires a recognized
native selection to avoid leaving the radio group without a native
destination.

After mapping, the probe compares fixed style attributes with the
native Channel toggle. It prints types and equality, plus any fixed
six-digit title color escape, not arbitrary attribute values. No
style values are copied, no editor or log value is read and no
chat routing is modified. Compare the enabled control visually with
the other controls before deciding whether any style adaptation
is necessary. The mock covers selection and deselection diagnostics,
cleanup gating and the absence of message sending. Native UI mutation
still carries a risk; restart if the test cannot be removed safely.

### Phase 8 live findings — December 30, 2026

The enabled Probe still appeared different and did not visibly change
when checked. The callback reported an on argument, an on Probe value
and no selected native toggle. These are logical radio states, not
proof of native destination routing. Font and image were present on
the native Channel toggle but missing from Probe; foreground color,
background color, size and raster size also differed. The native title
did not contain a color escape.

The log shows removal refused because none of the five original
destinations were selected. There is no successful cleanup in this
log. Restart the game before a new test. It is unknown why native
reselection did not occur; do not conclude from this that dynamically
appended controls support a complete radio-group lifecycle.

## Phase 9: use existing appearance references

After restarting, while safely docked, run:

~~~text
/chatprobe layout station styled
~~~

The probe reads only the font, foreground color, background color and
image reference of the existing native toggles. An attribute is used
only when all four unselected controls agree on a bounded nonempty
string and the selected control also provides a string. If the image
reference cannot be verified, no test toggle is appended. The probe
sets these attributes only on its own new widget, without copying
game images out of the engine, native callbacks, titles, dimensions
or state. When the two native visual states differ, the test callback
attempts to apply the observed corresponding attribute to the test
toggle only. No chat destination is routed.

Compare the new control visually. Click Probe once, take a screenshot,
and do not enter or submit chat text while it is selected. Click a
*different* native destination, such as Sector if Channel was the
original selection, and then reselect the original destination.
Use the game console (not the native chat input) for diagnostic
commands. The optional `/chatprobe layout status` reports current
states and style comparisons. Remove the test with
`/chatprobe layout remove` before leaving the screen. If a native
selection cannot be restored or removal fails, restart the game.

The mock confirms that an unverified image prevents append, the
per-state reference is applied only to the test widget, and native
sizes, native callbacks and routing remain untouched. Live rendering,
reselection and safe native chat routing remain unverified.

### Phase 9 live findings — December 30, 2026

The user reports that the styled test toggle now looks like the
existing toggles, but its appearance does not change when clicked.
All four borrowed attributes matched, and each had the same value on
the selected and unselected native toggles. The callback logs showed
Probe becoming on with no selected native toggle, and off when Channel
or Sector was selected. Native reselection therefore worked in this
test; the final log ends with Probe on, without a successful removal.

The user's saved Racecar archive, specifically the historical
[function list](https://www.vo-wiki.com/racecar2/index.php/List_of_IUP_functions),
lists a game-specific `iup.stationtoggle` constructor as distinct from
generic `iup.toggle`. It also lists `iup.GetAttributes`. The list is
historical (2008); neither API's current availability is established
by that source.

## Phase 10: game-provided stationtoggle factory

Restart or safely remove any earlier test. While docked, run:

~~~text
/chatprobe layout station factory
~~~

The test checks whether ordinary plugin Lua exposes
`iup.stationtoggle`. If available, it tries the normal Lua
constructor-table convention with title Probe, active YES and value
OFF. It does not pass or replace an action callback, or supply an
image, font, or other styling. The constructor must return an active
unchecked toggle before the probe will append it. The exposed
GetAttributes API, if available, provides a bounded diagnostic of
attribute *names* on the native and newly created toggle; raw values
are not published. The mock confirms absence of the factory is a
no-append condition and a factory-supplied action is left untouched.

Compare the appearance before and after clicking Probe. If needed,
use `/chatprobe layout status` **from the game console**, not the chat
input, to report its logical state. Do not send chat while Probe is
selected. Click a native destination and remove with
`/chatprobe layout remove`. If removal fails, restart the game.
No native message routing is established by this experiment.

### Phase 10 live findings — December 30, 2026

Both `iup.stationtoggle` and `iup.GetAttributes` are accessible from
ordinary plugin Lua. The factory-created control was appended and
mapped without changing the original native selection. The researcher
reports working visual selection, with a checkmark in place of the
filled square used by the native destinations. The researcher is
willing to accept the factory's design; no need to require a pixel
match for the chat integration. The supplied log ends after the initial
append, not after removal.

The attribute scan discovered `IMCHECK`, `IMCHECKINACTIVE`,
`IMMARGIN` and `IMMOUSEOVER` on both native and factory-created
toggles. The factory supplied the regular appearance itself and had
no action callback. The name IMCHECK suggests a checked-state image
reference; the actual visual effect of assigning it remains unverified.

## Phase 11: optional native checked-state image reference

If the checked-state distinction is worth testing once more, restart
or remove the previous experiment safely, dock, and run:

~~~text
/chatprobe layout station solid
~~~

This is the same native factory experiment, with only IMCHECK and
IMCHECKINACTIVE borrowed from the existing game widgets. Each reference
must be a bounded nonempty string that matches across all five native
destinations. IMCHECK must be verified and must read back correctly on
the new detached plugin-owned toggle before append. The optional
inactive checked image is used if it is verified. No image assets are
extracted or copied, no existing native widget or callback is changed,
and no chat routing is implemented. The test reports whether its
own resource reference matched, not the reference string itself.

Click Probe and observe its checked appearance. Reselect a native
destination and run `/chatprobe layout remove`. Do not send chat while
Probe is selected. If this optional experiment is unsuccessful, keep
the already accepted stationtoggle factory appearance instead of
spending further effort on styling. Mock tests cover missing or
inconsistent references and a factory overriding an input reference.
Visual confirmation is still required.

### Phase 11 live findings — December 30, 2026

Both IMCHECK and IMCHECKINACTIVE were shared across the five original
native destination toggles and matched on the factory-created test
widget after assignment. Append, Map and Refresh returned, and
the original native selection remained unchanged. The researcher
confirmed the test control visually matches the others including the
filled selected square. This is reuse of native engine resources,
not an exported image or a recreated UI. The supplied log records
the append, but does not record removal. The accepted appearance is
now sufficient; no further styling investigation is needed.

## Phase 12: observe native editor routing metadata

Before starting, remove the previous test control or restart the
game. With the native station Chat area open and Channel selected,
run the following using the game console:

~~~text
/chatprobe routing station
~~~

Choose Sector using the native selector, then repeat the command.
Repeat once more on Group or Guild if available, without sending
a message. Repeat in flight with Navigation open using:

~~~text
/chatprobe routing pda
~~~

This read-only probe checks the already observed native editor and
selector paths, reports selection, the immediate chatcontainer keys
and known metadata/callback types. It reports explicitly allowlisted
destination words and whether numeric metadata or callback identity
changed relative to the prior scan for that screen. Unknown strings
are redacted and numbers are not printed. It compares editor and
action identities with the exposed HUD, general or other native
editor handles. It does not read editor value, inspect chat text/logs,
call callbacks, synthesize input, send a message or modify native
routing. It refuses to run while the temporary layout test is attached.

The mock confirms metadata comparisons and redaction without calling
any game callbacks. Only live results can establish whether the
destination state is exposed and how selection affects routing.
The core plugin is unchanged.

### Phase 12 live findings — December 30, 2026

Switching Channel to Sector changed the native radio selection as
expected. In both scans StationChatArea[2][2] was identical to
GeneralChatPanel.chatentry and distinct from the HUD and PDA editor
handles. The native station editor exposed an action function that
compared equal between scans and to the PDA editor's action function.
The chatcontainer had six keys: chatentry, chattext, log, reset,
update_cb and vbox. None of the inspected route-named fields exposed
an actionable destination. These observations do not reveal the
actual internal destination state or the action's submission behavior.

## Phase 13: try direct native activation while docked

No new probe code is needed for this experiment. With any temporary
layout toggle removed and the station interface open, use the
existing Phase 5 trace and colored local opener:

~~~text
/chatprobe start
/chatprobe_alliance
~~~

Observe where the custom labeled input appears and which editor is
focused. Only if the visible input is clearly a **ProbeAlliance:**
prompt, enter exactly `chatprobe-alliance` (the fixed harmless
local test fixture) and press Enter. Otherwise cancel without
entering text. Stop the trace:

~~~text
/chatprobe stop
~~~

The existing test handlers do not send chat or connect to the
network. The event trace reports editor identity, focus and whether
the local fixture reached the registered command. Do not submit
real chat or assume that an event handler being callable implies it
sets the existing station editor's route. If the event opens a
separate editor or the fixture is not routed locally, a different
approach needs investigation. No native callback replacement is
attempted by this test.

### Phase 13 live findings — December 31, 2026

While docked, the test opener returned from ProcessEvent successfully.
The 120 ms sample showed the HUD editor still hidden but active and
its label changed to the colored ProbeAlliance prompt. The general
station editor remained visible, active and focused, with no exposed
title label. The researcher confirmed no colored prompt appeared.
The local fixture was not submitted. This establishes that the
direct native activation tested in flight targets the HUD when
docked, not a visible custom destination in the station editor.

## Phase 14: observe the native input action

This is a narrowly scoped opt-in experiment, not a production routing
hook. The historical IUP text ACTION callback has keyboard-event
arguments; VO's binding and Enter behavior still need live evidence.

With no other ChatProbe trace or layout experiment running and the
station interface open, use the **game console** to arm the test:

~~~text
/chatprobe input station
~~~

Then click the native station chat text field and type exactly this
harmless local slash command, press Enter:

~~~text
/chatprobe input_fixture
~~~

Do not type real chat during the experiment. Use the game console
to stop:

~~~text
/chatprobe input stop
~~~

If necessary, restart. The test also expires after 60 seconds and
attempts restoration on logout or interface unload. It refuses to
install unless the known station editor is the currently exposed
general editor and has a text action function. The corresponding
PDA screen supports `/chatprobe input pda`.

The wrapper is pass-through: it calls the original function with
its exact arguments and returns its complete results. It never
calls SendChat, rewrites arguments, consumes Enter, or forwards to
Skynet. The local command fixture is intended to be handled by
the existing slash-command machinery; if the native station input
does not recognize it, the harmless fixture could go to the
selected native destination. Only use this fixed fixture and avoid
real chat. The diagnostic records bounded argument types, candidate
Enter/Escape indicators and equality to the fixture, not text or
individual typed key codes. On candidate Enter it compares the
editor value only to the fixed fixture without publishing the value.
The registered test command records whether it was reached locally.

The original callback is restored only if the same editor still
owns the wrapper. A different replacement is never overwritten.
If restoration is not confirmed, restart the game. The mock checks
exact pass-through return values, redaction, the fixture, timeout,
manual cleanup, lifecycle cleanup, and not overwriting another
callback. Only live testing can show the actual callback signature
and whether ordinary plugin Lua can receive station submissions.

### Phase 14 live findings — December 31, 2026

The wrapper installed and restored the original action successfully.
The log recorded 47 callbacks without dropping any. On callback 25
the observed shape was two arguments after self (number, string),
the key was Return, the second argument matched the full slash
command fixture and the existing editor value matched. The local
command was received. The original native action remained responsible
for submission and clearing in this pass-through experiment. This
establishes an accessible per-editor callback and an Enter/text
signature while docked, but not yet a way to consume a submission.

## Phase 15: local-only native selector routing

This research experiment combines the verified native-style
stationtoggle with its IMCHECK references and the verified text
action. It requires exposed numeric IUP DEFAULT/IGNORE return
constants. The active native editor is wrapped before the Probe
selector is appended. Use the game console while docked:

~~~text
/chatprobe route station
~~~

Select Probe, enter precisely this harmless fixed plain-text fixture
in the existing station chat field and press Enter:

~~~text
chatprobe local test
~~~

The experiment must consume the submission locally, clear the field,
and not invoke the original action for the custom selection. It
does not connect to Skynet or send a test message to VO. Observe
whether the field clears and whether the chat log shows any native
chat echo. Other text is blocked while Probe is selected; do not
enter real chat during this test. The mock confirms this logic but
cannot prove the live engine's handling of DEFAULT and IGNORE.

Select Channel or another original native destination, and type
the local slash command into the native field:

~~~text
/chatprobe input_fixture
~~~

Finally, stop the test from the game console:

~~~text
/chatprobe route stop
~~~

The summary reports the count of custom fixture captures, successful
clears, blocked submissions, native Enter calls, and receipt of
the local command. The expected result is captured=1, cleared=1,
local-command=received and a confirmed restoration. Native selections
are passed through to their original action with all arguments and
return values unchanged. Custom selections use default IUP editing
and consume candidate Enter via IGNORE; uncertain selections fail
closed. The editor value is compared to the fixed fixture only for
an intercepted Enter; no arbitrary typed message is printed.

The 60-second timeout will not remove the wrapper while Probe is
selected. After timeout, custom submissions are blocked until the
player reselects an original native destination and removes the
test. Failure to remove the test or restore the action requires a
game restart. Keep this experiment docked and remove it before
switching screens. The mock covers native pass-through, fixture
capture/clear, unknown text blocking, timeout behavior, and cleanup.
No Skynet production code was changed.

### Phase 15 live findings — December 31, 2026

The station test recorded captured=1, cleared=1, blocked=0 and
native-enter=1. The original callback was restored and the native
selection was unchanged. The user observed that the text remained
visible after pressing Enter, despite the immediate empty VALUE
readback. The optional local slash-command fixture was not recorded
in this run. The test confirms capture, not visible clearing.
A possible cause is IUP restoring the previous value after ACTION
returns IGNORE; this remains a hypothesis.

## Phase 16: clear the native entry after ACTION returns

Repeat the Phase 15 station experiment with the updated probe.
After entering the fixed local-only fixture, press Enter once and
wait one second before typing or switching destination. Report
whether the existing field becomes visibly empty. The probe now
uses a one-shot 120 ms timer rather than clearing inside ACTION.
It checks that the same active native editor still owns the wrapper,
Probe is still selected, and the value is either already empty or
matches the fixed test fixture. It cancels on later keyboard input,
timeout, or cleanup. It never calls the native submit action for
the custom destination. A changed or uncertain draft is not erased.
The log distinguishes a deferred empty readback, already empty,
skipped clear, or unavailable timer. This is still a local-only
research test. Reselect an original destination and stop as before,
using the game console; restart if cleanup cannot be confirmed.

The mock verifies the deferred clear, stale timer cancellation,
destination change, native pass-through and fail-closed timeout.
Only a live observation can confirm that the text visibly clears.

### Phase 16 live findings — December 31, 2026

The researcher confirmed the station field visibly cleared after
Enter. The log reported deferred clear readback=empty, captured=1,
cleared=1, blocked=0, native-enter=1, restored=yes and native
selection unchanged. The optional local command fixture was not
recorded in this run. Phase 14 had already established native local
command pass-through while docked. This validates the station
fixture capture and deferred clear in ordinary plugin Lua. No real
Skynet message was sent.

## Phase 17: repeat the local-only route test on the PDA

Use the same Phase 16 plugin, without a code update. Undock with
the station test removed, open Navigation in the PDA and use the
game console:

~~~text
/chatprobe route pda
~~~

The test must identify the active PDA native text entry before
attaching the selector. If it refuses or Probe does not appear,
report that result without typing a test message. Otherwise select
Probe, type exactly `chatprobe local test` in the existing PDA
chat field, press Enter and wait one second. Confirm the field
clears and the original radio choices behave normally. Select an
original native destination, then stop the experiment from the game
console with `/chatprobe route stop` before closing Navigation.
No real chat or Skynet submission is part of this test.

The purpose is to determine whether the same adapter can work in
both station and PDA chat. The station result does not by itself
establish correct PDA operation or behavior as the game changes
screens.

### Phase 17 live findings — December 31, 2026

The follow-up log, supplied after the request to test Navigation
while undocked, records matched checked-image references, a local
fixture capture, deferred clear readback=empty, captured=1,
cleared=1, blocked=0, native-enter=1 and restored=yes. The original
selection was unchanged on removal. No optional slash-command
fixture was recorded. The report does not label the screen, so the
PDA screen is inferred from the requested test sequence. Visual
clearing on the PDA was not separately described by the researcher.

The same approach has now successfully captured and cleared the
fixed fixture twice. Further production design must cover screen
lifecycle, two distinct custom destinations, multi-word flight
submissions, dashboard preferences, and fail-closed custom routing
during disconnection or a failed send. No Skynet production code
was changed.

## Report results

Copy the lines starting with `[ChatProbe]` from the console or the game
log (if your client records them there), and include the game screen
and the keys/actions used. Review the report before sharing it: although
message text is not captured, table field names and chat-related command
names may vary across installations.

We will compare the output with historical Racecar references and
prior live observations, then decide what narrowly scoped test is
needed next. The active experiments invoke the observed activation
event only with known local test commands. Do not synthesize native incoming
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
gating, separate colored destination callbacks, the separator variants,
redacted argument shape diagnostics and canceled activation timers. It does not establish behavior
in VO.
