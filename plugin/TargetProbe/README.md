# Native target panel probe

This plugin studies the native target information UI. It is not part of
Skynet and does not need a Skynet login, TCP, RmlUi or privileged Lua.

It registers one command. When you run it, it reads:

- The types of PDATargetInfo, CreateTargetInfo, target_health_percentages,
  HUD and iup, if available.
- The return count and types of GetTargetInfo().
- The availability of IUP's GetType, GetParent, GetChildCount and GetChild.
- The health label, its parent and siblings, the PDA target box and direct
  target-related HUD keys, where accessible.
- Widget types, layout flags, sizes, and the shapes of title/value strings.
  A "target-match" means a string contains the current target name.
  The name and text themselves are not printed.

The probe does not call CreateTargetInfo(), create or modify widgets,
hook callbacks, register event watchers, start timers, send data or read
the Skynet cache. Widget handles are not saved between snapshots.

The tree walk has depth, node and child limits. A failed or blocked read
is not proof that a widget does not exist. In particular, the current UI
may not have created the widget yet. Historical names are only leads.
Protected Lua calls catch Lua errors, but cannot guarantee that native
code will never crash. Run the first test in a safe area.

## Install

From the Vendetta-Online-API-Docs checkout on the research branch:

```sh
mkdir -p "$HOME/.vendetta/plugins/TargetProbe"
cp plugin/TargetProbe/main.lua "$HOME/.vendetta/plugins/TargetProbe/main.lua"
```

Adjust the plugin directory if your installation uses another path.
Reload the game interface or restart the game.

## First live test

1. Enter space in a safe sector, with no target. Run `/targetprobe`.
2. Target an asteroid or NPC. Run `/targetprobe` again.
3. If another player is available, select that player and repeat.
4. Open the PDA/nav interface while targeted and repeat if the command
   is available there.

Send the lines from each snapshot, from BEGIN to END. Mark which state
each snapshot came from. An errors log or copied chat output is fine.
The probe intentionally does not print raw target names or widget text,
but other plugins/game output in a full log may contain private data.

Remove the TargetProbe folder and reload the interface to uninstall.

## Local mock test

From the repo root:

```sh
texlua t/mock-target-probe.lua
```

This tests the probe with mock widgets and blocked globals. It does not
verify widget names or behavior in a live game client.
