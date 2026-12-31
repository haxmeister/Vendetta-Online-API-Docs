# Native target panel probe

This is a standalone, read-only plugin for studying the native target
information UI. It is not part of Skynet and does not need a Skynet login,
TCP, RmlUi or privileged Lua.

The first live capture is documented in
[the research notes](../../docs/research/2026-12-31-native-target-panel.md).

The second probe reads the parent chain of the known flight HUD target
widgets. It prints a short ID for each widget, so you can tell when
different labels share a parent. For the closest three ancestors, it
also lists the immediate children in order. IDs are only valid within
one snapshot. The probe checks whether a few native IUP functions exist
without calling any functions that could change the UI.

Widget and target text are not printed. A "target-match" means the
string contains the current target name. The probe does not call widget
factories, create or modify widgets, hook callbacks, register event
watchers, start timers, send data or read the Skynet cache. Handles are
not saved between snapshots.

## Install or update

From the Vendetta-Online-API-Docs checkout on the research branch:

```sh
mkdir -p "$HOME/.vendetta/plugins/TargetProbe"
cp plugin/TargetProbe/main.lua "$HOME/.vendetta/plugins/TargetProbe/main.lua"
```

Adjust the plugin directory if your installation uses another path.
Reload the game interface or restart the game.

## Second live test

In a safe area in space, select a target and run:

```text
/targetprobe
```

The output should start with "BEGIN layout snapshot v2". Send the lines
from BEGIN to END and any Lua errors. The probe intentionally does not
print raw target names or widget text, but other plugins/game output
in a full log may contain private data.

If this works, repeat with no target and with the PDA/nav screen open.
The tree reads have depth, node and child limits. A failed or blocked
read is not proof that a widget does not exist. Protected Lua calls
catch Lua errors but cannot guarantee native code will never crash.

Remove the TargetProbe folder and reload the interface to uninstall.

## Local mock test

From the repo root:

```sh
texlua t/mock-target-probe.lua
```

This tests parent chains, shared widget IDs, blocked globals, and the
userdata guard. It does not verify behavior in a live game client.
