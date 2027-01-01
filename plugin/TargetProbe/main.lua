-- Standalone VO target UI research probe (nineteenth live test).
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

-- Focused K-window investigation. Live v11 found CharInfoMenu as
-- userdata but the PDA dialog was hidden. Classify that one named
-- candidate; follow only verified native handles and their children.
local function k_snapshot(mode)
    log("BEGIN K snapshot (" .. mode .. ") v12")
    local api = read(function() return iup end)
    local target = read(function() return GetTargetInfo() end)
    if type(target) ~= "string" then target = nil end
    local get_type = read(function() return api.GetType end)
    local get_parent = read(function() return api.GetParent end)
    local get_focus = read(function() return api.GetFocus end)
    log("K read API: GetType=" .. type(get_type) .. " GetParent=" .. type(get_parent)
        .. " GetFocus=" .. type(get_focus))
    local menu_handle = read(function() return CharInfoMenu end)
    local pda_handle = read(function() return PDATargetInfo end)
    log("K anchors: CharInfoMenu=" .. type(menu_handle) .. " PDATargetInfo=" .. type(pda_handle))
    if type(get_type) ~= "function" or type(get_parent) ~= "function" then
        log("END K snapshot; missing read API")
        return
    end
    local nodes, max_nodes = {}, 96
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
    local function vis(n) return layout_value(read(function() return n.w.visible end)) end
    local function chain(name, w)
        local n, visited, tags, root = record(w), {}, {}, nil
        for _ = 1, 16 do
            if not n or visited[n.id] then break end
            visited[n.id], root = true, n
            tags[#tags+1] = tag(n) .. ":" .. vis(n)
            if n.kind == "dialog" then break end
            n = record(read(function() return get_parent(n.w) end))
        end
        if #tags == 0 then
            log(name .. ": no verified handle (" .. type(w) .. ")")
        else
            for i = 1, #tags, 6 do
                local segment = {}
                for j = i, math.min(i+5, #tags) do segment[#segment+1] = tags[j] end
                log(name .. (i == 1 and ": " or " cont: ") .. table.concat(segment, " > "))
            end
        end
        return root, visited
    end
    local menu = record(menu_handle)
    local menu_root
    if menu then menu_root = chain("K CharInfoMenu", menu_handle)
    else log("K CharInfoMenu: no verified native handle") end
    local pda_root = chain("K PDA", pda_handle)
    local focus
    if type(get_focus) == "function" then focus = read(get_focus) end
    local focus_root, focus_seen = chain("K focus", focus)
    if menu then
        log("CharInfoMenu " .. tag(menu) .. " visible=" .. vis(menu)
            .. " raster=" .. layout_value(read(function() return menu.w.rastersize end))
            .. " title=" .. shape(read(function() return menu.w.title end), target)
            .. "; focus inside=" .. (focus_seen[menu.id] and "yes" or "no"))
    end
    if menu_root and pda_root then
        log("CharInfoMenu and PDA root: " .. (menu_root == pda_root and "same" or "different"))
    end
    local containers = {dialog = true, vbox = true, hbox = true, zbox = true,
        frame = true, tabs = true, scrollbox = true, split = true, sbox = true,
        cbox = true, gridbox = true, radio = true}
    -- Only expose exact static native captions already visible in the
    -- user's screenshot. Never print player names, stats or other titles.
    local known_titles = {
        ["faction standings:"] = true, ["faction standings"] = true,
        ["statistics:"] = true, ["statistics"] = true,
        ["accomplishments:"] = true, ["accomplishments"] = true,
        ["give money"] = true, ["message"] = true, ["ignore"] = true,
        ["group invite"] = true, ["guild invite"] = true, ["buddy invite"] = true,
        ["duel challenge"] = true, ["close"] = true,
    }
    local function caption(w)
        local val = read(function() return w.title end)
        if type(val) == "string" and known_titles[val:lower()] then return val end
        return shape(val, target)
    end
    local function walk(name, root)
        if not root or not containers[root.kind] then return end
        local queue, seen, cursor, total, limit = {{n = root, path = name, depth = 0}},
            {[root.id] = true}, 1, 1, 72
        while cursor <= #queue and cursor <= 26 do
            local item = queue[cursor]
            local n, w = item.n, item.n.w
            local entries, details = {}, {}
            if item.depth < 8 then
                for j = 1, 16 do
                    if total >= limit then break end
                    local c = record(read(function() return w[j] end))
                    if not c then break end
                    if not seen[c.id] and read(function() return get_parent(c.w) end) == w then
                        seen[c.id] = true
                        total = total + 1
                        local path = item.path .. "/" .. j
                        entries[#entries+1] = j .. "=" .. tag(c)
                        if containers[c.kind] then
                            queue[#queue+1] = {n = c, path = path, depth = item.depth+1}
                        elseif c.kind == "label" or c.kind == "button" or c.kind == "toggle" then
                            local title = caption(c.w)
                            if c.kind ~= "label" or known_titles[title:lower()]
                                or title:find("target-match", 1, true) then
                                local extra = c.kind ~= "label" and
                                    (" active=" .. layout_value(read(function() return c.w.active end))
                                    .. " action=" .. type(read(function() return c.w.action end))) or ""
                                details[#details+1] = path .. " " .. tag(c) .. " title=" .. title .. extra
                            end
                        end
                    end
                end
            end
            log(item.path .. " " .. tag(n) .. " vis=" .. vis(n)
                .. " raster=" .. layout_value(read(function() return w.rastersize end))
                .. " expand=" .. layout_value(read(function() return w.expand end)))
            for i = 1, #entries, 6 do
                local row = {}
                for j = i, math.min(i+5, #entries) do row[#row+1] = entries[j] end
                log(item.path .. " children: " .. table.concat(row, " "))
            end
            for _, line in ipairs(details) do log(line) end
            cursor = cursor + 1
        end
        if total >= limit or cursor <= #queue then log(name .. " tree bounded; " .. total .. " nodes") end
    end
    -- The closed capture is short. Only inspect the candidate tree in
    -- the delayed open capture; do not dump unrelated PDA/HUD dialogs.
    if mode == "delayed" then
        if menu and containers[menu.kind] then
            walk("CharInfo", menu)
        elseif menu_root and menu_root.kind == "dialog" then
            walk("CharInfoRoot", menu_root)
        elseif focus_root and focus_root.kind == "dialog" and focus_root ~= pda_root then
            walk("FocusDialog", focus_root)
        else
            log("No verified character-info container; no tree inspected")
        end
    end
    log("END K snapshot (" .. mode .. "); " .. #nodes .. " verified widgets")
end

local k_timer, k_generation, k_unloading = nil, 0, false
local k_owned, k_identity_capture
local k_identity_event_registered = false
local function cancel_k()
    k_identity_capture = nil
    k_generation = k_generation + 1
    local previous = k_timer
    k_timer = nil
    if previous then pcall(function() previous:Kill() end) end
end

local function k_schedule(delay, fn)
    if k_unloading then return false end
    cancel_k()
    local generation = k_generation
    local timer = read(function() return Timer() end)
    if not timer then log("K timer unavailable"); return false end
    k_timer = timer
    local ok, result = pcall(function()
        return timer:SetTimeout(delay, function()
            if k_unloading or k_generation ~= generation or k_timer ~= timer then return end
            k_timer = nil
            if not pcall(fn) then log("K probe stopped by unexpected error; reload interface if a test row remains") end
        end)
    end)
    if not ok or result == false then
        k_timer = nil
        pcall(function() timer:Kill() end)
        log("K timer could not be armed")
        return false
    end
    return true
end

local function k_after()
    if k_schedule(6000, function() k_snapshot("delayed") end) then
        log("Open K now and leave it open for at least 6 seconds")
    end
end

-- The v12 live capture identified this precise path to the right-hand
-- faction standings column. Match the native parent relations and
-- named headings on both sides; do not search/extend the dynamic
-- faction list itself or edit existing buttons.
local function k_layout(api)
    local menu = read(function() return CharInfoMenu end)
    if not kind(api, menu, "dialog") then return end
    if read(function() return menu.visible end) ~= "YES" then return end
    local function child_of(w, i, expected)
        local c = at(w, i)
        if type(c) ~= "userdata" or read(function() return api.GetParent(c) end) ~= w then return end
        if expected and not kind(api, c, expected) then return end
        return c
    end
    local top = child_of(menu, 1)
    if not top then return end
    local outer = child_of(top, 1, "frame")
    local inner = outer and child_of(outer, 1, "frame")
    local main = inner and child_of(inner, 1, "vbox")
    local details = main and child_of(main, 2, "vbox")
    local split = details and child_of(details, 1, "hbox")
    local stats = split and child_of(split, 1, "vbox")
    local column = split and child_of(split, 2, "vbox")
    if not stats or not column then return end
    local stats_title = child_of(stats, 1, "label")
    local stats_body = child_of(stats, 2, "multiline")
    local heading = child_of(column, 1, "label")
    local factions = child_of(column, 2, "vbox")
    if not stats_title or not stats_body or not heading or not factions
        or read(function() return stats_title.title end) ~= "Statistics:"
        or read(function() return heading.title end) ~= "Faction Standings:" then return end
    local controls = child_of(main, 3, "vbox")
    local buttons1 = controls and child_of(controls, 1, "hbox")
    local buttons2 = controls and child_of(controls, 2, "hbox")
    if not buttons1 or not buttons2 then return end
    local anchors = {top, outer, inner, main, details, split, stats,
        stats_title, stats_body, controls, buttons1, buttons2}
    for row, box in ipairs({buttons1, buttons2}) do
        local count = row == 1 and 5 or 6
        for i = 1, count do
            local w = child_of(box, i, i == 5 and "fill" or "button")
            if not w then return end
            anchors[#anchors+1] = w
        end
        if at(box, count+1) ~= nil then return end
    end
    if read(function() return buttons1[1].title end) ~= "Give Money"
        or read(function() return buttons2[6].title end) ~= "Close" then return end
    return {api = api, menu = menu, main = main, column = column, heading = heading,
        factions = factions, buttons1 = buttons1, native_button = buttons1[1], anchors = anchors}
end

-- The K dialog may outlive or differ from the current flight target.
-- Identify its displayed title without relying on GetTargetInfo.
local function k_identity_title(r)
    local section = at(r.main, 1)
    if not kind(r.api, section, "vbox")
        or read(function() return r.api.GetParent(section) end) ~= r.main then return end
    local title = at(section, 1)
    if not kind(r.api, title, "label")
        or read(function() return r.api.GetParent(title) end) ~= section then return end
    local raw = read(function() return title.title end)
    if type(raw) ~= "string" or #raw > 256 then return end
    return title, raw
end

local function k_valid_id(id)
    return type(id) == "number" and id >= 1 and id <= 999999999999999
        and id == math.floor(id)
end

local function k_identity_snapshot(capture)
    local api = read(function() return iup end)
    if not api or type(read(function() return api.GetType end)) ~= "function"
        or type(read(function() return api.GetParent end)) ~= "function" then
        log("K identity: read API unavailable")
        return
    end
    local r = k_layout(api)
    if not r then log("K identity: expected open layout not verified"); return end
    local w, raw = k_identity_title(r)
    if not w then log("K identity: header path not verified"); return end
    -- Only the game-specific color escape already used by VO is
    -- normalized. Other control characters or unfamiliar headings
    -- are not interpreted as a character name.
    local title, colors = raw:gsub("\127%x%x%x%x%x%x", "")
    local body = title:match("^Information for (.+)$")
    local tag, untagged
    if body then tag, untagged = body:match("^%[([^%[%]]+)%] (.+)$") end
    local clean = body and not body:find("[%z\1-\31\127]")
        and body:find("%S") and not body:match("^%s") and not body:match("%s$")
    local npc = body and (body:sub(1,1) == "*" or untagged and untagged:sub(1,1) == "*")
    log("K identity heading: prefix=" .. (body and "YES" or "NO")
        .. " colors=" .. colors .. " guild-prefix=" .. (tag and "YES" or "NO")
        .. " NPC=" .. (npc and "YES" or "NO"))
    local verified, ambiguous
    local function candidate(name, expected_tag)
        local id = read(function() return GetCharacterIDByName(name) end)
        if not k_valid_id(id) or read(function() return GetPlayerName(id) end) ~= name then return end
        if expected_tag and read(function() return GetGuildTag(id) end) ~= expected_tag then return end
        if verified and (verified.id ~= id or verified.name ~= name) then ambiguous = true; return end
        verified = {id=id, name=name, tagged=expected_tag ~= nil}
    end
    if clean and not npc then
        candidate(body)
        if tag and #tag <= 32 then candidate(untagged, tag) end
    end
    local radar, current = "not-confirmed", "not-confirmed"
    if verified and not ambiguous then
        local hit, conflict, count = false, false, 0
        local radar_ok = pcall(function()
            ForEachPlayer(function(id)
                count = count + 1
                if count > 2048 then return end
                if k_valid_id(id) and GetPlayerName(id) == verified.name then
                    if id == verified.id then hit = true else conflict = true end
                end
            end)
        end)
        radar = not radar_ok and "unavailable" or count > 2048 and "bounded"
            or conflict and "conflict" or hit and "MATCH" or "not-seen"
        local target = read(function() return GetTargetInfo() end)
        current = (type(target) ~= "string" or target == "") and "none"
            or target == verified.name and "SAME" or "DIFFERENT"
    end
    local again = k_layout(api)
    local final_w, final_raw
    if again and again.menu == r.menu and again.main == r.main then
        final_w, final_raw = k_identity_title(again)
    end
    if final_w ~= w or final_raw ~= raw then
        log("K identity: header changed during lookup; discarded")
        return
    end
    local result = ambiguous and "AMBIGUOUS" or verified and "MATCH" or "not-confirmed"
    log("K identity name/ID round-trip=" .. result .. " radar=" .. radar
        .. " flight-target=" .. current)
    if ambiguous then verified = nil end
    -- Probe named native fields by shape/match only. Do not print
    -- player names, IDs or arbitrary game state.
    local fields = {}
    for _, key in ipairs({"charid", "char_id", "characterid", "character_id",
        "playerid", "player_id", "targetid", "target_id", "charname",
        "charactername", "playername", "targetname"}) do
        local value = read(function() return r.menu[key] end)
        if value ~= nil then
            local match = verified and (value == verified.id or value == verified.name
                or value == string.format("%.0f", verified.id))
            fields[#fields+1] = key .. "=" .. shape(value) .. (match and ":MATCH" or "")
        end
    end
    log("K identity menu fields: " .. (#fields > 0 and table.concat(fields, " ") or "none"))
    log("K identity toggle registered=" .. (k_identity_event_registered and "YES" or "NO")
        .. " samples=" .. capture.count)
    for i, event in ipairs(capture.events) do
        local values = {}
        for _, arg in ipairs(event.args) do
            local match = verified and (arg.value == verified.id or arg.value == verified.name
                or arg.value == string.format("%.0f", verified.id))
            values[#values+1] = arg.kind .. (match and ":MATCH" or "")
        end
        log("K identity toggle " .. i .. " argc=" .. event.n
            .. " shapes=" .. (#values > 0 and table.concat(values," ") or "none"))
    end
    local input = {}
    for _, key in ipairs({"text", "stationtext", "stationedit", "list", "stationlist",
        "dropdown", "stationdropdown", "dialog", "stationbutton"}) do
        input[#input+1] = key .. "=" .. type(read(function() return api[key] end))
    end
    log("K warranty input factories: " .. table.concat(input," ")
        .. " msgdlgtemplate1a=" .. type(read(function() return msgdlgtemplate1a end)))
    log("END K identity; read-only")
end

local function k_identity_after()
    local capture = {count=0, events={}}
    if k_schedule(6000, function()
        k_identity_capture = nil
        k_identity_snapshot(capture)
    end) then
        k_identity_capture = capture
        log("Open K for a player now and leave it open for at least 6 seconds")
    end
end

-- Inspect the actual faction rows for a native background container.
-- No constructor calls, layout edits, captions, or asset names.
local function k_faction_style()
    local api = read(function() return iup end)
    if not api or type(read(function() return api.GetType end)) ~= "function"
        or type(read(function() return api.GetParent end)) ~= "function" then
        log("K faction: read API unavailable")
        return
    end
    local r = k_layout(api)
    if not r then log("K faction: expected open layout not verified"); return end
    log("K faction factories: FactionStandingTemplate="
        .. type(read(function() return FactionStandingTemplate end))
        .. " factioncontroltemplate3="
        .. type(read(function() return factioncontroltemplate3 end)))
    local candidates = {}
    for _, key in ipairs({"frame", "stationframe", "flatframe", "backgroundbox",
        "hbox", "vbox", "cbox", "zbox", "filler", "fill", "progressbar"}) do
        candidates[#candidates+1] = key .. "=" .. type(read(function() return api[key] end))
    end
    log("K faction iup: " .. table.concat(candidates, " "))
    -- Some VO-specific wrappers may be defined as raw table entries.
    -- Bounded enumeration only of IUP factory names, no global walk.
    if type(api) == "table" then
        local names, count = {}, 0
        local ok = pcall(function()
            for key, value in pairs(api) do
                count = count + 1
                if count > 512 then break end
                if type(key) == "string" and #key <= 64 and key:match("^[%a_][%w_]*$")
                    and type(value) == "function" then
                    local low = key:lower()
                    if low:find("frame", 1, true) or low:find("fill", 1, true)
                        or low:find("box", 1, true) or low:find("panel", 1, true) then
                        names[#names+1] = key
                        if #names >= 32 then break end
                    end
                end
            end
        end)
        table.sort(names)
        log("K faction enumerable wrappers: "
            .. (ok and (#names > 0 and table.concat(names, " ") or "none") or "unavailable")
            .. ((count > 512 or #names >= 32) and "; bounded" or ""))
    end
    local containers = {vbox=true, hbox=true, zbox=true, cbox=true,
        frame=true, backgroundbox=true, gridbox=true, scrollbox=true}
    local total, seen = 0, {}
    local function inspect(w, path, depth)
        if total >= 18 or seen[w] or type(w) ~= "userdata" then return end
        local typ = read(function() return api.GetType(w) end)
        if type(typ) ~= "string" or #typ > 32 or not typ:match("^[%w_]+$") then return end
        total = total + 1
        seen[w] = true
        local values = {}
        for _, key in ipairs({"bgcolor", "bordercolor", "border", "bordersize",
            "margin", "gap", "rastersize"}) do
            values[#values+1] = key .. "=" .. layout_value(read(function() return w[key] end))
        end
        log("K faction " .. path .. " " .. typ .. " " .. table.concat(values, " "))
        if containers[typ] or depth == 1 then
            local style = {}
            for _, key in ipairs({"image", "bgimage", "background", "uv", "centeruv",
                "borderimage", "frameimage", "flat", "sunken"}) do
                style[#style+1] = key .. "=" .. shape(read(function() return w[key] end))
            end
            log("K faction " .. path .. " style " .. table.concat(style, " "))
        end
        -- First two rows only, then bounded descendants of confirmed containers.
        if depth < 5 and containers[typ] then
            for i = 1, depth == 0 and 2 or 6 do
                if total >= 18 then break end
                local child = at(w, i)
                if type(child) ~= "userdata"
                    or read(function() return api.GetParent(child) end) ~= w then break end
                inspect(child, path .. "/" .. i, depth + 1)
            end
        end
    end
    inspect(r.factions, "list", 0)
    log("END K faction style; " .. total .. " verified widgets; read-only")
end

local function k_same(r)
    local current = k_layout(r.api)
    if not current or current.menu ~= r.menu or current.column ~= r.column
        or current.heading ~= r.heading or current.factions ~= r.factions then return false end
    for i, w in ipairs(r.anchors) do
        if current.anchors[i] ~= w then return false end
    end
    return true
end

-- A grouped visual probe owns an entire new tree. Check every
-- constructor child and native parent, not merely the top-level handle.
local function k_tree_valid(api, node)
    if not node or not kind(api, node.handle, node.kind) then return false end
    if node.children then
        for i, sub in ipairs(node.children) do
            if at(node.handle, i) ~= sub.handle
                or read(function() return api.GetParent(sub.handle) end) ~= node.handle
                or not k_tree_valid(api, sub) then return false end
        end
        if at(node.handle, #node.children+1) ~= nil then return false end
    end
    return true
end

local function k_members(r)
    return not r.tree or (r.tree.handle == r.label and k_tree_valid(r.api, r.tree))
end

local function k_attached(r)
    if not k_same(r) then return false end
    local third = at(r.column, 3)
    return (third == nil or third == r.label) and at(r.column, 4) == nil
        and parent(r.api, r.label, "vbox") == r.column and k_members(r)
end

local function k_remove()
    local r = k_owned
    if not r then log("K: no test label tracked"); return end
    if not k_attached(r) then
        log("K remove refused: window closed or layout changed; no handles touched")
        log("Reopen the same K window and use /targetprobe kremove, or reload interface")
        return
    end
    local api = r.api
    local detached = call(api.Detach, r.label)
    local ok, p = pcall(api.GetParent, r.label)
    if not detached or not ok or p ~= nil or not k_same(r) or at(r.column, 3) ~= nil
        or not k_members(r) then
        log("K remove stopped: detachment not verified; reload interface")
        return
    end
    if not call(api.Destroy, r.label) then log("K destroy failed; reload interface"); return end
    k_owned = nil
    if not call(api.Refresh, r.column) or not k_same(r) or at(r.column, 3) ~= nil then
        log("K test label removed, but layout refresh not verified")
        return
    end
    log("K test " .. (r.tree and "panel" or "label")
        .. " removed; native heading, faction list and buttons unchanged")
end

local function k_font(w)
    local font = read(function() return w.font end)
    local numeric = (type(font) == "number" or type(font) == "string") and tonumber(font)
    local explicit = (numeric and numeric > 0 and numeric < math.huge)
        or (not numeric and type(font) == "string" and #font > 0 and #font <= 128
            and not font:find("[%c\127]"))
    return explicit and font or nil, numeric, explicit
end

-- Compare style attributes without printing native texture names
-- or extracting assets. The stock stationtoggle factory worked for
-- chat; stationbutton is the analogous candidate for native buttons.
local function k_button_style(name, w)
    log("K " .. name .. " font=" .. font_value(w, "font")
        .. " fg=" .. layout_value(read(function() return w.fgcolor end))
        .. " bg=" .. layout_value(read(function() return w.bgcolor end))
        .. " expand=" .. layout_value(read(function() return w.expand end))
        .. " raster=" .. layout_value(read(function() return w.rastersize end)))
    local values = {}
    for _, key in ipairs({"image", "impress", "iminactive", "immouseover", "uv", "centeruv"}) do
        values[#values+1] = key .. "=" .. shape(read(function() return w[key] end))
    end
    log("K " .. name .. " style: " .. table.concat(values, " "))
end

-- Native layout attributes turned out not to equalize the cells.
-- Parse only actual, positive dimensions from the currently mapped
-- UI; never use a hard-coded size or convert logical units to pixels.
local function k_dimensions(value)
    if type(value) ~= "string" then return end
    local w, h = value:match("^%s*(%d+)%s*[xX]%s*(%d+)%s*$")
    w, h = tonumber(w), tonumber(h)
    if w and h and w > 0 and h > 0 and w < math.huge and h < math.huge then return w, h end
end

local function k_make_panel(r, font, vbox_test, native_test)
    local api = r.api
    local factory = type(read(function() return api.stationbutton end)) == "function"
        and "stationbutton" or "button"
    -- Use the game's own higher-level constructor if exposed, not a
    -- copied texture or a hand-drawn imitation of a native button.
    log("K button factory=" .. factory .. "; stationbutton="
        .. type(read(function() return api.stationbutton end)))
    local background = native_test and "stationsubsubframebg"
        or vbox_test and "vbox" or type(read(function() return api.backgroundbox end)) == "function"
        and "backgroundbox" or type(read(function() return api.flatframe end)) == "function"
        and "flatframe" or "frame"
    local capabilities = {}
    for _, name in ipairs({"backgroundbox", "flatframe", "stationframe", "canvas",
        "image", "imagergb", "imagergba", "normalizer", "gridbox"}) do
        capabilities[#capabilities+1] = name .. "=" .. type(read(function() return api[name] end))
    end
    log("K background factory=" .. background .. "; " .. table.concat(capabilities, " "))
    local color_api = {}
    for _, name in ipairs({"SetHandle", "GetHandle", "SetAttributeHandle",
        "GetAttributeHandle", "LoadImage", "image", "canvas"}) do
        color_api[#color_api+1] = name .. "=" .. type(read(function() return api[name] end))
    end
    log("K color API: " .. table.concat(color_api, " "))
    for _, name in ipairs({factory, "hbox", "vbox", background}) do
        if type(read(function() return api[name] end)) ~= "function" then
            log("K panel: native " .. name .. " constructor unavailable; nothing changed")
            return
        end
    end
    local button_font = k_font(r.native_button)
    local reference_size = read(function() return r.native_button.size end)
    local reference_raster = read(function() return r.native_button.rastersize end)
    if not k_dimensions(reference_size) then reference_size = nil end
    if not k_dimensions(reference_raster) then reference_raster = nil end
    log("K native button reference: size=" .. layout_value(reference_size)
        .. " raster=" .. layout_value(reference_raster))
    -- Derive spacing from the current native button gap or mapped
    -- heading height. Never impose a fixed physical button size.
    local native_gap = read(function() return r.buttons1.gap end)
    local gap = (type(native_gap) == "number" or type(native_gap) == "string") and tonumber(native_gap)
    if not gap or not (gap > 0 and gap < math.huge) then gap = nil end
    local raster = read(function() return r.heading.rastersize end)
    local height = type(raster) == "string" and tonumber(raster:match("^%s*%d+%s*[xX]%s*(%d+)%s*$"))
    if not gap and height and height > 0 then gap = math.max(1, math.floor(height/3 + 0.5)) end
    local padding = gap and math.ceil(gap * 1.5)
    local vertical = gap and math.max(1, math.floor(gap/2 + 0.5))
    local margin = padding and tostring(padding) .. "x" .. tostring(padding)
    local dark = "24 32 40"
    local roots, created = {}, {}
    local function discard()
        -- Only destroy disjoint, verified detached subtrees. If a
        -- constructor returned an unverified relation, leave it alone.
        for node, _ in pairs(roots) do
            local ok, p = pcall(api.GetParent, node.handle)
            if ok and p == nil and k_tree_valid(api, node) then call(api.Destroy, node.handle) end
        end
    end
    local function make(class, opts, children, constructor)
        for i, child in ipairs(children or {}) do
            if not roots[child] then return end
            local ok, p = pcall(api.GetParent, child.handle)
            if not ok or p ~= nil or not k_tree_valid(api, child) then return end
            opts[i] = child.handle
        end
        local w = read(function() return api[constructor or class](opts) end)
        if native_test and constructor == background then
            local actual = type(w) == "userdata" and read(function() return api.GetType(w) end)
            log("K native styled factory returned " .. (actual == "frame" and "frame"
                or actual == "vbox" and "vbox" or actual == "hbox" and "hbox"
                or actual == "cbox" and "cbox" or "unverified type"))
            if actual ~= "frame" and actual ~= "vbox" and actual ~= "hbox" and actual ~= "cbox" then
                return
            end
            class = actual
        end
        if not kind(api, w, class) or created[w] then return end
        local ok, p = pcall(api.GetParent, w)
        if not ok or p ~= nil then return end
        local node = {handle = w, kind = class, children = children}
        created[w] = true
        if not k_tree_valid(api, node) then return end
        for _, child in ipairs(children or {}) do roots[child] = nil end
        roots[node] = true
        return node
    end
    local function label(title, color)
        return make("label", {title = title, fgcolor = color,
            font = font, expand = "HORIZONTAL"})
    end
    local function button(title)
        local opts = {title = title, font = button_font, expand = "NO",
            action = function()
                log("K test button clicked: " .. title .. " (no game or server action)")
                return read(function() return api.DEFAULT end)
            end}
        -- Copy the current native logical size when available;
        -- otherwise copy the native raster size, not a fixed width.
        if reference_size then opts.size = reference_size
        elseif reference_raster then opts.rastersize = reference_raster end
        return make("button", opts, nil, factory)
    end
    local function pair(a, b)
        local left = button(a)
        local right = left and button(b)
        if not right then return end
        -- Start compact, with an optional native fill. Equalize from
        -- actual mapped button measurements before trying expansion.
        local children = {left, right}
        if type(read(function() return api.fill end)) == "function" then
            local fill = make("fill", {})
            if not fill then return end
            children[3] = fill
        end
        return make("hbox", {expand = "HORIZONTAL", gap = gap}, children)
    end
    local children = {}
    local function add(node)
        if not node then return false end
        children[#children+1] = node
        return true
    end
    if not add(label("SKYNET - test", "255 180 85"))
        or not add(label("Standing: Ally", "116 222 134"))
        or not add(pair("Ally", "Neutral"))
        or not add(pair("KOS", "Clear"))
        or not add(label(" ", "195 213 220"))
        or not add(label("Warranty: 02:34:00", "195 213 220"))
        or not add(pair("Grant...", "Revoke")) then
        discard()
        log("K panel: construction not verified; reload interface")
        return
    end
    local content_opts = {expand = "HORIZONTAL", gap = vertical, margin = margin}
    if not native_test then content_opts.bgcolor = dark end
    local content = make("vbox", content_opts, children)
    -- Use a real VO factory without overriding its background, border,
    -- texture, or font. Require the exact owned content as its only child.
    local framed = content
    if native_test then
        framed = content and make("frame", {expand = "HORIZONTAL"}, {content}, background)
    elseif not vbox_test then
        local frame_opts = {expand = "HORIZONTAL", bgcolor = dark}
        if background == "frame" then frame_opts.border = "NO" end
        framed = content and make(background, frame_opts, {content})
    end
    local spacer = framed and label(" ", "195 213 220")
    local root = spacer and make("vbox", {expand = "HORIZONTAL", gap = 0, margin = "0x0"},
        {spacer, framed})
    if not root then
        discard()
        log("K panel: container construction not verified; reload interface")
        return
    end
    r.tree, r.probe_frame, r.probe_content = root, framed.handle, content.handle
    r.vbox_test = vbox_test and not native_test
    r.native_test = native_test
    r.probe_header = children[1].handle
    r.probe_rows = {children[3], children[4], children[7]}
    r.probe_button = children[3].children[1].handle
    r.probe_buttons = {}
    for _, row in ipairs(r.probe_rows) do
        for i = 1, 2 do r.probe_buttons[#r.probe_buttons+1] = row.children[i].handle end
    end
    return root.handle
end

local function k_align_grid(r)
    local function measurements(attribute)
        local maxw, maxh, minw, minh
        for _, w in ipairs(r.probe_buttons) do
            local width, height = k_dimensions(read(function() return w[attribute] end))
            if not width then return end
            maxw, maxh = math.max(maxw or width, width), math.max(maxh or height, height)
            minw, minh = math.min(minw or width, width), math.min(minh or height, height)
        end
        return maxw, maxh, maxw-minw <= 1 and maxh-minh <= 1
    end
    local function set_all(attribute, value)
        if not k_attached(r) then return false end
        for _, w in ipairs(r.probe_buttons) do
            if not call(function() w[attribute] = value end) then return false end
        end
        return call(r.api.Refresh, r.column) and k_attached(r)
    end
    local width, height, equal = measurements("rastersize")
    if not width then log("K grid: native raster measurements unavailable"); return k_attached(r) end
    if not equal then
        log("K grid: equalize measured natural rasters to " .. width .. "x" .. height)
        if not set_all("rastersize", width .. "x" .. height) and not k_attached(r) then return false end
        width, height, equal = measurements("rastersize")
        if not equal then
            -- Some VO controls use logical SIZE rather than RASTERSIZE.
            -- Measure in that attribute's own units, do not assume pixels.
            local sw, sh = measurements("size")
            if sw then
                log("K grid: try measured logical size " .. sw .. "x" .. sh)
                if not set_all("size", sw .. "x" .. sh) and not k_attached(r) then return false end
                width, height, equal = measurements("rastersize")
            end
        end
    end
    if equal then
        -- Only expand after equalizing the natural widths. If the native
        -- allocator introduces unequal cells again, retain compact sizes.
        if not set_all("expand", "HORIZONTAL") and not k_attached(r) then return false end
        local _, _, expanded_equal = measurements("rastersize")
        if not expanded_equal then
            log("K grid: expansion uneven; retain compact equal-width controls")
            if not set_all("expand", "NO") and not k_attached(r) then return false end
        end
    end
    local _, _, final_equal = measurements("rastersize")
    log("K grid uniform=" .. (final_equal and "YES" or "NO"))
    return k_attached(r)
end

local function k_add(panel_test, vbox_test, native_test)
    if k_owned then log("K: test label already tracked; remove or reload interface first"); return end
    local api = visual_api()
    local r = api and k_layout(api)
    if not r or at(r.column, 3) ~= nil then
        log("K: expected open character-info layout not verified; nothing changed")
        return
    end
    -- Unlike flight HUD labels, K may use an inherited/default font
    -- or an explicit named font. Never substitute a fixed pixel size.
    local font, numeric, explicit = k_font(r.heading)
    log("K: right column verified; native heading font=" .. font_value(r.heading, "font")
        .. "; " .. (explicit and "copy explicit" or "inherit default"))
    log("K heading face=" .. font_value(r.heading, "fontface")
        .. " size=" .. font_value(r.heading, "fontsize")
        .. " raster=" .. layout_value(read(function() return r.heading.rastersize end)))
    local w
    if panel_test then
        w = k_make_panel(r, font, vbox_test, native_test)
        if not w then return end
    else
        w = read(function()
            return api.label({title = "SKYNET - test", font = font,
                fgcolor = "255 180 85", expand = "HORIZONTAL"})
        end)
        if not kind(api, w, "label") then log("K label creation not verified; reload interface"); return end
    end
    local parent_ok, p = pcall(api.GetParent, w)
    if not parent_ok or p ~= nil then log("K label not verified detached; reload interface"); return end
    r.label, k_owned = w, r
    local appended = call(api.Append, r.column, w)
    if not appended or not k_attached(r) then
        if k_attached(r) then
            k_remove()
        else
            local ok, current_parent = pcall(api.GetParent, w)
            if ok and current_parent == nil and k_same(r) and at(r.column, 3) == nil
                and k_members(r) and call(api.Destroy, w) then k_owned = nil end
        end
        log("K append not verified; reload interface if a test row remains")
        return
    end
    local mapped, result = call(api.Map, w)
    if not mapped or (type(result) == "number" and result ~= 0)
        or not call(api.Refresh, r.column) or not k_attached(r) then
        log("K map/refresh failed; attempting verified removal")
        k_remove()
        return
    end
    if panel_test and not k_align_grid(r) then
        log("K grid resize not verified; attempting removal")
        k_remove()
        return
    end
    local reference = panel_test and r.probe_header or w
    local actual = read(function() return reference.font end)
    local value = (type(actual) == "number" or type(actual) == "string") and tonumber(actual)
    log("K test " .. (panel_test and "panel" or "label")
        .. " appended; native heading, faction list and buttons unchanged")
    local matched = explicit and (actual == font
        or (numeric and value and math.abs(value-numeric) < 0.01))
    log("K label font=" .. font_value(reference, "font") .. " match="
        .. (explicit and (matched and "YES" or "NO") or "default/inherited")
        .. " face=" .. font_value(reference, "fontface")
        .. " size=" .. font_value(reference, "fontsize")
        .. " raster=" .. layout_value(read(function() return reference.rastersize end)))
    if panel_test then
        k_button_style("native button", r.native_button)
        k_button_style("test button", r.probe_button)
        for i, row in ipairs(r.probe_rows) do
            log("K grid row " .. i .. " homogeneous="
                .. layout_value(read(function() return row.handle.homogeneous end))
                .. " sizes=" .. layout_value(read(function() return row.children[1].handle.rastersize end))
                .. "," .. layout_value(read(function() return row.children[2].handle.rastersize end)))
        end
        if r.vbox_test then
            log("K plain vbox bg=" .. layout_value(read(function() return r.probe_content.bgcolor end))
                .. " margin=" .. layout_value(read(function() return r.probe_content.margin end))
                .. " gap=" .. layout_value(read(function() return r.probe_content.gap end))
                .. " raster=" .. layout_value(read(function() return r.probe_content.rastersize end))
                .. "; no frame or image")
        else
            if r.native_test then log("K native styled frame; no style overrides") end
            log("K frame bg=" .. layout_value(read(function() return r.probe_frame.bgcolor end))
                .. " content bg=" .. layout_value(read(function() return r.probe_content.bgcolor end))
                .. " border=" .. layout_value(read(function() return r.probe_frame.border end))
                .. " margin=" .. layout_value(read(function() return r.probe_content.margin end)))
            local style = {}
            for _, key in ipairs({"image", "bgimage", "background", "border", "uv", "centeruv"}) do
                style[#style+1] = key .. "=" .. shape(read(function() return r.probe_frame[key] end))
            end
            log("K frame style: " .. table.concat(style, " "))
        end
    end
    local seconds = panel_test and 30 or 20
    if not k_schedule(seconds*1000, k_remove) then
        log("K automatic removal timer unavailable; removing now")
        k_remove()
        return
    end
    log("K test will remove itself in " .. seconds .. " seconds; leave K open")
end

local function k_visual_after(fn)
    if k_schedule(6000, fn) then
        log("Open K now and leave it open for at least 6 seconds")
    end
end

-- Cancel the probe's own pending read on interface unload; VO can
-- destroy its native widgets before plugin cleanup runs.
local register = read(function() return RegisterEvent end)
if type(register) == "function" then
    local lifecycle = {}
    function lifecycle:UNLOAD_INTERFACE()
        k_unloading = true
        cancel_k()
        k_owned = nil
    end
    pcall(register, lifecycle, "UNLOAD_INTERFACE")
    function lifecycle:CHARINFOMENU_TOGGLE(...)
        local capture = k_identity_capture
        if not capture or k_unloading then return end
        capture.count = capture.count + 1
        if #capture.events >= 4 then return end
        local event = {n=select("#", ...), args={}}
        for i=1, math.min(event.n, 6) do
            local value = select(i, ...)
            local typ = type(value)
            local arg = {kind=shape(value)}
            if typ == "number" or typ == "boolean" or typ == "string" and #value <= 256 then
                arg.value = value
            end
            event.args[i] = arg
        end
        capture.events[#capture.events+1] = event
    end
    local registered, result = pcall(register, lifecycle, "CHARINFOMENU_TOGGLE")
    k_identity_event_registered = registered and result ~= false
end

RegisterUserCommand("targetprobe", function(_, args)
    local action = args and args[1]
    local fn = snapshot
    if k_unloading then return end
    if action == "add" then fn = add_row
    elseif action == "brand" then fn = function() add_row("◈ SKYNET", "255 180 85") end
    elseif action == "plain" then fn = function() add_row("SKYNET", "255 180 85") end
    elseif action == "layout" then fn = function() add_row(nil, nil, true) end
    elseif action == "k" then fn = function() k_snapshot("immediate") end
    elseif action == "kafter" then fn = k_after
    elseif action == "kidentity" then fn = k_identity_after
    elseif action == "kfaction" then fn = function() k_visual_after(k_faction_style) end
    elseif action == "kadd" then fn = function() k_visual_after(k_add) end
    elseif action == "kpanel" then fn = function() k_visual_after(function() k_add(true) end) end
    elseif action == "kvbox" then fn = function() k_visual_after(function() k_add(true, true) end) end
    elseif action == "knative" then fn = function() k_visual_after(function() k_add(true, false, true) end) end
    elseif action == "kremove" then fn = function() k_visual_after(k_remove) end
    elseif action == "remove" then fn = remove_row
    elseif action == "status" then fn = status
    elseif action == "typography" then fn = typography
    elseif action == "hide" then fn = function() visibility("NO") end
    elseif action == "show" then fn = function() visibility("YES") end
    elseif action and action ~= "snapshot" then
        log("Usage: /targetprobe [snapshot|add|brand|plain|layout|k|kafter|kidentity|kfaction|kadd|kpanel|kvbox|knative|kremove|remove|status|hide|show|typography]")
        return
    end
    local ok = pcall(fn)
    if not ok then log("Probe stopped by an unexpected error; reload the interface if a row remains") end
end)
log("visual probe v25 loaded; /targetprobe [snapshot|add|brand|plain|layout|k|kafter|kidentity|kfaction|kadd|kpanel|kvbox|knative|kremove|remove|status|hide|show|typography]")
