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
    debug.setmetatable(w, {__index = data, __newindex = data})
    for _, child in ipairs(data) do attrs[child].parent = w end
    return w
end

local function native(w)
    if type(w) ~= "userdata" or not attrs[w] or attrs[w].destroyed then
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

-- Exact native layout captured by the second live probe.
local function visual_environment()
    local name = widget("label", "Private Pilot")
    local health = widget("progressbar", "Health")
    local distance = widget("label", "100m")
    local ping = widget("label", "Ping")
    local nation = widget("label", "Nation")
    local ship = widget("label", "Ship")
    attrs[name].font, attrs[ship].font = 15.542857142857, 15.542857142857
    local rows = {
        widget("hbox", nil, widget("label", "Name:"), name),
        widget("hbox", nil, widget("label", "Health:"), widget("zbox", nil, health)),
        widget("hbox", nil, widget("label", "Distance:"), distance, ping),
        widget("hbox", nil, widget("label", "Nation:"), nation),
        widget("hbox", nil, widget("label", "Ship:"), ship),
    }
    local panel = widget("vbox", nil, (table.unpack or unpack)(rows))
    local frame = widget("frame", nil, panel)
    attrs[frame].rastersize = "256x88"
    local changes = {}
    local function changed(name) changes[#changes + 1] = name end
    local api = {
        GetType = function(w) return native(w).kind end,
        GetParent = function(w) return native(w).parent end,
        label = function(opts)
            changed("label")
            local w = widget("label", opts.title)
            attrs[w].expand, attrs[w].fgcolor, attrs[w].font = opts.expand, opts.fgcolor, opts.font
            return w
        end,
        vbox = function(opts)
            changed("vbox")
            local w = widget("vbox", nil, (table.unpack or unpack)(opts))
            attrs[w].gap, attrs[w].margin, attrs[w].bgcolor = opts.gap, opts.margin, opts.bgcolor
            return w
        end,
        hbox = function(opts)
            changed("hbox")
            local w = widget("hbox", nil, (table.unpack or unpack)(opts))
            attrs[w].gap, attrs[w].homogeneous, attrs[w].normalizesize =
                opts.gap, opts.homogeneous, opts.normalizesize
            return w
        end,
        frame = function(opts)
            changed("frame")
            local w = widget("frame", nil, (table.unpack or unpack)(opts))
            attrs[w].bgcolor, attrs[w].border = opts.bgcolor, opts.border
            return w
        end,
        button = function(opts)
            changed("button")
            local w = widget("button", opts.title)
            attrs[w].font, attrs[w].action, attrs[w].expand = opts.font, opts.action, opts.expand
            return w
        end,
        Append = function(parent, child)
            changed("append")
            local p, c = native(parent), native(child)
            assert(not c.parent)
            p[#p + 1], c.parent = child, parent
            return parent
        end,
        Map = function(w) native(w); changed("map"); return 0 end,
        Refresh = function(w) native(w); changed("refresh") end,
        Detach = function(w)
            changed("detach")
            local c = native(w)
            local p = native(c.parent)
            for i, child in ipairs(p) do
                if child == w then table.remove(p, i); break end
            end
            c.parent = nil
        end,
        Destroy = function(w)
            changed("destroy")
            local c = native(w)
            assert(not c.parent, "must detach before destroying")
            local function destroy_tree(data)
                for _, child in ipairs(data) do destroy_tree(native(child)) end
                data.destroyed = true
            end
            destroy_tree(c)
        end,
    }
    local env = {
        HUD = {targetname = name, targethealth = health, targetdistance = distance,
            targetpingstatus = ping, targetnation = nation, targetshiptype = ship},
        GetTargetInfo = function() return "Private Pilot" end,
        iup = api,
    }
    return env, panel, rows, frame, changes
end

local function run(action)
    command("targetprobe", {action})
end

local function check_rows(panel, rows)
    for i, row in ipairs(rows) do assert(panel[i] == row, "native row changed") end
end

lines, command = {}, nil
local env, panel, rows, frame, changes = visual_environment()
install(env)
assert(#changes == 0, "must not change UI on load")
run("snapshot")
assert(#changes == 0, "snapshot must be read-only")
run("add")
assert(table.concat(changes, ",") == "label,append,map,refresh")
local test_label = panel[6]
assert(test_label and test_label.title == "Skynet: Test label")
assert(test_label.font == env.HUD.targetshiptype.font)
assert(output():find("MATCH", 1, true))
assert(attrs[frame].rastersize == "256x88", "must not edit frame size")
check_rows(panel, rows)
run("add")
assert(panel[6] == test_label and #changes == 4, "no duplicate rows")
env.GetTargetInfo = function() end
run("remove")
assert(not panel[6] and attrs[test_label].destroyed)
assert(table.concat(changes, ",") == "label,append,map,refresh,detach,destroy,refresh")
assert(output():find("five native rows verified", 1, true))
check_rows(panel, rows)

-- Refuse to attach when an unexpected sixth row already exists.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
attrs[panel][6] = widget("label", "Existing plugin row")
install(env)
run("add")
assert(#changes == 0)
assert(output():find("nothing changed", 1, true))

-- A failed map must roll back the plugin-owned, verified row.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.iup.Map = function(w) native(w); changes[#changes + 1] = "map-fail"; return false end
install(env)
run("add")
assert(not panel[6])
assert(table.concat(changes, ",") == "label,append,map-fail,detach,destroy,refresh")
check_rows(panel, rows)

-- If the game replaces the HUD, never operate on the old handles.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
install(env)
run("add")
local replaced = visual_environment()
env.HUD = replaced.HUD
local count = #changes
run("remove")
assert(#changes == count and panel[6], "must not detach stale handles")
assert(output():find("no handles touched", 1, true))
assert(factory_calls == 0 and invalid_calls == 0)
assert(not output():find("unexpected error", 1, true))

-- Hide/show retains the owned widget and never changes native rows.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
install(env)
run("add")
test_label = panel[6]
run("hide")
assert(panel[6] == test_label and test_label.visible == "NO")
run("status")
assert(output():find("status: attached; index=owned; visible=NO", 1, true))
run("show")
assert(panel[6] == test_label and test_label.visible == "YES")
check_rows(panel, rows)
run("remove")
assert(panel[6] == nil)

-- Diagnose an apparent successful Detach that leaves the label attached.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.iup.Detach = function(w) native(w); changes[#changes + 1] = "detach-noop" end
install(env)
run("add")
test_label = panel[6]
run("remove")
assert(panel[6] == test_label and not attrs[test_label].destroyed)
run("status")
assert(output():find("detach=ok parent=panel sixth=owned", 1, true))
assert(output():find("status: attached", 1, true))
run("hide")
assert(test_label.visible == "NO")
check_rows(panel, rows)
assert(invalid_calls == 0)

-- A native Append may not update Lua's numeric constructor children.
-- Ownership still requires the native parent relationship, and the
-- original five native rows must remain unchanged.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
local extra
env.iup.Append = function(p, w)
    assert(p == panel and native(w).parent == nil)
    changes[#changes + 1] = "append-native"
    native(w).parent, extra = p, w
    return p
end
env.iup.Detach = function(w)
    assert(w == extra and native(w).parent == panel)
    changes[#changes + 1] = "detach-native"
    native(w).parent, extra = nil, nil
end
install(env)
run("add")
assert(extra and panel[6] == nil)
assert(table.concat(changes, ",") == "label,append-native,map,refresh")
run("status")
assert(output():find("status: attached; index=absent", 1, true))
local own = extra
run("hide")
assert(own.visible == "NO")
run("show")
assert(own.visible == "YES")
run("remove")
assert(extra == nil and attrs[own].destroyed)
assert(output():find("five native rows verified", 1, true))
check_rows(panel, rows)
assert(invalid_calls == 0)

-- Never treat a missing index alone as proof of attachment.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.iup.Append = function(p, w)
    changes[#changes + 1] = "append-noop"
    return p
end
install(env)
run("add")
assert(table.concat(changes, ",") == "label,append-noop,destroy")
assert(output():find("parent mismatch; index=absent", 1, true))
assert(not panel[6])
check_rows(panel, rows)
assert(invalid_calls == 0)

-- Typography is read-only: no size or font attributes are written.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
attrs[env.HUD.targetname].font = "Native HUD font"
attrs[env.HUD.targetshiptype].font = "18.731707317073"
attrs[env.HUD.targetshiptype].fontsize = "10"
install(env)
run("add")
test_label = panel[6]
assert(test_label.font == "18.731707317073")
local count = #changes
run("typography")
assert(#changes == count, "typography must not make native edit calls")
assert(output():find("HUD name: font=Native HUD font", 1, true))
assert(output():find("HUD ship: font=18.731707317073; face=nil; size=10", 1, true))
assert(output():find("Probe label: font=18.731707317073", 1, true))
assert(attrs[test_label].font == "18.731707317073")
check_rows(panel, rows)
run("remove")
assert(invalid_calls == 0)

-- Do not invent a font if the native reference is inaccessible.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
attrs[env.HUD.targetshiptype].font = nil
install(env)
run("add")
assert(#changes == 0 and panel[6] == nil)
assert(output():find("no verified numeric font", 1, true))

-- Amber wordmark variants use the same owned, native-font label path.
-- Both can be removed without changing the original five rows.
for _, variant in ipairs({{"brand", "◈ SKYNET"}, {"plain", "SKYNET"}}) do
    lines, command = {}, nil
    env, panel, rows, frame, changes = visual_environment()
    attrs[env.HUD.targetshiptype].font = "18.731707317073"
    install(env)
    run(variant[1])
    test_label = panel[6]
    assert(test_label and test_label.title == variant[2])
    assert(test_label.fgcolor == "255 180 85")
    assert(test_label.font == env.HUD.targetshiptype.font)
    assert(table.concat(changes, ",") == "label,append,map,refresh")
    check_rows(panel, rows)
    run("remove")
    assert(panel[6] == nil and attrs[test_label].destroyed)
    check_rows(panel, rows)
    assert(invalid_calls == 0)
end

-- One composite row: a blank native-font spacer and three colored labels.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
attrs[env.HUD.targetshiptype].font = "18.731707317073"
install(env)
run("layout")
local group = assert(panel[6])
assert(native(group).kind == "vbox")
local expected = {{" ", "195 213 220"}, {"SKYNET", "255 180 85"}, {"Standing: Ally", "116 222 134"},
    {"Warranty: 02:34:00", "195 213 220"}}
local children = {}
for i, item in ipairs(expected) do
    local w = assert(group[i])
    children[i] = w
    assert(w.title == item[1] and w.fgcolor == item[2])
    assert(w.font == env.HUD.targetshiptype.font)
    assert(native(w).parent == group)
end
assert(table.concat(changes,",") == "label,label,label,label,vbox,append,map,refresh")
assert(not panel[7] and not group[5])
check_rows(panel, rows)
run("layout")
assert(panel[6] == group and #changes == 8)
run("hide")
assert(group.visible == "NO")
run("show")
assert(group.visible == "YES")
run("typography")
assert(output():find("Probe row 4: font=18.731707317073", 1, true))
run("remove")
assert(not panel[6] and attrs[group].destroyed)
for _, w in ipairs(children) do assert(attrs[w].destroyed) end
check_rows(panel, rows)
assert(invalid_calls == 0)

-- Unavailable constructor: no native changes.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.iup.vbox = nil
install(env)
run("layout")
assert(#changes == 0 and not panel[6])
assert(output():find("vbox constructor unavailable", 1, true))

-- A constructor that doesn't parent the labels must never be appended.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.iup.vbox = function() return widget("vbox", nil) end
install(env)
run("layout")
assert(not panel[6])
assert(output():find("Group children not verified", 1, true))
check_rows(panel, rows)
assert(invalid_calls == 0)

-- Live VO may attach a group without exposing a new numeric index.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
local extra_group
env.iup.Append = function(p, w)
    assert(p == panel and native(w).parent == nil)
    changes[#changes+1] = "append-native"
    native(w).parent, extra_group = p, w
    return p
end
env.iup.Detach = function(w)
    assert(w == extra_group and native(w).parent == panel)
    changes[#changes+1] = "detach-native"
    native(w).parent, extra_group = nil, nil
end
install(env)
run("layout")
assert(extra_group and not panel[6])
local saved_group = extra_group
run("status")
assert(output():find("status: attached; index=absent", 1, true))
run("remove")
assert(not extra_group and attrs[saved_group].destroyed)
check_rows(panel, rows)
assert(invalid_calls == 0)

-- Mapping failure must remove the whole verified group.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.iup.Map = function(w)
    native(w)
    return 1
end
install(env)
run("layout")
assert(not panel[6])
assert(output():find("Map or refresh failed", 1, true))
assert(output():find("five native rows verified", 1, true))
check_rows(panel, rows)
assert(invalid_calls == 0)

-- K investigation: the discovered CharInfoMenu is a separate dialog.
-- Verify its tree with static native captions, no private target title,
-- no widget mutation, and a one-shot delayed capture.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
local k_label = widget("label", "Private Pilot")
local faction_heading = widget("label", "Faction Standings:")
local k_button = widget("button", "Close")
attrs[k_button].active = "YES"
local invoked = 0
attrs[k_button].action = function() invoked = invoked + 1 end
local k_column = widget("vbox", nil, faction_heading, widget("label", "Private standings"))
local k_dialog = widget("dialog", "Private Pilot", widget("vbox", nil,
    widget("hbox", nil, k_label, k_column), k_button))
local k_pda = widget("vbox", nil, widget("label", "Private Pilot"))
local pda_dialog = widget("dialog", nil, k_pda)
attrs[k_dialog].visible = "NO"
attrs[pda_dialog].visible = "NO"
local focused
env.PDATargetInfo = k_pda
env.CharInfoMenu = k_dialog
env._G = false
env.iup.GetFocus = function() return focused end
local timers, unload = {}, nil
env.RegisterEvent = function(obj, event)
    assert(event == "UNLOAD_INTERFACE")
    unload = function() obj:UNLOAD_INTERFACE() end
end
env.Timer = function()
    local t = {}
    function t:SetTimeout(ms, fn) self.ms, self.fn = ms, fn end
    function t:Kill() self.killed = true end
    timers[#timers+1] = t
    return t
end
install(env)
run("k")
assert(output():find("BEGIN K snapshot (immediate) v12", 1, true))
assert(output():find("CharInfoMenu=userdata", 1, true))
assert(output():find("PDATargetInfo=userdata", 1, true))
assert(output():find("CharInfoMenu #1(dialog) visible=NO", 1, true))
assert(output():find("CharInfoMenu and PDA root: different", 1, true))
assert(not output():find("Private Pilot", 1, true))
assert(#changes == 0 and invoked == 0 and invalid_calls == 0)
run("kafter")
assert(timers[1].ms == 6000 and output():find("Open K now", 1, true))
run("kafter")
assert(timers[1].killed and timers[2].ms == 6000)
local old_output = output()
timers[1].fn()
assert(output() == old_output, "stale timer must not capture")
attrs[k_dialog].visible = "YES"
focused = k_button
timers[2].fn()
out = output()
assert(out:find("BEGIN K snapshot (delayed) v12", 1, true))
assert(out:find("CharInfoMenu #1(dialog) visible=YES", 1, true))
assert(out:find("focus inside=yes", 1, true))
assert(out:find("CharInfo/1/1/2/1", 1, true))
assert(out:find("title=Faction Standings:", 1, true))
assert(out:find("title=Close active=YES action=function", 1, true))
assert(out:find("END K snapshot (delayed)", 1, true))
assert(not out:find("Private Pilot", 1, true) and not out:find("Private standings", 1, true))
assert(#changes == 0 and invoked == 0 and invalid_calls == 0)
old_output = output()
timers[2].fn()
assert(output() == old_output, "timer must be one-shot")
run("kafter")
assert(unload and timers[3])
unload()
assert(timers[3].killed)
attrs[k_dialog].destroyed = true
old_output = output()
timers[3].fn()
run("k")
assert(output() == old_output and invalid_calls == 0, "no inspection after unload")

-- Missing/invalid candidates and timers are benign. A plain table is
-- never passed to GetType; the known PDA is still inspectable.
lines, command = {}, nil
env, panel, rows, frame, changes = visual_environment()
env.PDATargetInfo = k_pda
env.CharInfoMenu = {}
install(env)
run("k")
assert(output():find("PDATargetInfo=userdata", 1, true))
assert(output():find("CharInfoMenu=table", 1, true))
assert(output():find("K CharInfoMenu: no verified native handle", 1, true))
assert(output():find("GetFocus=nil", 1, true))
run("kafter")
assert(output():find("K timer unavailable", 1, true))
assert(#changes == 0 and invoked == 0 and invalid_calls == 0)

-- K visual experiment: exact v12 indexed character-info hierarchy.
-- The owned label is appended to the outer right column, not its
-- dynamic faction list, and removed while the same dialog is open.
local function k_visual_environment()
    local e, _, _, _, changes = visual_environment()
    local stitle = widget("label", "Statistics:")
    local stats = widget("vbox", nil, stitle, widget("multiline", "Private stats"))
    local heading = widget("label", "Faction Standings:")
    attrs[heading].font = "18.731707317073"
    local factions = widget("vbox", nil, widget("hbox", nil, widget("label", "Faction")))
    local column = widget("vbox", nil, heading, factions)
    local split = widget("hbox", nil, stats, column)
    local details = widget("vbox", nil, split, widget("vbox", nil))
    local buttons1 = widget("hbox", nil, widget("button", "Give Money"),
        widget("button", "Message"), widget("button", "Ignore"),
        widget("button", "Group Invite"), widget("fill", nil))
    local buttons2 = widget("hbox", nil, widget("button", "Guild Invite"),
        widget("button", "Buddy Invite"), widget("button", "Duel Challenge"),
        widget("button", "Trade"), widget("fill", nil), widget("button", "Close"))
    local controls = widget("vbox", nil, buttons1, buttons2)
    local main = widget("vbox", nil, widget("vbox", nil), details, controls)
    local top = widget("vbox", nil, widget("frame", nil, widget("frame", nil, main)))
    local menu = widget("dialog", nil, top)
    attrs[menu].visible = "NO"
    e.CharInfoMenu = menu
    local timers = {}
    e.Timer = function()
        local t = {}
        function t:SetTimeout(ms, fn) self.ms, self.fn = ms, fn end
        function t:Kill() self.killed = true end
        timers[#timers+1] = t
        return t
    end
    return e, menu, column, heading, factions, controls, timers, changes
end

lines, command = {}, nil
local e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
install(e)
run("kadd")
assert(#changes == 0 and timers[1].ms == 6000)
attrs[menu].visible = "YES"
timers[1].fn()
local label = assert(column[3])
assert(label.title == "SKYNET - test" and label.font == heading.font
    and label.fgcolor == "255 180 85")
assert(column[1] == heading and column[2] == factions and not column[4])
assert(controls[1][1].title == "Give Money" and controls[2][6].title == "Close")
assert(table.concat(changes, ",") == "label,append,map,refresh")
assert(timers[2].ms == 20000)
timers[2].fn()
assert(not column[3] and attrs[label].destroyed)
assert(column[1] == heading and column[2] == factions)
assert(output():find("K test label removed", 1, true))
assert(invalid_calls == 0)

-- Closed window: no changes. Opening a verified window later works.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
install(e)
run("kadd")
timers[1].fn()
assert(#changes == 0 and not column[3])
assert(output():find("expected open character-info layout not verified", 1, true))
run("kadd")
attrs[menu].visible = "YES"
timers[2].fn()
label = assert(column[3])
attrs[menu].visible = "NO"
local count = #changes
timers[3].fn()
assert(column[3] == label and #changes == count)
assert(output():find("K remove refused", 1, true))
run("kremove")
attrs[menu].visible = "YES"
timers[4].fn()
assert(not column[3] and attrs[label].destroyed and invalid_calls == 0)

-- VO's live Append may not populate the new numeric slot.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
local attached_label
e.iup.Append = function(p, w)
    assert(p == column and not native(w).parent)
    native(w).parent, attached_label = p, w
    return p
end
e.iup.Detach = function(w)
    assert(w == attached_label and native(w).parent == column)
    native(w).parent, attached_label = nil, nil
end
install(e)
run("kadd")
attrs[menu].visible = "YES"
timers[1].fn()
assert(attached_label and not column[3])
local saved_label = attached_label
timers[2].fn()
assert(not attached_label and attrs[saved_label].destroyed)
assert(column[1] == heading and column[2] == factions and invalid_calls == 0)

-- No edit if the layout is unfamiliar, even if the headings look close.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
heading.title = "Other heading"
install(e)
run("kadd")
attrs[menu].visible = "YES"
timers[1].fn()
assert(#changes == 0 and not column[3] and invalid_calls == 0)

-- Mapping failure rolls back the K test without changing native rows.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.Map = function(w) native(w); return 1 end
install(e)
run("kadd")
attrs[menu].visible = "YES"
timers[1].fn()
assert(not column[3] and column[1] == heading and column[2] == factions)
assert(output():find("K map/refresh failed", 1, true))
assert(output():find("K test label removed", 1, true))
assert(invalid_calls == 0)

-- The K heading may use an inherited default or a named font rather
-- than the HUD's numeric font. Never invent a size for the former.
for _, variant in ipairs({{false, false}, {"Play-Bold", true}, {0, false}}) do
    lines, command = {}, nil
    e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
    attrs[heading].font = variant[1] ~= false and variant[1] or nil
    install(e)
    run("kadd")
    attrs[menu].visible = "YES"
    timers[1].fn()
    label = assert(column[3])
    if variant[2] then
        assert(label.font == variant[1] and output():find("copy explicit", 1, true))
    else
        assert(label.font == nil and output():find("inherit default", 1, true))
    end
    timers[2].fn()
    assert(not column[3] and attrs[label].destroyed and invalid_calls == 0)
end

-- Full K panel: default native fonts, two-button rows, pure test
-- callbacks, whole owned tree teardown and native controls untouched.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
attrs[heading].font = nil
attrs[controls[1][1]].font = "Button-Font"
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
local panel_test = assert(column[3])
assert(native(panel_test).kind == "vbox")
assert(panel_test[1].title == " " and native(panel_test[2]).kind == "frame")
local content = panel_test[2][1]
assert(panel_test[2].bgcolor == "24 32 40" and content.bgcolor == "24 32 40")
assert(panel_test[2].border == "NO", "test borderless variant of native frame")
assert(content[1].title == "SKYNET - test")
assert(content.margin == "11x11", "padding derives from mock native heading height 20")
assert(content[1].font == nil and content[1].fgcolor == "255 180 85")
assert(content[2].title == "Standing: Ally" and content[5].title == " "
    and content[6].title == "Warranty: 02:34:00")
local actions = {{"Ally","Neutral"}, {"KOS","Clear"}, {"Grant...","Revoke"}}
for j, index in ipairs({3,4,7}) do
    local row = content[index]
    assert(native(row).kind == "hbox" and not row.homogeneous)
    for k, title in ipairs(actions[j]) do
        local b = row[k]
        assert(b.title == title and b.font == "Button-Font" and b.expand == "HORIZONTAL"
            and type(b.action) == "function")
        local n = #changes
        b.action()
        assert(#changes == n and output():find("K test button clicked: " .. title, 1, true))
    end
end
assert(timers[2].ms == 30000)
assert(column[1] == heading and column[2] == factions)
assert(controls[1][1].title == "Give Money" and controls[2][6].title == "Close")
local descendant = content[3][1]
timers[2].fn()
assert(not column[3] and attrs[panel_test].destroyed and attrs[descendant].destroyed)
assert(output():find("K test panel removed", 1, true) and invalid_calls == 0)

-- Missing button constructor must not create anything.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.button = nil
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
assert(#changes == 0 and not column[3])
assert(output():find("button constructor unavailable", 1, true))

-- A failed constructor must never append an incomplete group.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.hbox = function(opts) return nil end
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
assert(not column[3] and output():find("construction not verified", 1, true))
assert(invalid_calls == 0)

-- Group mapping failure must roll back the verified whole tree.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.Map = function(w) native(w); return 1 end
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
assert(not column[3] and column[1] == heading and column[2] == factions)
assert(output():find("K map/refresh failed", 1, true))
assert(output():find("K test panel removed", 1, true) and invalid_calls == 0)

-- Prefer the game's stationbutton constructor; it still returns a
-- native button. Natural sizes are measured before expansion.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
local factory_calls = 0
e.iup.stationbutton = function(opts)
    factory_calls = factory_calls + 1
    local w = widget("button", opts.title)
    attrs[w].action, attrs[w].font, attrs[w].expand = opts.action, opts.font, opts.expand
    attrs[w].fgcolor = "100 220 255"
    return w
end
e.iup.button = function() error("generic constructor should not be used") end
e.iup.fill = function() return widget("fill", nil) end
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
panel_test = assert(column[3])
assert(factory_calls == 6 and output():find("K button factory=stationbutton", 1, true))
content = panel_test[2][1]
assert(native(content[3][3]).kind == "fill")
assert(content[3][1].expand == "HORIZONTAL")
assert(output():find("K grid row 3", 1, true))
assert(output():find("K frame bg=", 1, true))
assert(output():find("K native button style:", 1, true))
assert(output():find("K test button style:", 1, true))
timers[2].fn()
assert(not column[3] and attrs[panel_test].destroyed and invalid_calls == 0)

-- The frame must be available before creating anything; padding can
-- instead be derived from the actual native button row gap.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
local frame_factory = e.iup.frame
e.iup.frame = nil
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
assert(#changes == 0 and not column[3])
assert(output():find("frame constructor unavailable", 1, true))
e.iup.frame = frame_factory
attrs[controls[1]].gap = "8"
run("kpanel")
timers[2].fn()
panel_test = assert(column[3])
content = panel_test[2][1]
assert(content.margin == "12x12" and content.gap == 4 and content[3].gap == 8)
timers[3].fn()
assert(not column[3] and attrs[panel_test].destroyed and invalid_calls == 0)

-- Live-like stationbutton captions yield different natural rasters.
-- The probe equalizes only its own buttons from current measurements.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.stationbutton = function(opts)
    local w = widget("button", opts.title)
    attrs[w].action, attrs[w].expand = opts.action, opts.expand
    attrs[w].rastersize = (40 + #opts.title*6) .. "x21"
    attrs[w].size = attrs[w].rastersize
    return w
end
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
panel_test = assert(column[3])
content = panel_test[2][1]
for _, index in ipairs({3,4,7}) do
    for j = 1, 2 do assert(content[index][j].rastersize == "88x21") end
end
assert(output():find("equalize measured natural rasters to 88x21",1,true))
assert(output():find("K grid uniform=YES",1,true))
assert(controls[1][1].rastersize == "100x20")
timers[2].fn()
assert(not column[3] and attrs[panel_test].destroyed and invalid_calls == 0)

-- A dedicated background container, if exposed, is preferred over
-- the themed frame. Its children are still verified and removed.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.backgroundbox = function(opts)
    local w = widget("backgroundbox", nil, opts[1])
    attrs[w].bgcolor = opts.bgcolor
    return w
end
e.iup.frame = function() error("themed frame must not be used") end
install(e)
run("kpanel")
attrs[menu].visible = "YES"
timers[1].fn()
panel_test = assert(column[3])
assert(native(panel_test[2]).kind == "backgroundbox")
assert(panel_test[2].bgcolor == "24 32 40")
assert(output():find("K background factory=backgroundbox",1,true))
timers[2].fn()
assert(not column[3] and attrs[panel_test].destroyed and invalid_calls == 0)

-- The unframed variant must use only a plain styled vbox, even
-- when no frame constructor is available. The controls and spacer
-- remain in the verified owned subtree.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.frame = nil
e.iup.backgroundbox = function() error("backgroundbox not needed") end
e.iup.image = function() error("image not needed") end
install(e)
run("kvbox")
attrs[menu].visible = "YES"
timers[1].fn()
panel_test = assert(column[3])
content = panel_test[2]
assert(native(content).kind == "vbox" and content.bgcolor == "24 32 40")
assert(content.margin and content[1].title == "SKYNET - test")
assert(panel_test[1].title == " " and not panel_test[3])
for _, index in ipairs({3,4,7}) do
    assert(native(content[index]).kind == "hbox")
    assert(content[index][1].rastersize == content[index][2].rastersize)
end
assert(output():find("K plain vbox bg=24 32 40",1,true))
assert(output():find("K grid uniform=YES",1,true))
assert(column[1] == heading and column[2] == factions)
timers[2].fn()
assert(not column[3] and attrs[panel_test].destroyed and attrs[content].destroyed and invalid_calls == 0)

-- A missing native themed factory must leave the native UI alone.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.stationsubsubframebg = nil
install(e)
run("knative")
attrs[menu].visible = "YES"
timers[1].fn()
assert(not column[3] and #changes == 0)
assert(output():find("stationsubsubframebg constructor unavailable", 1, true))

-- One normal native constructor with no background/style overrides.
-- Its verified direct child is the same aligned test grid.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.frame = function() error("generic frame not needed") end
e.iup.canvas = function() error("canvas not needed") end
e.iup.image = function() error("image not needed") end
local themed_calls = 0
e.iup.stationsubsubframebg = function(opts)
    themed_calls = themed_calls + 1
    assert(opts.bgcolor == nil and opts.border == nil and opts.image == nil and opts.font == nil)
    assert(opts.expand == "HORIZONTAL" and native(opts[1]).kind == "vbox")
    local w = widget("frame", nil, opts[1])
    attrs[w].bgcolor, attrs[w].border = "42 50 60", "YES"
    return w
end
install(e)
run("knative")
attrs[menu].visible = "YES"
timers[1].fn()
panel_test = assert(column[3])
local themed = panel_test[2]
content = themed[1]
assert(themed_calls == 1 and native(themed).kind == "frame" and content.bgcolor == nil)
assert(themed.bgcolor == "42 50 60" and themed.border == "YES")
assert(output():find("K native styled factory returned frame", 1, true))
assert(output():find("K native styled frame; no style overrides", 1, true))
assert(output():find("K grid uniform=YES", 1, true))
assert(column[1] == heading and column[2] == factions)
timers[2].fn()
assert(not column[3] and attrs[panel_test].destroyed and attrs[themed].destroyed and invalid_calls == 0)

-- Unexpected native wrapper structure is not attached or destroyed
-- through an unverified ownership chain.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
e.iup.stationsubsubframebg = function(opts)
    return widget("frame", nil, widget("vbox", nil, opts[1]))
end
install(e)
run("knative")
attrs[menu].visible = "YES"
timers[1].fn()
assert(not column[3] and output():find("container construction not verified", 1, true))
assert(invalid_calls == 0)

-- Read-only faction style inspection must neither call native
-- factories nor disclose titles or texture identifiers.
lines, command = {}, nil
e, menu, column, heading, factions, controls, timers, changes = k_visual_environment()
local row = widget("frame", nil, widget("hbox", nil,
    widget("label", "Private faction label"), widget("progressbar", "Private rating")))
attrs[row].parent, attrs[row].bgcolor, attrs[row].border = factions, "24 32 40", "YES"
attrs[row].image = "Private texture name"
attrs[factions][1] = row
e.FactionStandingTemplate = function() error("factory must not be called") end
e.factioncontroltemplate3 = function() error("factory must not be called") end
e.iup.customframe = function() error("wrapper must not be called") end
e.iup.Append, e.iup.Destroy, e.iup.Map = nil, nil, nil
install(e)
run("kfaction")
attrs[menu].visible = "YES"
timers[1].fn()
assert(#changes == 0 and not column[3] and factions[1] == row)
assert(output():find("FactionStandingTemplate=function", 1, true))
assert(output():find("customframe", 1, true))
assert(output():find("K faction list/1 frame bgcolor=24 32 40", 1, true))
assert(output():find("K faction list/1/1/2 progressbar", 1, true))
assert(output():find("END K faction style", 1, true))
assert(not output():find("Private faction label", 1, true))
assert(not output():find("Private rating", 1, true))
assert(not output():find("Private texture name", 1, true))
assert(invalid_calls == 0)

-- K identity is drawn from the displayed header, not the live
-- flight target. All lookups are local and no game widget is modified.
local function identity_environment(title, flight, roster)
    local env, dialog, col, _, _, _, ts, edits = k_visual_environment()
    local section = dialog[1][1][1][1][1]
    local label = widget("label", title)
    attrs[section][1], attrs[label].parent = label, section
    local toggle
    env.RegisterEvent = function(obj,event)
        if event == "CHARINFOMENU_TOGGLE" then
            toggle = function(...) obj:CHARINFOMENU_TOGGLE(...) end
        end
    end
    local ids = {["Private Pilot"]=918273, ["Other Pilot"]=918274}
    local names = {[918273]="Private Pilot",[918274]="Other Pilot"}
    env.GetCharacterIDByName = function(name) return ids[name] end
    env.GetPlayerName = function(id) return names[id] end
    env.GetGuildTag = function(id) if id == 918273 then return "TAG" end end
    env.GetTargetInfo = function() return flight end
    env.ForEachPlayer = function(callback)
        for _, id in ipairs(roster or {918273,918274}) do callback(id) end
    end
    env.iup.Append, env.iup.Destroy, env.iup.Map = nil, nil, nil
    return env, dialog, col, label, ts, edits, function(...) toggle(...) end
end

lines, command = {}, nil
local identity_env, identity_menu, identity_column, identity_label, identity_timers, identity_edits, toggle =
    identity_environment("Information for [TAG] Private Pilot", "Other Pilot")
attrs[identity_menu].charid = 918273
install(identity_env)
run("kidentity")
toggle(918273, "Private Pilot", true)
attrs[identity_menu].visible = "YES"
identity_timers[1].fn()
assert(#identity_edits == 0 and not identity_column[3])
assert(output():find("guild-prefix=YES NPC=NO",1,true))
assert(output():find("round-trip=MATCH radar=MATCH flight-target=DIFFERENT",1,true))
assert(output():find("charid=number:MATCH",1,true))
assert(output():find("toggle registered=YES samples=1",1,true))
assert(output():find("number:MATCH string(13):MATCH boolean",1,true))
assert(not output():find("Private Pilot",1,true) and not output():find("918273",1,true))
assert(invalid_calls == 0)
local before_toggle = #lines
toggle(918273)
assert(#lines == before_toggle) -- not armed after capture

-- Plain and colored title with no currently selected flight target,
-- and roster absence are reported distinctly, not treated as a match.
lines, command = {}, nil
identity_env, identity_menu, identity_column, identity_label, identity_timers, identity_edits =
    identity_environment("Information for " .. string.char(127) .. "FFFFFFPrivate Pilot", nil, {})
install(identity_env)
run("kidentity")
attrs[identity_menu].visible = "YES"
identity_timers[1].fn()
assert(output():find("colors=1 guild-prefix=NO",1,true))
assert(output():find("round-trip=MATCH radar=not-seen flight-target=none",1,true))
assert(#identity_edits == 0)

-- An incorrect tag does not authorize a stripped-name match.
lines, command = {}, nil
identity_env, identity_menu, identity_column, identity_label, identity_timers, identity_edits =
    identity_environment("Information for [WRONG] Private Pilot","Private Pilot")
install(identity_env)
run("kidentity")
attrs[identity_menu].visible = "YES"
identity_timers[1].fn()
assert(output():find("round-trip=not-confirmed",1,true))

-- A title that changes during the lookup cannot produce a result.
lines, command = {}, nil
identity_env, identity_menu, identity_column, identity_label, identity_timers, identity_edits =
    identity_environment("Information for Private Pilot","Private Pilot")
identity_env.GetCharacterIDByName = function()
    attrs[identity_label].title = "Information for Other Pilot"
    return 918273
end
install(identity_env)
run("kidentity")
attrs[identity_menu].visible = "YES"
identity_timers[1].fn()
assert(output():find("header changed during lookup; discarded",1,true))
assert(not output():find("round-trip=MATCH",1,true))

-- NPC heading is not sent to the character ID lookup.
lines, command = {}, nil
identity_env, identity_menu, identity_column, identity_label, identity_timers, identity_edits =
    identity_environment("Information for *Some Station Guard","Private Pilot")
local looked_up = false
identity_env.GetCharacterIDByName = function() looked_up = true; return 918273 end
install(identity_env)
run("kidentity")
attrs[identity_menu].visible = "YES"
identity_timers[1].fn()
assert(not looked_up and output():find("NPC=YES",1,true))
assert(output():find("round-trip=not-confirmed",1,true))
assert(#identity_edits == 0 and invalid_calls == 0)

for _, saved in ipairs(handles) do
    debug.setmetatable(saved[1], saved[2])
    saved[1]:close()
end
print("TargetProbe mock tests: PASS")
