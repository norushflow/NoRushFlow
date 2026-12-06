local _, Project = ...
-- Character overview model shared by Retail and Forever: number/text guards, time formats,
-- filtering, sorting and class statistics. No WoW frames, so it runs in plain Lua tests.
-- The clients keep their own snapshot code (rested XP, professions) and all drawing.
local Model = {}
Project.CharactersModel = Model

local function isSecret(value) return issecretvalue and issecretvalue(value) end

function Model.SafeStr(x)
    if isSecret(x) then return "—" end
    return (x and x ~= "" and x) or "—"
end

function Model.SafeNum(x)
    if isSecret(x) then return 0 end
    x = tonumber(x)
    return x or 0
end

function Model.Round1(x) return math.floor((x * 10) + 0.5) / 10 end

-- "3d 4h"; "—" for no time.
function Model.SecToDH(sec)
    sec = Model.SafeNum(sec)
    if sec <= 0 then return "—" end
    local d = math.floor(sec / 86400)
    local h = math.floor((sec % 86400) / 3600)
    return string.format("%dd %dh", d, h)
end

function Model.SecToDHM(sec)
    sec = Model.SafeNum(sec)
    local d = math.floor(sec / 86400)
    local rem = sec % 86400
    local h = math.floor(rem / 3600)
    rem = rem % 3600
    local m = math.floor(rem / 60)
    return string.format("%dd %dh %dm", d, h, m)
end

-- A click on the active sort column flips the direction, another column starts descending.
function Model.ToggleSort(state, key)
    if state.key == key then
        state.asc = not state.asc
    else
        state.key = key
        state.asc = false
    end
end

-- flt: {class, faction, prof}; the profession matches either of the two slots.
function Model.MatchesFilters(c, flt)
    if flt.class and c.class ~= flt.class then return false end
    if flt.faction and c.faction ~= flt.faction then return false end
    if flt.prof then
        if c.prof1_name ~= flt.prof and c.prof2_name ~= flt.prof then return false end
    end
    return true
end

-- Playtime per class, longest first.
function Model.ClassStats(chars)
    local stats = {}
    for _, c in pairs(chars) do
        if c.class and c.playtime_sec then
            stats[c.class] = (stats[c.class] or 0) + Model.SafeNum(c.playtime_sec)
        end
    end
    local sorted = {}
    for classTag, seconds in pairs(stats) do sorted[#sorted + 1] = {class = classTag, time = seconds} end
    table.sort(sorted, function(a, b) return a.time > b.time end)
    return sorted
end

local NUMERIC = {level = true, ilvl = true, restxp_pct = true, playtime_sec = true}

-- chars: map of snapshots. opts.value(c, key) gives the cell value; opts.rested(c, now) (optional)
-- gives the estimated rested XP percent, which then also drives the "restxp_pct" sort.
-- Returns the sorted list and the rested values per character.
function Model.BuildSortedList(chars, filters, sort, opts)
    local list, values, rested = {}, {}, {}
    local now = opts.now or time()
    local key, asc = sort.key, sort.asc
    local numeric = NUMERIC[key] == true
    for _, c in pairs(chars) do
        if c and c.name and c.realm and Model.MatchesFilters(c, filters) then
            local value = opts.value(c, key)
            if opts.rested then
                rested[c] = opts.rested(c, now)
                if key == "restxp_pct" then value = rested[c] or -1 end
            end
            values[c] = numeric and Model.SafeNum(value) or tostring(Model.SafeStr(value))
            list[#list + 1] = c
        end
    end
    table.sort(list, function(a, b)
        local av, bv = values[a], values[b]
        if av == bv then
            local ar, br = a.realm or "", b.realm or ""
            if ar == br then return (a.name or "") < (b.name or "") end
            return ar < br
        end
        if asc then return av < bv end
        return av > bv
    end)
    return list, rested
end

-- Equipped item level from the first source that returns a usable number, else nil (the caller keeps
-- the last stored value). Sources, in order: average() the game's own average, paperdoll() the
-- paper-doll value, slots() a list of per-slot item levels, averaged here.
function Model.ItemLevel(sources)
    local function usable(v) return type(v) == "number" and not isSecret(v) and v > 0 end
    for _, name in ipairs({"average", "paperdoll"}) do
        local fn = sources[name]
        if fn then
            local ok, value = pcall(fn)
            if ok and usable(value) then return math.floor(value + 0.5) end
        end
    end
    if sources.slots then
        local ok, levels = pcall(sources.slots)
        if ok and type(levels) == "table" then
            local total, count = 0, 0
            for _, level in ipairs(levels) do
                if usable(level) then total, count = total + level, count + 1 end
            end
            if count > 0 then return math.floor(total / count + 0.5) end
        end
    end
end
