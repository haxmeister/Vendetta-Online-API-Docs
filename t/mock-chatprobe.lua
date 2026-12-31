-- Run from repository root with lua5.1 or lua5.4 (texlua also works).
local printed, watchers, handlers = {}, {}, {}
local registry_calls = 0
local timers, focused = {}, nil
local sent, writes, forbidden_reads = 0, 0, 0
local activation_available, direct_calls = false, 0
local colored_calls = {}
local alliance_command = "\12737c8abProbeAlliance:"
local public_command = "\127e6bb63ProbePublic:"
local function guard(t)
    return setmetatable(t, {
        __index = function(_, name)
            if name == "value" or name == "title" then
                forbidden_reads = forbidden_reads + 1
                error("must not read private widget text")
            end
        end,
        __newindex = function() writes = writes + 1; error("UI write") end,
    })
end
local entry = guard({action = function() sent = sent + 1 end, visible = "YES"})
local label = guard({title = "\12737c8abChannel 100:"})
local root = guard({chatframe = {{{{false, entry}}}},
    chatcontainer = guard({vbox = {}, chatentry = entry, chattitle = label})})
local mock = {
    HUD = root,
    GeneralChatPanel = guard({chatentry = entry, chattitle = label, setup = function() end}), 
    iup = {GetFocus = function() return focused end},
    Timer = function()
        local timer = {}
        function timer:SetTimeout(ms, fn)
            assert(ms == 120 or ms == 60000)
            self.fn = fn
            self.pending = true
        end
        function timer:Kill() self.pending = false end
        timers[#timers + 1] = timer
        return timer
    end,
    chatinfo = {CHAT_MSG_CHANNEL = {}, [5] = "private chat text"},
    chatreceiver = {OnEvent = function() end},
    command_pretty_names = {say_channel = "private description"},
    SendChat = function() sent = sent + 1; error("chat sent") end,
    ProcessEvent = function(event, arg)
        assert(event == "ACTIVATE_CHAT_USER", "only a local activation can be synthesized")
        if arg == "chatprobe_input " then
            direct_calls = direct_calls + 1
            label.title = "chatprobe_input:"
        else
            assert(arg == alliance_command or arg == public_command
                or arg == alliance_command .. " " or arg == public_command .. " ",
                "unknown destination")
            colored_calls[#colored_calls + 1] = arg
            label.title = arg
        end
        watchers[event]:OnEvent(event, arg)
    end,
    gkinterface = {
        GKProcessCommand = function() sent = sent + 1; error("command executed") end,
        GetBindsForCommand = function() error("unexpected call") end,
    },
    GetRegisteredCommands = function()
        registry_calls = registry_calls + 1
        return {[11] = "say_channel", say_guild = 12, prompt = 13, [99] = "private key"}
    end,
    GetRegisteredUserCommands = function()
        registry_calls = registry_calls + 1
        return {[1] = "chatprobe", [2] = "private name"}
    end,
    RegisterUserCommand = function(name, callback)
        assert(not handlers[name]); handlers[name] = callback
    end,
    RegisterEvent = function(observer, name)
        assert(not watchers[name], "duplicate subscription")
        if name == "ACTIVATE_CHAT_USER" and not activation_available then error("event unavailable") end
        watchers[name] = observer
    end,
    UnregisterEvent = function(observer, name)
        assert(watchers[name] == observer)
        watchers[name] = nil
    end,
    print = function(line) printed[#printed + 1] = line end,
}
local normal = _G
local env = setmetatable({}, {
    __index = function(_, name)
        if name == "_G" or name == "getfenv" then error("private globals") end
        if mock[name] ~= nil then return mock[name] end
        if normal[name] == nil then error("undeclared " .. name) end
        return normal[name]
    end,
    __newindex = function(_, name) error("unexpected global write " .. name) end,
})
local path = "plugin/ChatProbe/main.lua"
local chunk
if type(setfenv) == "function" then
    chunk = assert(loadfile(path))
    setfenv(chunk, env)
else
    chunk = assert(loadfile(path, "t", env))
end
chunk()
assert(handlers.chatprobe and handlers.chatprobe_input)
assert(next(watchers) == nil and registry_calls == 0, "not opt-in")
local function run(command, option, variant)
    handlers.chatprobe("chatprobe", command and {command, option, variant} or nil)
end
local function fire(name, ...)
    if watchers[name] then watchers[name]:OnEvent(name, ...) end
end
local function output() return table.concat(printed, "\n") end
local function contains(expected)
    assert(string.find(output(), expected, 1, true), "missing: " .. expected)
end
local function absent(unexpected)
    assert(not string.find(output(), unexpected, 1, true), "leak: " .. unexpected)
end
run()
run("scan")
contains("HUD=table")
contains("StationChatArea=unavailable")
contains("CHAT_MSG_CHANNEL:table")
contains("OnEvent:function")
assert(registry_calls == 0, "scan must not call registry getters")
run("widgets")
contains("HUD.chatframe[1][1][1][2]=table action:function visible:string")
assert(forbidden_reads == 0 and writes == 0)
run("commands")
assert(registry_calls == 2)
contains("say_channel(slot=11)")
contains("say_guild(slot=12)")
contains("prompt(slot=13)")
absent("private key")
absent("private name")
absent("private description")
absent("private chat text")
run("start")
contains("unavailable: ACTIVATE_CHAT_USER")
fire("ACTIVATE_CHAT_CHANNEL")
focused = entry
assert(#timers == 1 and timers[1].pending)
timers[1].pending = false
timers[1].fn()
fire("COMMAND", 200, {"secret command argument"})
fire("CHAT_ENTERED", "secret message")
fire("CHAT_DONE")
fire("CHAT_CANCELLED")
run("start")
run("stop")
contains("1 ACTIVATE_CHAT_CHANNEL argc=0 types=")
contains("editor(v/a): general=Y/? hud=Y/? same=Y focus=nil")
contains("2 after ACTIVATE_CHAT_CHANNEL editor(v/a): general=Y/? hud=Y/? same=Y focus=general")
contains("label=channel/channel action=fn1/fn1")
contains("3 COMMAND argc=2 types=number,table command_id=200")
contains("4 CHAT_ENTERED argc=1 types=string")
contains("5 CHAT_DONE argc=0 types=")
contains("6 CHAT_CANCELLED argc=0 types=")
absent("secret message")
absent("secret command argument")
assert(next(watchers) == nil, "subscriptions not cleared")
run("start")
for i = 1, 100 do fire("CHAT_CANCELLED") end
run("stop")
contains("trace begin; events=80 dropped=20")
run("start")
fire("CHAT_ENTERED", "separate session")
fire("PLAYER_LOGGED_OUT")
assert(next(watchers) == nil, "logout left subscriptions")
run("report")
contains("2 PLAYER_LOGGED_OUT argc=0 types=")
absent("separate session")
run("start")
label.title = "Private recipient secret"
fire("ACTIVATE_CHAT_GUILD")
local pending = timers[#timers]
assert(pending.pending)
fire("UNLOAD_INTERFACE")
assert(not pending.pending, "pending timer was not killed")
run("report")
absent("recipient secret")
-- A stale timer cannot add samples to a later recording.
run("start")
pending.fn()
run("stop")
contains("trace begin; events=0 dropped=0")
assert(next(watchers) == nil, "unload left subscriptions")
-- Phase 3: record an actual baseline activation and the exact local
-- fixture callback before the direct activation can run.
activation_available = true
run("start")
run("open")
assert(direct_calls == 0)
fire("ACTIVATE_CHAT_USER", "private prompt argument")
handlers.chatprobe_input(nil, {"chatprobe-test"})
run("open")
assert(direct_calls == 0, "unknown prompt must not permit direct activation")
label.title = "\12737c8abchatprobe_input:"
fire("ACTIVATE_CHAT_USER", "chatprobe_input ")
handlers.chatprobe_input(nil, {"secret typed text"})
run("open")
assert(direct_calls == 0, "unexpected text must not permit direct activation")
handlers.chatprobe_input(nil, {"chatprobe-test"})
run("open")
local direct_timer = timers[#timers]
assert(direct_timer.pending and direct_calls == 0)
direct_timer.pending = false
direct_timer.fn()
assert(direct_calls == 1)
handlers.chatprobe_input(nil, {"chatprobe-test"})
run("open")
assert(direct_calls == 1)
run("stop")
contains("probe_argument=match trailing_spaces=1 source=baseline")
contains("local test callback fixture=match source=baseline")
contains("direct activation request")
contains("probe_argument=match trailing_spaces=1 source=direct")
contains("direct activation call=returned")
contains("local test callback fixture=match source=direct")
absent("private prompt argument")
absent("secret typed text")
-- Stop must also cancel a delayed direct activation, including callbacks
-- delivered late by the game.
run("start")
fire("ACTIVATE_CHAT_USER", "chatprobe_input ")
handlers.chatprobe_input(nil, {"chatprobe-test"})
run("open")
local cancelled = timers[#timers]
run("stop")
assert(not cancelled.pending)
cancelled.fn()
assert(direct_calls == 1)
-- Phase 4: two colors and two independent local callbacks. The openers
-- cannot run before an opt-in recording or outlive its timers.
assert(handlers.chatprobe_alliance and handlers.chatprobe_public)
assert(handlers[alliance_command] and handlers[public_command])
local prior_timers = #timers
handlers.chatprobe_alliance()
assert(#timers == prior_timers and #colored_calls == 0)
run("start")
handlers.chatprobe_alliance()
local open_alliance = timers[#timers]
handlers.chatprobe_public()
assert(timers[#timers] == open_alliance, "second pending open allowed")
open_alliance.pending = false
open_alliance.fn()
assert(colored_calls[1] == alliance_command .. " ")
handlers[alliance_command](nil, {"chatprobe-alliance"})
handlers.chatprobe_public()
local open_public = timers[#timers]
open_public.pending = false
open_public.fn()
assert(colored_calls[2] == public_command .. " ")
handlers[public_command](nil, {"chatprobe-public"})
handlers[public_command](nil, {"chatprobe-alliance"})
handlers.chatprobe_alliance(nil, {"nospace"})
local no_space = timers[#timers]
no_space.pending = false
no_space.fn()
assert(colored_calls[3] == alliance_command)
handlers[alliance_command](nil, {"hatprobe-alliance"})
handlers[alliance_command](nil, nil)
handlers[alliance_command](nil, {"secret text"})
handlers.chatprobe_alliance()
local canceled_colored = timers[#timers]
run("stop")
assert(not canceled_colored.pending)
canceled_colored.fn()
assert(#colored_calls == 3)
contains("colored_destination=alliance separator=1")
contains("colored_destination=public separator=1")
contains("colored_destination=alliance separator=0")
contains("label=probe-alliance(color)/probe-alliance(color)")
contains("label=probe-public(color)/probe-public(color)")
contains("colored local callback channel=alliance fixture=match")
contains("colored local callback channel=public fixture=match")
contains("colored local callback channel=public fixture=not-matched")
contains("colored local callback channel=alliance fixture=missing-first-character args=table[1:string:17] separator=0")
contains("colored local callback channel=alliance fixture=missing args=nil separator=0")
absent("secret text")
-- Phase 6: only known selector labels and toggle states may be printed.
local selection_callback = function() sent = sent + 1; error("selector invoked") end
local sector = guard({title = "Sector", value = "OFF", action = selection_callback})
local channel = guard({title = "\12737c8abChannel", value = "ON", action = selection_callback})
local current = guard({title = "Current channel: PRIVATE_CHANNEL"})
local other = guard({title = "PRIVATE_LABEL"})
local radio = guard({sector, channel})
local pda = guard({radio, current, entry, other})
local classes = {[pda] = "vbox", [radio] = "radio", [sector] = "toggle",
    [channel] = "toggle", [current] = "label", [entry] = "text", [other] = "label"}
mock.PDAChatArea = pda
mock.iup.GetClassName = function(w) return classes[w] end
mock.iup.GetChildCount = function(w) return #w end
mock.iup.GetChild = function(w, i) return w[i + 1] end
mock.iup.Append = function() writes = writes + 1; error("append invoked") end
run("selector", "pda")
contains("selector pda/1/1 class=toggle label=sector state=off action=fn1")
contains("selector pda/1/2 class=toggle label=channel state=on action=fn1")
contains("selector pda/2 class=label label=current-channel")
contains("selector pda/3 class=text")
contains("selector pda/4 class=label label=other")
contains("selector end root=pda nodes=7 limited=no")
contains("selector iup.Append=function")
absent("PRIVATE_CHANNEL")
absent("PRIVATE_LABEL")
-- Test VO-style numeric indexing when the standard child APIs are absent.
mock.iup.GetChildCount, mock.iup.GetChild = nil, nil
mock.iup.GetClassName = nil
mock.iup.GetType = function(w) return classes[w] end
sector.value, channel.value = "ON", "OFF"
run("selector", "pda")
contains("selector pda/1/1 class=toggle label=sector state=on action=fn1")
contains("selector pda/1/2 class=toggle label=channel state=off action=fn1")
-- If the class is unknown, do not inspect private entry text.
mock.iup.GetType = nil
run("selector", "pda")
contains("selector pda/3 class=unknown")
run("selector", "station")
contains("selector root unavailable")
run("selector", "bad")
contains("/chatprobe selector pda|station")
-- Phase 7: explicitly opt in to one disabled test widget. The mock
-- permits changes solely through the simulated plugin-owned widget API.
local children = {}
for i, title in ipairs({"Sector", "Channel", "Group", "Guild", "System"}) do
    children[i] = guard({title = title, value = i == 5 and "ON" or "OFF",
        action = selection_callback})
    classes[children[i]] = "toggle"
end
local selector_row = guard(children)
local selector_radio = guard({selector_row})
mock.PDAChatArea = guard({guard({guard({selector_radio})})})
classes[selector_row], classes[selector_radio] = "hbox", "radio"
mock.iup.GetType = function(w) return classes[w] end
local own_widget, created, appended, detached, destroyed, refreshed = nil, 0, 0, 0, 0, 0
mock.iup.toggle = function(attrs)
    assert(attrs.active == "NO" and attrs.value == "OFF" and attrs.action == nil)
    created = created + 1
    own_widget = guard(attrs)
    classes[own_widget] = "toggle"
    return own_widget
end
mock.iup.Append = function(parent, widget)
    assert(parent == selector_row and widget == own_widget and not parent[6])
    rawset(parent, 6, widget)
    appended = appended + 1
    return parent
end
mock.iup.Detach = function(widget)
    assert(widget == own_widget and selector_row[6] == widget)
    rawset(selector_row, 6, nil)
    detached = detached + 1
end
mock.iup.Refresh = function(parent)
    assert(parent == selector_row)
    refreshed = refreshed + 1
end
run("layout", "pda")
contains("layout required API unavailable: Destroy")
assert(created == 0)
mock.iup.Destroy = function(widget)
    assert(widget == own_widget and not selector_row[6])
    destroyed = destroyed + 1
end
run("layout", "station")
assert(created == 0)
run("layout", "pda")
contains("layout sixth child=test-toggle")
contains("layout native selection=unchanged")
assert(created == 1 and appended == 1 and refreshed == 1)
assert(selector_row[6] == own_widget)
run("layout", "pda")
assert(created == 1 and appended == 1)
run("layout", "remove")
contains("layout removed refresh=returned")
assert(detached == 1 and destroyed == 1 and refreshed == 2)
assert(selector_row[6] == nil and selector_row[5].value == "ON")
run("layout", "remove")
assert(destroyed == 1)
-- Phase 8: active selection diagnostics, no native callback replacement.
mock.iup.toggle = function(attrs)
    assert(attrs.active == "YES" and attrs.value == "OFF" and type(attrs.action) == "function")
    created = created + 1
    own_widget = guard(attrs)
    classes[own_widget] = "toggle"
    return own_widget
end
run("layout", "pda", "select")
contains("layout style fgcolor native=nil probe=nil same=yes")
contains("layout initial probe=off native=-,-,-,-,system")
assert(created == 2 and appended == 2 and refreshed == 3)
assert(selector_row[6] == own_widget)
selector_row[5].value = "OFF"
own_widget.value = "ON"
own_widget.action(own_widget, 1)
contains("layout test action argument=on")
contains("layout callback probe=on native=none")
run("layout", "remove")
contains("layout select a native destination first")
assert(destroyed == 1 and selector_row[6] == own_widget)
selector_row[5].value = "ON"
own_widget.value = "OFF"
own_widget.action(own_widget, 0)
contains("layout test action argument=off")
contains("layout callback probe=off native=-,-,-,-,system")
run("layout", "remove")
assert(detached == 2 and destroyed == 2 and refreshed == 4)
assert(selector_row[6] == nil and selector_row[5].value == "ON")
-- Phase 9: borrow a small allowlist of native appearance references
-- without copying native callbacks, sizes or modifying any native control.
run("layout", "pda", "styled")
contains("layout native image style not verified; no append")
assert(created == 2 and appended == 2)
for i = 1, 5 do
    rawset(selector_row[i], "font", "native-font")
    rawset(selector_row[i], "fgcolor", "native-fg")
    rawset(selector_row[i], "bgcolor", "native-bg")
    rawset(selector_row[i], "image", i == 5 and "native-checked-image" or "native-unchecked-image")
    rawset(selector_row[i], "size", "native-size-do-not-copy")
end
mock.iup.toggle = function(attrs)
    assert(attrs.active == "YES" and attrs.value == "OFF" and type(attrs.action) == "function")
    assert(attrs.font == "native-font" and attrs.fgcolor == "native-fg"
        and attrs.bgcolor == "native-bg" and attrs.image == "native-unchecked-image")
    assert(attrs.size == nil)
    created = created + 1
    own_widget = guard(attrs)
    classes[own_widget] = "toggle"
    return own_widget
end
run("layout", "pda", "styled")
contains("layout borrowed image state-variant=yes")
assert(created == 3 and appended == 3)
selector_row[5].value = "OFF"
own_widget.value = "ON"
own_widget.action(own_widget, 1)
assert(own_widget.image == "native-checked-image")
contains("layout own style image=updated")
run("layout", "status")
contains("layout status probe=on native=none")
selector_row[5].value = "ON"
own_widget.value = "OFF"
own_widget.action(own_widget, 0)
assert(own_widget.image == "native-unchecked-image")
run("layout", "remove")
assert(detached == 3 and destroyed == 3 and refreshed == 6)
assert(selector_row[6] == nil and selector_row[5].image == "native-checked-image")
-- Phase 10: use the historical game-specific factory only if exposed.
-- A factory must supply its own appearance and callback without copying
-- or replacing any native destination callback.
mock.iup.GetAttributes = function(w)
    assert(w == selector_row[2] or w == own_widget)
    return 'FONT="private-font-value",IMAGE="private-image-value",TITLE="private-title-value"'
end
run("layout", "pda", "factory")
contains("layout stationtoggle factory unavailable; no append")
contains("layout native attribute names FONT IMAGE TITLE")
assert(created == 3 and appended == 3)
local factory_action = function() error("probe must not invoke factory callback") end
mock.iup.stationtoggle = function(attrs)
    assert(attrs.title == "Probe" and attrs.active == "YES" and attrs.value == "OFF")
    assert(attrs.action == nil and attrs.image == nil and attrs.font == nil)
    attrs.action = factory_action
    created = created + 1
    own_widget = guard(attrs)
    classes[own_widget] = "toggle"
    return own_widget
end
run("layout", "pda", "factory")
contains("layout stationtoggle action=function")
contains("layout factory attribute names FONT IMAGE TITLE")
contains("layout factory callback untouched")
absent("private-font-value")
absent("private-image-value")
absent("private-title-value")
assert(created == 4 and appended == 4)
assert(own_widget.action == factory_action)
selector_row[5].value = "OFF"
own_widget.value = "ON"
run("layout", "status")
contains("layout status probe=on native=none")
run("layout", "remove")
assert(destroyed == 3)
selector_row[5].value = "ON"
own_widget.value = "OFF"
run("layout", "remove")
assert(detached == 4 and destroyed == 4 and refreshed == 8)
assert(selector_row[6] == nil and selector_row[5].action == selection_callback)
-- Phase 11: the live attribute scan named IMCHECK/IMCHECKINACTIVE.
-- Fail closed when the reference is missing or differs between controls.
run("layout", "pda", "solid")
contains("layout native checked image unverified; no append")
assert(created == 4 and appended == 4)
for i = 1, 5 do
    rawset(selector_row[i], "imcheck", "native-solid-reference")
    rawset(selector_row[i], "imcheckinactive", "native-inactive-reference")
end
selector_row[1].imcheck = "different"
run("layout", "pda", "solid")
assert(created == 4 and appended == 4)
selector_row[1].imcheck = "native-solid-reference"
mock.iup.stationtoggle = function(attrs)
    assert(attrs.title == "Probe" and attrs.active == "YES" and attrs.value == "OFF")
    assert(attrs.action == nil and attrs.image == nil and attrs.font == nil)
    assert(attrs.imcheck == "native-solid-reference")
    assert(attrs.imcheckinactive == "native-inactive-reference")
    attrs.action = factory_action
    attrs.imcheck = "factory-checkmark-reference"
    created = created + 1
    own_widget = guard(attrs)
    classes[own_widget] = "toggle"
    return own_widget
end
run("layout", "pda", "solid")
contains("layout own checked image imcheck=matches")
contains("layout own checked image imcheckinactive=matches")
assert(created == 5 and appended == 5)
assert(own_widget.imcheck == "native-solid-reference")
assert(own_widget.action == factory_action)
run("layout", "remove")
assert(detached == 5 and destroyed == 5 and refreshed == 10)
assert(selector_row[5].imcheck == "native-solid-reference")
assert(selector_row[6] == nil and selector_row[5].action == selection_callback)
-- Phase 12: route metadata only. Neither editor value nor callbacks
-- may be read as text or executed.
local route_container = guard({chatmode = "CHANNEL", channel = 100,
    destination = "PRIVATE_DESTINATION_METADATA", unrelated = "PRIVATE_CONTAINER_TEXT",
    sendchat = selection_callback})
local route_entry = guard({chatcontainer = route_container, action = selection_callback})
local other_entry = guard({action = selection_callback})
rawset(mock.PDAChatArea, 2, guard({false, route_entry}))
mock.StationChatArea = guard({mock.PDAChatArea[1], guard({false, other_entry})})
run("routing", "pda")
contains("routing container.chatmode=string route=channel")
contains("routing container.channel=number")
contains("routing container.destination=string value=redacted")
contains("routing editor same general=N hud=N other=N")
contains("routing editor action same other=Y")
selector_row[5].value = "OFF"
selector_row[2].value = "ON"
route_container.chatmode = "SECTOR"
route_container.channel = 101
run("routing", "pda")
contains("routing container.chatmode=string route=sector change=different")
contains("routing container.channel=number change=different")
contains("routing entry.action=function change=same")
absent("PRIVATE_DESTINATION_METADATA")
absent("PRIVATE_CONTAINER_TEXT")
run("routing", "bogus")
contains("/chatprobe routing pda|station")
-- Phase 14: pass-through action observer restores the same callback
-- on manual stop, timeout, or unload. No arbitrary typed text is logged.
classes[other_entry] = "text"
mock.GeneralChatPanel.chatentry = other_entry
mock.iup.K_CR, mock.iup.K_ESC = 13, 27
local original_calls = 0
local function native_action(self, key, after)
    assert(self == other_entry)
    original_calls = original_calls + 1
    if key == 13 and after == "/chatprobe input_fixture" then
        run("input_fixture")
    end
    return -2, nil, 44
end
other_entry.action = native_action
rawset(other_entry, "value", "/chatprobe input_fixture")
run("input", "station")
contains("input pass-through installed")
local wrapper = other_entry.action
assert(wrapper ~= native_action)
local a, b, c = wrapper(other_entry, 97, "PRIVATE_TYPED_TEXT")
assert(a == -2 and b == nil and c == 44)
wrapper(other_entry, 13, "/chatprobe input_fixture")
assert(original_calls == 2)
run("input", "stop")
assert(other_entry.action == native_action)
contains("input finished reason=manual restored=yes")
contains("key=return fixture-args=2 editor-fixture=match")
contains("local-fixture=received")
absent("PRIVATE_TYPED_TEXT")
run("input", "station")
local timeout = timers[#timers]
timeout.fn()
assert(other_entry.action == native_action)
contains("input finished reason=timeout restored=yes")
run("input", "station")
fire("UNLOAD_INTERFACE")
assert(other_entry.action == native_action)
contains("input finished reason=UNLOAD_INTERFACE restored=yes")
run("input", "station")
local replacement = function() end
other_entry.action = replacement
run("input", "stop")
assert(other_entry.action == replacement)
contains("input finished reason=manual restored=not-confirmed")
-- Phase 15 combines the native-styled layout with a local-only
-- submit path. Native selections still use exactly the original action.
other_entry.action = native_action
run("route", "station")
contains("route IUP callback return constants unavailable")
assert(other_entry.action == native_action)
mock.iup.IGNORE, mock.iup.DEFAULT = -1, -2
run("route", "station")
contains("route test ready")
local route_timer = timers[#timers]
local routed_wrapper = other_entry.action
assert(routed_wrapper ~= native_action and selector_row[6] == own_widget)
local route_calls_before = original_calls
selector_row[2].value = "OFF"
own_widget.value = "ON"
assert(routed_wrapper(other_entry, 97, "chatprobe") == -2)
other_entry.value = "chatprobe local test"
assert(routed_wrapper(other_entry, 13, "chatprobe local test") == -1)
-- Simulate the value still present after the native callback returns.
assert(other_entry.value == "chatprobe local test" and original_calls == route_calls_before)
local clear_timer = timers[#timers]
clear_timer.fn()
assert(other_entry.value == "" and original_calls == route_calls_before)
contains("route deferred clear readback=empty")
-- A subsequent key cancels a clear. A stale timer must not erase a draft.
other_entry.value = "chatprobe local test"
assert(routed_wrapper(other_entry, 13, "chatprobe local test") == -1)
local stale_clear = timers[#timers]
assert(routed_wrapper(other_entry, 97, "PRIVATE_CUSTOM_TEXT") == -2)
other_entry.value = "PRIVATE_CUSTOM_TEXT"
stale_clear.fn()
assert(other_entry.value == "PRIVATE_CUSTOM_TEXT")
-- A destination change before the timer is also safe.
other_entry.value = "chatprobe local test"
assert(routed_wrapper(other_entry, 13, "chatprobe local test") == -1)
local changed_clear = timers[#timers]
selector_row[2].value = "ON"
own_widget.value = "OFF"
changed_clear.fn()
assert(other_entry.value == "chatprobe local test")
contains("route deferred clear skipped: editor or destination changed")
selector_row[2].value = "OFF"
own_widget.value = "ON"
other_entry.value = "PRIVATE_CUSTOM_TEXT"
assert(routed_wrapper(other_entry, 13, "PRIVATE_CUSTOM_TEXT") == -1)
assert(other_entry.value == "PRIVATE_CUSTOM_TEXT" and original_calls == route_calls_before)
run("route", "stop")
assert(other_entry.action == routed_wrapper and selector_row[6] == own_widget)
contains("route select an original native destination before stopping")
-- Timeouts must never leave the native sender restored with Probe on.
route_timer.fn()
assert(other_entry.action == routed_wrapper)
other_entry.value = "chatprobe local test"
assert(routed_wrapper(other_entry, 13, "chatprobe local test") == -1)
assert(other_entry.value == "chatprobe local test")
assert(original_calls == route_calls_before)
selector_row[2].value = "ON"
own_widget.value = "OFF"
other_entry.value = "/chatprobe input_fixture"
local a, b, c = routed_wrapper(other_entry, 13, "/chatprobe input_fixture")
assert(a == -2 and b == nil and c == 44 and original_calls == route_calls_before + 1)
run("route", "stop")
contains("route summary captured=3 cleared=1 blocked=2 native-enter=1 local-command=received")
assert(other_entry.action == native_action and selector_row[6] == nil)
absent("PRIVATE_CUSTOM_TEXT")
assert(sent == 0 and writes == 0 and forbidden_reads == 0)
print("ChatProbe mock: PASS")
