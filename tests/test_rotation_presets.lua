-- Loads the bundled rotation defaults with a small WoW stub and checks data and import logic.
local function load(client, opts)
    local names = opts.names
    local env = setmetatable({
        GetLocale = function() return opts.locale or "deDE" end,
        print = function(text) opts.printed = text end,
        InCombatLockdown = function() return opts.inCombat == true end,
        UnitClass = function() return opts.className, opts.class end,
        UnitLevel = function() return opts.level or 80 end,
        GetSpellLevelLearned = false,
        IsPlayerSpell = function(id) return (opts.talents or {})[id] == true end,
        C_Spell = {
            GetSpellInfo = function(id) return names[id] and { name = names[id] } or nil end,
            GetOverrideSpell = function(id) return (opts.overrides or {})[id] or id end,
            GetSpellLevelLearned = function(id) return (opts.levels or {})[id] or 0 end,
        },
        GetSpecialization = function() return opts.spec and 1 end,
        GetSpecializationInfo = function() return opts.spec, opts.specName end,
        GetTalentTabInfo = opts.trees and function(tree)
            return opts.trees[tree][1], "icon", opts.trees[tree][2], "file"
        end,
        GetMacroInfo = function(index) return index, 1, (opts.bodies or {})[index] end,
        DeleteMacro = function(index) opts.deleted = (opts.deleted or 0) + 1; opts.macros[index] = nil end,
        CreateFrame = function()
            return { RegisterEvent = function() end, SetScript = function(_, _, fn) opts.fire = fn end }
        end,
    }, { __index = _G })
    local loader
    local project = { client = client, Register = function(_, _, fn) loader = fn end,
        Inline = function(_, english) return english end }
    local chunk = assert(loadfile("Shared/Modules/NRFRotationPresets.lua"))
    if setfenv then setfenv(chunk, env) end
    chunk("NoRushFlow", project)
    opts.macros = opts.macros or {}
    local NRF = {
        BlockHelpers = opts.helpers,
        char = {},
        Bars = { MacroLookup = function(key)
            local present = (opts.macros or {})[key]
            return present and opts.bodies and key or nil, present and "character" or "missing"
        end },
        GetRotationSpells = function()
            local list = {}
            for _, name in ipairs(opts.known) do list[#list + 1] = { name = name, icon = name .. ".tga" } end
            if opts.assistant then list[#list + 1] = { name = "Assistent", icon = 1, assistant = 1229376 } end
            return list, opts.bookByID
        end,
    }
    loader("NoRushFlow", NRF)
    local stored, synced = {}, 0
    NRF.StartRotationPresets({
        records = function() return stored, opts.data end,
        serial = function() return NRF.char.rotationSerial or 0 end,
        setSerial = function(n) NRF.char.rotationSerial = n end,
        sync = function(record) synced = synced + 1; record.body = "macro"; opts.macros[record.key] = true end,
    })
    return NRF, stored, function() return synced end
end

-- Every specialization compiles a short rotation; every class has a usable starter.
do
    local NRF = load("Retail", { names = {}, known = {}, class = "MAGE" })
    local starters = {
        Retail = { WARRIOR = 1464, PALADIN = 1279187, HUNTER = 56641, ROGUE = 1752, PRIEST = 585,
            DEATHKNIGHT = 316239, SHAMAN = 188196, MAGE = 116, WARLOCK = 686, MONK = 100780,
            DRUID = 190984, DEMONHUNTER = 162243, EVOKER = 361469 },
        Forever = { WARRIOR = 78, PALADIN = 21084, HUNTER = 2973, ROGUE = 1752, PRIEST = 585,
            SHAMAN = 403, MAGE = 133, WARLOCK = 686, DRUID = 5176 },
    }
    local function learn(template, names, known)
        assert(#template.cycle >= 1 and #template.cycle <= 9)
        assert(#(template.once or {}) <= 3 and #(template.cd or {}) <= 2)
        for _, list in ipairs({template.cycle, template.once or {}, template.cd or {}}) do
            for _, entry in ipairs(list) do
                for _, spell in ipairs(type(entry) == "table" and entry or {entry}) do
                    assert(type(spell) == "number" and spell > 0)
                    if not names[spell] then
                        names[spell] = "Spell " .. spell
                        known[#known + 1] = names[spell]
                    end
                end
            end
        end
    end
    local counts = {}
    for client, classes in pairs(NRF.RotationPresets) do
        counts[client] = 0
        for class, data in pairs(classes) do
            local first = assert(starters[client][class], class)
            local _, starter = load(client, { class = class, className = class,
                names = {[first] = "Starter"}, known = {"Starter"} })
            assert(starter[1] and starter[1].steps[1].name == "Starter", client .. "." .. class)
            for spec, template in pairs(data) do
                if type(spec) == "number" then
                    counts[client] = counts[client] + 1
                    local names, known = {}, {}
                    learn(template, names, known)
                    if template.heal then learn(template.heal, names, known) end
                    local trees = {{"Tree 1", 0}, {"Tree 2", 0}, {"Tree 3", 0}}
                    if client == "Forever" then trees[spec][2] = 10 end
                    local _, stored = load(client, {
                        class = class, className = class, names = names, known = known, assistant = true,
                        spec = client == "Retail" and spec or nil, specName = "Selected", trees = trees,
                    })
                    local label = client == "Retail" and "Selected" or trees[spec][1]
                    assert(stored[1] and stored[1].label == label,
                        client .. "." .. class .. "." .. spec)
                    local damage = stored[1]
                    local cooldowns = template.cd or {}
                    local opener = #(template.once or {})
                    local assistantCount = client == "Retail" and 1 or 0
                    assert(not damage.fallback and not damage.priority)
                    if template.blocks then
                        -- One step per macro block, the assistant as the last block.
                        assert(#damage.steps == #template.blocks + (template.blocks.assisted and 0 or assistantCount), "block steps")
                        for _, step in ipairs(damage.steps) do
                            assert(step.macro and #step.macro <= 255 and step.macro:find("/cast ", 1, true))
                        end
                    else
                        assert(#damage.steps == #template.cycle + opener + #cooldowns + assistantCount)
                    end
                    for i, cooldown in ipairs(template.blocks and {} or cooldowns) do
                        local id = type(cooldown) == "table" and cooldown[1] or cooldown
                        assert(damage.steps[opener + 1 + i].name == names[id])
                    end
                    assert(template.blocks or damage.steps[#damage.steps].assistant == (assistantCount == 1 and 1229376 or nil))
                    if template.heal then
                        local heal = stored[2]
                        assert(heal.preset == "heal" and not heal.priority)
                        assert(#heal.steps == #template.heal.cycle + #(template.heal.cd or {}))
                        for _, step in ipairs(heal.steps) do assert(step.mouseover and not step.assistant) end
                    end
                end
            end
        end
    end
    assert(counts.Retail == 40 and counts.Forever == 27)
end

-- Client languages: every macro line names its spells as the client reports them for the spell ID.
-- Nothing in the templates carries a fixed German or English name, also with multi-byte letters.
do
    local prefixes = { esES = "Ráfaga de ejecución ñ", frFR = "Frappe détruisante é", ruRU = "Яростный удар ",
        zhCN = "怒击斩杀", koKR = "분노의 일격", deDE = "Wütender Schlag ü" }
    local NRF = load("Retail", { names = {}, known = {}, class = "MAGE" })
    for locale, prefix in pairs(prefixes) do
        for class, data in pairs(NRF.RotationPresets.Retail) do
            for spec, template in pairs(data) do
                if type(spec) == "number" then
                    local names, known, allowed = {}, {}, { null = true }
                    local function learn(list)
                        for _, group in ipairs({list.cycle, list.once or {}, list.cd or {}}) do
                            for _, entry in ipairs(group) do
                                for _, id in ipairs(type(entry) == "table" and entry or {entry}) do
                                    if not names[id] then
                                        names[id] = prefix .. id
                                        known[#known + 1] = names[id]
                                        allowed[names[id]] = true
                                    end
                                end
                            end
                        end
                    end
                    learn(template)
                    if template.heal then learn(template.heal) end
                    local _, stored = load("Retail", { class = class, className = class, names = names, known = known,
                        assistant = true, spec = spec, specName = "Selected", helpers = {}, locale = locale })
                    for _, record in ipairs(stored) do
                        for _, step in ipairs(record.steps) do
                            if step.macro then
                                assert(#step.macro <= 255, locale .. " " .. class .. " " .. spec .. ": macro too long")
                                for line in step.macro:gmatch("[^\n]+") do
                                    local rest = line:gsub("^/%S+", ""):gsub("%b[]", ""):gsub("reset=%S+", "")
                                    for entry in rest:gmatch("[^,]+") do
                                        entry = entry:match("^%s*(.-)%s*$")
                                        assert(entry == "" or allowed[entry] or entry == "Assistent",
                                            locale .. " " .. class .. " " .. spec .. ": fixed name in macro line: " .. line)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Retail Holy Priest: damage and heal sequences, unknown spells skipped, ranks by name.
do
    local names = { [589] = "Schattenwort: Schmerz", [14914] = "Heiliges Feuer", [585] = "Göttliche Pein",
        [33076] = "Gebet der Besserung", [2061] = "Blitzheilung", [2050] = "Heilung" }
    local opts = {
        names = names, class = "PRIEST", className = "Priester", spec = 257, specName = "Heilig",
        known = { "Schattenwort: Schmerz", "Heiliges Feuer", "Göttliche Pein", "Blitzheilung", "Heilung" },
        assistant = true,
    }
    local NRF, stored, synced = load("Retail", opts)
    assert(#stored == 2 and synced() == 2)
    local damage, heal = stored[1], stored[2]
    assert(damage.preset == "damage" and damage.label == "Heilig" and damage.resetMode == "combat")
    assert(damage.key == "NRFRot1" and heal.key == "NRFRot2" and NRF.char.rotationSerial == 2)
    assert(#damage.steps == 3 and not damage.fallback and damage.steps[1].name == "Heiliges Feuer")
    for _, step in ipairs(damage.steps) do assert(step.mouseover and not step.oncePerTarget) end
    assert(damage.steps[2].icon == "Göttliche Pein.tga")
    assert(heal.preset == "heal" and heal.label == "Heilig – Heilung" and heal.resetMode == "combat")
    assert(#heal.steps == 2 and heal.steps[1].mouseover and heal.steps[1].name == "Heilung")

    -- A deleted default comes back as a fresh copy; a deleted macro is recreated.
    table.remove(stored, 2)
    opts.fire(nil, "UPDATE_MACROS")
    assert(#stored == 2 and stored[2].preset == "heal" and stored[2].key == "NRFRot2" and synced() == 3,
        "a default reuses the character's macro for its slot")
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
    assert(#stored == 2 and stored[1].label == "Heilig" and #stored[1].steps == 3 and synced() == 6)
    -- A linked legacy heal adopts the combat reset even when its spells haven't changed.
    stored[2].resetMode = "none"
    opts.fire(nil, "SPELLS_CHANGED")
    assert(stored[2].resetMode == "combat" and synced() == 7)
    -- Switched off: deleted defaults stay deleted.
    NRF.ImportRotationPresets("aus")
    table.remove(stored, 2)
    opts.fire(nil, "SPELLS_CHANGED")
    assert(#stored == 1 and NRF.char.rotationPresetsOff)
end

-- One macro per slot and character for all specializations: another spec's default takes the
-- current key, its old unchanged macro is deleted; an edited default keeps its own macro.
do
    local names = { [589] = "Schattenwort: Schmerz", [14914] = "Heiliges Feuer", [585] = "Göttliche Pein",
        [33076] = "Gebet der Besserung", [2061] = "Blitzheilung", [2050] = "Heilung" }
    local other = {
        { key = "NRFRot7", preset = "damage", body = "macro", steps = {} },
        { key = "NRFRot8", preset = "heal", body = "changed by hand", steps = {} },
        { key = "NRFRot9", preset = "damage", presetCustom = true, body = "macro", steps = {} },
    }
    local opts = {
        names = names, class = "PRIEST", className = "Priester", spec = 257, specName = "Heilig",
        known = { "Schattenwort: Schmerz", "Heiliges Feuer", "Göttliche Pein", "Blitzheilung", "Heilung" },
        macros = { NRFRot7 = true, NRFRot8 = true, NRFRot9 = true },
        bodies = { NRFRot7 = "macro", NRFRot8 = "old", NRFRot9 = "macro" },
    }
    opts.data = { specs = { [258] = other } }
    local NRF, stored = load("Retail", opts)
    local damage, heal = NRF.char.presetKeys.damage, NRF.char.presetKeys.heal
    assert(stored[1].key == damage and stored[2].key == heal and damage ~= heal)
    assert(other[1].key == damage and other[2].key == heal and other[3].key == "NRFRot9")
    assert(opts.deleted == 1 and not opts.macros.NRFRot7 and opts.macros.NRFRot8 and opts.macros.NRFRot9,
        "only the unchanged default macro of the other spec is deleted")
end

-- Forever: talent tree with most points, start template before talents, alternatives by rank.
do
    local names = { [589] = "Shadow Word: Pain", [585] = "Smite", [8092] = "Mind Blast",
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
    assert(#early == 1 and early[1].label == "Priest" and #early[1].steps == 1)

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

-- A Retail Paladin keeps the same action-bar macros as spells and specializations unlock.
do
    local opts = {
        class = "PALADIN", className = "Paladin", assistant = true,
        names = { [1279187] = "Crusader Strike", [20271] = "Judgment", [19750] = "Flash of Light",
            [53600] = "Shield of the Righteous", [31935] = "Avenger's Shield", [204019] = "Blessed Hammer",
            [375576] = "Divine Toll", [26573] = "Consecration",
            [85256] = "Templar's Verdict", [383328] = "Final Verdict", [184575] = "Blade of Justice",
            [407480] = "Templar Strike", [255937] = "Wake of Ashes", [20473] = "Holy Shock",
            [31884] = "Avenging Wrath", [343527] = "Execution Sentence" },
        known = { "Crusader Strike" },
    }
    local _, stored, synced = load("Retail", opts)
    local damage = stored[1]
    assert(#stored == 1 and damage.steps[1].name == "Crusader Strike")
    opts.known = { "Crusader Strike", "Judgment", "Flash of Light" }
    opts.fire(nil, "PLAYER_LEVEL_UP")
    assert(stored[1] == damage and #damage.steps == 3 and stored[2].steps[1].mouseover)
    local heal = stored[2]
    opts.spec, opts.specName = 66, "Schutz"
    opts.talents = { [31935] = true }
    opts.known[#opts.known + 1] = "Shield of the Righteous"
    opts.fire(nil, "PLAYER_SPECIALIZATION_CHANGED")
    assert(stored[1] == damage and damage.label == "Schutz" and not damage.priority)
    assert(damage.steps[2].name == "Shield of the Righteous")
    assert(damage.steps[3].name == "Crusader Strike" and damage.steps[4].name == "Avenger's Shield")
    assert(stored[2] == heal)
    opts.known[#opts.known + 1] = "Blessed Hammer"
    opts.known[#opts.known + 1] = "Divine Toll"
    opts.known[#opts.known + 1] = "Consecration"
    opts.fire(nil, "SPELLS_CHANGED")
    assert(#damage.steps == 7 and damage.steps[3].name == "Blessed Hammer" and damage.steps[3].repeats == 2)
    assert(damage.steps[5].name == "Divine Toll" and damage.steps[6].name == "Consecration")
    assert(damage.steps[7].assistant == 1229376)
    opts.spec, opts.specName = 70, "Vergeltung"
    opts.talents = { [85256] = true, [184575] = true, [255937] = true, [31884] = true }
    -- Simulate an older linked Retribution template with casts surrounding the runner.
    damage.fallback, damage.priority, damage.combatPriority = 1229376, {255937}, true
    opts.fire(nil, "PLAYER_SPECIALIZATION_CHANGED")
    assert(damage.attack == "melee" and not damage.combatPriority and not damage.priority and not damage.fallback)
    assert(#damage.steps == 8 and damage.steps[1].name == "Blade of Justice" and damage.steps[3].name == "Wake of Ashes")
    assert(damage.steps[4].name == "Templar's Verdict" and damage.steps[5].name == "Divine Toll")
    assert(damage.steps[6].name == "Blade of Justice" and damage.steps[8].assistant == 1229376)
    opts.known[#opts.known + 1] = "Avenging Wrath"
    opts.known[#opts.known + 1] = "Execution Sentence"
    opts.fire(nil, "SPELLS_CHANGED")
    assert(#damage.steps == 10 and damage.steps[2].name == "Avenging Wrath" and damage.steps[3].name == "Execution Sentence")
    opts.assistant = false
    opts.talents[407480], opts.talents[383328] = true, true
    opts.fire(nil, "SPELLS_CHANGED")
    assert(#damage.steps == 9 and damage.steps[6].name == "Final Verdict")
    assert(damage.steps[8].name == "Templar Strike" and damage.steps[9].name == "Final Verdict")
    opts.spec, opts.specName = 65, "Heilig"
    opts.talents = { [20473] = true }
    opts.fire(nil, "SPELLS_CHANGED")
    assert(heal.steps[1].name == "Holy Shock" and heal.steps[2].name == "Avenging Wrath")
    assert(heal.steps[3].name == "Flash of Light")
    local count = synced()
    opts.fire(nil, "SPELLS_CHANGED")
    assert(synced() == count and not damage.fallback and not damage.combatPriority and not damage.attack)
end

-- A Forever Paladin can start auto-attacking while its only known offensive spell is a seal.
do
    local opts = {
        class = "PALADIN", className = "Paladin",
        names = { [21084] = "Seal of Righteousness", [1311649] = "Seal of Fury", [635] = "Holy Light",
            [20271] = "Judgement", [679] = "Holy Strike", [20925] = "Holy Shield" },
        known = { "Seal of Righteousness", "Holy Light" },
        trees = { { "Holy", 0 }, { "Protection", 0 }, { "Retribution", 0 } },
    }
    local _, stored = load("Forever", opts)
    local damage = stored[1]
    assert(damage.attack == "melee" and #damage.steps == 1 and damage.steps[1].oncePerTarget)
    assert(stored[2].steps[1].name == "Holy Light")
    opts.known = { "Seal of Righteousness", "Holy Light", "Judgement", "Holy Strike" }
    opts.fire(nil, "SPELLS_CHANGED")
    assert(#damage.steps == 3 and damage.steps[2].name == "Judgement")
    opts.trees[2][2] = 31
    opts.known[#opts.known + 1] = "Seal of Fury"
    opts.known[#opts.known + 1] = "Holy Shield"
    opts.fire(nil, "CHARACTER_POINTS_CHANGED")
    assert(damage.label == "Protection" and damage.steps[1].name == "Seal of Fury")
    assert(not damage.priority and damage.steps[3].name == "Holy Shield")
end

-- A talent override updates the displayed step while keeping the base cast.
-- Applying a loadout in combat must wait until combat ends.
do
    local opts = {
        class = "MAGE", className = "Mage", spec = 62, specName = "Arcane",
        names = { [30451] = "Arcane Blast", [1295942] = "Prismatic Bolt", [44425] = "Arcane Barrage" },
        known = { "Arcane Blast", "Arcane Barrage" },
    }
    local _, stored, synced = load("Retail", opts)
    assert(stored[1].steps[1].name == "Arcane Blast" and not stored[1].steps[1].castName)
    opts.known = { "Prismatic Bolt", "Arcane Barrage" }
    opts.overrides = {[30451] = 1295942}
    opts.bookByID = {[1295942] = {name = "Prismatic Bolt", icon = 123}}
    opts.inCombat = true
    opts.fire(nil, "TRAIT_CONFIG_UPDATED")
    assert(synced() == 1 and stored[1].steps[1].name == "Arcane Blast")
    opts.inCombat = false
    opts.fire(nil, "PLAYER_REGEN_ENABLED")
    assert(synced() == 2 and stored[1].steps[1].name == "Prismatic Bolt")
    assert(stored[1].steps[1].castName == "Arcane Blast" and stored[1].steps[1].icon == 123)
    opts.known = { "Arcane Blast", "Arcane Barrage" }
    opts.overrides, opts.bookByID = {}, {}
    opts.fire(nil, "ACTIVE_COMBAT_CONFIG_CHANGED")
    assert(synced() == 3 and stored[1].steps[1].name == "Arcane Blast")
end

-- A passive replacement must not leave an unusable old attack in the sequence.
do
    local _, stored = load("Retail", {
        class = "PALADIN", className = "Paladin", spec = 70, specName = "Retribution",
        names = { [1279187] = "Crusader Strike", [20271] = "Judgment" },
        known = { "Judgment" }, talents = { [1279187] = true },
        bookByID = { [1279187] = false },
    })
    assert(#stored[1].steps == 1 and stored[1].steps[1].name == "Judgment")
end

-- A character without any usable spell gets no empty sequence.
do
    local _, stored = load("Retail", { names = {}, class = "MAGE", className = "Magier", known = {} })
    assert(#stored == 0)
end
-- vorlage check: borrowed healing spells are not "missing", later levels and bad ids are told apart.
local function check(opts)
    local NRF = load("Retail", opts)
    NRF.ImportRotationPresets("check")
    return opts.printed
end
local shaman = {[188196] = "Blitzschlag", [188389] = "Flammenschock", [51505] = "Lavaeruption",
    [117014] = "Elementarschlag", [8042] = "Erdschock", [191634] = "Sturmhüter", [61295] = "Springflut",
    [108280] = "Totem der Heilungsflut", [77472] = "Welle der Heilung", [8004] = "Heilende Woge",
    [1064] = "Kettenheilung", [444995] = "Wogendes Totem"}
local function elemental(known, level, levels)
    return {class = "SHAMAN", className = "Schamane", spec = 262, specName = "Elementar", names = shaman,
        known = known, level = level, levels = levels}
end
local all = {"Blitzschlag", "Flammenschock", "Lavaeruption", "Elementarschlag", "Sturmhüter"}
local text = check(elemental(all, 80))
assert(text == "NRFRotation Elementar: alle Zauber bekannt.", text)
text = check(elemental({"Blitzschlag"}, 5, {[188389] = 3, [51505] = 11, [117014] = 0, [8042] = 12}))
assert(text:find("nicht gelernt (Talent oder Lehrer): ", 1, true), text)
assert(text:find("Flammenschock(188389)", 1, true) < text:find("kommt später: ", 1, true), text)
assert(text:find("Lavaeruption(51505) ab Stufe 11", 1, true) > text:find("kommt später: ", 1, true), text)
assert(not text:find("Springflut", 1, true) and not text:find("Heilungsflut", 1, true), text)
text = check(elemental({"Blitzschlag"}, 1, {[188389] = 3, [51505] = 11, [117014] = 20, [8042] = 12, [191634] = 40}))
assert(text:find("alle bisher erlernbaren Zauber bekannt.", 1, true), text)
-- The healer specialization still reports its own healing spells, each only once.
text = check({class = "SHAMAN", className = "Schamane", spec = 264, specName = "Wiederherstellung", names = shaman,
    known = {"Blitzschlag", "Flammenschock", "Lavaeruption", "Wogendes Totem"}, level = 80})
assert(text:find("Springflut(61295)", 1, true) and text:find("Totem der Heilungsflut(108280)", 1, true), text)
-- An id the client does not know at all stays a real error.
text = check({class = "SHAMAN", className = "Schamane", spec = 262, specName = "Elementar",
    names = {[188196] = "Blitzschlag"}, known = {"Blitzschlag"}, level = 1})
assert(text:find("unbekannte Zauber-ID: ", 1, true) and text:find("?(188389)", 1, true), text)

-- Frost blocks: channel guard first, unknown spells dropped, weights kept.
do
    local names = {[199786] = "Gletscherstachel", [431044] = "Frostfeuerblitz", [116] = "Frostblitz",
        [44614] = "Flurry", [30455] = "Eislanze", [84714] = "Gefrorene Kugel", [205021] = "Froststrahl"}
    local _, stored = load("Retail", {class = "MAGE", className = "Magier", spec = 64, specName = "Frost",
        names = names, known = {"Frostfeuerblitz", "Flurry", "Eislanze", "Gefrorene Kugel", "Froststrahl"}})
    local steps = stored[1].steps
    assert(#steps == 5 and steps[1].repeats == 3 and steps[3].repeats == 2 and steps[4].repeats == 2)
    assert(steps[1].macro == "/stopmacro [channeling:Froststrahl]\n/cast Frostfeuerblitz", steps[1].macro)
    do
        -- With the base spell known the blocks cast it by its base name.
        local all = {[116] = "Frostblitz", [431044] = "Frostfeuerblitz"}
        local _, base = load("Retail", {class = "MAGE", className = "Magier", spec = 64, specName = "Frost",
            names = all, known = {"Frostblitz"}})
        assert(base[1].steps[1].macro == "/cast Frostblitz", base[1].steps[1].macro)
    end
    assert(steps[4].macro == "/stopmacro [channeling:Froststrahl]\n/cast Froststrahl\n/cast Frostfeuerblitz")
    assert(steps[5].macro == "/stopmacro [channeling:Froststrahl]\n/cast Gefrorene Kugel\n/cast Frostfeuerblitz")
end
-- With the rotation module present every Retail specialization is built from macro blocks.
do
    local function run(class, spec, names, known)
        local NRF = load("Retail", {class = class, className = class, spec = spec, specName = "S", names = names, known = {}})
        local opts = {class = class, className = class, spec = spec, specName = "S", names = names, known = known,
            helpers = {channeled = function(name) return names.channel == name end, ground = function() end}}
        local _, stored = load("Retail", opts)
        return stored
    end
    local Retail = load("Retail", {names = {}, known = {}, class = "MAGE"}).RotationPresets.Retail
    local total = 0
    for class, data in pairs(Retail) do
        for spec, template in pairs(data) do
            if type(spec) == "number" then
                local names, known = {}, {}
                for _, part in ipairs({template, template.heal or {}}) do
                    for _, list in ipairs({part.cycle or {}, part.once or {}, part.cd or {}}) do
                        for _, entry in ipairs(list) do
                            for _, id in ipairs(type(entry) == "table" and entry or {entry}) do
                                if not names[id] then names[id] = "Spell " .. id; known[#known + 1] = names[id] end
                            end
                        end
                    end
                end
                local stored = run(class, spec, names, known)
                assert(#stored >= 1, class .. spec)
                for _, record in ipairs(stored) do
                    assert(#record.steps >= 1, class .. spec)
                    for _, step in ipairs(record.steps) do
                        assert(step.macro and #step.macro <= 255 and step.macro:find("/cast", 1, true), class .. spec)
                        if record.preset == "heal" then
                            assert(step.macro:find("[@mouseover,help,nodead][help,nodead][@player]", 1, true), class .. spec)
                        end
                    end
                end
                total = total + 1
            end
        end
    end
    assert(total == 40, total)
end
-- Shadow leans on the assistant: it has its own blocks and is the fallback of the others.
do
    local names = {[34914] = "Touch", [589] = "Pain", [8092] = "Blast", [15407] = "Flay", [335467] = "Madness",
        [228260] = "Voidform", [263165] = "Torrent"}
    local known = {}
    for _, name in pairs(names) do known[#known + 1] = name end
    local opts = {class = "PRIEST", className = "Priest", spec = 258, specName = "Shadow", names = names,
        known = known, assistant = true, helpers = {channeled = function() return false end,
        ground = function() end}}
    local _, stored = load("Retail", opts)
    local assisted, record = 0, stored[1]
    for _, step in ipairs(record.steps) do
        assert(step.macro:find("/cast [harm] Assistent", 1, true) and #step.macro <= 255)
        assert(step.macro:find("/stopmacro [channeling:Flay][channeling:Torrent]", 1, true))
        if step.macro:match("\n/cast %[harm%] Assistent") == "\n/cast [harm] Assistent" and step.name == "Assistent" then
            assisted = assisted + 1
        end
    end
    assert(#record.steps == 8 and assisted >= 3, #record.steps .. " " .. assisted)
end
-- Forever keeps single-spell steps even when the block helpers exist (they are loaded in both clients).
do
    local names = {[133] = "Feuerball", [2136] = "Feuerschlag", [11366] = "Pyroblast"}
    local opts = {class = "MAGE", className = "Magier", names = names, known = {"Feuerball", "Feuerschlag"},
        assistant = true, trees = {{"Feuer", 10}, {"Frost", 0}, {"Arkan", 0}},
        helpers = {channeled = function() return false end, ground = function() end}}
    local _, stored = load("Forever", opts)
    assert(stored[1] and #stored[1].steps >= 1)
    for _, step in ipairs(stored[1].steps) do assert(step.macro == nil, "Forever step is a block") end
end
print("rotation presets ok")
