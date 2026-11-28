local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF = ...

-- Bundled default sequences per class and specialization.
-- Spells are stored as spell IDs and resolved to the client's spell names at runtime, so the
-- data works in every locale. On Retail the damage sequence falls back to Blizzard's
-- Single-Button Assistant when a step is on cooldown. Steps not learned yet are skipped; a linked
-- sequence fills up on its own while levelling and follows specialization changes until the
-- player edits it in the rotation window.
--
-- Template fields:
--   once  = steps cast once per target (opener, DoTs)
--   cycle = repeating steps; a table lists alternatives (first known spell wins), x = repeats
--   cd    = cooldowns cast with priority on every press while ready (Retail; extra macro lines)
--   heal  = optional second template for healers, cast on mouseover or the current target
-- Retail specializations are keyed by spec ID, Forever (talent trees) by tree index 1-3. A spec
-- without its own key gets the class template whose spells it knows best.
-- `start` is used before a specialization is chosen (spec ID, tree index or own template).
-- A class-wide `heal` (tree index) gives healer classes a heal sequence in every tree.
local Presets = {
Retail = {
    -- Midnight 12.1.5, single target (Method.gg guides, Oct 2026). `cd` = cooldowns cast with priority
    -- on every press while ready; the cycle covers the core rotation. Conditional spells (procs,
    -- execute) are fine: when they cannot be cast, the Single-Button Assistant fills the press.
    -- Ground-targeted spells (Death and Decay, sigils, Volley, Meteor, kegs) stay out: they would
    -- wait for a click on the ground.
    WARRIOR = {
        start = 71,
        [71] = {once = {772}, cd = {107574, 167105, {436358, 227847}},
            cycle = {12294, 5308, 7384, 1464, 12294, 7384, 5308, 772, 1464}},
        [72] = {cd = {1719, 107574, 227847},
            cycle = {184367, 5308, 23881, 85288, 184367, 23881, 85288, 6343, 190411}},
        [73] = {cd = {2565, 107574, 385952},
            cycle = {23922, 1160, 6343, 23922, 6572, 190456, 436358, 5308, 6572}},
    },
    PALADIN = {
        start = 70,
        [65] = {
            cd = {375576},
            cycle = {20473, {275773, 20271}, 35395, 53600, 20473, 24275, 26573},
            heal = {cycle = {20473, {156322, 85673}, 19750, 20473, 82326, 85222, 19750}},
        },
        [66] = {once = {26573}, cd = {31884, 375576, 53600},
            cycle = {31935, 24275, {427453, 429826}, {275779, 20271}, {204019, 53595}, 31935, 24275, 26573}},
        [70] = {cd = {31884, 343527, 255937},
            cycle = {427453, {383328, 85256}, 375576, 184575, 20271, 24275, {383328, 85256}, 184575,
                {407480, 35395}}},
    },
    HUNTER = {
        start = 253,
        [253] = {once = {257284}, cd = {19574},
            cycle = {217200, 34026, 466930, 193455, 34026, 217200, 193455}},
        [254] = {once = {257284}, cd = {288613, 212431},
            cycle = {19434, 257044, {466930, 53351}, 185358, 19434, 392060, 185358, 56641}},
        [255] = {once = {257284}, cd = {1250646, 1261193},
            cycle = {259489, 259495, {259387, 186270}, 259489, 1264902, {259387, 186270}, 259495}},
    },
    ROGUE = {
        start = 260,
        [259] = {once = {703, 1943}, cd = {360194, 385627},
            cycle = {1329, 1329, 32645, 703, 1329, 1329, 32645, 1943}},
        [260] = {once = {315508, 5171}, cd = {13750, 271877, 315508},
            cycle = {{193315, 1752}, {193315, 1752}, 185763, 315341, 2098, {193315, 1752}, {193315, 1752}, 2098}},
        [261] = {cd = {185313, 121471, 426591},
            cycle = {185438, {200758, 53}, {200758, 53}, 280719, 196819, 185438, {200758, 53}, 196819}},
    },
    PRIEST = {
        start = 258,
        [256] = {
            once = {589}, cd = {47540, 8092},
            cycle = {{450405, 585}, 32379, 585, 585},
            heal = {cycle = {17, 1253593, 47540, 2061, 194509, 17, 2061}},
        },
        [257] = {
            once = {589}, cd = {88625, 14914},
            cycle = {585},
            heal = {cycle = {33076, 2050, 1262755, 2061, 596, 33076, 2050, 2061}},
        },
        [258] = {once = {34914, 589}, cd = {228260, 10060, {120644, 263165}},
            cycle = {335467, 1227280, 8092, {1242173, 1240401}, 450405, 32379, 15407, 8092, 15407}},
    },
    DEATHKNIGHT = {
        start = 251,
        [250] = {once = {195292}, cd = {49028, 1263824},
            cycle = {195182, 49998, 206930, 50842, 206930, 49998, 206930}},
        [251] = {once = {49184}, cd = {51271, 279302, 47568},
            cycle = {49020, 49143, 49184, 49020, 49143, 196770}},
        [252] = {once = {77575}, cd = {42650, {1233448, 63560}, 1247378},
            cycle = {455397, {1242174, 47541}, 85948, 55090, 47541, 343294, 55090, 47541}},
    },
    SHAMAN = {
        start = 262,
        [262] = {once = {188389}, cd = {{191634, 383009}, 114049, 443454},
            cycle = {51505, {117014, 394150, 8042}, 188196, 51505, 188196, 470057, 188196}},
        [263] = {once = {470057}, cd = {384352, 114051, 444995},
            cycle = {187874, 17364, 60103, {454009, 318044, 188196}, 17364, 60103, 197214, 1218047}},
        [264] = {
            once = {188389}, cd = {444995},
            cycle = {51505, 188196, 188196},
            heal = {cycle = {61295, 5394, 73685, 77472, 1064, 61295, 77472}},
        },
    },
    MAGE = {
        start = 63,
        [62] = {cd = {365350, 321507},
            cycle = {5143, 30451, 30451, 1295942, 44425, 153626, 30451}},
        [63] = {cd = {190319},
            cycle = {133, 108853, 11366, 133, 2948, 11366, {431044, 133}}},
        [64] = {cd = {84714, {205021, 1247777}},
            cycle = {44614, 30455, 199786, {431044, 116}, 30455, {431044, 116}, 44614}},
    },
    WARLOCK = {
        start = 265,
        [265] = {once = {48181, 980, {445465, 172}}, cd = {205180, 442726, 1257052},
            cycle = {316099, {388667, 198590, 686}, 316099, 1261149, 48181, {388667, 198590, 686}, 980,
                {445465, 172}}},
        [266] = {cd = {265187, 104316, {1288945, 1276467}},
            cycle = {105174, 264178, 686, 264130, 105174, 686, 264178}},
        [267] = {once = {{445465, 348}}, cd = {1122, {430014, 442726}, 17962},
            cycle = {116858, 265321, 29722, 17877, 29722, 116858, 29722, {445465, 348}}},
    },
    MONK = {
        start = 269,
        [268] = {cd = {132578, 123986},
            cycle = {100784, 100780, 121253, 115181, 100784, 121253, 100780}},
        [269] = {cd = {1249625, 123904, 152175},
            cycle = {100780, 113656, {1250566, 107428}, 100784, 392983, 100780, 101546, 100784}},
        [270] = {
            cycle = {107428, 100784, {100780, x = 2}},
            heal = {cd = {116680}, cycle = {115151, 116670, 124682, 116670, 399491}},
        },
    },
    DRUID = {
        start = 102,
        [102] = {once = {8921, 93402}, cd = {{102560, 194223}, 202770, 205636},
            cycle = {78674, {190984, 5176}, {190984, 5176}, 194153, 78674, 8921, 93402}},
        [103] = {once = {1822, 1079}, cd = {5217, 106951, {274837, 391528}},
            cycle = {5221, 5221, 1822, 5221, 22568, 5221, 1079, 5221, 22568}},
        [104] = {once = {8921}, cd = {204066, {102558, 50334}, 192081},
            cycle = {77758, 33917, 441583, 77758, 33917, 8921, 6807, 213771}},
        [105] = {
            once = {8921, 93402}, cycle = {{190984, 5176}},
            heal = {cycle = {33763, 774, 48438, {18562, 142421}, 8936, 774, 8936}},
        },
    },
    DEMONHUNTER = {
        start = 577,
        [577] = {cd = {191427, 370965, 198013},
            cycle = {258860, 188499, 162794, 258920, 232893, 162794, 188499, 162243, 162794}},
        [581] = {cd = {204021, 212084, 207407},
            cycle = {{263642, 203782}, 228477, 258920, 247454, {263642, 203782}, 228477}},
        -- Devourer: chosen automatically by its known spells (spec ID not confirmed).
        devourer = {cd = {471306, 1246167, 1241937},
            cycle = {473662, {1226019, 1226033, 1245453}, 473728, 1221167, 1217610, 473662,
                {1226019, 1226033, 1245453}}},
    },
    EVOKER = {
        start = 1467,
        [1467] = {cd = {375087, 357208, 359073},
            cycle = {356995, 361469, 1265867, 356995, 361469, 362969}},
        [1468] = {
            cycle = {357208, 361469, 361469, 356995},
            heal = {cycle = {366155, 364343, 360995, 361469, 355936, 364343, 361469}},
        },
        [1473] = {once = {409311}, cd = {395152, 357208, 396286},
            cycle = {395160, 361469, 409311, 395160, 361469}},
    },
},
Forever = {
    -- Talent trees in client order. IDs are rank 1; the game casts the highest known rank.
    WARRIOR = {
        start = {once = {772}, cycle = {284, 6343, 284}},
        {once = {772}, cycle = {21551, 7384, 1240193, 284, 1240193}},
        {once = {772}, cycle = {23892, 1680, 284, 23892, 284}},
        {cycle = {23923, 6572, 7405, 2565, 284}},
    },
    PALADIN = {
        heal = 1,
        start = {once = {20287}, cycle = {20271, 20287, 679}},
        {
            once = {20287}, cycle = {20271, 679, 20473, 679},
            heal = {cycle = {20473, 19750, 639, 19750}},
        },
        {once = {20287}, cycle = {20927, 20271, 679, 26573, 679}},
        {once = {{20915, 20287}}, cycle = {20271, {20915, 20287}, 679, 679}},
    },
    HUNTER = {
        start = {once = {1978}, cycle = {3044, 14260}},
        {once = {1130, 1978}, cycle = {3044, 2643}},
        {once = {1130, 1978}, cycle = {20900, 3044, 1310785, 2643}},
        {once = {1130, 1978}, cycle = {3044, 2643, 14260}},
    },
    ROGUE = {
        start = {cycle = {1757, 1757, 6760}},
        {cycle = {{399956, 1757}, {399956, 1757}, 5171, {399956, 1757}, {399956, 1757}, 6760}},
        {cycle = {1757, 1757, 5171, 1757, 1757, 6760}},
        {cycle = {{16511, 1757}, {16511, 1757}, 5171, {16511, 1757}, {16511, 1757}, 6760}},
    },
    PRIEST = {
        heal = 1,
        start = {once = {589}, cycle = {591, 8092, 591}},
        {
            once = {589}, cycle = {1240720, 8092, {591, x = 2}},
            heal = {cycle = {17, 1240720, {2061, 2052}, 139, {2061, 2052}}},
        },
        {
            once = {589}, cycle = {14914, 8092, {591, x = 2}},
            heal = {cycle = {1240826, 139, {2060, 2054, 2052}, 2061, {2060, 2054, 2052}}},
        },
        {once = {589, 2944, 15286}, cycle = {8092, {17311, 591, x = 2}}},
    },
    SHAMAN = {
        heal = 3,
        start = {once = {8050}, cycle = {529, 8042, 529}},
        {once = {8050}, cycle = {1238299, 529, 8042, 529}},
        {once = {8050}, cycle = {17364, 8042, 17364}},
        {
            once = {8050}, cycle = {{529, x = 2}, 8042},
            heal = {cycle = {1239242, {8004, 332}, 332, 1064, 332}},
        },
    },
    MAGE = {
        start = {cycle = {116, 116, 2136}},
        {cycle = {{1239696, 116, x = 2}, 5143}},
        {cycle = {143, 143, 2136, 143, 12505}},
        {cycle = {116, 116, 400640, 116, 2136}},
    },
    WARLOCK = {
        start = {once = {348, 172}, cycle = {695}},
        {once = {172, 980, 18879}, cycle = {695}},
        {once = {172, 980}, cycle = {695}},
        {once = {348}, cycle = {1293818, {1293812, 695}, {1293812, 695}}},
    },
    DRUID = {
        heal = 3,
        start = {once = {8921}, cycle = {5177}},
        {once = {8921, 24974}, cycle = {{5177, x = 2}, 2912}},
        {once = {1822}, cycle = {{3029, x = 4}, 9492, {3029, x = 4}, 22568}},
        {
            once = {8921}, cycle = {5177},
            heal = {cycle = {774, 8936, 1238214, 18562, 5186}},
        },
    },
},
}
NRF.RotationPresets = Presets

local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or english end
local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h end
end

local function spellName(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = call(C_Spell.GetSpellInfo, id)
        if type(info) == "table" and type(info.name) == "string" then return info.name, info.iconID end
    end
    local name, _, icon = call(GetSpellInfo, id)
    if type(name) == "string" then return name, icon end
end

-- Spellbook names first; talent spells and overrides are also accepted by ID.
local known = {}
local function knownSpell(id)
    local name, icon = spellName(id)
    if not name then return end
    local book = known[name]
    if book then return name, book ~= true and book or icon end
    if call(IsPlayerSpell, id) or call(IsSpellKnownOrOverridesKnown, id)
        or (C_SpellBook and call(C_SpellBook.IsSpellKnown, id)) then
        return name, icon
    end
end

local function firstKnown(entry)
    for _, id in ipairs(type(entry) == "table" and entry or {entry}) do
        local name, icon = knownSpell(id)
        if name then return id, name, icon end
    end
end

local function templateScore(template)
    local score = 0
    for _, list in ipairs({template.once or {}, template.cycle or {}, template.cd or {}}) do
        for _, entry in ipairs(list) do if firstKnown(entry) then score = score + 1 end end
    end
    return score
end

-- Returns the template for the current character, a readable label and the heal template.
local function currentTemplate()
    local classes = Presets[Project.client]
    local _, class = UnitClass("player")
    local data = classes and class and classes[class]
    if not data then return end
    local key, label
    if Project.client == "Retail" then
        local index = call(GetSpecialization)
        if type(index) == "number" then
            local id, name = call(GetSpecializationInfo, index)
            label = name
            if type(id) == "number" and data[id] then
                key = id
            elseif type(id) == "number" then
                -- New or unknown spec (e.g. Devourer): the class template it knows best.
                local best = 3
                for candidate, template in pairs(data) do
                    if candidate ~= "start" and type(template) == "table" then
                        local score = templateScore(template)
                        if score > best then best, key = score, candidate end
                    end
                end
            end
        end
    else
        -- Forever: a chosen primary tree wins, otherwise the tree with the most talent points.
        local function tabName(tree)
            local r = {call(GetTalentTabInfo, tree)}
            return type(r[1]) == "string" and r[1] or r[2], type(r[1]) == "string" and r[3] or r[5]
        end
        local chosen = C_SpecializationInfo and call(C_SpecializationInfo.GetSpecialization)
        if type(chosen) ~= "number" then chosen = call(GetPrimaryTalentTree) end
        if type(chosen) == "number" and data[chosen] then
            key, label = chosen, tabName(chosen)
        else
            local best = 0
            for tree = 1, 3 do
                local name, points = tabName(tree)
                if type(points) == "number" and points > best then best, key, label = points, tree, name end
            end
        end
    end
    local template = key and data[key]
    if not template then
        template = data.start
        if type(template) ~= "table" then template = data[template] end
        label = UnitClass("player")
    end
    -- Classes with a class-wide heal (Forever) keep a heal sequence in every tree and while levelling.
    local heal = template and template.heal
    if not heal and data.heal then heal = type(data.heal) == "table" and data.heal or (data[data.heal] or {}).heal end
    return template, type(label) == "string" and label or tr("Standard", "Default"), heal
end

local function buildSteps(template, mouseover)
    local steps = {}
    local function add(entry, once)
        local _, name, icon = firstKnown(entry)
        if name then
            local x = type(entry) == "table" and entry.x or 1
            steps[#steps + 1] = {
                name = name, icon = icon,
                repeats = not once and x > 1 and x or nil,
                oncePerTarget = once or nil, mouseover = mouseover or nil,
            }
        end
    end
    for _, entry in ipairs(template.once or {}) do add(entry, true) end
    for _, entry in ipairs(template.cycle or {}) do add(entry, false) end
    local cycles = 0
    for _, step in ipairs(steps) do if not step.oncePerTarget then cycles = cycles + 1 end end
    if cycles == 0 then return end
    return steps
end

local function priority(template)
    local ids = {}
    for _, entry in ipairs(template.cd or {}) do
        local id = firstKnown(entry)
        if id then ids[#ids + 1] = id end
    end
    return #ids > 0 and ids or nil
end

local function signature(want)
    local parts = {want.label, tostring(want.fallback), table.concat(want.priority or {}, ",")}
    for _, s in ipairs(want.steps) do
        parts[#parts + 1] = s.name .. ":" .. (s.repeats or 1) .. (s.oncePerTarget and "o" or "")
            .. (s.mouseover and "m" or "")
    end
    return table.concat(parts, "|")
end

local function scanSpellbook()
    known = {}
    local assistant
    for _, spell in ipairs(NRF.GetRotationSpells()) do
        if spell.assistant then assistant = spell else known[spell.name] = spell.icon or true end
    end
    return assistant
end

-- Builds the wanted sequences for the current specialization: damage (on Retail with
-- cooldown priority lines and the Single-Button Assistant as fallback) and, for healers, heal.
local function wanted()
    local assistant = scanSpellbook()
    local template, label, heal = currentTemplate()
    if not template then return {} end
    local result = {}
    local steps = buildSteps(template, false)
    if steps then
        result.damage = {label = label, steps = steps, resetMode = "combat", priority = priority(template)}
    end
    -- Retail: Blizzard's Single-Button Assistant casts whenever the planned step cannot be cast.
    if result.damage and assistant then
        result.damage.fallback = assistant.assistant
        result.damage.label = result.damage.label .. tr(" + Assistent", " + Assistant")
    end
    if heal then
        steps = buildSteps(heal, true)
        if steps then
            result.heal = {label = label .. tr(" – Heilung", " – Healing"), steps = steps, resetMode = "none",
                priority = priority(heal)}
        end
    end
    return result
end

-- /nrfrotation vorlage check: lists the template spells this character cannot use yet.
local function report()
    scanSpellbook()
    local template, label, heal = currentTemplate()
    if not template then return print("NRFRotation: " .. tr("Keine Vorlage für diese Klasse.", "No template for this class.")) end
    local missing = {}
    for _, t in ipairs({template, heal or {}}) do
        for _, list in ipairs({t.once or {}, t.cd or {}, t.cycle or {}}) do
            for _, entry in ipairs(list) do
                if not firstKnown(entry) then
                    local ids = type(entry) == "table" and entry or {entry}
                    local name = spellName(ids[1])
                    missing[#missing + 1] = (name or "?") .. "(" .. table.concat(ids, "/") .. ")"
                end
            end
        end
    end
    print(("NRFRotation %s: %s"):format(label, #missing == 0 and tr("alle Zauber bekannt.", "all spells known.")
        or tr("nicht bekannt: ", "not known: ") .. table.concat(missing, ", ")))
end

local api, pending
local failed = {} -- one macro warning per sequence and session
local function nextKey()
    local serial = NRF.char.rotationSerial or 0
    local Bars = NRF.Bars
    repeat
        serial = serial + 1
        local _, scope = Bars.MacroLookup("NRFRot" .. serial)
        if scope == "api" or not scope then return end
    until scope == "missing"
    NRF.char.rotationSerial = serial
    return "NRFRot" .. serial
end

-- Keeps the bundled sequences available: a deleted default comes back as a fresh copy, a
-- default edited in the window keeps its slot but no longer follows the template, and a
-- deleted character macro is recreated for every saved sequence.
-- /nrfrotation vorlage aus switches the automatic defaults off for this character.
local function refresh()
    if not api or not NRF.char or InCombatLockdown() then pending = true return end
    pending = false
    local records, Bars = api.records(), NRF.Bars
    local linked = {}
    for _, record in ipairs(records) do
        if record.preset then linked[record.preset] = record end
    end
    local created, updated, restored, wants = 0, 0, 0, wanted()
    for _, slot in ipairs({"damage", "heal"}) do
        local want = wants[slot]
        local record = linked[slot]
        if want then
            local sig = signature(want)
            if record and not record.presetCustom and record.presetSig ~= sig then
                record.label, record.steps, record.resetMode = want.label, want.steps, want.resetMode
                record.fallback = want.fallback
                record.priority = want.priority
                record.presetSig = sig
                local problem = api.sync(record)
                if problem then print("NRFRotation (" .. record.label .. "): " .. problem) end
                updated = updated + 1
            elseif not record and not NRF.char.rotationPresetsOff then
                local key = nextKey()
                if key then
                    record = {label = want.label, steps = want.steps, key = key, resetMode = want.resetMode,
                        preset = slot, presetSig = sig, fallback = want.fallback, priority = want.priority}
                    records[#records + 1] = record
                    local problem = api.sync(record)
                    if problem then
                        table.remove(records)
                        print("NRFRotation (" .. want.label .. "): " .. problem)
                    else
                        created = created + 1
                    end
                end
            end
        end
    end
    for _, record in ipairs(records) do
        local _, scope = Bars.MacroLookup(record.key)
        if scope == "missing" and #record.steps > 0 and not failed[record.key] then
            local problem = api.sync(record)
            if problem then
                failed[record.key] = true
                print("NRFRotation (" .. record.label .. "): " .. problem)
            else
                restored = restored + 1
            end
        end
    end
    return created, updated, restored
end

local function schedule()
    if not C_Timer then return refresh() end
    if pending == "timer" then return end
    pending = "timer"
    C_Timer.After(2, function() if pending == "timer" then refresh() end end)
end

-- Called by NRF.InitializeRotation with the module's record access and macro sync.
function NRF.StartRotationPresets(access)
    if api then return end
    api = access
    local events = CreateFrame("Frame")
    for _, event in ipairs({
        "SPELLS_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE",
        "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_REGEN_ENABLED", "UPDATE_MACROS",
    }) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if pending == true then schedule() end
        else
            schedule()
        end
    end)
    schedule()
end

-- /nrfrotation vorlage [aus|reset|check]: defaults on (and created), off, reset to the template,
-- or list the template spells this character does not know.
function NRF.ImportRotationPresets(option)
    if not api or not NRF.char then return end
    if InCombatLockdown() then
        print(tr("NRFRotation: Vorlagen nach dem Kampf erneut versuchen.", "NRFRotation: Try again after combat."))
        return
    end
    if option == "check" or option == "prüfen" then return report() end
    if option == "aus" or option == "off" then
        NRF.char.rotationPresetsOff = true
        print(tr("NRFRotation: Standardfolgen werden nicht mehr automatisch angelegt.",
            "NRFRotation: Default sequences are no longer added automatically."))
        return
    end
    NRF.char.rotationPresetsOff = nil
    failed = {}
    if option == "reset" then
        for _, record in ipairs(api.records()) do
            if record.preset then record.presetCustom, record.presetSig = nil, nil end
        end
    end
    local created, updated = refresh()
    print(("NRFRotation: %s"):format(tr("Standardfolgen angelegt: ", "Defaults added: ") .. (created or 0)
        .. tr(", aktualisiert: ", ", updated: ") .. (updated or 0)))
end
end)
