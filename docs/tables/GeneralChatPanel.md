# GeneralChatPanel

**Status:** Named fields observed from ordinary plugin Lua on December 30, 2026.

## Historical purpose

table with parts of a chat area. seems to point to PDA or HUD chat panel depending on what is visible(?)

No individual detail page for this library was included in the supplied archive; only the Index2 description is available.

## Live observations

| Field | Lua type |
| --- | --- |
| chatentry | userdata |
| chattext | userdata |
| chattitle | userdata |
| vbox | userdata |
| log | table |
| reset | function |
| update_cb | function |

In the observed in-flight chat captures, `GeneralChatPanel.chatentry`
and `HUD.chatcontainer.chatentry` compared equal. Native group, guild,
channel and user-command chat used the same editor, focus and action
callback within each trace. The title changed according to the
destination. The `ACTIVATE_CHAT_USER` event also opened colored local
command prompts in that editor. Supplying a trailing space in the
colored command activation argument produced the visible gap before
entered text and both local callbacks received their fixed test tokens.

The log table's contents and function behavior were not inspected or
invoked. No widget properties were changed, and station/PDA behavior
has not been verified by these captures.

See [native chat research](../research/native-chat.md).

## Evidence and limitations

- [Racecar Index2](https://www.vo-wiki.com/racecar2/index.php/API_Index2) listing only.
- Historical claims may be incomplete or outdated. Observe live keys and method values before assigning modern type or behavioral confidence.
