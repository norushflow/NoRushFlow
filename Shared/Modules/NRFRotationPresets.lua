local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF = ...
local Brand = NRF.RotationBrand

-- Leveling defaults: a short cycle plus an optional opener or cooldown steps.
-- Each press advances through the cycle. Repeating a core spell gives it more attempts.
-- Entries are spell IDs (Forever: first rank, or the first trainer rank of talent spells), or ordered alternatives with optional x repeats.
-- Only learned spells get compiled. Each class has a starter cycle before specializing.
local Presets = {
Retail = {
    WARRIOR = {
        start = {cycle = {1464, 23922}},
        [71] = {cd = {107574, {262161, 167105}}, cycle = {12294, 7384, 1464}},
        [72] = {cd = {1719}, cycle = {23881, 85288, 184367}},
        [73] = {cycle = {23922, 6343, 6572}, cd = {2565}},
    },
    PALADIN = {
        heal = 65,
        start = {cycle = {{1279187, 35395}, 20271}},
        [65] = {cd = {375576}, cycle = {20473, {275773, 20271}, {1279187, 35395}},
            heal = {cd = {{31884, 231895}}, cycle = {20473, {156322, 85673}, 19750}}},
        [66] = {
            -- The hammer is the repeatable Holy Power generator. Fall back to the starter strike.
            cycle = {{275779, 20271}, {204019, 53595, 1279187, 35395, x = 2}, 31935, 375576, 26573},
            cd = {53600},
        },
        [70] = {
            attack = "melee",
            -- Each cooldown and the assistant get their own press. Wings may be passive.
            cycle = {184575, {31884, 231895, bookOnly = true}, 343527, 20271, 255937,
                {383328, 85256}, 375576, {407480, 184575, 1279187, 35395}, {383328, 85256}},
        },
    },
    HUNTER = {
        start = {cycle = {56641, 185358}},
        [253] = {cycle = {34026, 217200, 34026, {193455, 185358}}, cd = {19574}},
        [254] = {cd = {288613}, cycle = {19434, {466930, 185358}, 257044}},
        [255] = {cd = {1250646}, cycle = {259489, 259495, {1261193, bookOnly = true}, {259387, 186270}}},
    },
    ROGUE = {
        start = {cycle = {{1752, x = 2}, 196819}},
        [259] = {cd = {360194}, once = {703}, cycle = {{1329, x = 2}, 32645, 1943}},
        [260] = {cd = {13750, 51690}, cycle = {{193315, 1752, x = 2}, 185763, 2098}},
        [261] = {cd = {185313, 280719}, cycle = {{200758, 53, x = 2}, 196819, 185438}},
    },
    PRIEST = {
        heal = 256,
        start = {cycle = {585, 589}},
        [256] = {cd = {10060}, cycle = {47540, {450405, 585}}, heal = {cd = {10060}, cycle = {17, 47540, 2061}}},
        [257] = {cd = {88625}, mouseover = true, cycle = {14914, {585, x = 2}},
            heal = {cd = {64843}, cycle = {2050, 33076, 2061}}},
        -- Shadow: a macro sees no procs or debuffs, so the assistant is the main path and also the fallback
        -- of every block. Fixed blocks only pull the cooldowns and spenders forward (method.gg 12.1.7).
        [258] = {cd = {228260, 263165}, once = {34914, 589}, cycle = {335467, 8092, 1227280, {15407, 585}},
            blocks = {channel = {15407, 263165}, assisted = true,
                {{spell = 34914, once = true}, {spell = 589, once = true}, "assistant", 8092},
                {"assistant", 8092, {15407, 585}},
                {228260, 120644, "assistant", 8092},
                {335467, "assistant", 8092},
                {"assistant", 8092, {15407, 585}},
                {1242173, 263165, "assistant", 1227280},
                {"assistant", 8092, {15407, 585}},
                {1227280, 8092, "assistant", {15407, 585}},
            }},
    },
    DEATHKNIGHT = {
        start = {cycle = {316239, 49998, 47541}},
        -- Blood: Heart Strike is the main filler, Marrowrend keeps Bone Shield, Blood Boil adds area threat,
        -- Death Strike only as the last line of a block. The assistant gets one block at the end.
        [250] = {attack = "melee", cd = {49028}, cycle = {195182, 206930, 49998, 50842},
            blocks = {
                {206930, 195182},
                {50842, 206930},
                {195182, 206930},
                {206930, 50842, 49998},
            }},
        [251] = {cd = {51271, 279302}, cycle = {49020, 49143, 49184}},
        [252] = {cd = {42650}, once = {77575}, cycle = {55090, 47541, 85948}},
    },
    SHAMAN = {
        heal = 264,
        start = {cycle = {{188196, 403}, 188389}},
        [262] = {cd = {{191634, 383009}}, once = {188389}, cycle = {51505, {117014, 8042}, {188196, 403}}},
        [263] = {cd = {{384352, 466772, 114051}}, cycle = {17364, 60103, {187874, 188196}}},
        [264] = {cd = {444995}, once = {188389}, cycle = {51505, {188196, 403}},
            heal = {cd = {108280}, cycle = {61295, {77472, 8004}, 1064}}},
    },
    MAGE = {
        start = {cycle = {{116, 133, 30451}, 319836}},
        [62] = {cd = {365350, 321507}, cycle = {30451, 5143, 44425}},
        -- Fire: Pyroblast depends on procs a macro cannot see (hard cast otherwise), so the assistant picks it.
        [63] = {cd = {190319}, cycle = {{431044, 133}, 108853, 11366},
            blocks = {assisted = true,
                {"assistant", {431044, 133}},
                {190319, "assistant", {431044, 133}},
                {"assistant", {431044, 133}},
                {108853, "assistant", {431044, 133}},
            }},
        -- Frost, built from macro blocks: every press runs one block and tries its lines top to bottom, so a
        -- spell on cooldown falls through to the next line. x = weight (presses during a cast are lost). An
        -- instant needs its own block, a cast-time line above it would always win. cycle only lists the spells.
        -- Frostbolt comes first in the blocks: casting the base spell fires its replacement Frostfire Bolt.
        [64] = {cycle = {{431044, 116}, 44614, 30455, 199786, 84714, 205021},
            blocks = {channel = 205021,
                {x = 3, 199786, {116, 431044}},
                {44614, {116, 431044}},
                {x = 2, 30455},
                {x = 2, 205021, {116, 431044}},
                {84714, {116, 431044}}}},
    },
    WARLOCK = {
        start = {cycle = {686, 172}},
        [265] = {cd = {205180}, once = {980, {445465, 172}}, cycle = {{1259790, 30108}, {198590, 686}, 48181}},
        -- Demonology: Demonbolt is only worth it as a proc (instant), so no block casts it; the assistant does.
        [266] = {cd = {265187}, cycle = {686, 105174, 264178},
            blocks = {assisted = true,
                {"assistant", 686},
                {104316, "assistant", 686},
                {"assistant", 686},
                {105174, "assistant", 686},
                {265187, "assistant", 686},
            }},
        [267] = {cd = {1122}, once = {{445465, 348}}, cycle = {17962, 29722, 116858}},
    },
    MONK = {
        heal = 270,
        start = {cycle = {100780, 100784}},
        [268] = {cd = {132578}, cycle = {121253, 100784, 115181, 100780}},
        [269] = {cd = {{1249625, 123904}, 443028}, cycle = {100780, {1250566, 107428}, 113656, 100784}},
        [270] = {cycle = {100780, 100784, 107428}, heal = {cd = {116680, 443028}, cycle = {115151, 116670, 124682}}},
    },
    DRUID = {
        heal = 105,
        start = {once = {8921}, cycle = {{190984, 5176}}},
        [102] = {cd = {{102560, 194223}, {274281, 202770}}, once = {8921, 93402},
            cycle = {{190984, 5176}, 194153, 78674}},
        [103] = {cd = {5217, {102543, 106951}}, once = {1822}, cycle = {{5221, x = 2}, 1079, 22568}},
        [104] = {cycle = {33917, 77758, 6807}, cd = {192081}},
        [105] = {once = {8921}, cycle = {{190984, 5176}},
            heal = {cd = {391528}, cycle = {33763, 774, 18562, 8936, {48438, bookOnly = true}}}},
    },
    DEMONHUNTER = {
        start = {cycle = {162243, 162794}},
        [577] = {cd = {191427, 370965}, cycle = {188499, {232893, 162243}, {258860, bookOnly = true}, 162794}},
        -- Vengeance: threat first in the opening block (aura, sigil at the feet, Spirit Bomb or Soul Cleave),
        -- then blocks that lead with the builder, so Fracture comes up most. All instants except the
        -- channel. Demon Spikes and Torment stay manual.
        [581] = {attack = "melee", cd = {212084}, cycle = {{263642, 203782}, 228477, 258920, 204596},
            blocks = {assisted = true, channel = 212084,
                {258920, {spell = 204596, at = "player"}, {247454, 228477}, {263642, 203782}},
                {{263642, 203782}, 228477},
                {212084, {263642, 203782}},
                {258920, {263642, 203782}, 232893},
                {{263642, 203782}, 204157, 228477},
            }},
        [1480] = {cd = {471306}, cycle = {473662, 1226019, 473728, 1221167},
            blocks = {assisted = true, channel = 473728,
                {{471306, 1221167}, 473662},
                {1226019, 473662},
                {473728, 473662},
                {1245412, 1241937, 473662},
                {473728, 1226019, 473662},
                {473662},
            }},
    },
    EVOKER = {
        heal = 1468,
        start = {cycle = {361469, 356995}},
        -- Empower spells (Fire Breath, Eternity Surge) get their own block; a key press only taps them, so they
        -- come out at the lowest rank unless the key is held.
        [1467] = {cd = {375087}, cycle = {{382266, 357208}, {382411, 359073}, 356995, 361469, 362969}},
        [1468] = {cycle = {361469, 356995}, heal = {cd = {363534}, cycle = {{382614, 355936}, 367226, 366155, 364343, 361469}}},
        [1473] = {cycle = {{408092, 396286}, 395160, 361469, 409311}, cd = {395152, 404977}},
    },
},
Forever = {
    WARRIOR = {
        start = {cycle = {78, 772, 402927, 5308}},
        {cd = {1310222, 2687}, once = {772}, cycle = {21551, 7384, 78, 402927, 5308}},
        {cd = {12292, 2687}, cycle = {23892, 1680, 78, 402927, 5308}},
        {cycle = {23922, 6572, 7405}, cd = {2565, 2687}},
    },
    PALADIN = {
        attack = "melee",
        heal = 1,
        start = {once = {{21084, 20287}}, cycle = {20271, 679, 879, 24275}},
        {once = {{21084, 20287}}, cycle = {20271, 679, 879, 24275},
            heal = {cd = {20216}, cycle = {20473, 19750, 635}}},
        {once = {{1311649, 21084, 20287}}, cycle = {679, 26573, 879, 24275}, cd = {20925}},
        {once = {{20375, 21084, 20287}}, cycle = {20271, 679, 24275, 879}},
    },
    HUNTER = {
        attack = "ranged",
        -- Extra attempts on the same press, in order. Wing Clip stays manual.
        melee = {2973, 1495, 19306, 1317257},
        start = {once = {1130, 1978}, cycle = {{3044, 2973}, 2643}},
        {once = {1130, 1978}, cycle = {1293241, 19434, 3044, 2643}, cd = {19574}},
        {cd = {3045}, once = {1130, 1978}, cycle = {1310687, 19434, 3044, 2643}},
        {cd = {3045}, once = {1130, 1978}, cycle = {3044, 2973, 2643}},
    },
    ROGUE = {
        start = {cycle = {{1752, x = 2}, 5171, {1752, x = 2}, 2098}},
        {cd = {14177}, cycle = {{399956, 1752, x = 2}, 5171, {399956, 1752, x = 2}, 2098}},
        {cd = {13750}, cycle = {{1752, x = 2}, 5171, {1752, x = 2}, 2098}},
        {cycle = {{1752, x = 2}, 5171, {1752, x = 2}, {1316709, bookOnly = true}, 2098}},
    },
    PRIEST = {
        -- Keep the shared starter/Shadow fallback separate from Discipline.
        heal = "basic",
        basic = {heal = {cd = {10060}, cycle = {17, {2061, 2052}, 139}}},
        start = {once = {589}, cycle = {585, 8092, 14914}},
        -- Penance has one name for all ranks. Rank 1 can resolve by name even on the damage path.
        {once = {589}, cycle = {{1240720, channeled = true}, 585, 8092, 14914},
            heal = {cd = {10060}, cycle = {17,
                {402174, 1240720, 1240721, 1316995, bookOnly = true, channeled = true, helpful = true},
                {2061, 2052}, 139}}},
        {cycle = {14914, 585, 8092}, heal = {cd = {401859}, cycle = {139, 1240826, {2060, 2054, 2052}, 2061}}},
        {once = {589, 2944}, cycle = {8092, {15407, 17311, 585}}},
    },
    SHAMAN = {
        heal = 3,
        start = {once = {8050}, cycle = {403, 8042}},
        {cd = {16166}, once = {8050}, cycle = {1238299, 421, 403, 8042}},
        {once = {8050}, cycle = {17364, 8042, 403}},
        {once = {8050}, cycle = {403, 8042}, heal = {cd = {16188}, cycle = {1239242, {8004, 331}, 1064}}},
    },
    MAGE = {
        start = {cycle = {133, 2136}},
        {cd = {12042}, cycle = {{1239696, 133}, 5143, 2136}},
        {cd = {11129}, cycle = {133, 2136, 11366}},
        {cycle = {116, 400640, 2136}},
    },
    WARLOCK = {
        start = {once = {348, 172, 980}, cycle = {686}},
        {cd = {18288}, once = {172, 980}, cycle = {686, 18879}},
        {once = {172, 980}, cycle = {686}},
        {once = {348, 172, 980}, cycle = {1293818, {1293812, 686}}},
    },
    DRUID = {
        heal = 3,
        start = {once = {8921}, cycle = {5176}},
        {once = {8921, 5570}, cycle = {5176, {2912, x = 2}}},
        {cd = {5217}, once = {1822}, cycle = {{1082, 3029, x = 3}, 1079, 22568}},
        {once = {8921}, cycle = {5176}, heal = {cd = {17116, 408120}, cycle = {774, {8936, 5185}, 18562}}},
    },
},
}
NRF.RotationPresets = Presets

-- Spells worth an own key next to the sequence: interrupt, protection, control, movement and
-- support. The editor lists the first six that are learned and not part of the sequence.
NRF.RotationExtras = {
Retail = {
    WARRIOR = {{6552, "kick"}, {118038, "def"}, {184364, "def"}, {871, "def"}, {107570, "cc"}, {100, "move"}, {97462, "def"}, {6544, "move"}, {5246, "cc"}},
    PALADIN = {{96231, "kick"}, {642, "def"}, {633, "def"}, {213644, "util"}, {4987, "util"}, {853, "cc"}, {190784, "move"}, {498, "def"}, {1044, "util"}},
    HUNTER = {{147362, "kick"}, {187707, "kick"}, {109304, "def"}, {186265, "def"}, {187650, "cc"}, {781, "move"}, {5384, "def"}, {186257, "move"}},
    ROGUE = {{1766, "kick"}, {185311, "def"}, {5277, "def"}, {408, "cc"}, {2983, "move"}, {1856, "move"}, {31224, "def"}, {2094, "cc"}},
    PRIEST = {{15487, "kick"}, {19236, "def"}, {527, "util"}, {213634, "util"}, {8122, "cc"}, {586, "def"}, {73325, "util"}, {528, "util"}},
    DEATHKNIGHT = {{47528, "kick"}, {48707, "def"}, {48792, "def"}, {49576, "util"}, {221562, "cc"}, {48265, "move"}},
    SHAMAN = {{57994, "kick"}, {108271, "def"}, {77130, "util"}, {51886, "util"}, {192058, "cc"}, {2645, "move"}, {51514, "cc"}},
    MAGE = {{2139, "kick"}, {45438, "def"}, {475, "util"}, {118, "cc"}, {1953, "move"}, {212653, "move"}, {122, "cc"}},
    WARLOCK = {{104773, "def"}, {108416, "def"}, {6789, "cc"}, {30283, "cc"}, {5782, "cc"}, {48020, "move"}},
    MONK = {{116705, "kick"}, {115203, "def"}, {322101, "def"}, {218164, "util"}, {115450, "util"}, {119381, "cc"}, {109132, "move"}, {115078, "cc"}},
    DRUID = {{106839, "kick"}, {78675, "kick"}, {22812, "def"}, {88423, "util"}, {2782, "util"}, {5211, "cc"}, {1850, "move"}, {61336, "def"}},
    DEMONHUNTER = {{183752, "kick"}, {198589, "def"}, {179057, "cc"}, {217832, "cc"}, {195072, "move"}, {196718, "def"}},
    EVOKER = {{351338, "kick"}, {363916, "def"}, {365585, "util"}, {360823, "util"}, {358267, "move"}, {368970, "cc"}, {374348, "def"}, {360806, "cc"}},
},
Forever = {
    WARRIOR = {{72, "kick"}, {6552, "kick"}, {20230, "def"}, {871, "def"}, {1715, "cc"}, {100, "move"}, {355, "util"}, {5246, "cc"}},
    PALADIN = {{498, "def"}, {642, "def"}, {633, "def"}, {853, "cc"}, {1152, "util"}, {4987, "util"}, {1022, "util"}},
    HUNTER = {{5116, "cc"}, {2974, "cc"}, {5384, "def"}, {781, "move"}, {1499, "cc"}, {5118, "move"}},
    ROGUE = {{1766, "kick"}, {5277, "def"}, {2983, "move"}, {1856, "move"}, {1776, "cc"}, {408, "cc"}, {6770, "cc"}, {2094, "cc"}},
    PRIEST = {{17, "def"}, {586, "def"}, {8122, "cc"}, {527, "util"}, {528, "util"}, {552, "util"}},
    MAGE = {{2139, "kick"}, {118, "cc"}, {122, "cc"}, {1953, "move"}, {1463, "def"}, {475, "util"}},
    WARLOCK = {{5782, "cc"}, {6789, "def"}, {1454, "util"}, {755, "util"}, {5484, "cc"}, {6229, "def"}},
    SHAMAN = {{8042, "kick"}, {8056, "cc"}, {2484, "cc"}, {2645, "move"}, {370, "util"}, {526, "util"}, {8177, "def"}},
    DRUID = {{22812, "def"}, {339, "cc"}, {2782, "util"}, {2893, "util"}, {783, "move"}, {20484, "util"}, {2637, "cc"}},
},
}

local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end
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

-- Match an active spellbook slot first, including slots replaced by talents.
local known, knownByID = {}, {}
local function knownSpell(id, activeOnly)
    local slot = knownByID[id]
    if slot == nil and C_Spell then
        local override = call(C_Spell.GetOverrideSpell, id, 0, true)
        if type(override) == "number" and override ~= id then slot = knownByID[override] end
    end
    if slot == false then return end
    local name, icon = spellName(id)
    if slot then
        -- Cast via the base spell so WoW follows replacement procs inside combat.
        return slot.name, slot.icon or icon, name ~= slot.name and name or nil
    end
    if not name then return end
    local book = known[name]
    if book then return name, book ~= true and book or icon end
    if activeOnly then return end
    if call(IsPlayerSpell, id) or call(IsSpellKnownOrOverridesKnown, id)
        or (C_SpellBook and call(C_SpellBook.IsSpellKnown, id)) then
        return name, icon
    end
end

local function firstKnown(entry, activeOnly)
    local alternatives = type(entry) == "table" and entry or {entry}
    local needsSpellbook = activeOnly or alternatives.bookOnly
    for _, id in ipairs(alternatives) do
        local name, icon, castName = knownSpell(id, needsSpellbook)
        if name then
            return id, name, icon, castName
        end
    end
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
        label = UnitClass("player")
    end
    -- Classes with healing spells also have a small Mouseover sequence while levelling.
    local heal = template.heal or (data.heal and data[data.heal].heal)
    return template, type(label) == "string" and label or tr("Standard", "Default"), heal, data
end

if Project.client == "Forever" then NRF.ForeverCooldownTemplate = currentTemplate end

local function buildSteps(template, mouseover, attack)
    local steps = {}
    local function add(entry, once, activeOnly)
        local _, name, icon, castName = firstKnown(entry, activeOnly)
        if name then
            local x = type(entry) == "table" and entry.x or 1
            steps[#steps + 1] = {
                name = name, icon = icon, castName = castName,
                repeats = not once and x > 1 and x or nil,
                oncePerTarget = once or nil, mouseover = mouseover or nil,
                channeled = type(entry) == "table" and entry.channeled or nil,
                helpful = type(entry) == "table" and entry.helpful or nil,
            }
            return true
        end
    end
    for _, entry in ipairs(template.once or {}) do add(entry, true) end
    local hasCycle
    for _, entry in ipairs(template.cycle) do
        if add(entry, false) and not hasCycle then
            hasCycle = true
            -- Open with a core action, then give each learned cooldown its own press.
            for _, cooldown in ipairs(template.cd or {}) do add(cooldown, false, true) end
        end
    end
    if #steps > 0 and (attack or not steps[#steps].oncePerTarget) then return steps end
end

-- Derives blocks from a template without own blocks: every cycle spell gets a block that tries it first and
-- falls through to the other cycle spells, so a press never idles. Openers run once per target, cooldowns
-- get their own block.
local function deriveBlocks(template)
    local core, blocks = template.cycle, {}
    local function with(lead, from)
        local block = {}
        for _, line in ipairs(lead) do block[#block + 1] = line end
        for offset = 0, #core - 1 do
            block[#block + 1] = {spell = core[(from - 1 + offset) % #core + 1]}
        end
        block.lead = #lead
        return block
    end
    local openers, cooldowns = {}, {}
    for _, entry in ipairs(template.once or {}) do openers[#openers + 1] = {spell = entry, once = true} end
    for _, entry in ipairs(template.cd or {}) do cooldowns[#cooldowns + 1] = {spell = entry, activeOnly = true} end
    if #openers > 0 then blocks[#blocks + 1] = with(openers, 1) end
    for index, entry in ipairs(core) do
        local block = with({}, index)
        block.lead, block.x = 1, type(entry) == "table" and entry.x or nil
        blocks[#blocks + 1] = block
        if index == 1 and #cooldowns > 0 then blocks[#blocks + 1] = with(cooldowns, 1) end
    end
    return blocks
end

-- Turns blocks into one step per macro block. Unknown spells are left out; a block whose leading spells are
-- all unknown is dropped. order = "priority" expands to 1, 1 2, 1 2 3 ... so earlier blocks come up more often.
local function buildBlocks(blocks, assistant, options)
    options = options or {}
    local helpers = NRF.BlockHelpers or {}
    local resolved, channels, seenChannel = {}, {}, {}
    for _, block in ipairs(blocks) do
        local lines, name, icon, seen, led = {}, nil, nil, {}, false
        for position, item in ipairs(block) do
            if item == "assistant" then
                if assistant then
                    led = led or position <= (block.lead or #block)
                    name, icon = name or assistant.name, icon or assistant.icon
                    lines[#lines + 1] = "/cast [harm] " .. assistant.name
                end
            else
            local wrapped = type(item) == "table" and item.spell ~= nil
            local _, found, foundIcon, castName = firstKnown(wrapped and item.spell or item,
                wrapped and item.activeOnly or false)
            local cast = castName or found
            if found and not seen[cast] then
                seen[cast] = true
                led = led or position <= (block.lead or #block)
                name, icon = name or found, icon or foundIcon
                if helpers.channeled and helpers.channeled(cast) and not seenChannel[cast] then
                    seenChannel[cast] = true
                    channels[#channels + 1] = cast
                end
                local ground = helpers.ground and helpers.ground(cast)
                if wrapped and item.once then
                    lines[#lines + 1] = "/castsequence reset=target " .. cast .. ", null"
                elseif wrapped and item.at then
                    lines[#lines + 1] = "/cast [@" .. item.at .. "] " .. cast
                elseif ground then
                    lines[#lines + 1] = "/cast [@" .. ground .. "] " .. cast
                else
                    lines[#lines + 1] = "/cast " .. (options.condition or "") .. cast
                end
            end
            end
        end
        if led and #lines > 0 then resolved[#resolved + 1] = {lines = lines, name = name, icon = icon, x = block.x or 1} end
    end
    -- Channels the blocks may not cast themselves (the assistant can): one id or a list of them.
    local extra = blocks.channel
    for _, id in ipairs(type(extra) == "table" and extra or {extra}) do
        local _, name = firstKnown(id)
        if name and not seenChannel[name] then
            seenChannel[name] = true
            channels[#channels + 1] = name
        end
    end
    if #resolved == 0 then return end
    local guard
    if #channels > 0 then
        local conditions = {}
        for _, name in ipairs(channels) do conditions[#conditions + 1] = "[channeling:" .. name .. "]" end
        guard = "/stopmacro " .. table.concat(conditions)
    end
    local built = {}
    local function add(lines, name, icon, weight)
        if options.attack == "melee" then table.insert(lines, 1, "/startattack [harm,nodead]") end
        if guard then table.insert(lines, 1, guard) end
        local text = table.concat(lines, "\n")
        while #text > 255 and #lines > 1 do
            table.remove(lines)
            text = table.concat(lines, "\n")
        end
        built[#built + 1] = {name = name, icon = icon, macro = text, repeats = weight > 1 and weight or nil}
    end
    for _, block in ipairs(resolved) do add(block.lines, block.name, block.icon, block.x) end
    if assistant and not blocks.assisted then add({"/cast [harm] " .. assistant.name}, assistant.name, assistant.icon, 1) end
    if blocks.order ~= "priority" then return built end
    local expanded = {}
    for last = 1, #built do
        for index = 1, last do
            local step = built[index]
            expanded[#expanded + 1] = {name = step.name, icon = step.icon, macro = step.macro}
        end
    end
    return expanded
end

local function signature(want)
    local parts = {want.label}
    for _, s in ipairs(want.steps) do
        parts[#parts + 1] = s.name .. ":" .. (s.repeats or 1) .. (s.oncePerTarget and "o" or "")
            .. (s.mouseover and "m" or "") .. (s.assistant and ":assistant:" .. s.assistant or "")
            .. (s.castName and ":cast:" .. s.castName or "")
            .. (s.channeled and ":channel" or "") .. (s.helpful and ":help" or "")
            .. (s.macro and ":block:" .. s.macro or "")
    end
    if want.attack then parts[#parts + 1] = want.attack end
    if want.priority then parts[#parts + 1] = "melee:" .. table.concat(want.priority, ",") end
    return table.concat(parts, "|")
end

local function scanSpellbook()
    known = {}
    local spells, byID = NRF.GetRotationSpells()
    knownByID = byID or {}
    local assistant
    for _, spell in ipairs(spells) do
        if spell.assistant then
            assistant = spell
        else
            known[spell.name] = spell.icon or true
        end
    end
    return Project.client == "Retail" and assistant or nil
end

-- Leave the HUD's spell catalog intact. As soon as a shot is learned,
-- Raptor Strike must no longer take a press away from the ranged cycle.
local function hunterMelee(steps, ids)
    local priority = {}
    for _, id in ipairs(ids) do
        local name = knownSpell(id, true)
        if name then
            local slot, other
            for i, step in ipairs(steps) do
                if step.name == name then slot = i
                elseif not step.oncePerTarget then other = true end
            end
            -- At level one Raptor Strike itself may be the only cycle step.
            if not slot or other then
                if slot then table.remove(steps, slot) end
                priority[#priority + 1] = id
            end
        end
    end
    return #priority > 0 and priority or nil
end

-- Builds the damage and optional mouseover heal sequence for the current specialization.
local function wanted()
    local assistant = scanSpellbook()
    local template, label, heal, data = currentTemplate()
    if not template then return {} end
    local result = {}
    local attack = template.attack or data.attack
    -- Retail builds every sequence from macro blocks; Forever keeps single-spell steps for now.
    local derive = Project.client == "Retail" and NRF.BlockHelpers ~= nil
    local own = template.blocks or derive and deriveBlocks(template)
    local blocks = own and buildBlocks(own, assistant, {attack = attack,
        condition = template.mouseover and "[@mouseover,harm,nodead][] " or nil})
    local steps = blocks or buildSteps(template, template.mouseover, attack)
    if not steps and template ~= data.start then
        steps = buildSteps(data.start, template.mouseover, attack)
    end
    if steps then
        if assistant and not blocks then
            steps[#steps + 1] = {name = assistant.name, icon = assistant.icon, assistant = assistant.assistant,
                mouseover = template.mouseover}
        end
        result.damage = {label = label, steps = steps, resetMode = "combat", attack = attack}
        if data.melee then result.damage.priority = hunterMelee(steps, data.melee) end
    end
    if heal then
        -- Healing: friendly mouseover, then friendly target, then the player.
        steps = derive and buildBlocks(deriveBlocks(heal), nil,
            {condition = "[@mouseover,help,nodead][help,nodead][@player] "}) or buildSteps(heal, true)
        if steps then
            -- Move to the next heal on the next press even if the current one is on cooldown.
            result.heal = {label = label .. tr(" – Heilung", " – Healing"), steps = steps, resetMode = "combat"}
        end
    end
    return result
end

-- Level at which the spell is learned, if that is still ahead. Talents report no level.
local function laterLevel(ids)
    local level = call(UnitLevel, "player")
    if type(level) ~= "number" then return end
    local lowest
    for _, id in ipairs(ids) do
        local required = spellName(id) and (call(C_Spell and C_Spell.GetSpellLevelLearned, id)
            or call(GetSpellLevelLearned, id))
        if type(required) == "number" and required > 0 then
            if required <= level then return end
            lowest = math.min(lowest or required, required)
        end
    end
    return lowest
end

-- the vorlage command check: lists the template spells this character cannot use yet.
local function report()
    scanSpellbook()
    local template, label, heal = currentTemplate()
    if not template then return print(Brand.name .. ": " .. tr("Keine Vorlage für diese Klasse.", "No template for this class.")) end
    -- A healing sequence borrowed from the healer specialization only uses what is already known,
    -- so its spells are not missing for the current one.
    local own = {template}
    if template.heal then own[2] = heal end
    local missing, later, invalid, seen = {}, {}, {}, {}
    for _, t in ipairs(own) do
        for _, group in ipairs({"once", "cycle", "cd"}) do
            for _, entry in ipairs(t[group] or {}) do
                local ids = type(entry) == "table" and entry or {entry}
                local key = table.concat(ids, "/")
                if not seen[key] and not firstKnown(entry, group == "cd") then
                    local name
                    for _, id in ipairs(ids) do name = name or spellName(id) end
                    local level = name and laterLevel(ids)
                    local list = not name and invalid or level and later or missing
                    list[#list + 1] = (name or "?") .. "(" .. key .. ")"
                        .. (level and tr(" ab Stufe ", " at level ") .. level or "")
                end
                seen[key] = true
            end
        end
    end
    local parts = {}
    local function part(list, german, english)
        if #list > 0 then parts[#parts + 1] = tr(german, english) .. table.concat(list, ", ") end
    end
    part(invalid, "unbekannte Zauber-ID: ", "unknown spell ID: ")
    part(missing, "nicht gelernt (Talent oder Lehrer): ", "not learned (talent or trainer): ")
    part(later, "kommt später: ", "coming later: ")
    if #missing == 0 and #invalid == 0 then
        table.insert(parts, 1, #later == 0 and tr("alle Zauber bekannt.", "all spells known.")
            or tr("alle bisher erlernbaren Zauber bekannt.", "all spells learnable so far are known."))
    end
    print((Brand.name .. " %s: %s"):format(label, table.concat(parts, " · ")))
end

local api, pending
local failed = {} -- one macro warning per sequence and session
local function nextKey()
    local serial = api.serial()
    local Bars = NRF.Bars
    repeat
        serial = serial + 1
        local _, scope = Bars.MacroLookup(Brand.keyPrefix .. serial)
        if scope == "api" or not scope then return end
    until scope == "missing"
    api.setSerial(serial)
    return Brand.keyPrefix .. serial
end

-- The defaults use one macro per slot and character (damage, heal) for every specialization: a spec
-- switch rewrites the same macro, so the action bars keep it. The key of the current spec's default
-- is kept; older default macros of other specs are deleted if unchanged. Edited defaults and own
-- sequences keep their own macros.
local function slotKey(slot, current)
    local keys = type(NRF.char.presetKeys) == "table" and NRF.char.presetKeys or {}
    NRF.char.presetKeys = keys
    if not keys[slot] then
        for _, record in ipairs(current) do
            if record.preset == slot and not record.presetCustom then keys[slot] = record.key end
        end
        keys[slot] = keys[slot] or nextKey()
    end
    return keys[slot]
end

local function adopt(record, key)
    if not key or record.key == key then return end
    local index, scope = NRF.Bars.MacroLookup(record.key)
    if index and scope == "character" and record.body and select(3, call(GetMacroInfo, index)) == record.body then
        call(DeleteMacro, index)
    end
    record.key = key
end

local function shareDefaultMacros(current, data)
    local lists = {current}
    if type(data) == "table" and type(data.specs) == "table" then
        for _, list in pairs(data.specs) do
            if type(list) == "table" and list ~= current then lists[#lists + 1] = list end
        end
    end
    for _, list in ipairs(lists) do
        for _, record in ipairs(list) do
            if record.preset and not record.presetCustom then adopt(record, slotKey(record.preset, current)) end
        end
    end
end

-- Keeps the bundled sequences available: a deleted default comes back as a fresh copy, a
-- default edited in the window keeps its slot but no longer follows the template, and a
-- deleted character macro is recreated for every saved sequence.
-- the vorlage command aus switches the automatic defaults off for this character.
local function refresh()
    if not api or not NRF.char or InCombatLockdown() then pending = true return end
    pending = false
    if api.ready and not api.ready() then return end
    local records, data = api.records()
    local Bars = NRF.Bars
    if not NRF.char.rotationPresetsOff then shareDefaultMacros(records, data) end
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
            if record and not record.presetCustom and (record.presetSig ~= sig or record.resetMode ~= want.resetMode) then
                record.label, record.steps, record.resetMode = want.label, want.steps, want.resetMode
                record.fallback, record.priority, record.combatPriority = nil, want.priority, nil
                record.native = nil
                record.attack = want.attack
                record.presetSig = sig
                local problem = api.sync(record)
                if problem then print(Brand.name .. " (" .. record.label .. "): " .. problem) end
                updated = updated + 1
            elseif not record and not NRF.char.rotationPresetsOff then
                local key = slotKey(slot, records)
                if key then
                    record = {label = want.label, steps = want.steps, key = key, resetMode = want.resetMode,
                        preset = slot, presetSig = sig, attack = want.attack, priority = want.priority}
                    records[#records + 1] = record
                    local problem = api.sync(record)
                    if problem then
                        table.remove(records)
                        print(Brand.name .. " (" .. want.label .. "): " .. problem)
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
                print(Brand.name .. " (" .. record.label .. "): " .. problem)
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

-- Lets the module trigger a refresh after a specialization switch or finished migration.
function NRF.RefreshRotationPresets()
    if api then schedule() end
end

-- Called by NRF.InitializeRotation with the module's record access and macro sync.
function NRF.StartRotationPresets(access)
    if api then return end
    api = access
    local events = CreateFrame("Frame")
    for _, event in ipairs({
        "SPELLS_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE",
        "ACTIVE_COMBAT_CONFIG_CHANGED", "TRAIT_CONFIG_UPDATED",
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

-- the vorlage command [aus|reset|check]: defaults on (and created), off, reset to the template,
-- or list the template spells this character does not know.
function NRF.ImportRotationPresets(option)
    if not api or not NRF.char then return end
    if InCombatLockdown() then
        print(tr(Brand.name .. ": Vorlagen nach dem Kampf erneut versuchen.", Brand.name .. ": Try again after combat."))
        return
    end
    if option == "check" or option == "prüfen" then return report() end
    if option == "aus" or option == "off" then
        NRF.char.rotationPresetsOff = true
        print(tr(Brand.name .. ": Standardfolgen werden nicht mehr automatisch angelegt.",
            Brand.name .. ": Default sequences are no longer added automatically."))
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
    print((Brand.name .. ": %s"):format(tr("Standardfolgen angelegt: ", "Defaults added: ") .. (created or 0)
        .. tr(", aktualisiert: ", ", updated: ") .. (updated or 0)))
end
end)
