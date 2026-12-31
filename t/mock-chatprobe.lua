-- Run from repository root with lua5.1 or lua5.4 (texlua also works).
local printed, watchers, handlers = {}, {}, {}
local registry_calls = 0
local timers, focused = {}, nil
local sent, writes, forbidden_reads = 0, 0, 0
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
            assert(ms == 120)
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
    ProcessEvent = function() sent = sent + 1; error("event synthesized") end,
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
        if name == "ACTIVATE_CHAT_USER" then error("event unavailable") end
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
assert(handlers.chatprobe)
assert(next(watchers) == nil and registry_calls == 0, "not opt-in")
local function run(command)
    handlers.chatprobe("chatprobe", command and {command} or nil)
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
assert(sent == 0 and writes == 0 and forbidden_reads == 0)
print("ChatProbe mock: PASS")
