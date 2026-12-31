-- Standalone, read-only VO target UI research probe.
-- No factory calls, UI changes, event watches, timers or network access.
-- Type checks use explicit closures because VO can reject unknown globals.
local function log(message)
    print("[TargetProbe] " .. message)
end

local function read(fn)
    local ok, value = pcall(fn)
    if ok then return value end
end

local function inspect_global(name, getter)
    local ok, value = pcall(getter)
    log(name .. ": " .. (ok and type(value) or "unavailable"))
    if ok then return value end
end

local function target_sample(ok, ...)
    if not ok then
        log("GetTargetInfo: unavailable")
        return
    end
    local types = {}
    for i = 1, select("#", ...) do
        types[i] = type(select(i, ...))
    end
    log("GetTargetInfo: " .. #types .. " returns (" .. table.concat(types, ", ") .. ")")
    return ...
end

local function shape(value, target)
    if type(value) ~= "string" then return type(value) end
    local tags = ""
    if target and string.find(value, target, 1, true) then tags = tags .. ",target-match" end
    if string.find(value, "%%") then tags = tags .. ",percent" end
    if string.find(value, "\n", 1, true) then tags = tags .. ",multiline" end
    return "string(" .. #value .. tags .. ")"
end

local function layout_value(value)
    -- Only report short numeric dimensions or simple layout flags.
    if type(value) == "number" then return tostring(value) end
    if type(value) ~= "string" then return type(value) end
    if #value <= 32 and string.match(value, "^[%d xX+%-]+$") then return value end
    if value == "YES" or value == "NO" or value == "ON" or value == "OFF"
        or value == "HORIZONTAL" or value == "VERTICAL" or value == "BOTH"
        or value == "NONE" then return value end
    return "string(" .. #value .. ")"
end

local function snapshot()
    log("BEGIN snapshot")
    local pda = inspect_global("PDATargetInfo", function() return PDATargetInfo end)
    local health = inspect_global("target_health_percentages", function() return target_health_percentages end)
    local hud = inspect_global("HUD", function() return HUD end)
    inspect_global("CreateTargetInfo", function() return CreateTargetInfo end)
    local api = inspect_global("iup", function() return iup end)
    local target = target_sample(pcall(function() return GetTargetInfo() end))
    if type(target) ~= "string" or target == "" then target = nil end

    local methods = {}
    for _, name in ipairs({"GetType", "GetParent", "GetChildCount", "GetChild"}) do
        local method = read(function() return api[name] end)
        if type(method) == "function" then methods[name] = method end
        log("iup." .. name .. ": " .. type(method))
    end

    local function widget_type(w)
        if not methods.GetType or (type(w) ~= "table" and type(w) ~= "userdata") then return end
        local kind = read(function() return methods.GetType(w) end)
        if type(kind) == "string" and kind ~= "" then return kind end
    end

    local seen, count = {}, 0
    local max_nodes, max_depth, max_children = 40, 5, 12
    local function walk(w, path, depth)
        local kind = widget_type(w)
        if not kind then
            log(path .. ": not a verified widget (" .. type(w) .. ")")
            return
        end
        if seen[w] then
            log(path .. ": same widget as " .. seen[w])
            return
        end
        if count >= max_nodes then return end
        count = count + 1
        seen[w] = path
        local n = read(function() return methods.GetChildCount(w) end)
        if type(n) ~= "number" or n < 0 or n ~= math.floor(n) then n = nil end
        local title = read(function() return w.title end)
        local value = read(function() return w.value end)
        log(path .. ": " .. kind .. " children=" .. (n and tostring(n) or "?")
            .. " visible=" .. layout_value(read(function() return w.visible end))
            .. " raster=" .. layout_value(read(function() return w.rastersize end))
            .. " expand=" .. layout_value(read(function() return w.expand end))
            .. " title=" .. shape(title, target) .. " value=" .. shape(value, target))
        if depth >= max_depth then
            if n == nil or n > 0 then log(path .. ": depth limit") end
            return
        end
        for i = 1, math.min(n or max_children, max_children) do
            if count >= max_nodes then return end
            -- The native chat probe verified 1-based widget indexing.
            local child = read(function() return w[i] end)
            if not widget_type(child) and n and methods.GetChild then
                child = read(function() return methods.GetChild(w, i - 1) end)
            end
            if not widget_type(child) then break end
            walk(child, path .. "[" .. i .. "]", depth + 1)
        end
        if n and n > max_children then log(path .. ": child limit") end
    end

    -- Start at the health label's parent to discover neighboring labels
    -- in the flight HUD. This does not change parent/child relationships.
    if widget_type(health) then
        walk(health, "health", 0)
        if methods.GetParent then
            local parent = read(function() return methods.GetParent(health) end)
            if widget_type(parent) then
                walk(parent, "health.parent", 0)
                local grandparent = read(function() return methods.GetParent(parent) end)
                if widget_type(grandparent) then
                    log("health.parent.parent: " .. widget_type(grandparent))
                end
            else
                log("health.parent: not available")
            end
        end
    end
    if widget_type(pda) then walk(pda, "pda", 0) end
    if type(hud) == "table" then
        -- Inspect only direct target-related keys; no arbitrary global scan.
        local ok = pcall(function()
            local scanned, matched = 0, 0
            for key, value in pairs(hud) do
                scanned = scanned + 1
                if type(key) == "string" and #key <= 64
                    and string.match(key, "^[%w_]+$")
                    and string.find(string.lower(key), "target", 1, true) then
                    matched = matched + 1
                    local path = "HUD." .. key
                    log(path .. ": " .. type(value))
                    if widget_type(value) then walk(value, path, 0) end
                    if matched >= 12 then break end
                end
                if scanned >= 512 then break end
            end
            log("HUD target-key scan: " .. matched .. " matches in " .. scanned .. " keys (bounded)")
        end)
        if not ok then log("HUD target-key scan: unavailable") end
    end
    log("END snapshot; " .. count .. " widgets" .. (count >= max_nodes and " (node limit)" or ""))
end

RegisterUserCommand("targetprobe", function()
    -- Do not retain any handles between commands or across UI reloads.
    local ok = pcall(snapshot)
    if not ok then log("Snapshot stopped by an unexpected read error") end
end)
log("loaded; /targetprobe takes a read-only snapshot")
