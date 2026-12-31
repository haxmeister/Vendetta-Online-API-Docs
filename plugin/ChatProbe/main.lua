-- Standalone, opt-in native chat research. No socket, chat send, aliases,
-- key bindings or privileged API calls. Do not log chat text.
-- Phases 7–11 optionally append and remove one test toggle.
-- Direct native activation was verified in phase 3. Phases 4 and 5 use
-- fixed colored local test destinations, never real chat destinations.
-- Phase 5 compares the command token with and without a trailing space.
-- No native key bindings or descriptions are written.
local function info(message)
    -- Avoid oversized lines in the game console. Prefer a word boundary.
    while #message > 180 do
        local cut = 180
        while cut > 1 and string.sub(message, cut, cut) ~= " " do cut = cut - 1 end
        if cut == 1 then cut = 180 end
        print("[ChatProbe] " .. string.sub(message, 1, cut))
        message = string.sub(message, cut + 1)
    end
    print("[ChatProbe] " .. message)
end

-- Explicit closures are needed for VO's strict-global environment.
local globals = {
    {"HUD", function() return HUD end},
    {"GeneralChatPanel", function() return GeneralChatPanel end},
    {"chatinfo", function() return chatinfo end},
    {"chatreceiver", function() return chatreceiver end},
    {"command_pretty_names", function() return command_pretty_names end},
    {"PDAChatArea", function() return PDAChatArea end},
    {"StationChatArea", function() return StationChatArea end},
    {"CapShipChatArea", function() return CapShipChatArea end},
    {"MaximizedSpaceChat", function() return MaximizedSpaceChat end},
    {"MaximizedStationChat", function() return MaximizedStationChat end},
    {"MaximizedCapShipChat", function() return MaximizedCapShipChat end},
    {"ChatLogTemplate", function() return ChatLogTemplate end},
    {"chatareatemplate", function() return chatareatemplate end},
    {"chatareatemplate2", function() return chatareatemplate2 end},
    {"GetRegisteredCommands", function() return GetRegisteredCommands end},
    {"GetRegisteredUserCommands", function() return GetRegisteredUserCommands end},
    {"SendChat", function() return SendChat end},
    {"ProcessEvent", function() return ProcessEvent end},
    {"SetChatLogReceiver", function() return SetChatLogReceiver end},
    {"GetCurrentChatTab", function() return GetCurrentChatTab end},
    {"SetCurrentChatTab", function() return SetCurrentChatTab end},
    {"gkinterface", function() return gkinterface end},
    {"gkinterface.GKProcessCommand", function() return gkinterface.GKProcessCommand end},
    {"gkinterface.GetBindsForCommand", function() return gkinterface.GetBindsForCommand end},
    {"iup", function() return iup end},
    {"iup.GetFocus", function() return iup.GetFocus end},
    {"Timer", function() return Timer end},
}

local function read(get)
    local ok, value = pcall(get)
    if not ok then return "unavailable", nil end
    return type(value), value
end

-- Inspect only the immediate keys of selected, already accessible tables.
-- Never stringify their values, recurse into tables, or inspect chat logs.
local function keys(value)
    local found, count, skipped, limited = {}, 0, 0, false
    local key
    while true do
        local k, v = next(value, key)
        if k == nil then break end
        key = k
        count = count + 1
        if count > 128 then limited = true; break end
        if type(k) == "string" and #k <= 60
                and string.match(k, "^[%a_][%w_]*$") then
            found[#found + 1] = k .. ":" .. type(v)
        else
            skipped = skipped + 1
        end
    end
    table.sort(found)
    if #found > 36 then
        for i = #found, 37, -1 do found[i] = nil end
        limited = true
    end
    local suffix = "; non-identifier keys omitted=" .. skipped
    if limited then suffix = suffix .. "; truncated" end
    return table.concat(found, " ") .. suffix
end

local function scan()
    info("scan begin")
    local parts = {}
    for _, entry in ipairs(globals) do
        local kind = read(entry[2])
        parts[#parts + 1] = entry[1] .. "=" .. kind
        if #parts == 4 then
            info(table.concat(parts, " "))
            parts = {}
        end
    end
    if #parts > 0 then info(table.concat(parts, " ")) end
    for i = 1, 4 do
        local entry = globals[i]
        local kind, value = read(entry[2])
        if kind == "table" then
            local ok, summary = pcall(keys, value)
            info(entry[1] .. " keys: " .. (ok and summary or "unavailable"))
        end
    end
    info("scan end")
end

-- These paths come from old plugin examples, not verified modern layouts.
-- Read only named fields and types; never read value, title or log contents.
local widgets = {
    {"HUD.chatframe", function() return HUD.chatframe end},
    {"HUD.chatcontainer", function() return HUD.chatcontainer end},
    {"HUD.chatcontainer.vbox", function() return HUD.chatcontainer.vbox end},
    {"HUD.chatframe[1][1][1][2]", function() return HUD.chatframe[1][1][1][2] end},
    {"HUD.chatframe[1][1][2][2]", function() return HUD.chatframe[1][1][2][2] end},
    {"GeneralChatPanel", function() return GeneralChatPanel end},
    {"PDAChatArea[2][2]", function() return PDAChatArea[2][2] end},
    {"StationChatArea[2][2]", function() return StationChatArea[2][2] end},
    {"CapShipChatArea[2][2]", function() return CapShipChatArea[2][2] end},
    {"MaximizedSpaceChat[1][1][1][2][2]", function() return MaximizedSpaceChat[1][1][1][2][2] end},
    {"MaximizedStationChat[1][1][1][2][2]", function() return MaximizedStationChat[1][1][1][2][2] end},
    {"MaximizedCapShipChat[1][1][1][2][2]", function() return MaximizedCapShipChat[1][1][1][2][2] end},
    -- The first live experiment established these named fields.
    {"GeneralChatPanel.chatentry", function() return GeneralChatPanel.chatentry end},
    {"GeneralChatPanel.chattitle", function() return GeneralChatPanel.chattitle end},
    {"GeneralChatPanel.chattext", function() return GeneralChatPanel.chattext end},
    {"HUD.chatcontainer.chatentry", function() return HUD.chatcontainer.chatentry end},
    {"HUD.chatcontainer.chattitle", function() return HUD.chatcontainer.chattitle end},
}
local fields = {
    "action", "k_any", "keypress_cb", "getfocus_cb", "killfocus_cb",
    "valuechanged_cb", "button_cb", "enter_cb", "action_cb", "reset", "update_cb",
    "visible", "active", "nc", "input", "entry", "chatentry", "chatinput",
    "edit", "textbox", "chatlog", "chatframe", "chatcontainer", "area",
    "setup", "prompt", "activate", "send", "sendchat", "show", "hide",
}
local function inspect_widgets()
    info("widgets begin")
    for _, entry in ipairs(widgets) do
        local kind, value = read(entry[2])
        local parts = {entry[1] .. "=" .. kind}
        if kind == "table" or kind == "userdata" then
            for _, field in ipairs(fields) do
                local k = read(function() return value[field] end)
                if k ~= "nil" and k ~= "unavailable" then
                    parts[#parts + 1] = field .. ":" .. k
                end
            end
        end
        info(table.concat(parts, " "))
    end
    info("widgets end")
end

-- The documented registry getters are called only on explicit request.
-- Report only recognized chat-related command tokens, not aliases, arguments,
-- descriptions or arbitrary registry strings.
local function chat_command(value)
    if type(value) ~= "string" or #value > 60
            or not string.match(value, "^[%a_][%w_]*$") then return false end
    local lower = string.lower(value)
    return lower == "say" or lower == "sector" or lower == "msg"
        or lower == "prompt" or lower == "echo"
        or string.match(lower, "^say_")
        or string.match(lower, "^chat")
        or string.match(lower, "^activate_?chat")
end
local function commands()
    local getters = {
        {"GetRegisteredCommands", function() return GetRegisteredCommands() end},
        {"GetRegisteredUserCommands", function() return GetRegisteredUserCommands() end},
    }
    info("commands begin")
    for _, entry in ipairs(getters) do
        local kind, value = read(entry[2])
        info(entry[1] .. " returns=" .. kind)
        if kind == "table" then
            local ok, summary = pcall(function()
                local result, count, truncated = {}, 0, false
                local key
                while true do
                    local k, v = next(value, key)
                    if k == nil then break end
                    key = k
                    count = count + 1
                    if count > 4096 then truncated = true; break end
                    local name, id
                    if chat_command(k) then
                        name = k
                        if type(v) == "number" then id = v end
                    elseif chat_command(v) then
                        name = v
                        if type(k) == "number" then id = k end
                    end
                    if name then
                        if #result >= 64 then truncated = true; break end
                        result[#result + 1] = name .. (id and ("(slot=" .. id .. ")") or "")
                    end
                end
                table.sort(result)
                return table.concat(result, " ") .. "; scanned=" ..
                    math.min(count, 4096) .. (truncated and "; truncated" or "")
            end)
            info(entry[1] .. ": " .. (ok and summary or "unavailable"))
        end
    end
    info("commands end")
end

-- The first live capture found the named editor handles, while all four
-- old paths stayed hidden. Compare the real handles in each event and
-- once more after the game's activation handler has had time to run.
local function flag(value, field)
    local ok, result = pcall(function() return value[field] end)
    if not ok then return "?" end
    if result == true or result == "YES" then return "Y" end
    if result == false or result == "NO" then return "N" end
    return "?"
end

local function handle(get)
    local kind, value = read(get)
    if kind == "table" or kind == "userdata" then return value end
end

local function state(value)
    if not value then return "?" end
    return flag(value, "visible") .. "/" .. flag(value, "active")
end

local function same(a, b)
    if not a or not b then return "?" end
    return rawequal(a, b) and "Y" or "N"
end

-- A label can contain a private recipient's name or localized text.
-- Never output the actual title or read the editor's value/chat log.
local colored_channels = {
    {id = "alliance", opener = "chatprobe_alliance", color = "37c8ab",
        name = "ProbeAlliance:", fixture = "chatprobe-alliance"},
    {id = "public", opener = "chatprobe_public", color = "e6bb63",
        name = "ProbePublic:", fixture = "chatprobe-public"},
}
for _, channel in ipairs(colored_channels) do
    channel.command = "\127" .. channel.color .. channel.name
end

local function label_kind(label)
    if not label then return "unavailable" end
    local kind, title = read(function() return label.title end)
    if kind ~= "string" then return kind end
    local plain = string.lower((string.gsub(title, "\127%x%x%x%x%x%x", "")))
    if string.match(plain, "^%s*$") then return "blank" end
    for _, channel in ipairs(colored_channels) do
        if string.match(plain, "^%s*" .. string.lower(channel.name)) then
            local colored = string.find(string.lower(title), "\127" .. channel.color, 1, true)
            return "probe-" .. channel.id .. (colored and "(color)" or "(plain)")
        end
    end
    if string.match(plain, "^%s*chatprobe_input%f[%W]") then return "probe" end
    for _, word in ipairs({"channel", "guild", "group", "sector", "mission",
            "station", "private", "public", "alliance", "echo", "say", "chat"}) do
        if string.match(plain, "^%s*" .. word .. "%f[%W]") then return word end
    end
    if string.match(plain, "^%s*%d+%s*:?%s*$") then return "number" end
    return "other"
end

-- Function labels are local to one capture, never memory addresses.
local callback_ids, callback_count = {}, 0
local function callback(value, field)
    if not value then return "?" end
    local kind, fn = read(function() return value[field] end)
    if kind ~= "function" then return kind end
    if not callback_ids[fn] then
        callback_count = callback_count + 1
        callback_ids[fn] = callback_count
    end
    return "fn" .. callback_ids[fn]
end

local function editor_state()
    local general = handle(function() return GeneralChatPanel.chatentry end)
    local hud = handle(function() return HUD.chatcontainer.chatentry end)
    local label = handle(function() return GeneralChatPanel.chattitle end)
    local hud_label = handle(function() return HUD.chatcontainer.chattitle end)
    local focus_kind, focus = read(function() return iup.GetFocus() end)
    local focused = focus_kind
    if focus and (focus_kind == "table" or focus_kind == "userdata") then
        if general and rawequal(focus, general) then focused = "general"
        elseif hud and rawequal(focus, hud) then focused = "hud"
        else focused = "other" end
    end
    return "editor(v/a): general=" .. state(general) .. " hud=" .. state(hud)
        .. " same=" .. same(general, hud) .. " focus=" .. focused
        .. " label=" .. label_kind(label) .. "/" .. label_kind(hud_label)
        .. " action=" .. callback(general, "action") .. "/" .. callback(hud, "action")
        .. " k_any=" .. callback(general, "k_any") .. "/" .. callback(hud, "k_any")
end

local event_names = {
    "ACTIVATE_CHAT_CHANNEL", "ACTIVATE_CHAT_GROUP", "ACTIVATE_CHAT_GUILD",
    "ACTIVATE_CHAT_MISSION", "ACTIVATE_CHAT_PRIVATE", "ACTIVATE_CHAT_SAY",
    "ACTIVATE_CHAT_SECTOR", "ACTIVATE_CHAT_USER", "CHAT_DONE",
    "CHAT_ENTERED", "CHAT_CANCELLED", "CHANGE_ACTIVE_CHATTAB", "COMMAND",
    "PLAYER_LOGGED_OUT", "UNLOAD_INTERFACE",
}
local MAX_EVENTS = 80
local watching, trace, dropped, running = {}, {}, 0, false
local observer = {}
local pending, sample_count = {}, 0
local MAX_SAMPLES = 16
local TEST_COMMAND, TEST_TEXT = "chatprobe_input", "chatprobe-test"
local baseline_argument, baseline_passed, direct_attempted, direct_fired
local colored_requests, colored_pending, colored_variants = 0, false, {}
local function append(line)
    if #trace >= MAX_EVENTS then dropped = dropped + 1; return end
    trace[#trace + 1] = line
end

local function later(callback)
    local ok, timer = pcall(function() return Timer() end)
    if not ok or not timer then return false end
    local token = {}
    pending[token] = timer
    local armed, result = pcall(function()
        return timer:SetTimeout(120, function()
            if not running or pending[token] ~= timer then return end
            pending[token] = nil
            callback()
        end)
    end)
    if not armed or result == false then
        pending[token] = nil
        return false
    end
    return true
end

local function delayed_sample(event)
    if sample_count >= MAX_SAMPLES then return end
    sample_count = sample_count + 1
    if not later(function()
        append("after " .. event .. " " .. editor_state())
    end) then
        append("after " .. event .. " timer unavailable")
    end
end

-- Only recognize the deliberately created test command and optional
-- trailing ASCII spaces. Never store or print unknown prompt arguments.
local function fixture_argument(value)
    return type(value) == "string" and #value <= #TEST_COMMAND + 4
        and string.match(value, "^" .. TEST_COMMAND .. " *$") ~= nil
end

-- Do not print while observing: print can itself cause chat events.
-- Except the numeric command ID, all arbitrary arguments remain type-only.
function observer:OnEvent(event, ...)
    if not running or not watching[event] then return end
    if #trace >= MAX_EVENTS then
        dropped = dropped + 1
        return
    end
    local count, parts = select("#", ...), {}
    for i = 1, math.min(count, 12) do
        parts[#parts + 1] = type(select(i, ...))
    end
    local line = event .. " argc=" .. count .. " types=" .. table.concat(parts, ",")
    if count > 12 then line = line .. ",..." end
    if event == "COMMAND" and type((...)) == "number" then
        line = line .. " command_id=" .. (...)
    end
    if event == "ACTIVATE_CHAT_USER" and count == 1 and fixture_argument((...)) then
        local arg = (...)
        if not direct_attempted then baseline_argument = arg end
        line = line .. " probe_argument=match trailing_spaces=" .. (#arg - #TEST_COMMAND)
            .. " source=" .. (direct_fired and "direct" or "baseline")
    end
    if event == "ACTIVATE_CHAT_USER" and count == 1 then
        for _, channel in ipairs(colored_channels) do
            local arg = (...)
            if arg == channel.command or arg == channel.command .. " " then
                line = line .. " colored_destination=" .. channel.id
                    .. " separator=" .. (#arg - #channel.command)
                break
            end
        end
    end
    local activation = string.match(event, "^ACTIVATE_CHAT_")
    if activation or event == "CHAT_DONE" or event == "CHAT_CANCELLED" then
        line = line .. " " .. editor_state()
    end
    append(line)
    if activation then delayed_sample(event) end
end

local function stop()
    running = false
    colored_pending = false
    for token, timer in pairs(pending) do
        pending[token] = nil
        pcall(function() timer:Kill() end)
    end
    for _, name in ipairs(event_names) do
        if watching[name] then
            local ok, result = pcall(UnregisterEvent, observer, name)
            if ok and result ~= false then
                watching[name] = nil
            else
                info("could not unregister " .. name .. "; observer is inactive")
            end
        end
    end
end

local function start()
    if running then info("already watching; stop first"); return end
    trace, dropped = {}, 0
    callback_ids, callback_count, sample_count = {}, 0, 0
    baseline_argument, baseline_passed, direct_attempted, direct_fired = nil, false, false, false
    colored_requests, colored_pending, colored_variants = 0, false, {}
    local available, failed = {}, {}
    for _, name in ipairs(event_names) do
        if not watching[name] then
            local ok, result = pcall(RegisterEvent, observer, name)
            if ok and result ~= false then watching[name] = true end
        end
        if watching[name] then
            available[#available + 1] = name
        else
            failed[#failed + 1] = name
        end
    end
    running = #available > 0
    info("watching " .. #available .. " events; /chatprobe stop to report")
    if #failed > 0 then info("unavailable: " .. table.concat(failed, " ")) end
end

local function report()
    info("trace begin; events=" .. #trace .. " dropped=" .. dropped)
    for i, line in ipairs(trace) do info(i .. " " .. line) end
    info("trace end")
end

-- The lifecycle listener remains a passive observer; stop on logout/unload
-- so a recording cannot accidentally continue into another game session.
local event_handler = observer.OnEvent
function observer:OnEvent(event, ...)
    event_handler(self, event, ...)
    if running and (event == "PLAYER_LOGGED_OUT" or event == "UNLOAD_INTERFACE") then
        stop()
    end
end

-- This local test command intentionally has no transport and never sends
-- a message. Only the fixed fixture is acknowledged; arbitrary input is
-- discarded without logging it.
RegisterUserCommand(TEST_COMMAND, function(_, args)
    if not running then return end
    local matched = type(args) == "table" and args[1] == TEST_TEXT and args[2] == nil
    if matched and baseline_argument and not direct_attempted then baseline_passed = true end
    append("local test callback fixture=" .. (matched and "match" or "not-matched")
        .. " source=" .. (direct_fired and "direct" or "baseline"))
end)

local function open_direct()
    if not running then info("start a trace first"); return end
    if direct_attempted then info("direct test already attempted; start a new trace"); return end
    if not baseline_argument or not baseline_passed then
        info("first use /prompt chatprobe_input and submit chatprobe-test")
        return
    end
    local arg = baseline_argument
    if not fixture_argument(arg) then return end
    direct_attempted = true
    append("direct activation scheduled")
    -- Let the game's normal chat command finish closing before opening
    -- the editor. Reuse only the known, successfully tested local prompt.
    if not later(function()
        direct_fired = true
        append("direct activation request")
        local ok, result = pcall(function() return ProcessEvent("ACTIVATE_CHAT_USER", arg) end)
        append("direct activation call=" .. ((ok and result ~= false) and "returned" or "failed"))
    end) then
        append("direct activation timer unavailable")
        direct_attempted = false
    end
end

-- Compare the known fixture only. Unknown text is never printed, copied
-- to the trace, or retained. Report only types and bounded string lengths.
local function colored_fixture(args, expected)
    local kind = type(args)
    if kind ~= "table" then
        local shape = kind
        if kind == "string" then shape = shape .. ":" .. #args end
        return "fixture=" .. (kind == "nil" and "missing" or "not-matched")
            .. " args=" .. shape
    end
    local parts = {}
    for i = 1, 4 do
        local v = rawget(args, i)
        local t = type(v)
        if t ~= "nil" then
            parts[#parts + 1] = i .. ":" .. t
                .. (t == "string" and (":" .. #v) or "")
        end
    end
    local first, second = rawget(args, 1), rawget(args, 2)
    local result = "not-matched"
    if first == nil then result = "missing"
    elseif first == expected and second == nil then result = "match"
    elseif first == expected then result = "match-extra-args"
    elseif first == string.sub(expected, 2) then result = "missing-first-character"
    elseif first == "" then result = "empty-first-argument"
    elseif first == " " .. expected or first == expected .. " " then
        result = "match-with-extra-space"
    elseif second == expected then result = "match-second-argument" end
    return "fixture=" .. result .. " args=table[" .. table.concat(parts, ",") .. "]"
end

local function open_colored(channel, args)
    if not running then info("start a trace first"); return end
    if not channel.registered then info("test destination registration unavailable"); return end
    if colored_pending or colored_requests >= 8 then
        info("colored test is pending or limit reached"); return
    end
    local option = args and args[1]
    if (option and option ~= "space" and option ~= "nospace")
            or (args and args[2] ~= nil) then
        info("/" .. channel.opener .. " [space|nospace]"); return
    end
    -- The old Skynet2 prompt alias placed a space after its colored
    -- command. Compare this explicitly rather than ask the player to
    -- type a separator manually.
    local separator = option == "nospace" and "" or " "
    colored_requests = colored_requests + 1
    colored_pending = true
    append("colored open scheduled channel=" .. channel.id .. " separator=" .. #separator)
    if not later(function()
        colored_pending = false
        colored_variants[channel.id] = #separator
        local ok, result = pcall(function()
            return ProcessEvent("ACTIVATE_CHAT_USER", channel.command .. separator)
        end)
        append("colored open channel=" .. channel.id .. " separator=" .. #separator
            .. " call=" .. ((ok and result ~= false) and "returned" or "failed"))
    end) then
        colored_pending = false
        append("colored open timer unavailable channel=" .. channel.id)
    end
end

-- The visible command token and independently bindable opener are both
-- registered with ordinary plugin Lua. No player key is assigned here.
for _, entry in ipairs(colored_channels) do
    local channel = entry
    local ok, result = pcall(RegisterUserCommand, channel.command, function(_, args)
        if not running then return end
        append("colored local callback channel=" .. channel.id
            .. " " .. colored_fixture(args, channel.fixture)
            .. " separator=" .. (colored_variants[channel.id] or "unknown"))
    end)
    channel.registered = ok and result ~= false
    local opener_ok, opener_result = pcall(RegisterUserCommand, channel.opener, function(_, args)
        open_colored(channel, args)
    end)
    channel.opener_registered = opener_ok and opener_result ~= false
    info("colored test channel=" .. channel.id
        .. " destination=" .. (channel.registered and "registered" or "unavailable")
        .. " opener=" .. (channel.opener_registered and "registered" or "unavailable"))
end

-- Knowing a description table is exposed does not establish that the
-- game's controls menu consumes arbitrary entries. Only read key types.
local function binding_metadata()
    info("binding metadata begin")
    for _, name in ipairs({"say_channel", "say_guild", "chatprobe_alliance", "chatprobe_public"}) do
        local kind = read(function() return command_pretty_names[name] end)
        info(name .. " description=" .. kind)
    end
    info("binding metadata end")
end

-- Phase 6: inspect the native destination selector without invoking a
-- control callback, changing selection, or reading chat entry/log text.
local selector_roots = {
    pda = function() return PDAChatArea end,
    station = function() return StationChatArea end,
    capship = function() return CapShipChatArea end,
    ["max-space"] = function() return MaximizedSpaceChat end,
    ["max-station"] = function() return MaximizedStationChat end,
    ["max-capship"] = function() return MaximizedCapShipChat end,
}
local selector_labels = {
    sector = true, channel = true, group = true, guild = true,
    system = true, maximize = true, station = true, mission = true,
}
local function inspect_selector(which)
    which = which or "pda"
    local getroot = selector_roots[which]
    if not getroot then
        info("/chatprobe selector pda|station|capship|max-space|max-station|max-capship")
        return
    end
    info("selector begin root=" .. which)
    local api = {}
    for _, name in ipairs({"GetClassName", "GetType", "GetChildCount", "GetChild",
            "Append", "Insert", "Detach", "Refresh", "toggle", "radio"}) do
        local kind, value = read(function() return iup[name] end)
        info("selector iup." .. name .. "=" .. kind)
        if kind == "function" then api[name] = value end
    end
    local root = handle(getroot)
    if not root then info("selector root unavailable"); return end
    local seen, callbacks, nodes, next_id, limited = {}, {}, 0, 0, false
    local function class_name(widget)
        local function safe(value)
            if type(value) == "string" and #value <= 40
                    and string.match(value, "^[%a_][%w_]*$") then
                return string.lower(value)
            end
        end
        for _, name in ipairs({"GetClassName", "GetType"}) do
            if api[name] then
                local _, value = read(function() return api[name](widget) end)
                local class = safe(value)
                if class then return class end
            end
        end
        for _, name in ipairs({"classname", "class"}) do
            local _, value = read(function() return widget[name] end)
            local class = safe(value)
            if class then return class end
        end
        return "unknown"
    end
    local function callback_id(widget, field)
        local kind, value = read(function() return widget[field] end)
        if kind ~= "function" then return kind end
        if not callbacks[value] then
            next_id = next_id + 1
            callbacks[value] = next_id
        end
        return "fn" .. callbacks[value]
    end
    local function walk(widget, path, depth)
        if seen[widget] then return end
        if nodes >= 96 or depth > 8 then limited = true; return end
        seen[widget], nodes = true, nodes + 1
        local class = class_name(widget)
        local line = "selector " .. path .. " class=" .. class
        local is_toggle = class == "toggle"
        if is_toggle or class == "label" or class == "button" then
            local _, title = read(function() return widget.title end)
            if type(title) == "string" then
                local name = string.lower(title)
                name = string.gsub(name, "\127%x%x%x%x%x%x", "")
                name = string.gsub(name, "&", "")
                name = string.gsub(name, "^%s*(.-)%s*$", "%1")
                if selector_labels[name] then line = line .. " label=" .. name
                elseif string.match(name, "^current channel:") then
                    line = line .. " label=current-channel"
                else line = line .. " label=other" end
            end
        end
        -- Only read toggle values, never those of text inputs or logs.
        if is_toggle then
            local _, value = read(function() return widget.value end)
            local state = "unknown"
            if value == "ON" or value == "YES" or value == "1"
                    or value == 1 or value == true then state = "on"
            elseif value == "OFF" or value == "NO" or value == "0"
                    or value == 0 or value == false then state = "off" end
            line = line .. " state=" .. state
        end
        line = line .. " action=" .. callback_id(widget, "action")
            .. " valuechanged_cb=" .. callback_id(widget, "valuechanged_cb")
        info(line)
        if nodes >= 96 or depth >= 8 then limited = true; return end
        -- Standard IUP child indexes are zero-based. Diagnostic paths use
        -- one-based positions to also match historical VO widget paths.
        local count
        if api.GetChildCount and api.GetChild then
            local _, value = read(function() return api.GetChildCount(widget) end)
            if type(value) == "number" and value >= 0 and value < 100000
                    and value == math.floor(value) then count = value end
        end
        if count and count > 16 then limited = true end
        for i = 1, math.min(count or 16, 16) do
            local child
            if count then
                child = handle(function() return api.GetChild(widget, i - 1) end)
            else
                child = handle(function() return widget[i] end)
            end
            if child then walk(child, path .. "/" .. i, depth + 1)
            elseif not count then break end
            if nodes >= 96 then limited = true; break end
        end
    end
    walk(root, which, 0)
    info("selector end root=" .. which .. " nodes=" .. nodes
        .. " limited=" .. (limited and "yes" or "no"))
end

-- Phase 7: disabled layout toggle. Phase 8: opt-in enabled test toggle
-- with a diagnostic-only callback. Neither provides chat routing.
local attached_probe
local function selector_layout_state(row, allow_none)
    local _, gettype = read(function() return iup.GetType end)
    if type(gettype) ~= "function" then return nil end
    local signature, on = {}, 0
    for i, expected in ipairs({"sector", "channel", "group", "guild", "system"}) do
        local child = handle(function() return row[i] end)
        if not child then return nil end
        local _, class = read(function() return gettype(child) end)
        local _, title = read(function() return child.title end)
        if class ~= "toggle" or type(title) ~= "string" then return nil end
        local name = string.lower(title)
        name = string.gsub(name, "\127%x%x%x%x%x%x", "")
        name = string.gsub(name, "&", "")
        name = string.gsub(name, "^%s*(.-)%s*$", "%1")
        if name ~= expected then return nil end
        local _, value = read(function() return child.value end)
        if value == "ON" or value == "YES" or value == "1" or value == 1 or value == true then
            on = on + 1
            signature[i] = name
        elseif value == "OFF" or value == "NO" or value == "0" or value == 0 or value == false then
            signature[i] = "-"
        else return nil end
    end
    if on == 0 and allow_none then return "none" end
    if on ~= 1 then return nil end
    return table.concat(signature, ",")
end

local function toggle_state(value)
    if value == "ON" or value == "YES" or value == "1" or value == 1 or value == true then return "on" end
    if value == "OFF" or value == "NO" or value == "0" or value == 0 or value == false then return "off" end
    return "unknown"
end

local function selector_style(probe)
    local reference = handle(function() return probe.row[2] end)
    if not reference then info("layout style reference unavailable"); return end
    -- Compare only attributes associated with the appearance of a toggle.
    -- Never copy a value or log arbitrary style strings/handles.
    for _, field in ipairs({"font", "fontface", "fontsize", "fontstyle",
            "fgcolor", "bgcolor", "textcolor", "titlecolor", "color",
            "flat", "border", "bordercolor", "alignment", "padding",
            "spacing", "image", "impress", "iminactive", "imcheck",
            "imcheckinactive", "immargin", "immouseover", "checkmark",
            "checkcolor", "checkimage", "imageposition", "skin", "size", "rastersize"}) do
        local nk, nv = read(function() return reference[field] end)
        local pk, pv = read(function() return probe.widget[field] end)
        info("layout style " .. field .. " native=" .. nk .. " probe=" .. pk
            .. " same=" .. ((nk == pk and rawequal(nv, pv)) and "yes" or "no"))
    end
    local _, title = read(function() return reference.title end)
    local color = type(title) == "string" and string.match(title, "\127(%x%x%x%x%x%x)")
    info("layout native title color=" .. (color or "none"))
end

local function selector_status(probe, source)
    local _, value = read(function() return probe.widget.value end)
    info("layout " .. source .. " probe=" .. toggle_state(value)
        .. " native=" .. (selector_layout_state(probe.row, true) or "unknown"))
end

-- Use only the game-provided appearance references on our own widget.
-- Never read an image file, change a native toggle, or copy size attributes.
local borrowed_style_fields = {"font", "fgcolor", "bgcolor", "image"}
local function native_toggle_style(row)
    local selected, unselected = nil, {}
    for i = 1, 5 do
        local child = handle(function() return row[i] end)
        if not child then return nil end
        local _, value = read(function() return child.value end)
        local state = toggle_state(value)
        if state == "on" then selected = child
        elseif state == "off" then unselected[#unselected + 1] = child
        else return nil end
    end
    if not selected or #unselected ~= 4 then return nil end
    local style = {on = {}, off = {}}
    for _, field in ipairs(borrowed_style_fields) do
        local nk, nv = read(function() return selected[field] end)
        local ok, ov = read(function() return unselected[1][field] end)
        local consistent = ok == "string" and #ov > 0 and #ov <= 1024
        for i = 2, #unselected do
            local kind, value = read(function() return unselected[i][field] end)
            if kind ~= ok or not rawequal(value, ov) then consistent = false end
        end
        if consistent and nk == "string" and #nv > 0 and #nv <= 1024 then
            style.on[field], style.off[field] = nv, ov
            info("layout borrowed " .. field .. " state-variant=" .. (nv ~= ov and "yes" or "no"))
        else
            info("layout borrowed " .. field .. " unavailable-or-inconsistent")
        end
    end
    if not style.off.image then return nil end
    return style
end

local function sync_probe_style(probe, state)
    if not probe.style or (state ~= "on" and state ~= "off") then return end
    for _, field in ipairs(borrowed_style_fields) do
        local value = probe.style[state][field]
        if value and probe.style.on[field] ~= probe.style.off[field] then
            local ok = pcall(function() probe.widget[field] = value end)
            info("layout own style " .. field .. "=" .. (ok and "updated" or "failed"))
        end
    end
end

local function current_selector_probe()
    local probe = attached_probe
    if not probe or probe.detached then return nil end
    local current = handle(function() return selector_roots[probe.root]()[1][1][1][1] end)
    if current and rawequal(current, probe.row) then return probe end
end

local function remove_selector_probe()
    local probe = attached_probe
    if not probe then info("layout no test toggle to remove"); return end
    -- Never operate on an old parent after a screen has been rebuilt.
    local current = handle(function() return selector_roots[probe.root]()[1][1][1][1] end)
    if not current or not rawequal(current, probe.row) then
        info("layout parent changed; restart the game to clear the test"); return
    end
    if not probe.detached then
        if probe.enabled and not selector_layout_state(current) then
            info("layout select a native destination first, then remove; restart if unable")
            return
        end
        local ok, result = pcall(probe.api.Detach, probe.widget)
        if not ok or result == false then
            info("layout detach failed; restart the game"); return
        end
        probe.detached = true
    end
    local ok, result = pcall(probe.api.Destroy, probe.widget)
    if not ok or result == false then
        info("layout destroy failed; restart the game"); return
    end
    attached_probe = nil
    local refreshed, refresh_result = pcall(probe.api.Refresh, current)
    info("layout removed refresh=" .. ((refreshed and refresh_result ~= false) and "returned" or "failed"))
    info("layout native selection=" .. (selector_layout_state(current) == probe.selection and "unchanged" or "changed-or-unavailable"))
end

-- Historical VO documentation lists GetAttributes and stationtoggle.
-- Inspect only attribute names on the known native toggle or our own
-- factory-created widget. Do not dump an attribute value or any UI text.
local function inspect_toggle_attrs(api, widget, label)
    if not api.GetAttributes then return end
    local kind, result = read(function() return api.GetAttributes(widget) end)
    if kind == "table" then
        info("layout " .. label .. " attribute keys " .. keys(result))
    elseif kind == "string" then
        local found, seen, count = {}, {}, 0
        for name in string.gmatch(string.sub(result, 1, 8192), "([%a_][%w_]*)%s*=") do
            if #name <= 48 and not seen[name] then
                seen[name] = true
                found[#found + 1] = name
                count = count + 1
                if count >= 48 then break end
            end
        end
        table.sort(found)
        info("layout " .. label .. " attribute names " .. table.concat(found, " "))
    else
        info("layout " .. label .. " GetAttributes=" .. kind)
    end
end

-- Phase 11: the live GetAttributes scan revealed IMCHECK and
-- IMCHECKINACTIVE. Borrow their existing resource references only
-- when all five native destination toggles agree on a nonempty string.
local checked_image_fields = {"imcheck", "imcheckinactive"}
local function native_checked_images(row)
    local attrs = {}
    for _, field in ipairs(checked_image_fields) do
        local shared
        local valid = true
        for i = 1, 5 do
            local kind, value = read(function() return row[i][field] end)
            if kind ~= "string" or #value == 0 or #value > 1024
                    or (shared and shared ~= value) then
                valid = false
                break
            end
            shared = value
        end
        if valid then attrs[field] = shared end
        info("layout checked image " .. field .. "=" .. (valid and "shared" or "unverified"))
    end
    if attrs.imcheck then return attrs end
end

local function append_selector_probe(which, enabled, styled, factory, solid)
    if which ~= "pda" and which ~= "station" then
        info("/chatprobe layout pda|station [select|styled|factory|solid] | status | remove"); return
    end
    if attached_probe then info("layout remove the existing test first"); return end
    local api = {}
    for _, name in ipairs({"GetType", "toggle", "Append", "Detach", "Destroy", "Refresh", "Map", "stationtoggle", "GetAttributes"}) do
        local kind, value = read(function() return iup[name] end)
        info("layout iup." .. name .. "=" .. kind)
        if kind == "function" then api[name] = value end
    end
    for _, name in ipairs({"GetType", "toggle", "Append", "Detach", "Destroy", "Refresh"}) do
        if not api[name] then info("layout required API unavailable: " .. name); return end
    end
    local row = handle(function() return selector_roots[which]()[1][1][1][1] end)
    local radio = handle(function() return selector_roots[which]()[1][1][1] end)
    if not row or not radio then info("layout native selector unavailable"); return end
    local _, rowclass = read(function() return api.GetType(row) end)
    local _, radioclass = read(function() return api.GetType(radio) end)
    if rowclass ~= "hbox" or radioclass ~= "radio"
            or handle(function() return row[6] end) then
        info("layout unexpected selector structure; no changes made"); return
    end
    local selection = selector_layout_state(row)
    if not selection then info("layout native selection not recognized; no changes made"); return end
    if factory then
        local native = handle(function() return row[2] end)
        if native then inspect_toggle_attrs(api, native, "native") end
        if not api.stationtoggle then
            info("layout stationtoggle factory unavailable; no append"); return
        end
    end
    local checked_images
    if solid then
        checked_images = native_checked_images(row)
        if not checked_images then info("layout native checked image unverified; no append"); return end
    end
    local style
    if styled then
        style = native_toggle_style(row)
        if not style then info("layout native image style not verified; no append"); return end
    end
    local widget = handle(function()
        local attrs = {title = "Probe", active = enabled and "YES" or "NO", value = "OFF"}
        if style then
            for _, field in ipairs(borrowed_style_fields) do
                attrs[field] = style.off[field]
            end
        end
        if checked_images then
            for _, field in ipairs(checked_image_fields) do
                attrs[field] = checked_images[field]
            end
        end
        if enabled and not factory then
            attrs.action = function(self, state)
                local probe = attached_probe
                if probe and probe.enabled and rawequal(self, probe.widget) then
                    info("layout test action argument=" .. toggle_state(state))
                    local _, actual = read(function() return probe.widget.value end)
                    sync_probe_style(probe, toggle_state(actual))
                    selector_status(probe, "callback")
                end
            end
        end
        if factory then return api.stationtoggle(attrs) end
        return api.toggle(attrs)
    end)
    if not widget then info("layout toggle construction failed"); return end
    local _, class = read(function() return api.GetType(widget) end)
    if class ~= "toggle" then
        pcall(api.Destroy, widget)
        info("layout factory returned unexpected widget class; no append"); return
    end
    if checked_images then
        for _, field in ipairs(checked_image_fields) do
            local wanted = checked_images[field]
            if wanted then
                local _, actual = read(function() return widget[field] end)
                if actual ~= wanted then
                    -- The factory may have supplied its own default.
                    -- Only touch the new detached, plugin-owned toggle.
                    pcall(function() widget[field] = wanted end)
                    local _, after = read(function() return widget[field] end)
                    actual = after
                end
                info("layout own checked image " .. field .. "="
                    .. (actual == wanted and "matches" or "does-not-match"))
                if field == "imcheck" and actual ~= wanted then
                    pcall(api.Destroy, widget)
                    info("layout native checked image not applied; no append"); return
                end
            end
        end
    end
    if factory then
        local action_kind = read(function() return widget.action end)
        info("layout stationtoggle action=" .. action_kind)
        inspect_toggle_attrs(api, widget, "factory")
    end
    local _, active = read(function() return widget.active end)
    local _, value = read(function() return widget.value end)
    if toggle_state(active) ~= (enabled and "on" or "off") or toggle_state(value) ~= "off" then
        pcall(api.Destroy, widget)
        info("layout test toggle has unexpected state; no append"); return
    end
    attached_probe = {root = which, row = row, widget = widget, api = api,
        selection = selection, enabled = enabled, style = style, factory = factory}
    local ok, result = pcall(api.Append, row, widget)
    info("layout append=" .. (ok and type(result) or "failed"))
    if not ok or result == false then
        info("layout append not confirmed; use /chatprobe layout remove or restart"); return
    end
    -- VO's IUP implementation may not expose standard IupMap. Do not
    -- manufacture a mapping operation or use a privileged fallback.
    local appended = rawequal(result, row)
        or rawequal(handle(function() return row[6] end), widget)
    if api.Map and appended then
        local mapped, map_result = pcall(api.Map, widget)
        info("layout map=" .. (mapped and type(map_result) or "failed"))
    elseif api.Map then info("layout map skipped; attachment not independently confirmed")
    else info("layout map unavailable; testing append/refresh only") end
    local refreshed, refresh_result = pcall(api.Refresh, row)
    info("layout refresh=" .. ((refreshed and refresh_result ~= false) and "returned" or "failed"))
    local selected = selector_layout_state(row)
    info("layout native selection=" .. (selected == selection and "unchanged" or "changed-or-unavailable"))
    if selected ~= selection then
        info("layout removing test because native selection changed")
        remove_selector_probe()
        return
    end
    -- Numeric indexing may not reflect dynamic appends. This is diagnostic
    -- only; the player must visually confirm the control is displayed.
    local sixth = handle(function() return row[6] end)
    info("layout sixth child=" .. (sixth and rawequal(sixth, widget) and "test-toggle" or "not-confirmed"))
    if enabled then
        selector_style(attached_probe)
        selector_status(attached_probe, "initial")
        if factory then
            info("layout factory callback untouched; use layout status to observe selection")
        end
        info("layout click Probe once, do not type/send chat, reselect a different native channel and remove")
    else info("layout look for disabled Probe; remove it before leaving this screen") end
end

-- Phase 12: inspect route-related metadata of the existing native
-- station/PDA editor. No editor value, native callback invocation,
-- event synthesis, or chat submission. Compare across manual scans.
local routing_history = {}
local route_names = {
    sector = true, channel = true, group = true, guild = true,
    system = true, station = true, mission = true, user = true,
    private = true, public = true, alliance = true,
    chat_msg_sector = true, chat_msg_channel = true, chat_msg_group = true,
    chat_msg_guild = true, chat_msg_system = true, chat_msg_station = true,
}
local routing_fields = {
    "action", "k_any", "keypress_cb", "enter_cb", "action_cb",
    "valuechanged_cb", "getfocus_cb", "killfocus_cb",
    "send", "sendchat", "setchannel", "setmode", "setdestination",
    "set_chat_type", "set_chat_mode", "set_chat_destination",
    "chat_type", "chatmode", "chat_mode", "chattype", "chat_type_id",
    "chatdest", "chat_destination", "chatdestination", "destination",
    "dst", "dsttype", "mode", "channel", "current_channel", "currentchannel",
    "selectedchannel", "selected_channel", "send_cb", "submit_cb",
}

local function inspect_routing(which)
    if which ~= "pda" and which ~= "station" then
        info("/chatprobe routing pda|station"); return
    end
    if attached_probe then
        info("routing remove layout test or restart first"); return
    end
    local getroot = selector_roots[which]
    local entry = handle(function() return getroot()[2][2] end)
    local row = handle(function() return getroot()[1][1][1][1] end)
    if not entry or not row then info("routing native structure unavailable"); return end
    local selected = selector_layout_state(row)
    info("routing begin root=" .. which .. " native=" .. (selected or "unknown"))
    local _, container = read(function() return entry.chatcontainer end)
    local ck = type(container)
    info("routing editor=" .. type(entry) .. " chatcontainer=" .. ck)
    if ck == "table" then
        info("routing chatcontainer keys " .. keys(container))
    end
    local previous = routing_history[which]
    local current = {}
    local function inspect(label, object)
        if not object then return end
        for _, field in ipairs(routing_fields) do
            local kind, value = read(function() return object[field] end)
            if kind ~= "nil" and kind ~= "unavailable" then
                local id = label .. "." .. field
                local line = "routing " .. id .. "=" .. kind
                -- Compare functions and numeric/boolean metadata in memory.
                -- Never retain arbitrary strings or print numeric IDs.
                if kind == "function" or kind == "number" or kind == "boolean" then
                    current[id] = value
                    if previous and previous[id] ~= nil then
                        line = line .. " change=" .. (rawequal(value, previous[id]) and "same" or "different")
                    end
                elseif kind == "string" then
                    local normalized = string.lower(value)
                    if route_names[normalized] then
                        line = line .. " route=" .. normalized
                        current[id] = normalized
                        if previous and previous[id] ~= nil then
                            line = line .. " change=" .. (normalized == previous[id] and "same" or "different")
                        end
                    else
                        line = line .. " value=redacted"
                    end
                end
                info(line)
            end
        end
    end
    inspect("entry", entry)
    if ck == "table" or ck == "userdata" then inspect("container", container) end
    -- Check other exposed editor handles without holding game widgets
    -- beyond this synchronous command.
    local general = handle(function() return GeneralChatPanel.chatentry end)
    local hud = handle(function() return HUD.chatcontainer.chatentry end)
    local other = handle(function()
        if which == "pda" then return StationChatArea[2][2] end
        return PDAChatArea[2][2]
    end)
    info("routing editor same general=" .. same(entry, general)
        .. " hud=" .. same(entry, hud) .. " other=" .. same(entry, other))
    local _, own_action = read(function() return entry.action end)
    local _, other_action = read(function() return other.action end)
    info("routing editor action same other=" .. same(own_action, other_action))
    routing_history[which] = current
    info("routing end root=" .. which)
end

-- Phase 14: explicitly opt in to a bounded, pass-through observer
-- on the current station/PDA editor. This is not a routing override.
-- The original callback receives the original arguments and return
-- values; only a fixed locally registered slash-command fixture is
-- recognized. The user must not enter real chat while recording.
local input_probe
local INPUT_FIXTURE = "/chatprobe input_fixture"
local ROUTE_FIXTURE = "chatprobe local test"
local function is_input_fixture(value)
    return value == INPUT_FIXTURE or value == string.sub(INPUT_FIXTURE, 2)
end

-- Phase 16: IUP may restore the pre-Enter text after ACTION returns
-- IGNORE. Clear the fixed fixture outside that callback instead.
local function route_selection(probe)
    if current_selector_probe() ~= probe.layout then return false, false end
    local _, value = read(function() return probe.layout.widget.value end)
    local state = toggle_state(value)
    local selection = selector_layout_state(probe.layout.row, true)
    return state == "off" and selection ~= nil and selection ~= "none",
        state == "on" and selection == "none"
end

local function cancel_route_clear(probe)
    local timer = probe.clear_timer
    if not timer then return end
    probe.clear_timer = nil
    pcall(function() timer:Kill() end)
end

local function defer_route_clear(probe)
    cancel_route_clear(probe)
    local ok, timer = pcall(function() return Timer() end)
    if not ok or not timer then info("route deferred clear timer unavailable"); return end
    probe.clear_timer = timer
    local armed, result = pcall(function()
        return timer:SetTimeout(120, function()
            if input_probe ~= probe or probe.expired or probe.clear_timer ~= timer then return end
            probe.clear_timer = nil
            local current = handle(function() return GeneralChatPanel.chatentry end)
            local _, action = read(function() return probe.entry.action end)
            local selection_ok, _, custom = pcall(route_selection, probe)
            if not rawequal(current, probe.entry) or not rawequal(action, probe.wrapper)
                    or not selection_ok or not custom then
                info("route deferred clear skipped: editor or destination changed"); return
            end
            local _, value = read(function() return current.value end)
            if value == "" then
                probe.cleared = probe.cleared + 1
                info("route deferred clear already empty"); return
            end
            if value ~= ROUTE_FIXTURE then
                info("route deferred clear skipped: fixture changed"); return
            end
            probe.clearing = true
            pcall(function() current.value = "" end)
            probe.clearing = false
            local _, after = read(function() return current.value end)
            if after == "" then probe.cleared = probe.cleared + 1 end
            info("route deferred clear readback=" .. (after == "" and "empty" or "not-empty"))
        end)
    end)
    if not armed or result == false then
        cancel_route_clear(probe)
        info("route deferred clear timer unavailable")
    end
end

local function finish_input_probe(reason)
    local probe = input_probe
    if not probe then info("input no active test"); return end
    -- A radio test must never leave its custom destination selected
    -- with the native sender restored. Keep blocking custom Enter
    -- until the user selects a real native destination and removes it.
    if reason == "timeout" then probe.expired = true end
    cancel_route_clear(probe)
    if probe.layout and attached_probe == probe.layout then
        local current = current_selector_probe()
        local selected
        if current then
            local kind, value = read(function() return current.widget.value end)
            if kind ~= "unavailable" then selected = value end
        end
        if not current or toggle_state(selected) ~= "off"
                or not selector_layout_state(probe.layout.row) then
            info("route select an original native destination before stopping; restart if unable")
            return
        end
        remove_selector_probe()
        if attached_probe then
            info("route cleanup not confirmed; keep the wrapper and restart the game")
            return
        end
    end
    input_probe = nil -- a leftover wrapper, if any, remains a pass-through
    if probe.timer then pcall(function() probe.timer:Kill() end) end
    for _, event in ipairs(probe.events) do
        pcall(UnregisterEvent, probe.observer, event)
    end
    local current = handle(function() return selector_roots[probe.root]()[2][2] end)
    local restored = false
    if current and rawequal(current, probe.entry) then
        local _, action = read(function() return current.action end)
        if rawequal(action, probe.wrapper) then
            pcall(function() current.action = probe.original end)
            local _, after = read(function() return current.action end)
            restored = rawequal(after, probe.original)
        elseif rawequal(action, probe.original) then restored = true
        end
    end
    info("input finished reason=" .. reason .. " restored=" .. (restored and "yes" or "not-confirmed"))
    if not restored then info("input restart the game; no other callback was overwritten") end
    if probe.route_mode then
        info("route summary captured=" .. probe.captured .. " cleared=" .. probe.cleared
            .. " blocked=" .. probe.blocked .. " native-enter=" .. probe.native_enters
            .. " local-command=" .. (probe.local_fixture and "received" or "not-seen"))
    end
    info("input trace calls=" .. probe.calls .. " dropped=" .. probe.dropped
        .. " local-fixture=" .. (probe.local_fixture and "received" or "not-seen"))
    for i, line in ipairs(probe.lines) do info("input " .. i .. " " .. line) end
end

local function start_input_probe(which, route_mode)
    if which ~= "pda" and which ~= "station" then
        info("/chatprobe input station|pda|stop"); return
    end
    if input_probe or attached_probe or running then
        info("input stop other tests first"); return
    end
    local entry = handle(function() return selector_roots[which]()[2][2] end)
    local general = handle(function() return GeneralChatPanel.chatentry end)
    if not entry or not general or not rawequal(entry, general) then
        info("input expected active native editor unavailable"); return
    end
    local _, class = read(function() return iup.GetType(entry) end)
    local kind, original = read(function() return entry.action end)
    if class ~= "text" or kind ~= "function" then
        info("input unexpected native editor or action"); return
    end
    local _, enter_key = read(function() return iup.K_CR end)
    local _, escape_key = read(function() return iup.K_ESC end)
    local _, ignore = read(function() return iup.IGNORE end)
    local _, default = read(function() return iup.DEFAULT end)
    if route_mode and (type(ignore) ~= "number" or type(default) ~= "number") then
        info("route IUP callback return constants unavailable; no changes made"); return
    end
    local probe = {root = which, entry = entry, original = original,
        lines = {}, calls = 0, dropped = 0, events = {}, observer = {},
        route_mode = route_mode, captured = 0, cleared = 0, blocked = 0, native_enters = 0}
    probe.wrapper = function(self, ...)
        if input_probe == probe and probe.route_mode and probe.layout
                and not rawequal(self, probe.entry) then return ignore end
        if input_probe == probe and rawequal(self, probe.entry) then
            if probe.route_mode and probe.layout then
                local key, after = ...
                if probe.clearing then return ignore end
                -- Never clear a draft after a further keyboard edit.
                cancel_route_clear(probe)
                local is_enter = type(key) == "number" and (key == enter_key or key == 13)
                -- No native action callback at all for a custom or
                -- uncertain selection, including non-Enter keys.
                local ok, native, custom = pcall(route_selection, probe)
                if not ok or not native then
                    if not is_enter then return ok and custom and default or ignore end
                    local _, value = read(function() return self.value end)
                    if ok and custom and not probe.expired
                            and after == ROUTE_FIXTURE and value == ROUTE_FIXTURE then
                        probe.captured = probe.captured + 1
                        defer_route_clear(probe)
                    else
                        probe.blocked = probe.blocked + 1
                    end
                    return ignore
                end
                if is_enter then probe.native_enters = probe.native_enters + 1 end
            end
            -- Diagnostics must never change the normal callback behavior,
            -- even if the inspection itself encounters an error.
            pcall(function(...)
                probe.calls = probe.calls + 1
                if #probe.lines >= 80 then probe.dropped = probe.dropped + 1; return end
                local argc, shape, matches = select("#", ...), {}, {}
                local first = (...)
                local key = "other"
                if type(first) == "number" then
                    if first == enter_key or first == 13 then key = "return"
                    elseif first == escape_key or first == 27 then key = "escape" end
                end
                for i = 1, math.min(argc, 6) do
                    local arg = select(i, ...)
                    shape[i] = type(arg)
                    if is_input_fixture(arg) then matches[#matches + 1] = tostring(i) end
                end
                local line = "argc=" .. argc .. " types=" .. table.concat(shape, ",")
                    .. " key=" .. key
                    .. " fixture-args=" .. (#matches > 0 and table.concat(matches, ",") or "none")
                -- The explicit test is restricted to this local command.
                -- Compare the editor value only at the candidate Enter
                -- callback; do not record its raw value or arbitrary text.
                if key == "return" then
                    local vk, value = read(function() return self.value end)
                    line = line .. " editor-fixture=" .. (vk == "string"
                        and (is_input_fixture(value) and "match" or "not-matched") or vk)
                end
                probe.lines[#probe.lines + 1] = line
            end, ...)
        end
        return original(self, ...)
    end
    function probe.observer:OnEvent(event)
        if input_probe == probe then finish_input_probe(event) end
    end
    input_probe = probe
    for _, event in ipairs({"PLAYER_LOGGED_OUT", "UNLOAD_INTERFACE"}) do
        local ok, result = pcall(RegisterEvent, probe.observer, event)
        if not ok or result == false then
            finish_input_probe("lifecycle-unavailable"); return
        end
        probe.events[#probe.events + 1] = event
    end
    local ok, timer = pcall(function() return Timer() end)
    if not ok or not timer then finish_input_probe("timer-unavailable"); return end
    probe.timer = timer
    local armed, result = pcall(function()
        return timer:SetTimeout(60000, function()
            if input_probe == probe then probe.timer = nil; finish_input_probe("timeout") end
        end)
    end)
    if not armed or result == false then finish_input_probe("timer-unavailable"); return end
    local assigned = pcall(function() entry.action = probe.wrapper end)
    local _, actual = read(function() return entry.action end)
    if not assigned or not rawequal(actual, probe.wrapper) then
        finish_input_probe("assignment-not-confirmed"); return
    end
    if route_mode then
        -- Only attach our native-looking selector once the station input
        -- wrapper is installed and can consume custom submissions.
        append_selector_probe(which, true, false, true, true)
        probe.layout = attached_probe
        if not probe.layout then finish_input_probe("layout-unavailable"); return end
        info("route test ready; select Probe, type chatprobe local test, press Enter and wait one second")
        info("route reselect an original destination and use /chatprobe route stop")
        info("route no network send; custom Enter blocked after timeout until cleanup")
    else
        info("input pass-through installed; expires in 60 seconds")
        info("input type /chatprobe input_fixture in the native chat box; no real chat")
        info("input then run /chatprobe input stop from the game console")
    end
end

RegisterUserCommand("chatprobe", function(_, args)
    local command = args and args[1]
    if command == "scan" then scan()
    elseif command == "widgets" then inspect_widgets()
    elseif command == "commands" then commands(); binding_metadata()
    elseif command == "selector" then inspect_selector(args and args[2])
    elseif command == "routing" then inspect_routing(args and args[2])
    elseif command == "input" then
        if args and args[2] == "stop" then finish_input_probe("manual")
        else start_input_probe(args and args[2]) end
    elseif command == "route" then
        if args and args[2] == "stop" then finish_input_probe("manual")
        else start_input_probe(args and args[2], true) end
    elseif command == "input_fixture" then
        if input_probe then input_probe.local_fixture = true end
    elseif command == "layout" then
        if input_probe then info("input stop the input test first"); return end
        if args and args[2] == "remove" then remove_selector_probe()
        elseif args and args[2] == "status" then
            local probe = current_selector_probe()
            if probe then selector_status(probe, "status"); selector_style(probe)
            else info("layout no current probe") end
        elseif args and args[3] and args[3] ~= "select" and args[3] ~= "styled" and args[3] ~= "factory" and args[3] ~= "solid" then
            info("/chatprobe layout pda|station [select|styled|factory|solid] | status | remove")
        else append_selector_probe(args and args[2],
            args and (args[3] == "select" or args[3] == "styled" or args[3] == "factory" or args[3] == "solid"),
            args and args[3] == "styled", args and (args[3] == "factory" or args[3] == "solid"),
            args and args[3] == "solid") end
    elseif command == "start" then
        if input_probe then info("input stop the input test first") else start() end
    elseif command == "open" then open_direct()
    elseif command == "stop" then
        if input_probe then finish_input_probe("manual") else stop(); report() end
    elseif command == "report" then report()
    else info("/chatprobe scan | widgets | commands | selector [root] | routing [pda|station] | input [pda|station|stop] | route [pda|station|stop] | layout [root|status|remove] [select|styled|factory|solid] | start | open | stop | report") end
end)
info("loaded (phase 15); /chatprobe for help")
