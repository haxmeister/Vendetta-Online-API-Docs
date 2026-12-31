# Native target panel probe

This is a standalone plugin for studying the native target information
UI. It is not part of Skynet and does not need a Skynet login, TCP, RmlUi
or privileged Lua.

The first two live captures are documented in
[the research notes](../../docs/research/2026-12-31-native-target-panel.md).

## Install or update

From the Vendetta-Online-API-Docs checkout on the research branch:

```sh
mkdir -p "$HOME/.vendetta/plugins/TargetProbe"
cp plugin/TargetProbe/main.lua "$HOME/.vendetta/plugins/TargetProbe/main.lua"
```

Adjust the plugin directory if your installation uses another path.
Reload the game interface or restart the game.

## Third live test: add and remove one label

In a safe area in space, select a target and run:

```text
/targetprobe add
```

The probe checks the five native target rows before attaching a new label
that says "Skynet: Test label". It does not edit the native rows, change
the frame size or use any Skynet data.

Check if the new row is visible, if it overlaps existing text, and if the
native target panel is still working. Send a screenshot if possible.

Remove the test label before changing screens, docking or reloading:

```text
/targetprobe remove
```

If the new label is clipped or does not fit, remove it and send the log.
Do not adjust the native frame manually during this test.

The probe refuses unfamiliar layouts and avoids touching obsolete HUD
handles if the game rebuilds the interface. If it reports a failed or
uncertain removal, reload the interface rather than retrying edits.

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
duplicate prevention, rollback on map failure and stale-handle detection.
It cannot confirm behavior in a live game client.
