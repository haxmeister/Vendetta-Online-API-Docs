# Native target panel probe

This is a standalone plugin for studying the native target information
UI. It is not part of Skynet and does not need a Skynet login, TCP, RmlUi
or privileged Lua.

The live captures are documented in
[the research notes](../../docs/research/2026-12-31-native-target-panel.md).

## Install or update

From the Vendetta-Online-API-Docs checkout on the research branch:

```sh
mkdir -p "$HOME/.vendetta/plugins/TargetProbe"
cp plugin/TargetProbe/main.lua "$HOME/.vendetta/plugins/TargetProbe/main.lua"
```

Adjust the plugin directory if your installation uses another path.
Reload the game interface or restart the game.

## Fifth live test: verify native parent

The first visual test showed that the test label fits the native HUD,
but the next capture showed that Lua's sixth child entry was missing.
The revised probe checks the actual native parent rather than requiring
that index to exist. The five original rows must still match.

Reload the interface before installing another row. Select a target
and run:

```text
/targetprobe add
/targetprobe status
```

If status says "attached", test:

```text
/targetprobe hide
/targetprobe show
/targetprobe remove
/targetprobe status
```

Tell us whether the label hides, shows and disappears after removal.
A game chat screenshot showing the append, remove and status messages
works better than the startup-only errors logs.

Hide/show changes only the test label's visibility. No native row,
frame size, callback or Skynet data is changed. If structural removal
cannot be verified, reload the game interface rather than force it.

## Seventh live test: match the native font

The native label font changed across two display settings, while
the previous test label used an unspecified default. V7 copies the
native ship label's current font value when constructing the new
test label. It does not copy its raster size.

Select a target and run:

```text
/targetprobe add
/targetprobe typography
```

Look for the "font match" line and check the test label against the
native rows visually. Repeat after changing resolution or HUD scale
if convenient. Remove the test label before changing settings; add
it again after the interface reloads.

The typography command only reads attributes. Add sets the font of
the owned test label, never of the native labels.

## Eighth live test: amber wordmark

Temporarily disable **Show target standing** for your character on the
Skynet website and reload the game interface, so the production
Skynet label cannot conflict with the test row. Select a target in space.

```text
/targetprobe brand
/targetprobe typography
```

The test creates only a single amber label, `◈ SKYNET`, using the
current native target font. Check whether the diamond renders correctly
and whether the text fits the HUD. To compare the plain-text fallback:

```text
/targetprobe remove
/targetprobe plain
```

When finished, run `/targetprobe remove`, restore your previous
standing display preference and reload the interface. No images,
external UI libraries, fixed font sizes, or production code changes
are involved. The mock tests cannot verify glyph rendering on VO
or mobile.

## Tenth live test: grouped text display with separator

The diamond character did not render in the game. The plain ASCII
SKYNET wordmark is the accepted branding. Keep the production standing
display disabled during this experiment and reload the interface.

Select a target in space and run:

```text
/targetprobe layout
/targetprobe typography
```

The command appends a single owned native vbox containing a blank
spacer line, amber SKYNET, green Standing: Ally, and pale
Warranty: 02:34:00. The spacer uses the same native font as the
text, so no fixed pixel height is needed. These are fixed demonstration values, not data
about the selected target. Every label uses the current target font;
the box has no fixed dimensions. The original five native HUD rows
are not edited.

Check the appearance and send a screenshot. Then verify:

```text
/targetprobe hide
/targetprobe show
/targetprobe remove
/targetprobe status
```

If the new group cannot be verified or removed, reload the interface.
Restore the production standing preference after removing the probe.
The mock tests verify the lifecycle but do not establish actual VO
vbox rendering or device scaling.

## Twelfth live test: K character-info menu (read-only)

The v11 delayed capture found CharInfoMenu as userdata; the PDA
dialog was hidden. The focused v12 probe attempts to classify that
specific named candidate, compares its ancestor chain and visibility,
and follows the current native focus up to sixteen levels.

Keep Skynet enabled. With a player target selected and K closed, run:

```text
/targetprobe k
/targetprobe kafter
```

Immediately after the second command, press K normally. Leave the
window open for at least six seconds, then close it. Capture the
chat output from BEGIN to END K snapshot, using more than one
screenshot if needed.

The immediate capture is short; the delayed capture lists the
candidate container tree with indexed child paths, visible state,
raster size and expand information. The only literal titles printed
are exact static captions previously visible in the user's screenshot.
Other titles are summarized. The probe checks button action types
but never invokes them. The timer is cancelled on interface unload.
No native widget, key binding, interaction button, or production
Skynet code is changed.

## Fourteenth live test: temporary K right-column label

The v12 capture identified the faction standings column inside
CharInfoMenu. V13 offers a deliberately limited visual test of
appending a single owned label to that outer column, not the
dynamic faction list itself.

With the K window closed and a player selected, run:

```text
/targetprobe kadd
```

Immediately press K. Keep the window open. After six seconds,
look for the amber `SKYNET - test` label and take a screenshot.
It will attempt verified removal twenty seconds after it appears;
leave K open until then. Report where it appeared and whether it
disappeared. If it refuses or remains, close the dialog and reload
the game interface. If the same native window is still available,
`/targetprobe kremove` followed by K schedules a manual removal.

The test requires an open CharInfoMenu dialog with the live-captured
path and exact native headings and button rows. It copies the
native faction heading font when explicit (or leaves the font unset
for inherited/default scaling), checks native parents before/after
attachment, and verifies detachment before destroying only the
owned label. It does not mutate the native list, buttons, frame
dimensions or callbacks. A closed or changed layout stops removal
without accessing the owned label. Native rendering, sizing and
cleanup still need live verification. Production Skynet is unchanged.

## Nineteenth live test: borderless dark frame

The user confirmed the amber test label appears directly below the
native faction standings. V19 refines the grouped visual prototype:

```text
/targetprobe kpanel
```

With K closed and a target selected, run that command, immediately
open K and keep it open. After six seconds, the right column should
show the spacer, amber SKYNET - test heading, example standing and
warranty, and two-button rows. The buttons are Ally, Neutral, KOS,
Clear, Grant..., and Revoke. They only print test-click messages;
they do not change data, call server APIs, or interact with the
selected target. The text values are examples, not player data.

Take a screenshot, click one or two test buttons, and leave K open
for thirty seconds after the section appears so it can remove itself.
Send the screenshot and confirm the removal. The probe prefers the
native `iup.stationbutton` constructor if
available, otherwise uses the generic button factory and reports that
fallback. The v17 homogeneous attributes did not produce equal
widths in VO. V18 starts with the current native button's size
when available, then measures the owned buttons after mapping.
It tries equalizing measured rasters (or logical sizes) and only
expands the rows if their sizes remain equal; otherwise it retains
compact widths. No hard-coded button sizes are used.

The probe prefers a dedicated backgroundbox or flatframe constructor
if exposed, otherwise it reports the themed frame fallback. The v18 live capture verified uniform buttons of 165x28
at the user's current display setting; the native button size was
117x28. The frame color request was visible in readback but not
rendered as a dark fill. V19 tests the native frame with border=NO
and a darker background request, retaining the measured grid.
Chat includes the available background and image-handle APIs,
native and test button sizes, uniform grid status, border readback
and background attribute shapes. The dark rendering remains unverified.

This is a design experiment only. It checks the new group and all
children before appending or destroying it. Missing constructors,
unfamiliar structure, or failed ownership checks stop the experiment.
Actual native button styling, layout on smaller displays, callbacks,
and cleanup need live verification. Production Skynet is unchanged.

## Twenty-first live test: plain styled vbox

The v19 frame accepted border=NO and a dark background attribute,
but still drew its themed surface. The v20 image experiment was
not needed and has been removed from the probe.

With K closed and a target selected, run:

```text
/targetprobe kvbox
```

Open K immediately and leave it open for at least six seconds.
The existing aligned button grid and spacing are retained.
The contents now sit directly in a vbox with bgcolor=24 32 40,
with no frame or image. The spacer is outside the colored vbox.
Check whether the background visibly becomes darker and capture
the panel and the K plain vbox chat line.

Leave K open for thirty seconds after the section appears so it
can remove itself. The original kpanel command remains available
for comparison. All controls remain test-only, and no server
requests or native game actions are added.

The mock verifies the unframed layout, dark attribute, matching
button sizes and owned-tree removal even without a frame factory.
Live drawing is unverified: reading back a color does not prove
that a layout container paints the color. Production is unchanged.

## Retired canvas experiment

V22 included a separate canvas color experiment. The user chose not
to pursue custom background rendering; the command is removed in v24.

## Twenty-third live test: inspect faction row containers

The user pointed out that VO's native faction standings rows already
have an attractive border and background. Rather than drawing a
custom background, inspect the first two native rows and their
container types.

With K closed:

```text
/targetprobe kfaction
```

Open K immediately and leave it open for at least six seconds.
Capture the K faction chat lines through END K faction style.
Nothing is added or changed; there is no removal timer. The probe
reports the available historical faction factories, named and
enumerable IUP frame/fill/box wrappers, and the verified native row
types, color, margin, geometry and border attributes. Texture names
and player/faction captions are not printed. No factory is called.

This is read-only research. No custom images, canvases, or changes to
production Skynet are needed for this test.

## Twenty-fourth live test: native styled subframe

The v23 live readback confirmed both historical faction template
functions exist and exposed the game's native IUP styled wrappers,
including stationsubframebg and stationsubsubframebg. The faction
list's numeric children were not verified in this capture, so its
specific row factory remains unknown.

With K closed:

```text
/targetprobe knative
```

Open K immediately and wait six seconds. The ordinary aligned
test controls are wrapped using the game's
`iup.stationsubsubframebg` factory. No color, border, image, or
font overrides are supplied to the native wrapper. The test calls
only this one new constructor and verifies that it returns an
owned container with the exact test content as its sole child.
An unknown wrapper shape is not attached.

Capture the panel and the K native styled factory chat line.
Leave K open for thirty seconds after the panel appears to verify
removal. Mock tests cover factory availability, no style overrides,
unexpected structure refusal, aligned buttons and cleanup.
The v24 live screenshot confirms the native dark background and
aligned buttons. The exact diagnostic readback, cleanup and smaller
display behavior were not supplied for this test. Production is unchanged.

## Twenty-fifth live test: displayed character identity

Before wiring the buttons to the server, verify the character named
in the native K dialog. This may differ from the current flight target.

With K closed and another player targeted:

```text
/targetprobe kidentity
```

Open K immediately and leave it open for six seconds. Capture all
K identity / K warranty input factories lines through END K identity.
This does not add a visual panel or make any Skynet request.
If possible, repeat with a character-info dialog opened for a
different player than the selected flight target. A guild-tagged
player is particularly useful.

The probe verifies the known heading label and exact title prefix,
then checks the name-to-ID and ID-to-name round-trip. A stripped
guild prefix is accepted only when the native guild tag agrees.
It rejects NPC headings, ambiguous names and a title that changes
during the lookup. Radar agreement and the current flight target
are reported separately; no name or numeric character ID is printed.
The historical CHARINFOMENU_TOGGLE event is observed only during
the armed capture. Its argument shapes and identity matches, and
possible duration-input factories, are reported without invoking
any UI constructors.

Mock tests exercise guild tags, a different flight target, absent
radar data, an NPC, a changing title, and event capture. The native
identity lookup and event delivery need live verification.

## Read-only snapshot

```text
/targetprobe
```

The snapshot lists known native HUD target widgets, their parent chains
and the immediate children of nearby containers. It assigns temporary
IDs to show which labels share a parent. It does not print player names
or widget text. Other plugins or game output in a full log may contain
private data.

The tree reads have depth, node and child limits. A blocked read is not
proof that a widget does not exist. Protected Lua calls catch Lua errors
but cannot guarantee that native code never crashes.

Remove the TargetProbe folder and reload the interface to uninstall.

## Local mock test

From the repo root:

```sh
texlua t/mock-target-probe.lua
```

This tests snapshots, userdata guards, verified layout matching, add/remove,
duplicate prevention, rollback on map failure, stale-handle detection,
hide/show, a Detach that does not remove the row, and native attachment
without updates to the Lua numeric child list.
It cannot confirm behavior in a live game client.
