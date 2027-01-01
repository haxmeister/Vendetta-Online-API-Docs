-- Standalone VO target UI research probe (eleventh live test).
-- Snapshot/status are read-only; explicit visual commands edit only our label.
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

-- The visual experiment owns one label. Never mutate native attributes,
-- hook native callbacks, or use handles from a replaced HUD.
local owned
local last_result = "none"

local function outcome(message)
    last_result = message
    log(message)
end

local function call(fn, ...)
    local ok, result = pcall(fn, ...)
    return ok and result ~= false, result
end

local function visual_api()
    local api = read(function() return iup end)
    if not api then return end
    for _, key in ipairs({"GetType", "GetParent", "label", "Append", "Map",
        "Refresh", "Detach", "Destroy"}) do
        if type(read(function() return api[key] end)) ~= "function" then return end
    end
    return api
end

local function kind(api, w, expected)
    return type(w) == "userdata"
        and read(function() return api.GetType(w) end) == expected
end

local function parent(api, w, expected)
    if type(w) ~= "userdata" then return end
    local p = read(function() return api.GetParent(w) end)
    if kind(api, p, expected) then return p end
end

local function at(w, i)
    return read(function() return w[i] end)
end

-- Match the live-captured five-row flight HUD, not a guessed position
-- or a PDA/dialog that happens to contain a similar label.
local function layout(api)
    local hud = read(function() return HUD end)
    if type(hud) ~= "table" then return end
    local name = read(function() return hud.targetname end)
    local ship = read(function() return hud.targetshiptype end)
    local nation = read(function() return hud.targetnation end)
    local distance = read(function() return hud.targetdistance end)
    local ping = read(function() return hud.targetpingstatus end)
    local health = read(function() return hud.targethealth end)
    for _, w in ipairs({name or false, ship or false, nation or false,
        distance or false, ping or false}) do
        if not kind(api, w, "label") then return end
    end
    if not kind(api, health, "progressbar") then return end
    local nr = parent(api, name, "hbox")
    local sr = parent(api, ship, "hbox")
    local fr = parent(api, nation, "hbox")
    local dr = parent(api, distance, "hbox")
    local hb = parent(api, health, "zbox")
    local hr = hb and parent(api, hb, "hbox")
    if not nr or not sr or not fr or not dr or not hr then return end
    local panel = parent(api, nr, "vbox")
    if not panel then return end
    local frame = parent(api, panel, "frame")
    if not frame or at(frame, 1) ~= panel then return end
    local rows = {nr, hr, dr, fr, sr}
    for i, row in ipairs(rows) do
        if at(panel, i) ~= row or parent(api, row, "vbox") ~= panel then return end
        if not kind(api, at(row, 1), "label") then return end
    end
    if at(nr, 2) ~= name or at(sr, 2) ~= ship or at(fr, 2) ~= nation
        or at(dr, 2) ~= distance or at(dr, 3) ~= ping
        or at(hr, 2) ~= hb or at(hb, 1) ~= health then return end
    return {panel = panel, frame = frame, rows = rows, api = api}
end

local function unchanged(r)
    local current = layout(r.api)
    if not current or current.panel ~= r.panel or current.frame ~= r.frame then return false end
    for i, row in ipairs(r.rows) do
        if current.rows[i] ~= row then return false end
    end
    return true
end

local function dimensions(r, stage)
    log(stage .. ": frame raster=" .. layout_value(read(function() return r.frame.rastersize end))
        .. " panel raster=" .. layout_value(read(function() return r.panel.rastersize end)))
end

-- Lua's numeric child entries may be the original constructor's
-- children rather than an updated native list. The live probe saw
-- a visible appended label but then reported a missing sixth entry.
-- Require the native GetParent relation for our freshly created
-- handle, never merely a matching title or a numeric slot.
local function group_members(r)
    if not r.children then return true end
    if not kind(r.api, r.label, "vbox") then return false end
    for i, w in ipairs(r.children) do
        if not kind(r.api, w, "label") or at(r.label, i) ~= w
            or parent(r.api, w, "vbox") ~= r.label then return false end
    end
    return at(r.label, #r.children + 1) == nil
end

local function ownership(r)
    if not unchanged(r) then return "HUD changed", "unknown" end
    local sixth = at(r.panel, 6)
    local indexed = sixth == nil and "absent" or sixth == r.label and "owned" or "different"
    if indexed == "different" then return "sixth different", indexed end
    if at(r.panel, 7) ~= nil then return "seventh present", indexed end
    if parent(r.api, r.label, "vbox") ~= r.panel then return "parent mismatch", indexed end
    if not group_members(r) then return "group children mismatch", indexed end
    return "attached", indexed
end

local function attached(r)
    return ownership(r) == "attached"
end

-- Compact status goes through VO's normal chat print path, independent
-- of whether the currently uploaded errors log is being updated.
local function status()
    local r = owned
    local state, indexed = "not tracked", "unknown"
    if r then
        state, indexed = ownership(r)
    else
        local api = visual_api()
        local current = api and layout(api)
        if current then indexed = at(current.panel, 6) == nil and "absent" or "present" end
    end
    local visible = state == "attached"
        and layout_value(read(function() return r.label.visible end)) or "?"
    log("status: " .. state .. "; index=" .. indexed .. "; visible=" .. visible .. "; last=" .. last_result)
end

-- Inspect styles without assuming which IUP font attributes VO supports.
-- Never write a native font or use computed raster dimensions as a font.
local function font_value(w, key)
    local ok, value = pcall(function() return w[key] end)
    if not ok then return "unavailable" end
    if type(value) == "string" then
        return string.sub(string.gsub(value, "[%c\127]", " "), 1, 64)
    end
    if type(value) == "number" or type(value) == "boolean" then return tostring(value) end
    return type(value)
end

local function typography()
    local api = visual_api()
    local current = api and layout(api)
    if not current then log("Typography: flight HUD not verified"); return end
    local function describe(name, w)
        log(name .. ": font=" .. font_value(w, "font")
            .. "; face=" .. font_value(w, "fontface")
            .. "; size=" .. font_value(w, "fontsize")
            .. "; style=" .. font_value(w, "fontstyle"))
        log(name .. ": fontscale=" .. font_value(w, "fontscale")
            .. "; size=" .. font_value(w, "size")
            .. "; raster=" .. font_value(w, "rastersize"))
    end
    -- Read the actual labels in the verified native name and ship rows.
    describe("HUD name", at(current.rows[1], 2))
    describe("HUD ship", at(current.rows[5], 2))
    if owned and ownership(owned) == "attached" then
        if owned.children then
            for i, w in ipairs(owned.children) do describe("Probe row " .. i, w) end
        else
            describe("Probe label", owned.label)
        end
    else
        log("Probe label: not attached; use /targetprobe add for comparison")
    end
    dimensions(current, "typography")
end

local function visibility(value)
    local r = owned
    if not r or ownership(r) ~= "attached" then
        outcome("Cannot change visibility: owned label not verified")
        return
    end
    -- This is a visual test only, not structural removal. Do not
    -- change the size, visibility, or title of any native widget.
    local set = call(function() r.label.visible = value end)
    local refreshed = call(r.api.Refresh, r.panel)
    local actual = ownership(r) == "attached" and read(function() return r.label.visible end)
    if not set or actual ~= value or not refreshed or ownership(r) ~= "attached" then
        outcome("Visibility change not verified; read=" .. layout_value(actual))
        return
    end
    dimensions(r, "after visibility change")
    outcome("Owned label visible=" .. value .. "; still attached")
end

local function remove_row()
    local r = owned
    if not r then outcome("No test label is installed"); return end
    local state, indexed = ownership(r)
    if state ~= "attached" then
        outcome("Remove refused: " .. state .. "; index=" .. indexed .. "; no handles touched")
        return
    end
    local api = r.api
    log("remove: native parent verified; index=" .. indexed .. "; calling Detach")
    local detached = call(api.Detach, r.label)
    local ok, p = pcall(api.GetParent, r.label)
    local stable = unchanged(r)
    local sixth = stable and at(r.panel, 6) or nil
    local parent_state = not ok and "error" or p == r.panel and "panel" or type(p)
    local sixth_state = not stable and "unknown" or sixth == nil and "absent"
        or sixth == r.label and "owned" or "other"
    local report = "detach=" .. (detached and "ok" or "failed")
        .. " parent=" .. parent_state .. " sixth=" .. sixth_state
    log("remove: " .. report)
    -- Preserve the v3 safety rule. Do not destroy a handle unless
    -- the original five rows and the detached parent are verified.
    if not detached or not ok or p ~= nil or not stable or sixth ~= nil or not group_members(r) then
        outcome("Remove stopped: " .. report)
        return
    end
    log("remove: calling Destroy")
    if not call(api.Destroy, r.label) then
        outcome("Destroy failed; reload interface to reset")
        return
    end
    owned = nil
    if not call(api.Refresh, r.panel) or not unchanged(r) or at(r.panel, 6) ~= nil then
        outcome("Removed label, but layout refresh could not be verified")
        return
    end
    dimensions(r, "after removal")
    outcome("Test label removed; five native rows verified")
end

-- Construct one plugin-owned container off the HUD. A blank line
-- separates it from the native rows. All four labels use the same
-- font as the native ship row; the data values are examples only.
local function create_group(r, font)
    local api = r.api
    if type(read(function() return api.vbox end)) ~= "function" then
        outcome("Native vbox constructor unavailable; nothing changed")
        return
    end
    local children = {}
    local function discard_detached()
        for _, w in ipairs(children) do
            local ok, p = pcall(api.GetParent, w)
            if ok and p == nil then call(api.Destroy, w) end
        end
    end
    local examples = {
        {" ", "195 213 220"},
        {"SKYNET", "255 180 85"},
        {"Standing: Ally", "116 222 134"},
        {"Warranty: 02:34:00", "195 213 220"},
    }
    for _, item in ipairs(examples) do
        local w = read(function()
            return api.label({title = item[1], fgcolor = item[2],
                font = font, expand = "HORIZONTAL"})
        end)
        local ok, p
        if kind(api, w, "label") then ok, p = pcall(api.GetParent, w) end
        if not ok or p ~= nil then
            discard_detached()
            outcome("Group label creation not verified; reload interface")
            return
        end
        for _, existing in ipairs(children) do
            if existing == w then
                discard_detached()
                outcome("Group label creation returned duplicate; reload interface")
                return
            end
        end
        children[#children + 1] = w
    end
    local w = read(function()
        return api.vbox({children[1], children[2], children[3], children[4],
            expand = "HORIZONTAL", gap = 0, margin = "0x0"})
    end)
    local ok, p
    if kind(api, w, "vbox") then ok, p = pcall(api.GetParent, w) end
    if not ok or p ~= nil then
        discard_detached()
        outcome("Group construction not verified; reload interface")
        return
    end
    r.label, r.children = w, children
    if not group_members(r) then
        discard_detached()
        outcome("Group children not verified; reload interface")
        return
    end
    log("Four owned labels verified inside test group; example data only")
    return w
end

local function add_row(title, color, group)
    if owned then log("A test label is already tracked; /targetprobe remove first"); return end
    local target = read(function() return GetTargetInfo() end)
    if type(target) ~= "string" or target == "" then log("Select a target in space first"); return end
    local api = visual_api()
    if not api then log("Native IUP edit functions unavailable"); return end
    local r = layout(api)
    if not r or at(r.panel, 6) ~= nil then
        log("Expected unmodified five-row flight HUD not found; nothing changed")
        return
    end
    -- Live typography showed a numeric HUD font value that changed
    -- with screen settings. Copy its actual value/type at creation;
    -- do not copy a computed raster size or change a native label.
    local reference = at(r.rows[5], 2)
    local font = read(function() return reference.font end)
    local numeric = (type(font) == "number" or type(font) == "string") and tonumber(font)
    if not numeric or numeric <= 0 or numeric >= math.huge or numeric ~= numeric then
        outcome("Native ship label has no verified numeric font; nothing changed")
        return
    end
    log("font reference=" .. tostring(font) .. " (" .. type(font) .. ")")
    dimensions(r, "before append")
    local w
    if group then
        w = create_group(r, font)
        if not w then return end
    else
        w = read(function()
            return api.label({title = title or "Skynet: Test label", expand = "HORIZONTAL",
                fgcolor = color or "86 221 230", font = font})
        end)
        if not kind(api, w, "label") then log("Test label creation could not be verified; reload interface"); return end
    end
    r.label, owned = w, r
    local ok, result = call(api.Append, r.panel, w)
    local state, indexed = ownership(r)
    log("append: " .. (ok and "ok" or "failed")
        .. "; returned=" .. (result == r.panel and "panel" or type(result))
        .. "; " .. state .. "; index=" .. indexed)
    if not ok or state ~= "attached" then
        if attached(r) then
            log("Append returned failure; removing verified test row")
            remove_row()
        else
            -- Only destroy a newly created handle if it is demonstrably
            -- detached and we can still recognize the original layout.
            local read_ok, p = pcall(api.GetParent, w)
            if read_ok and p == nil and unchanged(r) and at(r.panel, 6) == nil and group_members(r) then
                if call(api.Destroy, w) then owned = nil end
            end
            log("Append could not be verified; " .. (owned and
                "reload the interface to reset" or "no row installed"))
        end
        return
    end
    local mapped, result = call(api.Map, w)
    if not mapped or (type(result) == "number" and result ~= 0)
        or not call(api.Refresh, r.panel) or not attached(r) then
        log("Map or refresh failed; attempting to remove the verified test row")
        remove_row()
        return
    end
    for i, label in ipairs(r.children or {w}) do
        local actual = read(function() return label.font end)
        local value = (type(actual) == "number" or type(actual) == "string") and tonumber(actual)
        local matched = value and math.abs(value - numeric) < 0.01
        log("font match: native=" .. tostring(font) .. "; test=" .. font_value(label, "font")
            .. "; " .. (matched and "MATCH" or "MISMATCH") .. (group and "; row=" .. i or ""))
    end
    dimensions(r, "after append")
    log("Test label raster=" .. layout_value(read(function() return w.rastersize end))
        .. " visible=" .. layout_value(read(function() return w.visible end)))
    outcome("Test label appended; five native rows unchanged")
end

-- Read-only K-window investigation. Candidate global names are only
-- inventoried by Lua type. Never pass an unknown global userdata to IUP.
-- Only the proven PDATargetInfo handle and IUP-returned focus/parents/
-- children are followed. Titles are summarized, not printed.
local function k_snapshot(mode)
    log("BEGIN K snapshot (" .. mode .. ")")
    local api = read(function() return iup end)
    local target = read(function() return GetTargetInfo() end)
    if type(target) ~= "string" then target = nil end
    local get_type = read(function() return api.GetType end)
    local get_parent = read(function() return api.GetParent end)
    local get_focus = read(function() return api.GetFocus end)
    log("K read API: GetType=" .. type(get_type) .. " GetParent=" .. type(get_parent)
        .. " GetFocus=" .. type(get_focus))
    local candidates = {}
    -- The strict plugin environment may not expose _G at all.
    local known = {
        PDATargetInfo = function() return PDATargetInfo end,
        TargetInfo = function() return TargetInfo end,
        TargetInfoDialog = function() return TargetInfoDialog end,
        TargetInfoMenu = function() return TargetInfoMenu end,
        CharInfoDialog = function() return CharInfoDialog end,
        CharInfoMenu = function() return CharInfoMenu end,
        CharInfo = function() return CharInfo end,
        PlayerInfoDialog = function() return PlayerInfoDialog end,
        PlayerInfoMenu = function() return PlayerInfoMenu end,
        CharacterInfoDialog = function() return CharacterInfoDialog end,
        CharacterInfoMenu = function() return CharacterInfoMenu end,
        KeyInfoDialog = function() return KeyInfoDialog end,
    }
    for name, getter in pairs(known) do
        local value = read(getter)
        if value ~= nil then candidates[name] = type(value) end
    end
    local function inventory(t, prefix)
        if type(t) ~= "table" then return "unavailable" end
        local count, found = 0, 0
        local ok = pcall(function()
            for key, value in pairs(t) do
                count = count + 1
                if count > 2048 or found >= 32 then break end
                if (type(value) == "table" or type(value) == "userdata")
                    and type(key) == "string" and #key <= 64 and key:match("^[%w_]+$") then
                    local name = key:lower():gsub("_", "")
                    if name:find("target", 1, true) or name:find("charinfo", 1, true)
                        or name:find("playerinfo", 1, true) or name:find("characterinfo", 1, true)
                        or name:find("interaction", 1, true) or name:find("keyinfo", 1, true)
                        or name:find("infodialog", 1, true) or name:find("infomenu", 1, true) then
                        candidates[prefix .. key] = type(value)
                        found = found + 1
                    end
                end
            end
        end)
        return ok and (count > 2048 or found >= 32) and "limited" or ok and "ok" or "blocked"
    end
    local global_result = inventory(read(function() return _G end), "")
    local hud_result = inventory(read(function() return HUD end), "HUD.")
    local names = {}
    for name, _ in pairs(candidates) do names[#names+1] = name end
    table.sort(names)
    local row = {}
    for i, name in ipairs(names) do
        row[#row+1] = name .. "=" .. candidates[name]
        if #row == 4 or i == #names then
            log("K candidates: " .. table.concat(row, " "))
            row = {}
        end
    end
    log("K candidate inventory: globals=" .. global_result .. "; HUD=" .. hud_result)
    if type(get_type) ~= "function" or type(get_parent) ~= "function" then
        log("END K snapshot; missing read API")
        return
    end
    local nodes, max_nodes = {}, 80
    local function record(w)
        if type(w) ~= "userdata" then return end
        for _, n in ipairs(nodes) do if n.w == w then return n end end
        if #nodes >= max_nodes then return end
        local k = read(function() return get_type(w) end)
        if type(k) ~= "string" or not k:match("^[%w_]+$") or #k > 32 then return end
        local n = {w = w, kind = k, id = #nodes+1}
        nodes[#nodes+1] = n
        return n
    end
    local function tag(n) return "#" .. n.id .. "(" .. n.kind .. ")" end
    local function chain(name, w)
        local n, visited, tags, root, dialog = record(w), {}, {}, nil, nil
        for _ = 1, 8 do
            if not n or visited[n.id] then break end
            visited[n.id], root = true, n
            tags[#tags+1] = tag(n) .. ":" .. layout_value(read(function() return n.w.visible end))
            if n.kind == "dialog" then dialog = n; break end
            n = record(read(function() return get_parent(n.w) end))
        end
        log(name .. ": " .. (#tags > 0 and table.concat(tags, " > ") or "no verified handle (" .. type(w) .. ")"))
        return dialog or root
    end
    local pda_handle = read(function() return PDATargetInfo end)
    local pda = record(pda_handle)
    -- PDATargetInfo has previously been verified to be a vbox.
    local pda_root = chain("K PDA ancestry", pda_handle)
    local focus
    if type(get_focus) == "function" then focus = read(get_focus) end
    local focus_root = chain("K focus ancestry", focus)
    local containers = {dialog = true, vbox = true, hbox = true, zbox = true,
        frame = true, tabs = true, scrollbox = true, split = true, sbox = true,
        cbox = true, gridbox = true, radio = true}
    local function walk(name, root, limit)
        if not root then return end
        local queue, seen, cursor = {{n = root, path = name, depth = 0}}, {[root.id] = true}, 1
        while cursor <= #queue and cursor <= limit do
            local item = queue[cursor]
            local n, w = item.n, item.n.w
            local title = shape(read(function() return w.title end), target)
            local extra = ""
            if n.kind == "button" or n.kind == "toggle" then
                extra = " active=" .. layout_value(read(function() return w.active end))
                    .. " action=" .. type(read(function() return w.action end))
            end
            log(item.path .. " " .. tag(n) .. " vis=" .. layout_value(read(function() return w.visible end))
                .. " raster=" .. layout_value(read(function() return w.rastersize end))
                .. " title=" .. title .. extra)
            if item.depth < 4 and containers[n.kind] then
                for j = 1, 12 do
                    if #queue >= limit then break end
                    local c = record(read(function() return w[j] end))
                    if not c then break end
                    if not seen[c.id] and read(function() return get_parent(c.w) end) == w then
                        seen[c.id] = true
                        queue[#queue+1] = {n = c, path = item.path .. "/" .. j, depth = item.depth+1}
                    end
                end
            end
            cursor = cursor + 1
        end
        if #queue == limit then log(name .. " tree limit=" .. limit) end
    end
    if pda then walk("PDA", pda, 18) end
    -- Compare the focus chain after opening K. Only traverse a verified
    -- dialog root, never a generic unrelated global or the entire HUD.
    if mode == "delayed" then
        if focus_root and focus_root.kind == "dialog" then
            walk("FocusDialog", focus_root, 24)
        elseif pda_root and pda_root.kind == "dialog" then
            walk("PDADialog", pda_root, 24)
        end
    end
    log("END K snapshot (" .. mode .. "); " .. #nodes .. " verified widgets")
end

local k_timer, k_generation = nil, 0
local function k_after()
    -- One explicit timer only. Do not open the dialog, send a command,
    -- bind keys, subscribe to native UI callbacks, or edit any widget.
    k_generation = k_generation + 1
    local generation = k_generation
    local previous = k_timer
    k_timer = nil
    if previous then pcall(function() previous:Kill() end) end
    local timer = read(function() return Timer() end)
    if not timer then log("K timer unavailable; try /targetprobe k while the window is open"); return end
    k_timer = timer
    local ok, result = pcall(function()
        return timer:SetTimeout(6000, function()
            if k_generation ~= generation or k_timer ~= timer then return end
            k_timer = nil
            if not pcall(k_snapshot, "delayed") then log("K snapshot stopped by unexpected error") end
        end)
    end)
    if not ok or result == false then
        k_timer = nil
        pcall(function() timer:Kill() end)
        log("K timer could not be armed")
        return
    end
    log("Open K now and leave it open for at least 6 seconds")
end

RegisterUserCommand("targetprobe", function(_, args)
    local action = args and args[1]
    local fn = snapshot
    if action == "add" then fn = add_row
    elseif action == "brand" then fn = function() add_row("◈ SKYNET", "255 180 85") end
    elseif action == "plain" then fn = function() add_row("SKYNET", "255 180 85") end
    elseif action == "layout" then fn = function() add_row(nil, nil, true) end
    elseif action == "k" then fn = function() k_snapshot("immediate") end
    elseif action == "kafter" then fn = k_after
    elseif action == "remove" then fn = remove_row
    elseif action == "status" then fn = status
    elseif action == "typography" then fn = typography
    elseif action == "hide" then fn = function() visibility("NO") end
    elseif action == "show" then fn = function() visibility("YES") end
    elseif action and action ~= "snapshot" then
        log("Usage: /targetprobe [snapshot|add|brand|plain|layout|k|kafter|remove|status|hide|show|typography]")
        return
    end
    local ok = pcall(fn)
    if not ok then log("Probe stopped by an unexpected error; reload the interface if a row remains") end
end)
log("visual probe v11 loaded; /targetprobe [snapshot|add|brand|plain|layout|k|kafter|remove|status|hide|show|typography]")
