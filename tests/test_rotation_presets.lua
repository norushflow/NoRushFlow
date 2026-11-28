-- Loads the bundled rotation defaults with a small WoW stub and checks data and import logic.
local function load(client, opts)
    local names = opts.names
    local env = setmetatable({
        GetLocale = function() return "deDE" end,
        print = function(text) opts.printed = text end,
        InCombatLockdown = function() return false end,
        UnitClass = function() return opts.className, opts.class end,
        IsPlayerSpell = function(id) return (opts.talents or {})[id] == true end,
        C_Spell = { GetSpellInfo = function(id) return names[id] and { name = names[id] } or nil end },
        GetSpecialization = opts.spec and function() return 1 end,
        GetSpecializationInfo = opts.spec and function() return opts.spec, opts.specName end,
        GetTalentTabInfo = opts.trees and function(tree)
            return opts.trees[tree][1], "icon", opts.trees[tree][2], "file"
        end,
        CreateFrame = function()
            return { RegisterEvent = function() end, SetScript = function(_, _, fn) opts.fire = fn end }
        end,
    }, { __index = _G })
    local loader
    local project = { client = client, Register = function(_, _, fn) loader = fn end }
    local chunk = assert(loadfile("Shared/Modules/NRFRotationPresets.lua"))
    if setfenv then setfenv(chunk, env) end
    chunk("NoRushFlow", project)
    opts.macros = opts.macros or {}
    local NRF = {
        char = {},
        Bars = { MacroLookup = function(key)
            return nil, (opts.macros or {})[key] and "character" or "missing"
        end },
        GetRotationSpells = function()
            local list = {}
            for _, name in ipairs(opts.known) do list[#list + 1] = { name = name, icon = name .. ".tga" } end
            if opts.assistant then list[#list + 1] = { name = "Assistent", icon = 1, assistant = 1229376 } end
            return list
        end,
    }
    loader("NoRushFlow", NRF)
    local stored, synced = {}, 0
    NRF.StartRotationPresets({
        records = function() return stored end,
        sync = function(record) synced = synced + 1; record.body = "macro"; opts.macros[record.key] = true end,
    })
    return NRF, stored, function() return synced end
end

-- Every template entry must be a spell ID or a list of alternatives.
do
    local NRF = load("Retail", { names = {}, known = {}, class = "MAGE" })
    local templates = 0
    local function checkList(list, where)
        assert(type(list) == "table", where)
        for i, entry in ipairs(list) do
            if type(entry) == "table" then
                assert(#entry > 0, where .. " #" .. i)
                for _, id in ipairs(entry) do assert(type(id) == "number" and id > 0, where) end
                assert(entry.x == nil or (type(entry.x) == "number" and entry.x >= 2), where)
            else
                assert(type(entry) == "number" and entry > 0, where .. " #" .. i)
            end
        end
    end
    local function checkTemplate(t, where)
        templates = templates + 1
        assert(t.cycle and #t.cycle > 0, where .. " needs a cycle")
        checkList(t.cycle, where .. ".cycle")
        if t.once then checkList(t.once, where .. ".once") end
        if t.cd then checkList(t.cd, where .. ".cd") end
        if t.heal then checkTemplate(t.heal, where .. ".heal") end
    end
    local heals = {}
    for client, classes in pairs(NRF.RotationPresets) do
        for class, data in pairs(classes) do
            assert(data.start, client .. "." .. class .. " needs a start template")
            local start = type(data.start) == "table" and data.start or data[data.start]
            assert(start, client .. "." .. class .. ".start")
            for key, t in pairs(data) do
                if key == "heal" then
                    assert(data[key] and data[data.heal] and data[data.heal].heal, client .. "." .. class .. ".heal")
                elseif key ~= "start" then
                    checkTemplate(t, client .. "." .. class .. "." .. key)
                    if t.heal then heals[client] = (heals[client] or 0) + 1 end
                end
            end
            if type(data.start) == "table" then checkTemplate(data.start, client .. "." .. class .. ".start") end
        end
    end
    local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
    assert(count(NRF.RotationPresets.Retail) == 13 and count(NRF.RotationPresets.Forever) == 9)
    assert(heals.Retail == 7 and heals.Forever == 5)
    assert(templates > 80)
end

-- Retail Holy Priest: damage and heal sequences, unknown spells skipped, ranks by name.
do
    local names = { [589] = "Schattenwort: Schmerz", [14914] = "Heiliges Feuer", [585] = "Göttliche Pein",
        [33076] = "Gebet der Besserung", [2061] = "Blitzheilung", [2060] = "Heilen" }
    local opts = {
        names = names, class = "PRIEST", className = "Priester", spec = 257, specName = "Heilig",
        known = { "Schattenwort: Schmerz", "Göttliche Pein", "Blitzheilung", "Heilen" },
    }
    local NRF, stored, synced = load("Retail", opts)
    assert(#stored == 2 and synced() == 2)
    local damage, heal = stored[1], stored[2]
    assert(damage.preset == "damage" and damage.label == "Heilig" and damage.resetMode == "combat")
    assert(damage.key == "NRFRot1" and heal.key == "NRFRot2" and NRF.char.rotationSerial == 2)
    assert(#damage.steps == 2 and damage.steps[1].oncePerTarget and not damage.steps[2].oncePerTarget)
    assert(damage.steps[2].icon == "Göttliche Pein.tga")
    assert(heal.preset == "heal" and heal.label == "Heilig – Heilung" and heal.resetMode == "none")
    assert(#heal.steps == 2 and heal.steps[1].mouseover and heal.steps[1].name == "Blitzheilung")

    -- A deleted default comes back as a fresh copy; a deleted macro is recreated.
    table.remove(stored, 2)
    opts.fire(nil, "UPDATE_MACROS")
    assert(#stored == 2 and stored[2].preset == "heal" and stored[2].key == "NRFRot3" and synced() == 3)
    opts.fire(nil, "SPELLS_CHANGED")
    assert(synced() == 3)
    opts.macros.NRFRot1 = nil
    opts.fire(nil, "UPDATE_MACROS")
    assert(synced() == 4 and opts.macros.NRFRot1 and #stored == 2)
    -- An edited default keeps its slot and is no longer overwritten; reset restores the template.
    stored[1] = { label = "Eigene", steps = { stored[1].steps[2] }, key = "NRFRot1", preset = "damage", presetCustom = true }
    NRF.ImportRotationPresets()
    assert(#stored == 2 and stored[1].label == "Eigene" and #stored[1].steps == 1 and synced() == 4)
    NRF.ImportRotationPresets("reset")
    assert(#stored == 2 and stored[1].label == "Heilig" and #stored[1].steps == 2 and synced() == 6)
    -- Switched off: deleted defaults stay deleted.
    NRF.ImportRotationPresets("aus")
    table.remove(stored, 2)
    opts.fire(nil, "SPELLS_CHANGED")
    assert(#stored == 1 and NRF.char.rotationPresetsOff)
end

-- Forever: talent tree with most points, start template before talents, alternatives by rank.
do
    local names = { [589] = "Shadow Word: Pain", [591] = "Smite", [8092] = "Mind Blast",
        [2052] = "Lesser Heal", [2061] = "Flash Heal", [17] = "Power Word: Shield", [1240720] = "Penance" }
    local _, stored = load("Forever", {
        names = names, class = "PRIEST", className = "Priest",
        trees = { { "Discipline", 11 }, { "Holy", 0 }, { "Shadow", 5 } },
        known = { "Shadow Word: Pain", "Smite", "Lesser Heal", "Power Word: Shield" },
    })
    assert(#stored == 2 and stored[1].label == "Discipline")
    local heal = stored[2].steps
    assert(heal[1].name == "Power Word: Shield" and heal[2].name == "Lesser Heal")

    local _, early = load("Forever", {
        names = names, class = "PRIEST", className = "Priest",
        trees = { { "Discipline", 0 }, { "Holy", 0 }, { "Shadow", 0 } },
        known = { "Smite" },
    })
    assert(#early == 1 and early[1].label == "Priest" and #early[1].steps == 2)

    -- Healer classes keep a heal sequence in a damage tree and before the first talent.
    local _, shadow = load("Forever", {
        names = names, class = "PRIEST", className = "Priest",
        trees = { { "Discipline", 0 }, { "Holy", 0 }, { "Shadow", 3 } },
        known = { "Smite", "Lesser Heal", "Power Word: Shield" },
    })
    assert(#shadow == 2 and shadow[1].label == "Shadow" and shadow[2].label == "Shadow – Heilung")
    local _, fresh = load("Forever", {
        names = names, class = "PRIEST", className = "Priest",
        trees = { { "Discipline", 0 }, { "Holy", 0 }, { "Shadow", 0 } },
        known = { "Smite", "Lesser Heal" },
    })
    assert(#fresh == 2 and fresh[2].preset == "heal" and fresh[2].steps[1].name == "Lesser Heal")
end

-- Retail with the Single-Button Assistant: it becomes the fallback of the damage sequence.
do
    local names = { [188389] = "Flammenschock", [188196] = "Blitzschlag" }
    local _, stored = load("Retail", {
        names = names, class = "SHAMAN", className = "Schamane", spec = 262, specName = "Elementar",
        known = { "Flammenschock", "Blitzschlag" }, assistant = true,
    })
    assert(#stored == 1 and stored[1].preset == "damage" and stored[1].fallback == 1229376)
    assert(stored[1].label == "Elementar + Assistent" and #stored[1].steps == 4)
    for _, step in ipairs(stored[1].steps) do assert(not step.assistant) end
end

-- Cooldowns become priority IDs; talent spells count as known by ID; unknown specs pick the
-- class template they know best.
do
    local names = { [1719] = "Tollkühnheit", [107574] = "Avatar", [184367] = "Toben", [23881] = "Blutdurst",
        [85288] = "Wütender Schlag", [5308] = "Hinrichten" }
    local _, stored = load("Retail", {
        names = names, class = "WARRIOR", className = "Krieger", spec = 72, specName = "Furor",
        known = { "Toben", "Blutdurst", "Tollkühnheit" }, talents = { [85288] = true, [107574] = true },
    })
    local record = stored[1]
    assert(record.priority[1] == 1719 and record.priority[2] == 107574 and #record.priority == 2)
    assert(#record.steps == 6 and record.steps[3].name == "Wütender Schlag")

    local _, guessed = load("Retail", {
        names = names, class = "WARRIOR", className = "Krieger", spec = 9999, specName = "Neu",
        known = { "Toben", "Blutdurst", "Wütender Schlag", "Tollkühnheit" },
    })
    assert(guessed[1].label == "Neu" and guessed[1].priority[1] == 1719)
end

-- A character without any usable spell gets no empty sequence.
do
    local _, stored = load("Retail", { names = {}, class = "MAGE", className = "Magier", known = {} })
    assert(#stored == 0)
end
print("rotation presets ok")
