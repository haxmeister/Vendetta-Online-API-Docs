-- Run with texlua t/mock-target-probe.lua from the research repo root.
local path = "plugin/TargetProbe/main.lua"
local lines, command, factory_calls = {}, nil, 0
local function widget(kind, title, ...)
    local w = {...}
    w.kind, w.title, w.visible, w.rastersize = kind, title, "YES", "100x20"
    for _, child in ipairs(w) do child.parent = w end
    return w
end
local health = widget("label", "90%")
local parent = widget("hbox", nil, health, widget("label", "Private Pilot"))
local pda = widget("vbox", nil, widget("label", "Private Pilot"))
local function install(env)
    env.print = function(s) lines[#lines + 1] = s end
    env.RegisterUserCommand = function(name, fn)
        assert(name == "targetprobe")
        command = fn
    end
    -- A factory is visible, but the probe must never call it.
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
local env = {
    PDATargetInfo = pda, target_health_percentages = health,
    HUD = {target_panel = parent, unrelated = "PRIVATE"},
    GetTargetInfo = function() return "Private Pilot", 0.9, 300, 1, nil, "Ship", nil end,
    iup = {
        GetType = function(w) return w.kind end,
        GetParent = function(w) return w.parent end,
        GetChildCount = function(w) return #w end,
        GetChild = function(w, i) return w[i+1] end,
    },
}
install(env)
command()
local out = output()
assert(out:find("GetTargetInfo: 7 returns", 1, true))
assert(out:find("health.parent[1]: same widget as health", 1, true))
assert(out:find("health.parent[2]: label", 1, true))
assert(out:find("target-match", 1, true))
assert(out:find("pda[1]: label", 1, true))
assert(out:find("HUD.target_panel: table", 1, true))
assert(out:find("END snapshot", 1, true))
assert(not out:find("Private Pilot", 1, true))
assert(not out:find("PRIVATE", 1, true))
assert(parent[1] == health and health.title == "90%")
assert(factory_calls == 0)
assert(not out:find("unexpected read error", 1, true))

-- Missing/blocked globals and a targetless getter: no crash.
lines, command = {}, nil
install({GetTargetInfo = function() end})
command()
out = output()
assert(out:find("PDATargetInfo: unavailable", 1, true))
assert(out:find("GetTargetInfo: 0 returns", 1, true))
assert(out:find("END snapshot; 0 widgets", 1, true))
assert(not out:find("unexpected read error", 1, true))
assert(factory_calls == 0)
print("TargetProbe mock tests: PASS")
