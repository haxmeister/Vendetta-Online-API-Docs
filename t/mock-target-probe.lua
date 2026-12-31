-- Run with texlua t/mock-target-probe.lua from the repo root.
-- Mock the native userdata handles and strict missing-global reads.
local path = "plugin/TargetProbe/main.lua"
local lines, command, handles, attrs = {}, nil, {}, {}
local factory_calls, invalid_calls = 0, 0

local function widget(kind, title, ...)
    local data = {...}
    data.kind, data.title, data.visible, data.rastersize = kind, title, "YES", "100x20"
    -- Use real userdata so a plain table can never pass the type guard.
    local w = assert(io.tmpfile())
    local original = debug.getmetatable(w)
    handles[#handles + 1] = {w, original}
    attrs[w] = data
    debug.setmetatable(w, {__index = data})
    for _, child in ipairs(data) do attrs[child].parent = w end
    return w
end

local function native(w)
    if type(w) ~= "userdata" or not attrs[w] then
        invalid_calls = invalid_calls + 1
        error("iup handle expected")
    end
    return attrs[w]
end

local function install(env)
    env.print = function(s) lines[#lines + 1] = s end
    env.RegisterUserCommand = function(name, fn)
        assert(name == "targetprobe")
        command = fn
    end
    env.CreateTargetInfo = function() factory_calls = factory_calls + 1; error("factory called") end
    setmetatable(env, {__index = function(_, name)
        if _G[name] ~= nil then return _G[name] end
        error("unavailable global: " .. name)
    end})
    local chunk
    if _VERSION == "Lua 5.1" then
        chunk = assert(loadfile(path)); setfenv(chunk, env)
    else
        chunk = assert(loadfile(path, "t", env))
    end
    chunk()
    assert(#lines == 1 and command, "no inspection before command")
end
local function output() return table.concat(lines, "\n") end

local name = widget("label", "Private Pilot")
local ship = widget("label", "Private Ship")
local name_row = widget("hbox", nil, name)
local panel = widget("vbox", nil, name_row, ship)
local outer = widget("zbox", nil, panel)
local pda = widget("vbox", nil, widget("label", "Private Pilot"))
local env = {
    PDATargetInfo = pda,
    HUD = {targetname = name, targetshiptype = ship,
        targetnation = {}, targetframes = {panel}},
    GetTargetInfo = function() return "Private Pilot", 0.9, 300, 1, nil, "Ship", nil end,
    iup = {
        GetType = function(w) return native(w).kind end,
        GetParent = function(w) return native(w).parent end,
    },
}
install(env)
command()
local out = output()
assert(out:find("GetTargetInfo: 7 returns", 1, true))
assert(out:find("HUD.targetname: #1(label) -> #2(hbox) -> #3(vbox) -> #4(zbox)", 1, true))
assert(out:find("HUD.targetshiptype: #5(label) -> #3(vbox) -> #4(zbox)", 1, true))
assert(out:find("#3(vbox) children: [1]=#2(hbox) [2]=#5(label)", 1, true))
assert(out:find("HUD.targetnation: no verified handle (table)", 1, true))
assert(out:find("HUD.targetframes: table", 1, true))
assert(out:find("target-match", 1, true))
assert(out:find("END layout snapshot", 1, true))
assert(not out:find("Private Pilot", 1, true))
assert(not out:find("Private Ship", 1, true))
assert(not out:find("unexpected read error", 1, true))
assert(panel[1] == name_row and name.title == "Private Pilot" and outer[1] == panel)
assert(factory_calls == 0 and invalid_calls == 0)

-- Missing/blocked globals and a targetless getter: no crash.
lines, command = {}, nil
install({GetTargetInfo = function() end})
command()
out = output()
assert(out:find("GetTargetInfo: 0 returns", 1, true))
assert(out:find("END layout snapshot; missing read API", 1, true))
assert(not out:find("unexpected read error", 1, true))
assert(factory_calls == 0 and invalid_calls == 0)

for _, saved in ipairs(handles) do
    debug.setmetatable(saved[1], saved[2])
    saved[1]:close()
end
print("TargetProbe mock tests: PASS")
