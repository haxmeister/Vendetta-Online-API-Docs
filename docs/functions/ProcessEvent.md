# ProcessEvent

**Status:** Live direct activation of ACTIVATE_CHAT_USER verified on December 30, 2026. Other call signatures and return values remain unverified by this experiment.

The [November 2026 function-name survey](../research/2026-11-08-full-function-survey.md) checks name accessibility but **does not invoke this function or verify its signature**.

## Historical Racecar signature

**Individual page:** `ProcessEvent(string eventtype, ...) -> nil`

**Index2 summary:** `ProcessEvent(string eventtype, data) -> nil`

## Historical description

Processes various events. Trigger a with RegisterEvent defined event.

### Arguments named by the historical source

- eventtype eventtype
- ... variable number of arguments depending on event.

## Live observation

The ordinary plugin Lua call below was tested from a timer callback,
after a preceding command input closed:

~~~lua
ProcessEvent("ACTIVATE_CHAT_USER", "chatprobe_input")
~~~

The event opened the native editor with the registered local command
label. Submitting the fixed test text reached that local command's
handler. Two color-prefixed local destinations were also activated and
received separate callbacks. Appending one ASCII space to the
activation argument (not to the registered colored command name)
produced a visible separator and exact single-token callback matches
for both test destinations.

The probe observed the event and successful local routing; it did not
establish a general authorization model or exact return signature for
ProcessEvent. No native incoming or submission events were synthesized.

See [native chat research](../research/native-chat.md) and
[ACTIVATE_CHAT_USER](../events/ACTIVATE_CHAT_USER.md).

## Evidence and limitations

- [Racecar historical function page](https://www.vo-wiki.com/racecar2/index.php/API_ProcessEvent) (archived in the user-supplied Racecar documentation ZIP).
- Historical wording, argument names and return layouts are **research leads**, not current-client verification.
- Our live captures, where present, override contradictions in these historical descriptions.
