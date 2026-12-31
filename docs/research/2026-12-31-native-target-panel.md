# Native target panel: first live capture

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
