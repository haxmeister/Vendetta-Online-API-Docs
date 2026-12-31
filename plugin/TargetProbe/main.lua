-- Standalone, read-only VO target UI research probe (second live test).
-- No factory calls, UI changes, event watches, timers or network access.
local function log(message)
    print("[TargetProbe] " .. message)
end

local function read(fn)
    local ok, value = pcall(fn)
    if ok then return value end
end

local function shape(value, target)
    if type(value) ~= "string" then return type(value) end
    local tags = ""
    if target and string.find(value, target, 1, true) then tags = tags .. ",target-match" end
    if string.find(value, "%%") then tags = tags .. ",percent" end
    return "string(" .. #value .. tags .. ")"
end

local function layout_value(value)
    if type(value) == "number" then return tostring(value) end
    if type(value) ~= "string" then return type(value) end
    if #value <= 32 and string.match(value, "^[%d xX+%-]+$") then return value end
    if value == "YES" or value == "NO" or value == "ON" or value == "OFF"
        or value == "HORIZONTAL" or value == "VERTICAL" or value == "BOTH"
        or value == "NONE" then return value end
    return "string(" .. #value .. ")"
end

local function sample(ok, ...)
    if not ok then log("GetTargetInfo: unavailable"); return end
    log("GetTargetInfo: " .. select("#", ...) .. " returns")
    local name = ...
    if type(name) == "string" and name ~= "" then return name end
end

local function snapshot()
    log("BEGIN layout snapshot v2")
    local hud = read(function() return HUD end)
    local api = read(function() return iup end)
    local target = sample(pcall(function() return GetTargetInfo() end))
    log("HUD: " .. type(hud) .. "; iup: " .. type(api))
    local methods = {}
    for _, name in ipairs({"GetType", "GetParent", "GetChildCount", "GetChild",
        "label", "Append", "Insert", "Map", "Refresh", "Detach", "Destroy"}) do
        local method = read(function() return api[name] end)
        if type(method) == "function" then methods[name] = method end
        log("iup." .. name .. ": " .. type(method))
    end
    if not methods.GetType or not methods.GetParent then log("END layout snapshot; missing read API"); return end

    local nodes, parents = {}, {}
    local max_nodes, max_ancestors, max_children = 100, 5, 16

    local function record(w)
        -- First live capture confirmed actual IUP handles are userdata.
        -- Passing a plain Lua table into GetType logged a native error,
        -- even under pcall. Never pass a table to an IUP function.
        if type(w) ~= "userdata" then return end
        for _, n in ipairs(nodes) do
            if n.handle == w then return n end
        end
        if #nodes >= max_nodes then return end
        local kind = read(function() return methods.GetType(w) end)
        if type(kind) ~= "string" or kind == "" then return end
        local n = {handle = w, kind = kind, id = #nodes + 1}
        nodes[n.id] = n
        return n
    end

    local function tag(n)
        return "#" .. n.id .. "(" .. n.kind .. ")"
    end

    local function describe(n)
        if n.described then return end
        n.described = true
        local w = n.handle
        log(tag(n) .. " visible=" .. layout_value(read(function() return w.visible end))
            .. " raster=" .. layout_value(read(function() return w.rastersize end))
            .. " expand=" .. layout_value(read(function() return w.expand end))
            .. " title=" .. shape(read(function() return w.title end), target))
    end

    local function ancestry(name, w)
        local n = record(w)
        if not n then log(name .. ": no verified handle (" .. type(w) .. ")"); return end
        local chain, tags, seen = {}, {}, {}
        for depth = 0, max_ancestors do
            if not n or seen[n.id] then break end
            seen[n.id] = true
            chain[#chain + 1], tags[#tags + 1] = n, tag(n)
            if depth >= 1 and depth <= 3 and not n.list_children then
                n.list_children = true
                parents[#parents + 1] = n
            end
            if depth < max_ancestors then
                n = record(read(function() return methods.GetParent(n.handle) end))
            end
        end
        log(name .. ": " .. table.concat(tags, " -> "))
        for _, ancestor in ipairs(chain) do describe(ancestor) end
    end

    -- Known, live-observed target widgets. Do not scan the rest of HUD.
    for _, name in ipairs({"targetname", "targetshiptype", "targetnation",
        "targetdistance", "targethealth", "targetshield", "targetpingstatus"}) do
        ancestry("HUD." .. name, read(function() return hud[name] end))
    end

    -- Merely report the Lua type; do not send targetframes to IUP.
    log("HUD.targetframes: " .. type(read(function() return hud.targetframes end)))
    local pda = record(read(function() return PDATargetInfo end))
    if pda then
        log("PDATargetInfo: " .. tag(pda))
        describe(pda)
        if not pda.list_children then
            pda.list_children = true
            parents[#parents + 1] = pda
        end
    else
        log("PDATargetInfo: no verified handle")
    end

    -- List immediate children only, not the whole interface. VO's
    -- live client supports 1-based indexing; GetChildCount/GetChild
    -- were absent in the first capture.
    for _, parent in ipairs(parents) do
        local children = {}
        for i = 1, max_children do
            if #nodes >= max_nodes then break end
            local child = record(read(function() return parent.handle[i] end))
            if not child then break end
            children[#children + 1] = "[" .. i .. "]=" .. tag(child)
        end
        log(tag(parent) .. " children: " .. table.concat(children, " ")
            .. (#children == max_children and " (limit)" or ""))
        if #nodes >= max_nodes then break end
    end
    log("END layout snapshot; " .. #nodes .. " widgets"
        .. (#nodes >= max_nodes and " (node limit)" or ""))
end

RegisterUserCommand("targetprobe", function()
    local ok = pcall(snapshot)
    if not ok then log("Snapshot stopped by an unexpected read error") end
end)
log("layout probe v2 loaded; /targetprobe takes a read-only snapshot")
