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

## Sixth live test: compare font and HUD scale

With the owned test label attached, run:

```text
/targetprobe typography
```

Capture the printed font and size attributes at the current game
resolution. Remove the test label before changing screen settings.
Then select a target, add the test label again, and repeat at a smaller
resolution (or a different HUD scale). If the game rebuilds the HUD,
reload the interface before adding the probe again.

Compare the native name and ship rows with the test label. This
command only reads the attributes; it does not change the resolution,
font, HUD scale or widget sizes.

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
