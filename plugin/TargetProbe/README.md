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

## Fourth live test: diagnose removal

The first visual test showed that the test label fits the native HUD,
but the user reported that it did not disappear when removed.

Reload the interface before installing another row. In a safe area in
space, select a target and run:

```text
/targetprobe add
/targetprobe status
/targetprobe hide
```

Check whether the label vanishes and whether its space is reclaimed.
Then run:

```text
/targetprobe show
/targetprobe remove
/targetprobe status
```

Send the short TargetProbe status and remove messages from game chat
(a screenshot works). The new messages distinguish an unchanged
attachment, a detached label, and a layout refresh problem. The
errors log has not reliably captured recent game messages.

Hide/show only changes the test label's visibility; it does not
detach it. No native row, frame size, callback or Skynet data is
changed. If structural removal cannot be verified, reload the game
interface instead of forcing a destroy.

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
hide/show, and an apparent successful Detach that does not remove the row.
It cannot confirm behavior in a live game client.
