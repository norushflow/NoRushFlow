-- Ring menu: storage, secure attributes and the restricted selection snippet (Retail and Forever).
local env_map = 1
local function run(client)
    local frames, wraps, hooks = {}, {}, {}
    local function frame(name)
        local object = {attributes = {}, events = {}, name = name}
        return setmetatable(object, {__index = function(self, key)
            if key == "SetAttribute" then return function(_, k, v) self.attributes[k] = v end end
            if key == "GetAttribute" then return function(_, k) return self.attributes[k] end end
            if key == "RegisterEvent" then return function(_, e) self.events[e] = true end end
            if key == "SetScript" then return function(_, s, h) self[s] = h end end
            if key == "HookScript" then return function(_, s, h) hooks[#hooks + 1] = {self, s, h} end end
            if key == "GetEffectiveScale" then return function() return 1 end end
            if key == "IsShown" then return function() return self.shown == true end end
            if key == "Show" then return function() self.shown = true end end
            if key == "Hide" then return function() self.shown = false if self.OnHide then self.OnHide(self) end end end
            if key == "SetCooldown" then return function(_, s, d) self.cd = {s, d} end end
            if key == "SetCooldownFromDurationObject" then return function(_, o) self.cd = {object = o} end end
            if key == "Clear" then return function() self.cd = nil end end
            if key == "UnregisterAllEvents" then return function() self.events = {} end end
            if type(key) == "string" and key:match("^Create") then return function() return frame("sub") end end
            if type(key) == "string" and key:match("^%u") then return function() end end
        end})
    end
    local spells = {[133] = "Fireball", [116] = "Frostbolt", [150544] = "Zufälliges Lieblingsreittier herbeirufen"}
    local env = setmetatable({
        GetLocale = function() return "deDE" end,
        UIParent = frame("UIParent"),
        InCombatLockdown = function() return false end,
        GetTime = function() return 100 end,
        GetCursorPosition = function() return 500, 400 end,
        CreateFrame = function(_, name)
            local f = frame(name)
            frames[#frames + 1] = f
            return f
        end,
        SecureHandlerWrapScript = function(f, script, _, body) wraps[f] = {script, body} end,
        GetSpellInfo = function(value)
            local id = tonumber(value)
            if not id then for k, v in pairs(spells) do if v == value then id = k end end end
            if spells[id] then return spells[id], nil, 1, 0, 0, 0, id end
        end,
        C_MountJournal = {GetMountInfoByID = function(id) if id == 42 then return "Schneller Greif", 32242, 4 end end},
        GetItemInfoInstant = function(value) return tonumber(value) end,
        GetItemInfo = function(id) return "Item " .. id end,
        GetItemIcon = function() return 2 end,
        GetMacroInfo = function(name) if name == "Heal" then return "Heal", 3 end end,
        SlashCmdList = {},
        C_Housing = {
            GetPlayerOwnedHouses = function() end,
            IsInsideHouseOrPlot = function() return false end,
            DoesFactionMatchNeighborhood = function(guid) return guid == "hood-mine" end,
        },
        ToggleAllBags = function() end,
        C_AddOns = {LoadAddOn = function() end},
        C_Map = {GetBestMapForUnit = function() return env_map end},
        LFDMicroButton = {},
        KeybindFrames_InQuickKeybindMode = function() return false end,
        ToggleGroupFinderFrame = function() end,
        -- Forever case: the button exists, its OnClick needs CanShowEncounterJournal, which is missing.
        EJMicroButton = {},
        ToggleEncounterJournal = function() end,
    }, {__index = _G})
    env._G = env
    local registered
    local project = {client = client, Register = function(target, component, load)
        assert(target == "Both" and component == "NRF")
        registered = load
    end}
    local chunk = setfenv and setfenv(assert(loadfile("Shared/Modules/Ring.lua")), env)
        or assert(loadfile("Shared/Modules/Ring.lua", "t", env))
    chunk("NoRushFlow", project)
    assert(env.BINDING_HEADER_NORUSHFLOWRING and env["BINDING_NAME_CLICK NoRushFlowRing8:LeftButton"])
    local nrf = {db = {rings = {list = {
        {name = "Kampf", entries = {
            {kind = "spell", id = 133}, {kind = "item", id = 6948}, {kind = "macro", id = "Heal"},
            {kind = "macro", text = "/sit\n/wave"}, {kind = "system", id = "bags"},
            {kind = "system", id = "lfd"}, {kind = "toy", id = 1}, {kind = "mount", id = 0},
            {kind = "system", id = "journal"}, {kind = "mount", id = 42}, {kind = "system", id = "macros"},
            {kind = "system", id = "housetele"},
        }},
    }}}, Message = function() end}
    registered("NoRushFlow", nrf)
    nrf.LoadRings()
    assert(env.SlashCmdList.NRFRING)

    local button = env.NoRushFlowRing1 or frames[2]
    for _, f in ipairs(frames) do if f.name == "NoRushFlowRing1" then button = f end end
    local attrs = button.attributes
    assert(attrs.useOnKeyDown == false and wraps[button][1] == "OnClick")
    -- Forever offers only its micro menu: the bags entry is skipped there, the group finder kept.
    local expected = client == "Retail" and 10 or 6
    assert(attrs["nrf-n"] == expected, "entries " .. tostring(attrs["nrf-n"]))
    assert(attrs["nrf-t1"] == "spell")
    assert(attrs["nrf-v1"] == (client == "Retail" and 133 or "Fireball"))
    assert(attrs["nrf-v2"] == "item:6948" and attrs["nrf-k3"] == "macro" and attrs["nrf-v3"] == "Heal")
    assert(attrs["nrf-k4"] == "macrotext" and attrs["nrf-v4"] == "/sit\n/wave")
    assert(attrs["nrf-k5"] == "macrotext")
    assert(attrs["nrf-v5"] == (client == "Retail" and "/run ToggleAllBags()" or "/click LFDMicroButton"))
    if client == "Retail" then
        assert(attrs["nrf-v6"] == "/click LFDMicroButton")
        assert(attrs["nrf-t7"] == "toy" and attrs["nrf-v7"] == 1)
        -- Mounts are summoned by name like a macro; the spell ID alone does nothing.
        assert(attrs["nrf-v8"] == "/cast Zufälliges Lieblingsreittier herbeirufen")
        assert(attrs["nrf-k9"] == "macrotext" and attrs["nrf-v9"] == "/cast Schneller Greif")
    end
    -- The adventure guide button is skipped while a function its OnClick calls is missing.
    local macros = expected
    assert(attrs["nrf-t" .. macros] == "macro" and attrs["nrf-k" .. macros] == "macrotext")
    assert(attrs["nrf-v" .. macros]:find("Blizzard_MacroUI", 1, true) and attrs["nrf-v" .. macros]:find("InCombatLockdown", 1, true))
    assert(#attrs["nrf-v" .. macros] <= 255, "macro text limit")
    assert(attrs["nrf-t" .. (expected + 1)] == nil)
    -- Housing teleport: only on Retail and only once the player's plot is known.
    local events
    for _, f in ipairs(frames) do if f.events.PLAYER_HOUSE_LIST_UPDATED then events = f end end
    if client == "Forever" then
        assert(events == nil, "Forever has no housing event")
    else
        assert(events and events.events.PLAYER_LOGIN)
        local before = attrs["nrf-n"]
        -- A plot of the other faction is ignored; the list may also be a single record.
        events.OnEvent(events, "PLAYER_HOUSE_LIST_UPDATED", {{houseGUID = "h0", neighborhoodGUID = "hood-other", plotID = 1}})
        assert(attrs["nrf-n"] == before and attrs["nrf-t" .. (before + 1)] == nil)
        events.OnEvent(events, "PLAYER_HOUSE_LIST_UPDATED",
            {{houseGUID = "h0", neighborhoodGUID = "hood-other", plotID = 1},
             {houseGUID = "h1", neighborhoodGUID = "hood-mine", plotID = 7}})
        local slice = before + 1
        assert(attrs["nrf-n"] == slice and attrs["nrf-t" .. slice] == "teleporthome")
        assert(attrs["nrf-k" .. slice] == "house-guid" and attrs["nrf-v" .. slice] == "h1")
        assert(attrs["nrf-hn" .. slice] == "hood-mine" and attrs["nrf-hp" .. slice] == 7)
        expected = slice
        -- In the housing zone the same slice returns instead; the zone events refresh it.
        assert(events.events.ZONE_CHANGED_NEW_AREA and events.events.PLAYER_ENTERING_WORLD)
        env_map = 2352
        events.OnEvent(events, "ZONE_CHANGED_NEW_AREA")
        assert(attrs["nrf-t" .. slice] == "returnhome" and attrs["nrf-k" .. slice] == "nrf-return")
        assert(attrs["nrf-n"] == slice and attrs["nrf-hn" .. slice] == nil)
        env_map = 1
        events.OnEvent(events, "ZONE_CHANGED_NEW_AREA")
        assert(attrs["nrf-t" .. slice] == "teleporthome" and attrs["nrf-v" .. slice] == "h1")
    end
    assert(env["BINDING_NAME_CLICK NoRushFlowRing1:LeftButton"] == "Ring 1: Kampf")

    -- Cooldowns on the open ring: duration object for spells, plain numbers for items and the teleport.
    do
        local hook
        for _, h in ipairs(hooks) do if h[1] == button and h[2] == "OnAttributeChanged" then hook = h[3] end end
        assert(hook)
        env.C_Spell = {GetSpellCooldownDuration = function() return "duration-object" end}
        env.C_Item = {GetItemCooldown = function(id) if id == 6948 then return 50, 30, true end return 0, 0, true end}
        if client == "Retail" then env.C_Housing.GetVisitCooldownInfo = function() return {startTime = 60, duration = 900} end end
        hook(button, "nrf-open", true)
        local cooldowns = {}
        for _, f in ipairs(frames) do if f.events.SPELL_UPDATE_COOLDOWN then cooldowns.watcher = f end end
        assert(cooldowns.watcher and cooldowns.watcher.events.BAG_UPDATE_COOLDOWN, "events only while the ring is open")
        local seen = {}
        for _, f in ipairs(frames) do if f.cd then seen[#seen + 1] = f.cd end end
        local spell, item, teleport
        for _, c in ipairs(seen) do
            if c.object == "duration-object" then spell = true end
            if c[1] == 50 and c[2] == 30 then item = true end
            if c[1] == 60 and c[2] == 900 then teleport = true end
        end
        assert(spell and item, "spell and item cooldowns shown")
        -- Clients without the duration object or C_Spell cooldowns fall back to the plain functions.
        env.C_Spell = {}
        env.GetSpellCooldown = function() return 70, 20, 1 end
        env.C_Item = nil
        env.C_Container = {GetItemCooldown = function() return 80, 40, 1 end}
        for _, f in ipairs(frames) do f.cd = nil end
        hook(button, "nrf-open", true)
        local legacySpell, legacyItem
        for _, f in ipairs(frames) do
            if f.cd and f.cd[1] == 70 and f.cd[2] == 20 then legacySpell = true end
            if f.cd and f.cd[1] == 80 and f.cd[2] == 40 then legacyItem = true end
        end
        assert(legacySpell and legacyItem, "legacy cooldown functions")
        assert((teleport == true) == (client == "Retail"), "housing teleport cooldown on Retail only")
    end

    -- Restricted snippet on a handle that reads the cursor in normalised screen coordinates.
    local body = wraps[button][2]
    local snippet = assert((loadstring or load)("local self, button, down = ...\n" .. body))
    if setfenv then setfenv(snippet, {math = math}) end
    local mouse = {.5, .5}
    local handle = {
        GetAttribute = function(_, k) return attrs[k] end,
        SetAttribute = function(_, k, v) attrs[k] = v end,
        GetMousePosition = function() return mouse[1], mouse[2] end,
        GetWidth = function() return 1000 end,
        GetHeight = function() return 1000 end,
    }
    local function press(x, y)
        mouse = {.5, .5}
        assert(snippet(handle, "LeftButton", true) == false and attrs["nrf-open"] == true)
        mouse = {x, y}
        return snippet(handle, "LeftButton", false)
    end
    -- Straight up is slice 1; slices go clockwise.
    assert(press(.5, .7) == nil and attrs.type == "spell" and attrs.spell == attrs["nrf-v1"])
    assert(attrs["nrf-open"] == false and attrs.item == nil)
    local count = attrs["nrf-n"]
    local angle = math.rad(360 / count)
    assert(press(.5 + .2 * math.sin(angle), .5 + .2 * math.cos(angle)) == nil and attrs.item == "item:6948")
    assert(attrs.spell == nil)
    -- Release inside the dead zone cancels.
    assert(press(.505, .505) == false)
    -- The teleport slice hands the secure button its three house attributes.
    if client == "Retail" then
        local last = attrs["nrf-n"]
        local step = math.rad(360 / last * (last - 1))
        assert(press(.5 + .2 * math.sin(step), .5 + .2 * math.cos(step)) == nil)
        assert(attrs.type == "teleporthome" and attrs["house-guid"] == "h1"
            and attrs["house-neighborhood-guid"] == "hood-mine" and attrs["house-plot-id"] == 7)
    end
    -- Entry data comes from the injectable game provider, so describe/action run without the client.
    local game, model = nrf.RingGame, assert(nrf.RingModel)
    game.spell = function(v) return 7, "Testzauber", "icon-spell" end
    game.item = function(v) return 9, "Testitem", "icon-item" end
    game.mount = function(id) return id, "Testreittier", "icon-mount", 55 end
    game.macro = function(id) return "Testmakro", "icon-macro" end
    local name, icon = model.describe({kind = "spell", id = 1})
    assert(name == "Testzauber" and icon == "icon-spell")
    name, icon = model.describe({kind = "item", id = 1})
    assert(name == "Testitem" and icon == "icon-item")
    name, icon = model.describe({kind = "mount", id = 3})
    assert(name == "Testreittier" and icon == "icon-mount")
    name = model.describe({kind = "macro", id = "x"})
    assert(name == "Testmakro")
    local t, k, v = model.action({kind = "spell", id = 1})
    assert(t == "spell" and k == "spell" and v == (client == "Retail" and 7 or "Testzauber"))
    if client == "Retail" then
        t, k, v = model.action({kind = "mount", id = 3})
        assert(t == "macro" and k == "macrotext" and v == "/cast Testreittier")
    end
    game.resolve = function() return nil end
    t = model.action({kind = "system", id = "bags"})
    assert(t == nil, "unavailable system windows give no action")
    -- Empty ring never opens.
    attrs["nrf-n"] = 0
    assert(snippet(handle, "LeftButton", true) == false and attrs["nrf-open"] == false)
end

run("Retail")
run("Forever")
print("ring menu test pass")
