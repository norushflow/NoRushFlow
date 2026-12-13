local _, Project = ...
Project.Register("Forever", "UI", function(_, UI)
-- Plan only from a snapshot of the widgets Blizzard actually assigned. No
-- calls into the settings provider (even getters can rebuild its caches).
local limits = {6, 7, 5, 2}
local function priority()
    local rotation = Project.rotationNamespace
    local _, class = UnitClass("player")
    local extras = rotation and rotation.RotationExtras
    local core, tools = {}, {}
    if rotation and rotation.ForeverCooldownTemplate then
        local template, _, heals = rotation.ForeverCooldownTemplate()
        local function add(list)
            for _, entry in ipairs(list or {}) do
                for _, id in ipairs(type(entry) == "table" and entry or {entry}) do
                    core[id] = true
                end
            end
        end
        if template then
            add(template.cycle)
            add(template.cd)
            add(template.once)
        end
        if heals and UnitGroupRolesAssigned and UnitGroupRolesAssigned("player") == "HEALER" then
            add(heals.cycle)
            add(heals.cd)
        end
    end
    for _, pair in ipairs(extras and extras.Forever[class] or {}) do
        tools[pair[1]] = (pair[2] == "kick" or pair[2] == "def") and 1 or 2
    end
    return core, tools
end

local function base(id)
    if id and FindBaseSpellByID then
        local ok, value = pcall(FindBaseSpellByID, id)
        if ok and UI.Public(value) and type(value) == "number" and value > 0 then return value end
    end
    return id
end

function UI.CooldownPlan(catalog, mode, previous)
    local plan = { {}, {}, {}, {}, more = {}, profile = catalog.profile, mode = mode }
    local core, tools = priority()
    local custom = (UI.GetCharacterSettings().cooldownChoices or {})[plan.profile] or {}
    local old, candidates = {}, {}
    if previous and previous.profile == plan.profile and previous.mode == mode then
        for row = 1, 4 do
            for index, item in ipairs(previous[row]) do old[item.key] = index end
        end
    end
    local seen = {{}, {}}
    for lane, entries in ipairs(catalog) do
        for _, entry in ipairs(entries) do
            local id, info = entry.id, entry.info
            if info.isKnown and not info.isInvisible then
                local spell = base(info.spellID)
                local override = base(info.overrideSpellID)
                local family = spell or override or ("cd"..id)
                local kind = lane <= 2 and 1 or 2
                local key = kind.."/"..family
                local choice = mode == "auto" and custom[key]
                local row, weight = lane, 3
                local alert = entry.alert
                if mode == "auto" then
                    if kind == 1 then
                        -- A linked aura can identify a class ability, but two actions
                        -- sharing a proc need not be the same spell.
                        local main, utility = core[spell] or core[override], tools[spell] or tools[override]
                        for _,linked in ipairs(info.linkedSpellIDs or {}) do
                            local rank = base(linked)
                            main, utility = main or core[rank], utility or tools[rank]
                        end
                        if main then row, weight = 1, 1
                        elseif utility then row, weight = 2, utility end
                    elseif info.selfAura == false and lane == 4 then
                        row, weight = 4, 1
                    end
                    if choice == "pin" then weight = 0 end
                    if alert then weight = -1 end
                end
                local duplicate = seen[kind][family] or seen[kind][override]
                if mode == "own" or alert or not duplicate then
                    seen[kind][family] = true
                    if override then seen[kind][override] = true end
                    candidates[#candidates+1] = {id=id, frame=entry.frame, key=key, spell=info.overrideSpellID or info.spellID,
                        row=row, weight=weight, choice=choice, alert=alert, order=#candidates+1, previous=old[key]}
                end
            end
        end
    end
    if mode == "auto" then
        table.sort(candidates, function(a,b)
            if a.weight ~= b.weight then return a.weight < b.weight end
            local x, y = a.previous or 1000, b.previous or 1000
            if x ~= y then return x < y end
            return a.order < b.order
        end)
    end
    for _, item in ipairs(candidates) do
        local row = plan[item.row]
        if mode == "auto" and not item.alert and (item.choice == "hide" or #row >= limits[item.row]) then
            row = plan.more
        end
        row[#row+1] = item
    end
    return plan
end
end)
