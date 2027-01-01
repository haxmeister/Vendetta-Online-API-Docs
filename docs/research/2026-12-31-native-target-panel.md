# Native target panel: live captures

Date: December 31, 2026.

The standalone TargetProbe plugin ran in a live VO client. The supplied log
contained three complete snapshots: one with no target and two with a target.
There was no exact target-type label in the captured output, so the two selected
targets are not independently classified here.

## Observed

| Name | Live result |
| --- | --- |
| PDATargetInfo | userdata, IUP vbox |
| CreateTargetInfo | function; not called |
| target_health_percentages | unavailable in this plugin context |
| HUD | table |
| HUD.targetname | userdata, IUP label |
| HUD.targetshiptype | userdata, IUP label |
| HUD.targetnation | userdata, IUP label |
| HUD.targetdistance | userdata, IUP label |
| HUD.targetpingstatus | userdata, IUP label |
| HUD.targethealth | userdata, IUP progressbar |
| HUD.targetshield | userdata, IUP progressbar |
| HUD.targetdirectionlayer | userdata, IUP vbox |
| HUD.targetframes | plain Lua table |
| HUD.SetTargetName, SetTargetFaction, SetTargetHealth | functions; not called |
| iup.GetType | function; successfully classified widgets |
| iup.GetParent | function; not called in capture one |
| iup.GetChildCount, iup.GetChild | nil |
| GetTargetInfo() | zero returns without target; seven with target |

The two selected-target snapshots showed that HUD.targetname's title contains
the current target name. Its raster size was 210x15 in all three captures. The
ship type label was 220x15. Target health was hidden without a target and
visible with a target. These are observations from this game setup, not
universal layout sizes.

PDATargetInfo had five immediate hbox children. Its detail labels remained
hidden and empty or unchanged across the snapshots, unlike the HUD target
labels. This suggests PDATargetInfo is a different interface context, not the
active flight target panel. Test with the PDA open before treating that as
confirmed.

## Probe correction

Each snapshot logged an IUP type error because the first probe tested a plain
Lua table (HUD.targetframes) with iup.GetType. The protected call let the
snapshot finish, but did not prevent the client from logging the error.
The second probe accepts only userdata for native handle reads and does not
traverse HUD.targetframes.

## Next read-only test

Follow the known HUD labels and health bar through iup.GetParent and list the
immediate children of their closest ancestors. Compare widget IDs within the
same snapshot to find the common container. No interface factories, setters,
widgets, callbacks, timers or network functions will be used.

This will help identify a possible insertion point for a later, separately
approved visual experiment. No production Skynet changes have been made.

## Second live capture: parent layout

Two complete v2 snapshots with selected targets reported the same 31-widget
layout. The v2 section had no Lua errors. The earlier v1 errors still appeared
in the cumulative log.

The target name, health, shield, distance, ping, nation and ship-type handles
all lead to the same vbox. Its immediate children, in order, were:

```text
frame (256x88 raster, expand=NO)
  vbox (expand=HORIZONTAL)
    hbox (name label and HUD.targetname)
    hbox (health label and zbox with native health/shield display)
    hbox (distance label, HUD.targetdistance, HUD.targetpingstatus)
    hbox (nation label and HUD.targetnation)
    hbox (ship label and HUD.targetshiptype)
```

The frame itself was inside a zbox and then a vbox. The candidate insertion
point is the common inner vbox, reachable via two GetParent calls from
HUD.targetname. PDATargetInfo was a separate vbox with five hbox children.

The observed IUP functions include label, Append, Map, Refresh, Detach and
Destroy; Insert, GetChildCount and GetChild were nil. Only type reads were
performed for the mutation functions. GetParent and one-based child indexing
worked for the live handles.

### Proposed visual experiment (approved)

Append a sixth, plugin-owned test row to the verified inner vbox, without
modifying or replacing any of the five native rows. Use a manual command for
attachment and another for removal. First check if the frame will fit the
extra row on its own: the observed 256x88 raster and expand=NO do not prove
whether the height is a fixed constraint or the result of layout. If the row
is clipped, remove it and investigate sizing separately.

The visual experiment is kept separate from production Skynet and from the
standings cache until the basic layout is verified.

## Visual probe v3 (live test)

The test is manual: /targetprobe add appends one plugin-owned native IUP
label to the verified five-row flight HUD; /targetprobe remove detaches and
destroys that label. The original snapshot command is still read-only.
The test does not edit frame size, replace the five native rows, hook
callbacks, register event watchers or use Skynet data.

Before appending, the probe checks the known native target labels, health
progress bar, their parent rows, common vbox and frame. It refuses unknown
layouts or duplicate rows. It reports frame/label layout values before and
after the changes. If the row is clipped, remove it rather than resizing
the native frame in this test.

Local mocks passed, including the exact layout, duplicate prevention,
successful removal, map failure rollback, and HUD replacement.

A live screenshot confirmed the appended cyan label was visible below the
ship row, without visible overlap with other native information. The user
reported that /targetprobe remove left the label visible. The supplied
follow-up logs ended at startup and did not contain TargetProbe messages.
The live detach, destroy and refresh results are therefore unverified;
do not assume removal succeeded or identify a particular cause yet.

## Visual probe v4: isolate the removal failure

A compact /targetprobe status command reports whether the tracked label is
still attached and visible, and the last operation result. Removal now
reports the Detach call result, the label's parent state and the sixth
child state. The v3 safety rule is unchanged: never destroy unless the
original five rows and successful detachment have been verified.

The new /targetprobe hide and /targetprobe show commands change only the
verified, plugin-owned label's visibility and refresh its parent. They
are a separate visual test, not structural removal; whether hiding
reclaims layout space in VO is unknown. Use this to learn whether a row
can be attached once and hidden or shown as target information changes.

Mocks passed for hide/show, status, a Detach call that leaves the widget
attached, the earlier tests, and preservation of all native rows. Actual
v4 results remain unverified.

## Separate target interaction window

The user reports that pressing K in-game opens a window with target
information and buttons to interact with that target. This window is a
separate investigation candidate. We do not yet know which Lua global or
IUP container owns it, or whether PDATargetInfo appears within it. Observe
the window with the read-only probe and identify its native controls before
considering an extension. No key binding or interaction button is changed
by the visual probe.

## Visual probe v5: verify the native parent instead of Lua indexing

A later live chat screenshot showed these v4 messages:

- Append could not be verified; reload the interface to reset.
- Cannot change visibility: owned label not verified.
- Remove refused: sixth absent; no handles touched.
- status: sixth absent.

This explains why the prior probe would not remove the row: it required
the appended label to appear at numeric slot six before it would even
check the native parent or call Detach. The earlier v3 screenshot showed
the label rendering on the HUD. The hypothesis is that the native IUP
child list and Lua numeric child entries are not synchronized after
Append. The latest screenshot does not establish whether GetParent
returns the expected panel; the next probe checks that directly.

V5 treats index six as optional when it is absent, but rejects any
conflicting indexed child. It still requires the original five rows,
the original panel and frame, and the plugin-owned label's native
GetParent result to match the panel. It reports the Append return,
parent verification result, and numeric index state. Detach/Destroy
still require verified ownership and a verified detached parent.

The mock suite now includes a native Append/Detach that does not update
the numeric list and a no-op Append that returns the parent without
attaching anything. Both cases pass. V5 has not been tested in VO yet.

## Visual probe v5: live result

The user reported that all the v5 commands worked in the game: add,
status, hide, show, and remove. This verifies the manual native-label
lifecycle using the revised ownership check. The user subsequently confirmed that hiding the label shrinks the target
panel back to its original size. Exact frame dimensions and status text
were not supplied. This supports keeping one label attached and hiding
it when no Skynet information should be displayed. The native parent relationship is sufficient
for the successful probe; the exact behavior of numeric child indexing
should not be assumed beyond the earlier observations.

Production Skynet remains unchanged. The next step is to agree on HUD
presentation and lifetime, then use the existing confirmed-player target
resolution and complete alliance standings cache to drive the native row.

## Visual probe v6: HUD typography and scaling

The user asked whether the label text will scale on a smaller screen.
The v3-v5 label uses the native IUP label default font, with no fixed
font size or raster dimensions. That alone does not establish that it
uses exactly the same HUD scaling as the native labels.

The new read-only /targetprobe typography command compares the current
HUD name and ship labels with the owned test label. It prints the
accessible font, fontface, fontsize, fontstyle, fontscale, size and
rastersize attributes without setting any of them. Compare captures
at the normal resolution and a smaller resolution or different game
HUD scale. Do not assume every candidate attribute exists or that
rastersize is a scalable style value.

The mock test verifies the command performs no native mutations.
The results from the actual game at different screen settings are
not yet known.


## Visual probe v6: live typography result

Two game chat captures showed the following values. The second capture
followed an interface reload. The exact resolutions were not supplied.

| Attribute | First display setting | Second display setting |
| --- | --- | --- |
| Native target name and ship font | 15.542857142857 | 18.731707317073 |
| Native name label raster | 210x15 | 368x18 |
| Native ship label raster | 220x15 | 380x18 |
| Test label font | nil | nil |
| Test label raster | 248x20 | 412x27 |
| Frame before append | 256x88 | 420x98 |
| Frame after append | 256x108 | 420x125 |

The native name and ship labels expose the same changing font value.
Our label has no explicit font value, and its raster height differs
from the native rows in both captures. The frame grows to fit exactly
the new row in each capture. This verifies adaptive layout, but not
an exact match of the default test label's typography.

## Visual probe v7: match the current native font

V7 reads the verified native ship label's font value (including its
actual Lua type) and passes it to the plugin-owned label constructor.
It does not set the font, raster size or any other attribute of the
native labels. It refuses to create a row if the reference is missing
or is not a positive finite numeric value. After mapping the new label,
it reports whether the font readback matches the reference.

The mock tests cover numeric and numeric-string font values,
missing reference refusal, and the earlier lifecycle checks. The
live matched-font result is not yet known.

## Visual probe v7: live matched-font result

The supplied game chat screenshot showed that the native ship font was
returned as the string `15.542857142857`. The new label reported a
successful font match with exactly the same value. Both native target
name and ship labels had a 15-pixel raster height, and the test label
now had the same 15-pixel height (248x15 raster). The frame grew from
256x88 to 256x104; the five original rows remained verified. Native
parent ownership was confirmed while the numeric sixth index was absent.

This verifies copying the native font value and matching the row height
for this display setting. The matched-font probe has not yet been
captured at the second display setting, so exact behavior across all
resolutions is not established. Production Skynet remains unchanged.

## Native target branding: text-only probe v8

The matched native font test was successful in the live client. The
user also reported that the production target label in Skynet Client
commit `78953a461d58e9fea1291b17d28dbcf4316128dc` worked in game.

The Skynet website uses an amber (#FFB455) diamond mark and SKYNET
wordmark. The user approved investigating a text-only version, with
no texture or image dependency. This probe compares `◈ SKYNET` and
`SKYNET` in the same amber and verified native font, using the
existing owned-label append and removal path. Test separately from
the production standing label; never modify the native game rows.

Glyph availability, actual amber rendering, and mobile layout remain
to be checked in the live game. Mock tests verify the supplied text,
color and inherited font, not rendering. The production client and
server are unchanged by this branding experiment.

## Native target branding: grouped text probe v9

The user reports that the Unicode diamond did not render. The plain
amber ASCII wordmark is accepted. This establishes a limitation of
the tested glyph, not the game client's complete character encoding.

V9 tests a single plugin-owned vbox enclosing three native labels:
amber SKYNET, green Standing: Ally, and pale Warranty: 02:34:00.
The values are static examples only. Each label inherits the actual
native target font. No texture, fixed dimensions, production cache,
or changes to native rows are involved. The group is attached and
removed as one unit after verifying its children and native parent.

The mock covers the grouped label properties, original row integrity,
missing constructor, invalid child relations, map failure, visibility,
and both indexed and native-only attachment. Acceptance in the
actual game still requires checking rendering and group removal.

## Native target branding: separator probe v10

The user reports that the v9 grouped display rendered nicely and
requested more space between the game rows and Skynet. V10 adds a
single blank label as the first child of the owned group. Its font
matches the current native target font; there is no fixed spacer
size or change to the native panel. The same group membership and
lifecycle checks now account for all four children.

Actual spacing, including whether VO preserves the whitespace
label's natural height, and group removal still need live verification.

## Branded production display

The user approved the v10 appearance in the live client, including the
native-font blank separator. The client implementation is now on
`feature/core-foundation`, commit `6ea25c94600b64d8c5322c0680c149ccc214cad0`.
It uses the verified four-label native vbox construction, with real
local cache data instead of static examples. The effective standing
is shown with its existing color; protection overrides the base
standing, and the warranty countdown row is visible only during an
active warranty. The entire group is hidden and private text cleared
when the target or cache is no longer valid. The chat fallback and
one-second local countdown are unchanged.

All five local client test suites pass. The updated production group,
live warranty transitions, removal, and mobile rendering still need
verification in VO. No server changes were required.

## K target interaction window: read-only probe v11

The user confirmed that the branded production flight HUD works in
game. They agreed to study the distinct K window next. The historical
Racecar CHARINFOMENU_TOGGLE event and CreateTargetInfo function are
leads only; neither establishes which dialog K opens in the current
client. RequestTargetStats is not called.

The probe captures an immediate snapshot of the closed UI and a
one-shot delayed snapshot six seconds after a command, allowing
the user to press K and keep the window open during observation.
It catalogs target/character-info-related candidate names and Lua
types, follows the known PDATargetInfo root and parent chain, and
reads IUP focus ancestry if GetFocus is available. It follows only
verified native handles; the delayed snapshot traverses a bounded
verified dialog tree. Titles are summarized by shape and target
match; action callbacks are not invoked. No native widget, event
handler, key binding, production code, or server data is changed.

Mock tests cover the two snapshots, dialog focus and button action
type, missing APIs, timer cancellation and one-shot execution,
privacy of target titles, and the absence of widget edits. The
current K window hierarchy is still unknown until a live capture.

## K window screenshot and interface teardown finding

The user supplied a live screenshot of the open K window. It shows
character information and alignment at the top, a statistics area on
the left, faction standings on the right, accomplishments below, and
native interaction buttons at the bottom. The open space below the
faction standings is a promising extension location, but only if a
suitable native container and responsive layout can be verified.

The accompanying error log did not contain the K snapshot output. It
instead revealed a separate production issue: four deleted IUP handle
references from the target HUD adapter during interface unload. The
native game handler had already destroyed the HUD before Skynet's
cleanup callbacks, including the subsequent session shutdown events.
Client commit `fccbb26ee6f8271fe79b823647daae3d3546883b` prevents HUD reads/writes after
the game lifecycle guard becomes false and releases its references on
shutdown. A regression mock reproduces the stale handles and callback
order; all five local client suites pass. Live reload verification and
the K-window chat snapshots remain outstanding. No K-window controls
or production server code were changed.

## K live capture: CharInfoMenu candidate (v11)

The supplied delayed chat screenshot reported GetType, GetParent,
and GetFocus as available. CharInfoMenu and KeyInfoDialog were
userdata; PDATargetInfo was also userdata. The global table was
unavailable and the HUD inventory worked.

PDATargetInfo led through vbox/frame/vbox/hbox/vbox to a dialog
with visible=NO and raster 1024x768; its detail labels were hidden.
It is not evidence of the open K window's contents. The focus
ancestry began at a visible toggle and reached a visible hbox
at the eighth inspected level without reaching a dialog. The
capture did not yet identify the open character-info container.

V12 focuses on the live-discovered CharInfoMenu candidate, attempts
one guarded native type classification, follows its and the focus
ancestors up to sixteen levels, and lists bounded container paths
in the delayed capture. Exact static captions from the user's
K screenshot are recognized, including Faction Standings and the
native interaction buttons; other titles remain summarized. It
also cancels the scheduled read on interface unload. Mock tests
pass. No actual K window tree or modification is yet verified.

## K v12 live capture: verified right-column path

The delayed snapshot successfully walked CharInfoMenu. The main
content vbox is at path 1/1/1/1. Its second child contains a split
hbox whose first vbox has the Statistics: label and multiline
widget, and whose second vbox is the faction standings column:

```text
CharInfoMenu[1][1][1][1][2][1] (hbox)
  [1] vbox: Statistics: label, multiline
  [2] vbox (expand=VERTICAL)
    [1] Faction Standings: label
    [2] vbox (expand=VERTICAL)
```

The main content's third child holds the two native interaction
button rows, including Give Money and Close. The faction list's
internal children were not exposed in the supplied numeric tree.
Do not attach a probe to that dynamic list or change its callbacks.

V13 schedules a one-label test after six seconds, only when the
named root is an open dialog and all captured anchors match.
The new label uses the faction heading font and amber text. It
is appended to the outer column after the two native children
and attempts verified removal twenty seconds later, with K still
open. The column's real placement is unknown because the existing
inner vbox expands vertically. The mock covers placement in the
tree, indexed/native-only append, closed-window refusal, safe
removal, unfamiliar layout refusal, and rollback after map failure.
No production code changes are made by this experiment.

## K v13 live result: font guard

The user reported no label. Chat showed "K: native heading font not
verified; nothing changed". The layout guard was passed, but the
faction heading did not expose a verified positive numeric font.
This is not evidence that the native append fails.

V14 copies an explicit positive numeric or named font when present.
Otherwise it leaves the font unset to allow native default/inherited
rendering. It reports font, face, size and raster for the heading and
test label; no fixed dimensions or sizes are introduced. Mock tests
cover explicit numeric, named and inherited/default fonts. Actual
type, font rendering, placement and automatic removal remain to be
verified in game. Production Skynet is unchanged.

## K v14 live appearance and v15 management prototype

The user supplied a screenshot and confirmed the test label worked.
It appeared immediately below the Local Faction row, in the intended
right-hand column, with amber text and no visible disruption to
statistics, accomplishments or the native interaction controls.
This verifies visual attachment using default/inherited typography;
the screenshot alone does not establish the cleanup result.

V15 tests a plugin-owned native vbox with a blank separator, amber
SKYNET - test heading, static standing and warranty labels, and
native button pairs: Ally/Neutral, KOS/Clear, Grant.../Revoke.
Buttons only report test clicks and have no game or server effects.
The section copies available explicit native fonts and button gap
without fixed dimensions, verifies the entire new tree, and attempts
removal thirty seconds after attachment. Native button construction,
appearance, click dispatch, scaling and group removal remain to be
verified live. The mock tests exercise all six click callbacks, the
owned group, missing/failed constructors and mapping rollback.
No production Skynet changes are made.

## K v15 live controls and v16 style investigation

The supplied v15 screenshot confirmed that the complete section and
six buttons appear in the desired right-side column. However, the
generic IUP buttons have a gray raised surface and white text, unlike
VO's blue native interaction controls. They also stretch across the
column. The screenshot establishes appearance, not click or removal
behavior.

The native chat investigation used iup.stationtoggle. V16 tries the
analogous iup.stationbutton constructor if it is exposed; otherwise
it reports the generic fallback. It uses natural-width buttons and
optional native fills to align them left, and adds a native-font
spacer before the warranty section. Style diagnostics compare font,
color, geometry and image-related attribute types only. No texture
names, textures, or native button assets are extracted or copied.
The mock verifies constructor selection, native fills, and cleanup;
the factory's actual availability, matching style, and responsive
appearance need live verification. Production remains unchanged.

## K v16 live buttons and v17 framed grid

The v16 screenshot showed buttons matching the game's native blue
controls. Natural-width buttons varied by caption length, however,
so rows did not line up. The user requested a uniform grid enclosed
in a darker box, like the original Skynet design.

V17 uses homogeneous, horizontally normalized hbox rows with two
expanding stationbuttons, rather than natural-width buttons and
fills. The section is enclosed in an owned native frame with a
dark RGB background request on frame and content; the separator
remains outside. The inner padding and spacing derive from the
current native button gap or heading raster height, not fixed
button dimensions. Logs report each row's button rasters and
background/margin readback. VO may not honor all IUP layout or
background attributes, so visual equality and the actual dark fill
remain unverified. Mock tests verify attributes, geometry inputs,
missing frame constructor refusal and complete owned-tree removal.
Production remains unchanged.

## K v17 live result: native attributes not sufficient

The new frame and padding rendered, but the frame retained VO's
themed surface rather than the requested dark RGB fill. Button
widths still differed in each row, despite the homogeneous and
normalizesize requests. Both conclusions are visual observations;
the attribute readbacks were not supplied.

V18 copies the currently mapped native interaction button's explicit
logical or raster size when available. It measures the new buttons
after mapping, attempts a common measured size, and expands only
when the measured widths stay equal; otherwise it retains compact
widths. Sizing modifies owned buttons only and is recomputed for
each test with the current UI geometry. It also inventories native
background constructors and prefers a backgroundbox or flatframe
if exposed, falling back to the themed frame otherwise. It does not
extract or recreate texture assets. The chat reports the chosen
factory, measured rasters and background style attribute shapes.
Mocks exercise differing natural widths, the dedicated-background
constructor path, and cleanup. Live sizing and background remain
unverified. Production code is unchanged.

## K v18 live result: aligned grid; themed background persists

The supplied chat and visual captures confirmed stationbutton is
available and the measured sizing produced all six buttons at
165x28 pixels on the tested display, based on a native reference
button of 117x28. The grid readback reported uniform=YES, and
all rows aligned visually. The frame still used the game's skin.

The available background candidates were frame only:
backgroundbox, flatframe and stationframe were nil. Canvas and
image were functions; imagergb and imagergba were nil. The frame
reported the requested RGB background 35 43 52 and a three-byte
border attribute; image, bgimage and background were nil. Thus
passing bgcolor alone did not establish an independently drawn
solid fill.

V19 retains the successful measured grid and requests border=NO
on the owned frame with a visibly darker background color
(24 32 40). It reports actual border readback and the types of
native image/handle APIs for future color-background research.
It does not create or load any texture. Mock tests pass; the
borderless frame appearance and dark fill require a live capture.
No production Skynet changes were made.

## K v19 live result and v20 generated image test

The v19 chat confirmed border=NO (a two-byte border attribute),
frame and content bgcolor=24 32 40, margin=8x8, and six equal
165x28 buttons. The game continued drawing its themed frame.
The client exposed image, canvas, SetHandle, GetHandle and
LoadImage; imagergb, imagergba, SetAttributeHandle, and
GetAttributeHandle were unavailable. The timed removal correctly
refused after the K window closed or its verified layout changed.

V20 introduces the separate kimage command. It generates an
original uniform 16x16 indexed image in Lua and registers it
under a probe-specific name after confirming that name is unused.
The owned frame requests that name as IMAGE, while an independent
image label displays the same generated color as a small swatch.
This separates image-constructor/label support from possible VO
frame-specific drawing behavior. Neither game textures nor external
images are loaded or copied. The normal kpanel path is unchanged.

IUP's older Lua image constructor accepts an array of pixel rows
and a palette of RGB strings; named handles associate an image
with a string identifier. These are research leads, not proof
that VO's themed frame honors IMAGE.

The image name is unregistered only after verified destruction of
the owned UI; the exact handle and successful name removal must
be confirmed before destroying the image. If the layout closes,
changes, or unregister fails, the probe retains uncertain resources
until reload instead of touching stale handles. Mock tests cover
successful registration, removal, name collision, and failed
unregistration. Native rendering and resource lifetime are
still unverified. Production Skynet is unchanged.

## K v21: plain styled vbox

The user preferred a direct native layout styling test rather than
an image. V20 was not live-tested; its generated image path and
resource management are removed in v21. The new kvbox command
reuses the measured button grid and the padded inner vbox, but
omits the frame entirely. The vbox requests bgcolor=24 32 40 and
the separator remains outside it. Chat reports the vbox color,
margin, gap, and raster. The original kpanel command retains the
borderless frame for comparison.

The previous vbox color readback occurred within a themed frame;
it did not establish whether a plain vbox draws a background.
The new test isolates that question. Mock coverage confirms the
unframed tree, equal button sizes and safe removal without a
frame or image constructor. Native rendering remains unverified.
No production changes were made.

## K v21 live result and v22 canvas test

The v21 screenshot confirmed the unframed vbox retained the even
button grid and padding. It showed no distinctly darker background.
No chat readback was provided for this run, so this describes the
visible result only.

Upstream IUP documents [vbox](https://iup.sourceforge.net/en/elem/iupvbox.html)
as a layout-only container without its own native representation.
The historical [IUP 2.6 canvas documentation](https://documentation.help/IUP2.6/iupcanvas.html)
describes painting its BGCOLOR when no ACTION redraw callback is
defined. VO's prior inventory confirmed the canvas constructor
exists; its actual painting behavior remains unverified.

V22 adds kcanvas, an unframed vbox with two small canvas controls
below the existing buttons (dark 24 32 40 and slate 75 100 125).
No images or custom drawing are used. The canvas height derives
from the current native heading raster or button raster; the
canvases expand horizontally. Nothing is layered behind the
controls yet. The separate strips test color rendering before
any investigation of layering. Mock tests verify the new tree,
its colors, computed dimensions, missing constructor refusal and
owned-tree removal. Production code remains unchanged.

## K v23: inspect native faction row styling

The user chose not to pursue custom background rendering and noted
that the game's existing faction standings rows already have a
suitable border and background. V22 was not required for this design.

The historical research repository documents
[FactionStandingTemplate](../functions/FactionStandingTemplate.md)
as accepting a frame factory and filler factory and
[factioncontroltemplate3](../functions/factioncontroltemplate3.md)
as a faction indicator constructor. These are historical leads, not
verified current capabilities.

The new kfaction command waits for the verified open K layout and
reads the first two native faction rows and their bounded child
trees. It records class names, numeric/enum background, border,
margin and raster values, and the shapes of texture-related
attributes. It checks the two documented historical factory names,
candidate IUP wrappers, and a bounded inventory of enumerable IUP
frame/fill/box/panel functions. No constructors, native modifications,
textures, captions, or callbacks are invoked or extracted.
The mock confirms the command works without mutation APIs and does
not print titles or texture names. Production remains unchanged.

## K v23 live wrapper discovery and v24 native subframe test

The live readback confirmed both FactionStandingTemplate and
factioncontroltemplate3 are functions. The enumerable IUP inventory
included pdarootframebg, pdasubframebg, pdasubsubframebg,
stationsubframebg, stationsubframebgfiller, stationsubhollowframe,
stationsubsubframebg, and other game-specific wrappers. The earlier
guesses stationframe, flatframe and backgroundbox were nil.

Only the faction list vbox was verified, with bgcolor=0 0 0
and border=YES. Its dynamic row handles were not verified through
the numeric indices, so the exact native row constructor remains
unknown. The inventory is bounded and not exhaustive.

V24 replaces the retired custom canvas test with knative. It
tries the existing compact stationsubsubframebg factory around
the previously verified aligned grid. Neither the wrapper nor its
content receives a custom background, and the wrapper retains its
own border and styling. The constructor must return a recognized
container directly owning the exact single content child; an
unverified structure is not appended. All test buttons remain
nonfunctional except for test logging. Mock tests pass. Native
rendering, signature and ownership still require a live test.
Production remains unchanged.

## K v24 live result: native styled background works

The user's v24 screenshot shows the complete test group on a
distinct dark native subframe, with the amber heading, standing
and warranty labels, and all six native buttons visibly aligned.
The stationsubsubframebg factory therefore provides the desired
native background using the ordinary Lua constructor path and
without custom images, canvases, or background/border overrides.

Use this wrapper as the visual candidate for the production K
integration, retaining the spaced heading and measured equal-width
button grid. There is no need to identify the precise faction row
factory merely to obtain a background. The screenshot confirms
appearance at the tested display setting only; the diagnostic
readback, timed removal, and behavior at other display scales were
not supplied for this run.

The next phase should verify the identity of the character shown
by the open native dialog independently of the live radar target,
then bind the existing local standings cache and permission-checked
Skynet actions to the owned controls. Do not infer that a screenshot
of test data establishes actual target identity or working actions.
Production remains unchanged.

## K v25: identity and warranty duration

The user approved continuing toward functional controls and noted
that the warranty grant needs a duration. Keep Grant... on the
compact native panel; it will open a native amount/unit chooser
with explicit confirmation and cancel. An amount in seconds,
minutes, hours or days can be converted to integer seconds and
validated against the existing server limit (1 through 315360000
seconds per grant). The dialog should indicate that active
warranties are extended rather than replaced.

The existing client slash command sends warranty.grant with
duration_seconds; the server determines the timestamp and extends
an active warranty from its existing expiration. The server
authorizes standing_write and warranty_write independently, and
the alliance.status reply provides current permission names.
Clear must remove only the base standing, and Revoke must remove
only the warranty. No automatic retry of a grant after an uncertain
response. See the current client and server feature-branch
documentation and implementations, including
[server API](https://github.com/haxmeister/VO-Skynet-Server/blob/feature/server-foundation/docs/api.md#character-standings).
Do not display private data from an incomplete cache or assume
read access implies either editing permission.

V25 is a read-only lead-in to the real controls. The kidentity
command verifies the first title label in the known K header
section, parses only the exact Information for prefix, and checks
a name-to-ID and reverse-name round-trip. A stripped guild tag
requires a matching native GetGuildTag result. It rejects NPCs,
ambiguous candidates and changes in the verified title during
lookup. Radar presence and selected flight target are separate
facts, not the source of the candidate name. The probe checks
candidate native menu fields and captures the shapes of up to
four CHARINFOMENU_TOGGLE events during the armed six-second
window. No actual character names or IDs are printed. Availability
of candidate text/list and dialog constructors is logged without
calling them.

A live sample is needed before choosing a production identity
strategy; a name round-trip alone is not proof that the dialog
target can be safely edited in all situations. Mock tests cover
a different flight target, tag validation, color escapes, missing
radar presence, changing title, an NPC, and event arguments.
No production code or server requests were made.

## K v25 live identity result and first client integration

The user's live chat capture confirmed the exact Information for
title prefix, no color escapes, a guild prefix, and a non-NPC.
The displayed name/ID round-trip and radar checks both reported
MATCH; the selected flight target happened to be the SAME player.
No checked native menu identity fields were exposed.
CHARINFOMENU_TOGGLE registration succeeded and one sample with
one string argument of length 19 was recorded. It did not match
the character name or ID; the event is an open/refresh lead rather
than a verified character identity source.

The current client exposes iup.text, iup.list, iup.dialog,
iup.stationbutton and msgdlgtemplate1a. The more specific
stationtext, stationedit, stationlist, dropdown and stationdropdown
names were nil. These are candidates for the planned amount/unit
chooser, not proof of its rendering or callback behavior.

The first client implementation is commit
[5d83dfc](https://github.com/haxmeister/VO-Skynet-Client/commit/5d83dfc40063e71050e0f3fca001a5f08b520225).
It uses the verified native styled wrapper for read-only cached
base standing and warranty in the K window, with a local timer
while the window is open. It requires confirmed radar identity
and the current login's ready cache and setting. This stage makes
no server requests and adds no editing controls. Client mocks
cover different flight and displayed targets, scope invalidation,
countdown, close/reopen, layout changes, mapping failure and
native teardown. The production integration itself still needs
a live open/close/reopen test, and identity outside radar remains
unverified. The server and its permissions are unchanged.

## Native editor implementation after successful read-only test

The user reported that the read-only production K panel works.
The next client commit
[9dba03a](https://github.com/haxmeister/VO-Skynet-Client/commit/9dba03a826b535d3e0a3306581090d07851b285a)
uses the verified stationbutton factory and measured button grid
for actual standing and warranty actions.

The editor learns standing_write and warranty_write from
alliance.status once per valid alliance access scope, invalidates
that snapshot when cache access changes, and leaves the server
as the final authority. Every button re-resolves the character
shown in the verified dialog; no action uses the flight target
as a substitute. Values update only through server-confirmed
standing events. No server code changes were necessary.

Grant... expands a native text input and unit dropdown within
the owned panel instead of creating an unverified modal dialog.
The chooser binds its confirmation to the exact displayed player
and alliance; positive integer seconds, minutes, hours and days
are converted within the existing per-grant limit. Cancel sends
nothing and no grant is retried automatically. A failed optional
widget constructor leaves available read-only/primary controls
rather than attaching an incomplete chooser.

All six client mock suites pass, including permission scope,
native grid geometry, duration bounds, cache-confirmed results,
target changes during confirmation, missing chooser constructors,
and stale callbacks after teardown. The actual native input
rendering and edit behavior still need a live game test.


## Live acceptance result

The user reported that the native duration chooser worked, then
confirmed that the live standing and warranty edit checks worked
after testing assignment/clear, a short grant and countdown,
extension, and revocation. This completes the initial native target
information integration on the tested game client.

The flight HUD and character-info dialog use ordinary plugin Lua
and VO's native widgets, with no additional UI library or custom
background rendering. The current client feature branch contains
the integration and the server API remains unchanged.

Remaining limitations are unchanged: the K editor requires a
confirmed player in radar range and a ready alliance cache for
the current login. Other platforms, display scales, and unusual
native layout variants have not been independently live-tested.
The local tests cover fail-closed behavior, including permissions,
identity changes and teardown.
