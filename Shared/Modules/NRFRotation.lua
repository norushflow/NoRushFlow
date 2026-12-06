local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF = ...
local Bars = NRF.Bars
local de = GetLocale() == "deDE"
local function tr(german, english) return de and german or Project.Inline(german, english) end
local panel, title, nameBox, hint
local controls = {rows={}, actions={}, mouseovers={}}
local draft, editing, spells, resetMode
local upcoming, previewOffset = {}, 0
local extras, extraHeading = {}, nil
local EXTRA_ROW, EXTRA_MAX = 26, 6
local loadedSteps -- the saved step list the open draft was copied from
local leftPage, rightPage = 0, 0
local draw
-- Rotations are stored per class and specialization in the account database, so every
-- character of the same class and spec shares them. The serial counter is per class because
-- character macros (NRFRotN) are shared by all specs of one character.
local STORE_NONE = "none"
local specKey, classStore, migrated

local function currentClass()
    local _, class = UnitClass("player")
    return Bars.Text(class) and class or nil
end

local function currentSpec()
    if Project.client == "Retail" then
        local index = Bars.Call(GetSpecialization)
        local id = Bars.Number(index) and Bars.Call(GetSpecializationInfo, index)
        return Bars.Number(id) and id or STORE_NONE
    end
    local chosen = C_SpecializationInfo and Bars.Call(C_SpecializationInfo.GetSpecialization)
    if not Bars.Number(chosen) and GetPrimaryTalentTree then chosen = Bars.Call(GetPrimaryTalentTree) end
    if Bars.Number(chosen) and chosen > 0 then return chosen end
    local best, tree = 0, STORE_NONE
    if GetTalentTabInfo then
        for index = 1, 3 do
            local r = {Bars.Call(GetTalentTabInfo, index)}
            local points = Bars.Text(r[1]) and r[3] or r[5]
            if Bars.Number(points) and points > best then best, tree = points, index end
        end
    end
    return tree
end

local function classData(class)
    local root = NRF.db
    root.rotationStore = type(root.rotationStore) == "table" and root.rotationStore or {}
    local data = root.rotationStore[class]
    if type(data) ~= "table" then
        data = {serial = 0, specs = {}}
        root.rotationStore[class] = data
    end
    data.specs = type(data.specs) == "table" and data.specs or {}
    data.serial = type(data.serial) == "number" and data.serial or 0
    return data
end

local function records()
    local class = currentClass()
    if not class or not NRF.db then return {} end
    local data = classData(class)
    specKey = specKey or currentSpec()
    local list = data.specs[specKey]
    if type(list) ~= "table" then
        list = {}
        data.specs[specKey] = list
    end
    return list, data
end

local function serial()
    local _, data = records()
    return data and data.serial or 0
end

local function setSerial(value)
    local _, data = records()
    if data then data.serial = value end
end

local function signatureOf(record)
    local parts = {record.label or ""}
    for _, step in ipairs(record.steps or {}) do
        parts[#parts + 1] = (step.name or "") .. ":" .. (step.repeats or 1) .. (step.oncePerTarget and "o" or "")
            .. (step.macro or "")
    end
    return table.concat(parts, "|")
end

local function cloneRecord(record)
    if type(record) ~= "table" then return record end
    local copy = {}
    for key, value in pairs(record) do copy[key] = cloneRecord(value) end
    return copy
end

-- One-time move of the old per-character list into the store of the current class and spec.
-- The old list stays in the character data untouched, so nothing is lost; a later hand-off
-- from the standalone addon clears the flag and merges again without duplicates.
local function migrateLegacy(final)
    if migrated or not NRF.db or not NRF.char then return migrated end
    local legacy = NRF.char.rotations
    if type(legacy) ~= "table" or #legacy == 0 or NRF.char.rotationsMigrated then
        migrated = true
        return true
    end
    local class = currentClass()
    if not class then return false end
    local key = currentSpec()
    if key == STORE_NONE and not final then return false end
    specKey = key
    local list, data = records()
    local known, used, slots = {}, {}, {}
    for _, record in ipairs(list) do
        known[signatureOf(record) .. "#" .. tostring(record.key)] = true
        used[record.key or ""] = true
        if record.preset then slots[record.preset] = true end
    end
    for _, spec in pairs(data.specs) do
        for _, record in ipairs(spec) do used[record.key or ""] = true end
    end
    data.serial = math.max(data.serial, NRF.char.rotationSerial or 0)
    for _, record in ipairs(legacy) do
        local sig = type(record) == "table" and type(record.steps) == "table" and signatureOf(record) .. "#" .. tostring(record.key)
        -- Skip exact copies and unmodified defaults that this spec already regenerates itself.
        local redundant = sig and (known[sig] or (record.preset and not record.presetCustom and slots[record.preset]))
        if sig and not redundant then
            local entry = cloneRecord(record)
            if entry.preset and slots[entry.preset] then
                entry.preset, entry.presetSig, entry.presetCustom = nil, nil, nil
            end
            if entry.preset then slots[entry.preset] = true end
            if not entry.key or used[entry.key] then
                -- Another character already used this macro name for a different sequence.
                repeat data.serial = data.serial + 1 until not used["NRFRot" .. data.serial]
                entry.key, entry.body = "NRFRot" .. data.serial, nil
            end
            used[entry.key] = true
            known[sig] = true
            list[#list + 1] = entry
        end
    end
    NRF.char.rotationsMigrated = true
    migrated = true
    return true
end

function NRF.GetRotationSpells()
    local list, seen, byID = {}, {}, {}
    local function add(name, icon, assistant)
        if Bars.Text(name) and not seen[name] then
            seen[name] = true
            list[#list + 1] = {name = name, icon = icon, assistant = assistant}
        end
    end
    local assisted = Project.client == "Retail" and C_AssistedCombat
    if assisted and Bars.Call(assisted.IsAvailable) and C_Spell then
        local spellID = Bars.Call(assisted.GetActionSpell)
        local spell = Bars.Number(spellID) and spellID > 0 and Bars.Call(C_Spell.GetSpellInfo, spellID)
        if Bars.Table(spell) then add(spell.name, spell.iconID, spellID) end
    end
    local api = C_SpellBook
    if api and api.GetNumSpellBookSkillLines then
        local bank = Enum.SpellBookSpellBank.Player
        for line = 1, api.GetNumSpellBookSkillLines() do
            local info = api.GetSpellBookSkillLineInfo(line)
            if info and (not info.offSpecID or info.offSpecID == 0) then
                for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = api.GetSpellBookItemInfo(slot, bank)
                    if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isOffSpec then
                        local entry = not item.isPassive and Bars.Text(item.name)
                            and {name = item.name, icon = item.iconID} or false
                        if Bars.Number(item.actionID) then byID[item.actionID] = byID[item.actionID] or entry end
                        if Bars.Number(item.spellID) then byID[item.spellID] = byID[item.spellID] or entry end
                        if entry then add(entry.name, entry.icon) end
                    end
                end
            end
        end
    elseif GetNumSpellTabs then
        for line = 1, GetNumSpellTabs() do
            local _, _, offset, count = GetSpellTabInfo(line)
            for slot = offset + 1, offset + count do
                if GetSpellBookItemInfo(slot, "spell") == "SPELL" and not IsPassiveSpell(slot, "spell") then
                    add(GetSpellBookItemName(slot, "spell"), GetSpellBookItemTexture(slot, "spell"))
                end
            end
        end
    end
    table.sort(list, function(a,b)
        if a.assistant ~= b.assistant then return a.assistant ~= nil end
        return a.name < b.name
    end)
    return list, byID
end

-- Spells of the edited default sequence that are not learned yet, with their level. kind is
-- the record's preset ("damage" or "heal"); own sequences follow no default and list none.
-- They are shown in the preview below the steps, never in the pickable spell list.
local function upcomingSpells(learned, kind)
    local list = {}
    if kind ~= "damage" and kind ~= "heal" then return list end
    local classes = NRF.RotationPresets and NRF.RotationPresets[Project.client]
    local data = classes and classes[currentClass() or ""]
    local level = UnitLevel("player")
    local levelOf = (C_Spell and C_Spell.GetSpellLevelLearned) or GetSpellLevelLearned
    if type(data) ~= "table" or not Bars.Number(level) or not levelOf then return list end
    local seen = {}
    for _, spell in ipairs(learned) do seen[spell.name] = true end
    local function consider(id)
        if not Bars.Number(id) then return end
        local ok, required = pcall(levelOf, id)
        if not (ok and Bars.Number(required) and required > level) then return end
        local name, icon
        if C_Spell and C_Spell.GetSpellInfo then
            local okInfo, info = pcall(C_Spell.GetSpellInfo, id)
            if okInfo and type(info) == "table" then name, icon = info.name, info.iconID end
        end
        if not name and GetSpellInfo then
            local okInfo, n, _, i = pcall(GetSpellInfo, id)
            if okInfo then name, icon = n, i end
        end
        if Bars.Text(name) and not seen[name] then
            seen[name] = true
            list[#list + 1] = {name = name, icon = icon, level = required, locked = true}
        end
    end
    local function walk(group)
        if type(group) ~= "table" then return end
        for _, key in ipairs({"once", "cycle", "cd"}) do
            for _, entry in ipairs(group[key] or {}) do
                if type(entry) == "table" then
                    for _, id in ipairs(entry) do consider(id) end
                else
                    consider(entry)
                end
            end
        end
    end
    local spec = currentSpec()
    local template = type(spec) == "number" and data[spec] or nil
    if kind == "damage" then
        walk(data.start)
        walk(template)
    else
        -- Without an own heal template the class heal sequence applies, as in the presets.
        local own = (template or data.start or {}).heal
        local shared = data.heal and data[data.heal]
        walk(type(own) == "table" and own or shared and shared.heal)
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    return list
end

NRF.UpcomingRotationSpells = upcomingSpells

-- Learned spells that deserve an own key next to the sequence, in the order of
-- NRF.RotationExtras. Rows can be dragged onto the action bars; nothing is placed automatically.
-- Spells a later level brings follow greyed out with that level, like the preview of the steps.
local function extraSpells(learned)
    local list, later = {}, {}
    local level = UnitLevel and Bars.Call(UnitLevel, "player")
    local levelOf = (C_Spell and C_Spell.GetSpellLevelLearned) or GetSpellLevelLearned
    local classes = NRF.RotationExtras and NRF.RotationExtras[Project.client]
    local data = classes and classes[currentClass() or ""]
    if not data then return list end
    local byName = {}
    for _, spell in ipairs(learned) do byName[spell.name] = spell end
    local seen = {}
    for _, entry in ipairs(data) do
        local id, name, icon = entry[1], nil, nil
        if C_Spell and C_Spell.GetSpellInfo then
            local ok, info = pcall(C_Spell.GetSpellInfo, id)
            if ok and type(info) == "table" then name, icon = info.name, info.iconID end
        end
        if not name and GetSpellInfo then
            local ok, result, _, texture = pcall(GetSpellInfo, id)
            if ok then name, icon = result, texture end
        end
        local spell = Bars.Text(name) and byName[name]
        if spell and not seen[name] then
            seen[name] = true
            list[#list + 1] = {id = id, name = name, icon = spell.icon, group = entry[2]}
        elseif Bars.Text(name) and not seen[name] and levelOf and Bars.Number(level) then
            local ok, required = pcall(levelOf, id)
            if ok and Bars.Number(required) and required > level then
                seen[name] = true
                later[#later + 1] = {id = id, name = name, icon = icon, group = entry[2], level = required, locked = true}
            end
        end
    end
    table.sort(later, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    for _, spell in ipairs(later) do list[#list + 1] = spell end
    return list
end
NRF.ExtraRotationSpells = extraSpells

local function start(index)
    editing, draft, spells = index, {}, NRF.GetRotationSpells()
    local old = records()[index]
    upcoming, previewOffset = upcomingSpells(spells, old and old.preset), 0
    extras = extraSpells(spells)
    loadedSteps = old and old.steps
    resetMode=old and old.resetMode or "none"
    if old then
        for i, step in ipairs(old.steps) do draft[i] = step end
    end
    leftPage, rightPage = 0, 0
    nameBox:SetText(old and old.label or "")
    draw()
end

local runners = {}
local questionIcon = 134400
local tooltipLine = "#showtooltip\n"
local actionBars = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button",
    "MultiBar6Button", "MultiBar7Button",
}
local iconLayers = {}
local refreshPending

local function normalizedMacroBody(body)
    if Bars.Text(body) then return (body:gsub("\r\n","\n"):gsub("%s+$","")) end
end

local function queueIconRefresh()
    if refreshPending or not C_Timer then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        local getText = C_ActionBar and C_ActionBar.GetActionText or GetActionText
        local getTexture = C_ActionBar and C_ActionBar.GetActionTexture or GetActionTexture
        local macroRunners = {}
        for _, prefix in ipairs(actionBars) do
            for slot = 1, 12 do
                local button = _G[prefix .. slot]
                if button and not button:IsForbidden() then
                    local icon = button.icon or button.Icon
                    local action = button.action
                    if not Bars.Number(action) then action = button:GetAttribute("action") end
                    local texture
                    if Bars.Public(icon) and icon and Bars.Number(action) then
                        local runner = macroRunners[action]
                        if runner == nil then
                            local kind, index = Bars.Call(GetActionInfo, action)
                            if kind == "macro" then
                                local name = Bars.Call(getText, action)
                                if Bars.Text(name) then
                                    local candidate = runners[name]
                                    index = candidate and candidate.rotationBody and Bars.MacroLookup(name) or nil
                                end
                                if Bars.Number(index) then
                                    local actual, _, body = Bars.Call(GetMacroInfo, index)
                                    runner = actual and runners[actual]
                                    if not (runner and runner.rotationBody and
                                        runner.rotationBody == normalizedMacroBody(body)) then
                                        runner = nil
                                    end
                                end
                            end
                            macroRunners[action] = runner or false
                        end
                        if runner then
                            if runner.rotationBody:sub(1, #tooltipLine) == tooltipLine then
                                -- A native once-per-target opener takes precedence while WoW reports its icon.
                                texture = Bars.Call(getTexture, action)
                            end
                            if not texture or texture == questionIcon then
                                local step = runner:GetAttribute("next")
                                texture = Bars.Number(step) and runner.rotationIcons[step]
                            end
                        end
                    end
                    local layer = iconLayers[button]
                    if texture then
                        -- Blizzard may repaint its own texture during the same click.
                        if not layer then
                            layer = button:CreateTexture(nil, "ARTWORK", nil, 1)
                            layer:SetAllPoints(icon)
                            layer:SetTexCoord(icon:GetTexCoord())
                            iconLayers[button] = layer
                        end
                        layer:SetTexture(texture)
                        layer:SetVertexColor(icon:GetVertexColor())
                        layer:Show()
                    elseif layer then
                        layer:Hide()
                    end
                end
            end
        end
    end)
end

local quietUntil
local function installRotationErrorFilter()
    local frame = UIErrorsFrame
    if not frame or frame:IsForbidden() or frame:IsProtected() or InCombatLockdown() then return end
    local onEvent = frame:GetScript("OnEvent")
    if not onEvent then return end
    frame:SetScript("OnEvent", function(self, event, ...)
        -- The macro marks each key press before attempting a cast.
        if event == "UI_ERROR_MESSAGE" and quietUntil and GetTime() <= quietUntil then return end
        return onEvent(self, event, ...)
    end)
end

local function sequenceButtonName(key)
    -- Established character macros still point at the original secure buttons.
    local prefix = key:match("^NRFRot%d+$") and "NRFSequence" or "ForeverBuddySequence"
    return prefix .. key
end

local function mouseoverOptions(steps, friendlyOnly)
    local options = {}
    local api = C_Spell
    local helpful = api and api.IsSpellHelpful or IsHelpfulSpell
    local harmful = api and api.IsSpellHarmful or IsHarmfulSpell
    for i, step in ipairs(steps) do
        if step.mouseover == true then
            local help = not step.assistant and Bars.Call(helpful, step.name)
            local harm = not friendlyOnly and (step.assistant or Bars.Call(harmful, step.name))
            local condition = help and "[@mouseover,help,nodead]" or ""
            if harm then condition = condition .. "[@mouseover,harm,nodead]" end
            if condition ~= "" then options[i] = condition end
        end
    end
    return options
end

-- Channeled spells run only while no other line casts: every line of such a sequence gets [nochanneling],
-- so a key press during the channel does nothing instead of cancelling it. Known channels by spell ID cover
-- tooltips that are not loaded yet; the spell tooltip's "Channeled" cast line finds the rest.
local CHANNELED = {[47540] = true, [15407] = true, [5143] = true, [257044] = true, [356995] = true, [113656] = true,
    [64843] = true, [263165] = true, [205021] = true, [391528] = true, [48045] = true, [234153] = true,
    [740] = true, [689] = true, [1120] = true, [755] = true, [10] = true, [5740] = true, [16914] = true,
    [198590] = true, [212084] = true, [404977] = true, [443028] = true, [473728] = true, [51690] = true, [1261193] = true,
    -- Forever ranks: a spell found by name carries the ID of the highest learned rank.
    [17311] = true, [17312] = true, [17313] = true, [17314] = true, [18807] = true, [5144] = true, [5145] = true,
    [8416] = true, [8417] = true, [10211] = true, [10212] = true, [25345] = true, [1240720] = true, [1240721] = true,
    [1316995] = true, [699] = true, [709] = true, [7651] = true, [11699] = true, [11700] = true, [8288] = true,
    [8289] = true, [11675] = true, [3698] = true, [3699] = true, [3700] = true, [11693] = true, [11694] = true,
    [11695] = true, [5138] = true, [6226] = true, [11703] = true, [11704] = true, [6141] = true, [8427] = true,
    [10185] = true, [10186] = true, [10187] = true, [6219] = true, [11677] = true, [11678] = true, [1949] = true,
    [11683] = true, [11684] = true, [17401] = true, [17402] = true, [8918] = true, [9862] = true, [9863] = true,
    [1510] = true, [14294] = true, [14295] = true, [605] = true, [10911] = true, [10912] = true, [12051] = true}
local channelCache = {}
local function isChanneled(name)
    if not Bars.Text(name) then return false end
    local cached = channelCache[name]
    if cached ~= nil then return cached end
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, name)
    local id = Bars.Table(info) and Bars.Number(info.spellID) and info.spellID
    if not id then return false end
    if CHANNELED[id] then channelCache[name] = true return true end
    local word = _G.SPELL_CAST_CHANNELED
    local data = C_TooltipInfo and C_TooltipInfo.GetSpellByID and Bars.Call(C_TooltipInfo.GetSpellByID, id)
    local lines = Bars.Table(data) and Bars.Table(data.lines) and data.lines
    if not (lines and #lines > 0 and Bars.Text(word)) then return false end
    local found = false
    for _, line in ipairs(lines) do
        if Bars.Table(line) then
            local left, right = line.leftText, line.rightText
            if (Bars.Text(left) and left:find(word, 1, true)) or (Bars.Text(right) and right:find(word, 1, true)) then
                found = true
            end
        end
    end
    channelCache[name] = found
    return found
end

-- "[a][b]" becomes "[a,nochanneling][b,nochanneling][nochanneling]" (the empty group keeps the default target).
local function guarded(condition)
    if condition == "" then return "[nochanneling]" end
    return (condition:gsub("%]", ",nochanneling]")) .. "[nochanneling]"
end

-- The presets build macro blocks with these.
NRF.BlockHelpers = {channeled = isChanneled}

local function castSequence(steps, options, once, resetTarget, guard)
    local names, condition = {}
    for i, step in ipairs(steps) do
        if (not not step.oncePerTarget) == once then
            if step.assistant then
                if not resetTarget then return end
                return nil, tr("Einzeltasten-Assistent: Für gemischte Folgen Reset Aus oder Kampf wählen, ohne 1×/Ziel für den Assistenten.",
                    "Single-Button Assistant: For mixed sequences, choose Off or Combat and leave once-per-target off for the assistant.")
            end
            local current = options[i] or ""
            if condition and condition ~= current then
                if not resetTarget then return end
                return nil, once
                    and tr("Bei 1×/Ziel brauchen alle Zauber dieselbe Zielbedingung.",
                        "Once-per-target spells must share the same targeting condition.")
                    or tr("Bei Zielwechsel brauchen alle wiederholten Zauber dieselbe Zielbedingung.",
                        "With Target reset, repeating spells must share the same targeting condition.")
            end
            condition = current
            for _ = 1, once and 1 or (step.repeats or 1) do
                names[#names + 1] = step.castName or step.name
            end
        end
    end
    if #names == 0 or (not resetTarget and condition == "") then return end
    if once then names[#names + 1] = "null" end
    if guard then condition = guarded(condition) .. " "
    elseif condition ~= "" then condition = condition .. "[] " end
    local reset = resetTarget and "reset=target " or ""
    return "/castsequence " .. condition .. reset .. table.concat(names, ", ")
end

-- Resolves IDs for macro lines on both clients, including Forever's ranked spells.
local function macroSpellName(spellID)
    if not Bars.Number(spellID) then return end
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, spellID)
    if Bars.Table(info) and Bars.Text(info.name) then return info.name end
    local name = Bars.Call(GetSpellInfo, spellID)
    if Bars.Text(name) then return name end
end

-- Spells placed on the ground (Retail totems such as Surging Totem, area spells, leaps). The sequence
-- button cannot place them (it shows the placement cursor), so they get an own line in the macro:
-- healing and support at the player's feet, damage at the mouse cursor. WoW's helpful/harmful check
-- does not classify ground spells, so the list says where each one goes.
local GROUND_SPELLS = {
    Retail = {
        -- Metamorphosis (Havoc) transforms in place instead of leaping to the mouse.
        player = {444995, 73920, 98008, 192077, 145205, 34861, 62618, 115315, 191427},
        cursor = {192222, 192058, 61882, 43265, 190356, 2120, 5740, 204596, 32375, 30283, 1122, 152108,
            113724, 6544, 189110, 187650, 1543},
    },
    Forever = {cursor = {10, 2120, 5740, 1510, 16914}},
}
local groundIDs, groundNames, groundMissing = {}, {}, true
for target, list in pairs(GROUND_SPELLS[Project.client] or {}) do
    for _, spellID in ipairs(list) do groundIDs[spellID] = target end
end

local function plainName(name)
    return Bars.Text(name) and (name:gsub("%s*%(.-%)$", "")) or nil
end

-- "player", "cursor" or nil. By spell ID where the client resolves the name (also an active
-- replacement such as Surging Totem for Healing Rain), else by localized name. Names missing at
-- login are looked up again later.
local function isGround(name)
    name = plainName(name)
    if not name then return nil end
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, name)
    local byID = Bars.Table(info) and Bars.Number(info.spellID) and groundIDs[info.spellID]
    if byID then return byID end
    if groundMissing then
        groundMissing = false
        for spellID, target in pairs(groundIDs) do
            local known = macroSpellName(spellID)
            if known then groundNames[known] = target else groundMissing = true end
        end
    end
    return groundNames[name]
end
NRF.BlockHelpers.ground = isGround

-- A replacement (Surging Totem for Healing Rain) ignores @player when cast by its own name and shows
-- the placement cursor. The base spell's name keeps the target; WoW casts the replacement.
local function groundCastName(name)
    local info = C_Spell and Bars.Call(C_Spell.GetSpellInfo, plainName(name))
    local spellID = Bars.Table(info) and info.spellID
    local base = Bars.Number(spellID) and Bars.Call(FindBaseSpellByID, spellID)
    if Bars.Number(base) and base ~= spellID then return macroSpellName(base) or name end
    return name
end

-- Macro line for a ground spell, once per target or fight: totems such as Surging Totem can be moved
-- again without a cooldown, and a plain /cast would take every press and stall the sequence.
local function groundLine(name, condition, guard)
    local combat = (condition or ""):find("^%[combat") and "combat," or ""
    if guard then combat = combat .. "nochanneling," end
    return "/castsequence [" .. combat .. "@" .. isGround(name) .. "] reset=target/combat "
        .. groundCastName(name) .. ", null"
end

local function groundStep(step)
    return not step.macro and not step.assistant and not step.oncePerTarget and isGround(step.castName or step.name)
end

-- Spell names for priority lines (cooldowns) cast before the sequence step on every press.
local function priorityNames(spellIDs)
    local names = {}
    for _, spellID in ipairs(Bars.Table(spellIDs) and spellIDs or {}) do
        names[#names + 1] = macroSpellName(spellID)
    end
    return names
end

-- A step may be a whole macro block (several /cast lines, tried top to bottom on one press). Such a sequence
-- consists of its button only: every condition lives inside the blocks.
local function hasBlocks(steps)
    for _, step in ipairs(steps) do if step.macro then return true end end
    return false
end

local function launcher(record, options)
    local key, steps, mode = record.key, record.steps, record.resetMode
    if hasBlocks(steps) then
        local lines = {}
        if record.attack == "melee" then lines[1] = "/startattack [harm,nodead]" end
        lines[#lines + 1] = "/click " .. sequenceButtonName(key)
        return "/nq\n" .. table.concat(lines, "\n")
    end
    local fallback = macroSpellName(record.fallback)
    local priority = priorityNames(record.priority)
    -- A channeled spell anywhere in the sequence, its cooldowns or the fallback guards all lines.
    local guard = isChanneled(fallback)
    for _, name in ipairs(priority) do guard = guard or isChanneled(name) end
    for _, step in ipairs(steps) do guard = guard or (not step.assistant and not step.macro and isChanneled(step.castName or step.name)) end
    local nc = guard and "nochanneling" or nil
    local opening, problem = castSequence(steps, options, true, true, guard)
    if problem then return nil, problem end
    local lines = {}
    if record.attack == "melee" then
        lines[1] = "/startattack [harm,nodead]"
    elseif record.attack == "ranged" then
        local autoShot = macroSpellName(75)
        if autoShot then lines[1] = "/cast [harm,nodead" .. (nc and ",nochanneling" or "") .. "] !" .. autoShot end
    end
    if opening then lines[#lines + 1] = opening end
    -- Cooldowns first: a ready one takes the global cooldown, otherwise the line fails quietly.
    local first, count = #lines + 1, 0
    local priorityCondition = record.combatPriority and "[combat,harm,nodead" .. (nc and ",nochanneling" or "") .. "] "
        or nc and "[nochanneling] " or ""
    for _, name in ipairs(priority) do
        lines[#lines + 1] = isGround(name) and groundLine(name, priorityCondition, guard)
            or "/cast " .. priorityCondition .. name
        count = count + 1
    end
    -- Ground steps leave the sequence and get their own line, cast whenever they are ready.
    local rest, restOptions = {}, {}
    local placed = {}
    for _, name in ipairs(priority) do placed[name] = true end
    for i, step in ipairs(steps) do
        if groundStep(step) then
            local name = step.castName or step.name
            if not placed[name] then
                placed[name] = true
                lines[#lines + 1] = groundLine(name, nil, guard)
                count = count + 1
            end
        else
            rest[#rest + 1] = step
            restOptions[#rest] = options[i]
        end
    end
    steps, options = rest, restOptions
    local cycle
    if #steps == 1 and steps[1].assistant then
        local condition = guard and guarded(options[1] or "") .. " " or options[1] and options[1] .. "[] " or ""
        cycle = "/cast " .. condition .. steps[1].name
    elseif mode == "target" then
        cycle, problem = castSequence(steps, options, false, true, guard)
        if problem then return nil, problem end
    elseif mode == "none" then
        -- A shared mouseover condition lets WoW advance only after each successful cast.
        cycle = castSequence(steps, options, false, false, guard)
        if cycle and #cycle + (opening and #opening + 1 or 0) > 255 then cycle = nil end
    end
    if cycle then
        lines[#lines + 1] = cycle
    elseif mode ~= "target" then
        for _, step in ipairs(steps) do
            if not step.oncePerTarget then
                lines[#lines + 1] = "/click " .. (guard and "[nochanneling] " or "") .. sequenceButtonName(key)
                break
            end
        end
    end
    if fallback and #lines > 0 then
        local condition = record.combatPriority and "[harm,nodead" .. (nc and ",nochanneling" or "") .. "] "
            or nc and "[nochanneling] " or ""
        lines[#lines + 1] = isGround(fallback) and groundLine(fallback, condition, guard) or "/cast " .. condition .. fallback
    end
    local body = table.concat(lines,"\n")
    -- Priority lines need the quiet prefix; drop the last ones until the macro fits.
    while count > 0 and #body + 4 > 255 do
        table.remove(lines, first + count - 1)
        count = count - 1
        body = table.concat(lines,"\n")
    end
    -- Leave room for existing sequences that already reach the macro limit.
    local quietBody = "/nq\n"..body
    if #quietBody<=255 then body=quietBody end
    if #body>255 then
        return nil,tr("Folge zu lang für ein Makro.", "Sequence exceeds the macro length limit.")
    end
    if count == 0 and (opening or cycle) and #body + #tooltipLine <= 255 then
        body = tooltipLine .. body
    end
    return body
end

-- WoW does not run a button's macro block when another macro clicks it. For block sequences the keys of the
-- action bar slots that hold the sequence's macro are therefore bound straight to its button; the macro stays
-- on the bar. Mouse clicks on the bar still go through the macro and cast nothing.
local barCommands = {ActionButton = "ACTIONBUTTON", MultiBarBottomLeftButton = "MULTIACTIONBAR1BUTTON",
    MultiBarBottomRightButton = "MULTIACTIONBAR2BUTTON", MultiBarRightButton = "MULTIACTIONBAR3BUTTON",
    MultiBarLeftButton = "MULTIACTIONBAR4BUTTON", MultiBar5Button = "MULTIACTIONBAR5BUTTON",
    MultiBar6Button = "MULTIACTIONBAR6BUTTON", MultiBar7Button = "MULTIACTIONBAR7BUTTON"}
local keyOwner, boundKeys, keyPending
local warnedKeys = {}

local function bindBlockKeys()
    if InCombatLockdown() or not (SetOverrideBindingClick and GetBindingKey and RegisterStateDriver) then return end
    local wanted, signature, seen, missing = {}, {}, {}, {}
    local getText = C_ActionBar and C_ActionBar.GetActionText or GetActionText
    -- Every action button holding a block macro, with the binding commands that press it.
    local function visit(button, ...)
        if type(button) ~= "table" then return end
        local action = button._state_action or button.action
        if not Bars.Number(action) and button.GetAttribute then action = button:GetAttribute("action") end
        local name = Bars.Number(action) and Bars.Call(getText, action)
        local runner = Bars.Text(name) and runners[name]
        if not (runner and runner.usesBlocks) then return end
        if missing[name] == nil then missing[name] = true end
        for index = 1, select("#", ...) do
            local command = select(index, ...)
            for _, key in ipairs(command and {Bars.Call(GetBindingKey, command)} or {}) do
                missing[name] = false
                if not seen[key] then
                    seen[key] = true
                    wanted[#wanted + 1] = {key = key, button = sequenceButtonName(name)}
                    signature[#signature + 1] = key .. "=" .. name
                end
            end
        end
    end
    for prefix, command in pairs(barCommands) do
        for slot = 1, 12 do visit(_G[prefix .. slot], command .. slot) end
    end
    -- Bar add-ons: Bartender4, Dominos and ElvUI (which names the binding of each button itself).
    for index = 1, 180 do
        visit(_G["BT4Button" .. index], "CLICK BT4Button" .. index .. ":Keybind",
            "CLICK BT4Button" .. index .. ":LeftButton")
        visit(_G["DominosActionButton" .. index], "CLICK DominosActionButton" .. index .. ":HOTKEY")
    end
    for bar = 1, 15 do
        for slot = 1, 12 do
            local button = _G["ElvUI_Bar" .. bar .. "Button" .. slot]
            if button then visit(button, button.keyBoundTarget) end
        end
    end
    -- Say once per sequence when its macro sits on a bar but no key could be found for it.
    for name, without in pairs(missing) do
        if without and not warnedKeys[name] then
            warnedKeys[name] = true
            print("NRFRotation: " .. tr("Keine Taste für " .. name .. " gefunden. Belege den Leistenplatz mit einer Taste; ein Mausklick auf das Makro zaubert nicht.",
                "No key found for " .. name .. ". Bind a key to its action bar slot; clicking the macro with the mouse casts nothing."))
        end
    end
    table.sort(signature)
    signature = table.concat(signature, ";")
    -- Setting a binding raises UPDATE_BINDINGS itself: act only on a change.
    if signature == (boundKeys or "") then return end
    boundKeys = signature
    if not keyOwner then
        keyOwner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        -- Vehicles, possessed units and pet battles need the keys back, also during combat.
        keyOwner:SetAttribute("_onstate-bars", [[
            self:ClearBindings()
            if newstate == "own" then
                for i = 1, self:GetAttribute("keys") or 0 do
                    self:SetBindingClick(true, self:GetAttribute("key" .. i), self:GetAttribute("button" .. i))
                end
            end
        ]])
        RegisterStateDriver(keyOwner, "bars", "[vehicleui][overridebar][possessbar][petbattle] other; own")
    end
    ClearOverrideBindings(keyOwner)
    keyOwner:SetAttribute("keys", #wanted)
    for index, entry in ipairs(wanted) do
        keyOwner:SetAttribute("key" .. index, entry.key)
        keyOwner:SetAttribute("button" .. index, entry.button)
        SetOverrideBindingClick(keyOwner, true, entry.key, entry.button)
    end
end
NRF.BindBlockKeys = bindBlockKeys

local function queueKeyBinding()
    if keyPending or not C_Timer then return end
    keyPending = true
    C_Timer.After(.2, function() keyPending = false; bindBlockKeys() end)
end

local function watchBlockKeys()
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS",
        "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM",
        "PLAYER_SPECIALIZATION_CHANGED"}) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", queueKeyBinding)
end

local function configure(key, steps, mode, options, friendlyOnly)
    local runner = runners[key]
    if not runner then
        runner = CreateFrame("Button",sequenceButtonName(key),UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
        runner:RegisterForClicks("LeftButtonUp")
        runner:SetAttribute("useOnKeyDown",false)
        runner.RefreshRotationIcon = queueIconRefresh
        SecureHandlerWrapScript(runner,"OnClick",runner,[[
            local count = self:GetAttribute("count")
            if not count or count == 0 then return end
            local step = self:GetAttribute("next") or 1
            local block = self:GetAttribute("block"..step)
            if block then
                self:SetAttribute("type","macro")
                self:SetAttribute("macrotext",block)
            else
                self:SetAttribute("type","spell")
                self:SetAttribute("macrotext",nil)
                self:SetAttribute("spell",self:GetAttribute("step"..step))
            end
            local condition = self:GetAttribute("mouseover"..step)
            local unit
            if condition then unit = SecureCmdOptionParse(condition .. " mouseover") end
            if not unit and self:GetAttribute("friendlyOnly") then
                unit = SecureCmdOptionParse("[help,nodead] target; player")
            end
            self:SetAttribute("unit", unit)
            self:SetAttribute("next",step % count + 1)
            self:CallMethod("RefreshRotationIcon")
        ]])
        runner:SetAttribute("_onstate-rotationcombat",[[
            if newstate == "out" and self:GetAttribute("resetCombat") then
                self:SetAttribute("next",1)
                self:CallMethod("RefreshRotationIcon")
            end
        ]])

        runners[key]=runner
    end
    if mode=="combat" and not runner.combatDriver then
        RegisterStateDriver(runner,"rotationcombat","[combat] in; out")
        runner.combatDriver=true
    end
    runner:SetAttribute("resetCombat",mode=="combat")
    runner:SetAttribute("friendlyOnly", friendlyOnly)
    runner.rotationIcons = {}
    local count=0
    for i,step in ipairs(steps) do
        if not step.oncePerTarget and not groundStep(step) then
            for attempt=1,step.repeats or 1 do
                count=count+1
                runner:SetAttribute("step"..count,step.assistant or step.castName or step.name)
                runner:SetAttribute("mouseover"..count,options[i])
                runner:SetAttribute("block"..count,step.macro)
                runner.rotationIcons[count] = step.icon or questionIcon
            end
        end
    end
    runner:SetAttribute("count",count)
    -- Blocks of an earlier version of this sequence must not survive behind the new steps.
    for index = count + 1, math.max(count, runner.blockSlots or 0) do runner:SetAttribute("block"..index, nil) end
    runner.blockSlots = count
    local block = runner:GetAttribute("block1")
    runner.usesBlocks = block ~= nil
    runner:SetAttribute("macrotext", block)
    runner:SetAttribute("spell",count>0 and not block and runner:GetAttribute("step1") or nil)
    runner:SetAttribute("unit",nil)
    runner:SetAttribute("next",1)
    runner:SetAttribute("type",count>0 and (block and "macro" or "spell") or nil)
end

local function macroBody(index)
    return normalizedMacroBody(select(3,GetMacroInfo(index)))
end

local function applySequence(record, body, options)
    local key, steps, mode = record.key, record.steps, record.resetMode
    local friendlyOnly = record.preset == "heal" and not record.presetCustom
    if not body then
        options = mouseoverOptions(steps, friendlyOnly)
        local problem
        body, problem = launcher(record, options)
        if not body then return nil, problem end
    end
    -- Existing action-bar macros must have a live target even before the
    -- character macro list is available during login.
    if mode~="target" then configure(key,steps,mode,options,friendlyOnly) end
    local index, scope = Bars.MacroLookup(key)
    local dynamic = body:sub(1, #tooltipLine) == tooltipLine
    local icon = dynamic and questionIcon or steps[1].icon or questionIcon
    local actual=index and macroBody(index)
    local ok=index and actual==body
    local previous=normalizedMacroBody(record.body)
    -- Default macros are shared by all specializations: a spec switch rewrites the other spec's body.
    if not ok and index and (actual==previous or record.preset) then
        ok=pcall(EditMacro,index,key,icon,body)
    elseif scope=="missing" then
        ok=pcall(CreateMacro,key,icon,body,true)
    end
    index=Bars.MacroLookup(key)
    if not ok or not index or macroBody(index)~=body then
        return nil,tr("Makro prüfen: freier Platz oder manuelle Änderung.","Check macro space or external edits.")
    end
    local runner = runners[key]
    if runner then
        runner.rotationBody = body:find(sequenceButtonName(key), 1, true) and body or nil
        queueIconRefresh()
        queueKeyBinding()
    end
    return body
end

local function sync(record, body, options)
    local ok,body,problem=pcall(applySequence,record,body,options)
    if ok and body then record.body=body end
    if not ok then return tostring(body) end
    return problem
end

local function restoreSequences()
    if InCombatLockdown() then return end
    for _,record in ipairs(records()) do
        local problem=sync(record)
        if problem then print("NRFRotation ("..record.label.."): "..problem) end
    end
end

local function save()
    if InCombatLockdown() then return end
    local label = nameBox:GetText():match("^%s*(.-)%s*$")
    if label == "" or #draft == 0 then
        hint:SetText(tr("Name und Zauber fehlen?", "Enter a name and choose a spell."))
        return
    end
    local old = records()[editing]
    local counter = serial()
    local key = old and old.key
    if not key then
        repeat
            counter = counter + 1
            key = "NRFRot" .. counter
            local _, scope = Bars.MacroLookup(key)
            if scope == "api" or not scope then return hint:SetText("Macro API?") end
        until scope == "missing"
    end
    local options = mouseoverOptions(draft)
    local record = {label=label,steps=draft,key=key,resetMode=resetMode,body=old and old.body,
        fallback=old and old.fallback,priority=old and old.priority,attack=old and old.attack,
        combatPriority=old and old.combatPriority}
    local body, problem = launcher(record, options)
    if not body then
        hint:SetText(problem)
        return
    end
    -- An edited default keeps its slot (no duplicate) but stops following the template.
    if old and old.preset then record.preset,record.presetCustom=old.preset,true end
    records()[editing or (#records()+1)]=record
    setSerial(counter)
    problem=sync(record,body,options)
    draft,editing,leftPage=nil,nil,0
    draw()
    hint:SetText(tr("Gespeichert: ","Saved: ")..label..(problem and (" — "..problem) or ""))

end

local function requestDelete()
    local record = records()[editing]
    if not record or InCombatLockdown() then return end
    local dialog = "NRF_DELETE_ROTATION"
    StaticPopupDialogs[dialog] = StaticPopupDialogs[dialog] or {
        text = tr("Folge „%s“ löschen?", "Delete sequence “%s”?"),
        button1 = DELETE, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, target)
            if InCombatLockdown() or records()[editing] ~= target then return end
            local index, scope = Bars.MacroLookup(target.key)
            if scope == "api" or scope == "ambiguous" then
                hint:SetText(tr("Makro konnte nicht geprüft werden.", "Could not verify the macro."))
                return
            end
            if index and scope=="character" and select(3,GetMacroInfo(index))==target.body then
                local ok = pcall(DeleteMacro,index)
                if not ok or Bars.MacroLookup(target.key) then
                    hint:SetText(tr("Makro konnte nicht gelöscht werden.", "Could not delete the macro."))
                    return
                end
            end
            configure(target.key,{},nil,{})
            table.remove(records(),editing)
            editing,draft,leftPage=nil,nil,0
            draw()
        end,
    }
    StaticPopup_Show(dialog,record.label,nil,record)
end

-- Rotation window in the NoRushFlow Aurora style. Layout: sequence list, or in edit mode a
-- searchable spell list on the left and the ordered steps on the right. All lists scroll with
-- the mouse wheel; one click on a spell appends it as the next step.
local Menu = Project.AuroraMenu(NRF.Style)
-- Forever keeps the classic Blizzard look: native frame, buttons, check boxes and fonts in
-- gold and parchment tones. Retail keeps Aurora. Only the look differs, never the behaviour.
-- BuddyRotation may ask for it on Retail with NRF.nativeSkin.
local NATIVE = Project.client == "Forever" or NRF.nativeSkin == true
if NATIVE then Menu = Project.NativeMenu(NRF.Style) end
local C = Menu.Color
local WIDTH, MIN_HEIGHT, HEADER = 680, 600, 50
local PAD, GAP, FOOT = 16, 16, 64
local LEFT_W = 260
local RIGHT_X = PAD + LEFT_W + GAP
local RIGHT_W = WIDTH - PAD - RIGHT_X
local ROW_H, STEP_H = 30, 34
local ICON_UP = "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up"
local ICON_DOWN = "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"
local ICON_REMOVE = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local height = MIN_HEIGHT
local subtitle, spellHeading, stepHeading, resetLabel, searchBox, emptyText
local spellCount, stepCount, sequenceCount, priorityText
local previewHeading, previewCount, previewEmpty
local PREVIEW_ROW, PREVIEW_H = 26, 120
local STEP_TOP = HEADER + 98
local insets, pools, modeButtons, footer = {}, {sequence={}, spell={}, step={}, preview={}, extra={}}, {}, {}
local filter = ""
local spellOffset = 0
local visible

local function text(parent, role, color)
    local fs = Menu.Text(parent, role, color)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function inputBox(box)
    if Menu.EditBox then return Menu.EditBox(box) end
    for _, key in ipairs({"Left", "Middle", "Right"}) do
        local piece = box[key]
        if piece and type(piece) ~= "function" then
            piece:SetDesaturated(true)
            piece:SetVertexColor(.55, .78, .71, 1)
        end
    end
    Menu.Font(box, "body", nil, C.text)
    return box
end

local function tooltip(owner, line1, line2)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(line1, 1, 1, 1)
        if line2 then GameTooltip:AddLine(line2, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function inset(x, y, w)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, FOOT)
    frame:SetWidth(w)
    Menu.Inset(frame)
    frame:EnableMouseWheel(true)
    frame.top = y
    return frame
end

local function capacity(frame, rowHeight)
    if frame.fixedRows then return frame.fixedRows end
    return math.max(1, math.floor((height - frame.top - (frame.bottom or FOOT) - 8) / rowHeight))
end

local function scroll(frame, setter, getter, total, rowHeight)
    frame:SetScript("OnMouseWheel", function(_, delta)
        local rows = capacity(frame, rowHeight)
        local maximum = math.max(0, total() - rows)
        setter(math.max(0, math.min(maximum, getter() - delta * 3)))
        draw()
    end)
end

-- A flat list row: subtle stripe, mint hover, icon and label. Used for sequences and spells.
-- While something hangs on the cursor the editor and the open spellbook turn see-through and step behind
-- the action bars, so the item can be dropped on any bar without closing a window. Nothing is hidden
-- or shown, which keeps Blizzard's protected spellbook untouched. Both return to normal as soon as the
-- cursor is empty again (dropped or cancelled).
local dragWatcher, dragAway, dragSaved, dragLate = CreateFrame("Frame"), false, {}, {}
local function topBook()
    for _, name in ipairs({"PlayerSpellsFrame", "SpellBookFrame", "SpellbookFrame", "SpellBookStandaloneFrame"}) do
        local frame = _G[name]
        if type(frame) == "table" and frame.IsShown and frame:IsShown() then return frame end
    end
end
-- Strata cannot be restored in combat; what is left over follows when combat ends.
dragWatcher:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    for _, saved in ipairs(dragLate) do saved.frame:SetFrameStrata(saved.strata) end
    dragLate = {}
end)
local function dragRestore()
    if not dragAway then return end
    dragAway = false
    dragWatcher:SetScript("OnUpdate", nil)
    for _, saved in ipairs(dragSaved) do
        if saved.alpha then saved.frame:SetAlpha(saved.alpha) end
        if saved.strata then
            if InCombatLockdown() then
                dragLate[#dragLate + 1] = saved
                dragWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
            else
                saved.frame:SetFrameStrata(saved.strata)
            end
        end
    end
    dragSaved = {}
end
-- keepAlpha: the frame already turns see-through with its faded parent.
local function dragFade(frame, keepAlpha)
    local entry = {frame = frame}
    if not InCombatLockdown() then entry.strata = frame:GetFrameStrata() end
    if not keepAlpha then
        entry.alpha = frame:GetAlpha()
        frame:SetAlpha(.2)
    end
    dragSaved[#dragSaved + 1] = entry
end
local function dragStart()
    if dragAway or not panel then return end
    dragAway = true
    local book = topBook()
    local inside, parent = false, panel:GetParent()
    while book and parent do
        if parent == book then inside = true break end
        parent = parent:GetParent()
    end
    -- Read every strata before changing one: a parent's change carries over to its children.
    if book then dragFade(book) end
    dragFade(panel, inside)
    for _, saved in ipairs(dragSaved) do
        if saved.strata then saved.frame:SetFrameStrata("BACKGROUND") end
    end
    local waited = 0
    dragWatcher:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < .15 then return end
        if not (GetCursorInfo and GetCursorInfo()) then dragRestore() end
    end)
end
-- An add-on built from this file may restyle new parts through NRF.skinHook(frame, kind).
local function reskin(frame, kind)
    if NRF.skinHook then pcall(NRF.skinHook, frame, kind) end
end

local function listRow(pool, parent, index)
    local row = pools[pool][index]
    if row then return row end
    row = CreateFrame("Button", nil, parent)
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(C.inset[1], C.inset[2], C.inset[3], index % 2 == 0 and .9 or .35)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    if NATIVE then
        hover:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hover:SetBlendMode("ADD")
    else
        hover:SetColorTexture(unpack(C.highlight))
    end
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 6, 0)
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.label = text(row, "body")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    row.label:SetPoint("RIGHT", -8, 0)
    row.detail = text(row, "small", C.muted)
    row.detail:SetJustifyH("RIGHT")
    row.detail:SetPoint("RIGHT", -10, 0)
    pools[pool][index] = row
    reskin(row, "list")
    return row
end

local function iconButton(parent, texture, tip, glyph)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    -- Aurora: drawn chevron or cross. Tinted Blizzard textures turn into grey smudges.
    if not NATIVE and Menu.Glyph and Menu.Glyph(b, glyph) then
        tooltip(b, tip)
        return b
    end
    b:SetNormalTexture(texture)
    b:SetHighlightTexture(texture, "ADD")
    local normal, highlight = b:GetNormalTexture(), b:GetHighlightTexture()
    if not NATIVE then
        normal:SetDesaturated(true)
        normal:SetVertexColor(.74, .88, .83, 1)
        highlight:SetDesaturated(true)
        highlight:SetVertexColor(unpack(C.highlight))
    end
    tooltip(b, tip)
    return b
end

-- The spells a macro-block step casts, in order, read back from its macro text.
local function blockSpells(step)
    local names = {}
    for line in (step.macro or ""):gmatch("[^\n]+") do
        local rest = line:match("^/cast%a*%s+(.*)$")
        if rest then
            rest = rest:gsub("^reset=%S+%s*", "")
            while rest:match("^%b[]") do rest = rest:gsub("^%b[]%s*", "") end
            rest = rest:gsub(",%s*null%s*$", "")
            if rest ~= "" then names[#names + 1] = rest end
        end
    end
    return names
end

local function stepRow(index)
    local row = pools.step[index]
    if row then return row end
    local parent = insets.step
    row = CreateFrame("Frame", nil, parent)
    row:SetHeight(STEP_H - 2)
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(C.inset[1], C.inset[2], C.inset[3], index % 2 == 0 and .9 or .35)
    row.number = text(row, "small", C.amber)
    row.number:SetJustifyH("RIGHT")
    row.number:SetPoint("LEFT", 2, 0)
    row.number:SetWidth(18)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 24, 0)
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.label = text(row, "body")
    row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.label:SetWidth(112)
    row.label:SetWordWrap(true)
    if row.label.SetMaxLines then row.label:SetMaxLines(2) end
    row:EnableMouse(true)
    row.count = Menu.Button(CreateFrame("Button", nil, row, "UIPanelButtonTemplate"))
    row.count:SetSize(54, 24)
    row.count:SetPoint("LEFT", 172, 0)
    row.count:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tooltip(row.count, tr("Wiederholungen", "Repeats"),
        tr("Linksklick: mehr · Rechtsklick: weniger. Nach 5× folgt „1×/Ziel“.",
            "Left-click: more · right-click: fewer. After 5× comes “1×/unit”."))
    row.mouseover = Menu.Check(CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"))
    row.mouseover:SetSize(22, 22)
    row.mouseover:SetPoint("LEFT", 232, 0)
    tooltip(row.mouseover, "Mouseover", tr("Zauber auf das Ziel unter dem Mauszeiger wirken.",
        "Cast on the unit under the mouse cursor."))
    local mo = text(row, "small", C.muted)
    mo:SetPoint("LEFT", row.mouseover, "RIGHT", 0, 0)
    mo:SetText("MO")
    row.up = iconButton(row, ICON_UP, tr("Nach oben", "Move up"), "up")
    row.up:SetPoint("LEFT", 284, 0)
    row.down = iconButton(row, ICON_DOWN, tr("Nach unten", "Move down"), "down")
    row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
    row.remove = iconButton(row, ICON_REMOVE, tr("Entfernen", "Remove"), "remove")
    row.remove:SetPoint("LEFT", row.down, "RIGHT", 4, 0)
    pools.step[index] = row
    reskin(row, "row")
    return row
end

local function matches(spell)
    if filter == "" then return true end
    return spell.name:lower():find(filter, 1, true) ~= nil
end

local function filteredSpells()
    local list = {}
    for _, spell in ipairs(spells or {}) do
        if matches(spell) then list[#list + 1] = spell end
    end
    return list
end

local function setCount(fs, count, singular, plural)
    fs:SetText(("%d %s"):format(count, count == 1 and singular or plural))
end

local function hideAll()
    for _, pool in pairs(pools) do
        for _, row in ipairs(pool) do row:Hide() end
    end
end

local function stepLabel(step)
    return step.oncePerTarget and tr("1×/Ziel", "1×/unit") or (step.repeats or 1) .. "×"
end

local function drawList()
    local list = records()
    local rows = capacity(insets.sequence, 36)
    leftPage = math.max(0, math.min(leftPage, math.max(0, #list - rows)))
    for slot = 1, rows do
        local i = leftPage + slot
        local record = list[i]
        if record then
            local row = listRow("sequence", insets.sequence, slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * 36)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * 36)
            row:SetHeight(34)
            row.icon:SetTexture(record.steps[1] and record.steps[1].icon or questionIcon)
            row.label:SetText(record.label)
            row.label:SetPoint("RIGHT", row.detail, "LEFT", -8, 0)
            local modes = {combat = tr("Kampf", "Combat"), target = tr("Zielwechsel", "Target")}
            local steps = #record.steps
            row.detail:SetText(steps .. (steps == 1 and tr(" Schritt", " step") or tr(" Schritte", " steps"))
                .. (modes[record.resetMode] and (" · " .. modes[record.resetMode]) or ""))
            row:RegisterForDrag("LeftButton")
            row:SetScript("OnClick", function() searchBox:SetText("") start(i) end)
            row:SetScript("OnDragStart", function()
                if InCombatLockdown() then return end
                local index = Bars.MacroLookup(record.key)
                if index then PickupMacro(index); dragStart() end
            end)
            row:Show()
        end
    end
    setCount(sequenceCount, #list, tr("Folge", "sequence"), tr("Folgen", "sequences"))
    emptyText:SetShown(#list == 0)
    hint:SetText(tr("Folge anklicken zum Bearbeiten, in die Aktionsleiste ziehen zum Benutzen.",
        "Click a sequence to edit it, drag it onto your action bar to use it."))
    for _, runner in pairs(runners) do
        if runner.usesBlocks then
            hint:SetText(tr("Aufs Blizzard-Leistenfeld ziehen und per Taste zaubern, nicht per Maus. Andere Leisten-Add-ons: auf eigene Gefahr.",
                "Drag onto a Blizzard action bar and cast by key, not mouse. Other bar add-ons: at your own risk."))
            break
        end
    end
end

local function drawSpells()
    local list = filteredSpells()
    local rows = capacity(insets.spell, ROW_H)
    spellOffset = math.max(0, math.min(spellOffset, math.max(0, #list - rows)))
    for slot = 1, rows do
        local spell = list[spellOffset + slot]
        if spell then
            local row = listRow("spell", insets.spell, slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * ROW_H)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * ROW_H)
            row:SetHeight(ROW_H - 2)
            row.icon:SetTexture(spell.icon or questionIcon)
            row.label:SetText(spell.name)
            row.label:SetTextColor(unpack(spell.assistant and C.mint or C.text))
            row.detail:SetText("")
            row:RegisterForDrag()
            row:SetScript("OnDragStart", nil)
            row:SetScript("OnClick", function()
                if not draft then return end
                draft[#draft + 1] = spell
                rightPage = math.max(0, #draft - capacity(insets.step, STEP_H))
                draw()
            end)
            row:Show()
        end
    end
    setCount(spellCount, #list, tr("Zauber", "spell"), tr("Zauber", "spells"))
end

local extraLabels = {
    kick = tr("Unterbrechen", "Interrupt"), def = tr("Schutz", "Defence"), cc = tr("Kontrolle", "Control"),
    move = tr("Bewegung", "Movement"), util = tr("Hilfe", "Utility"),
}

-- Sits below the spell list, which gives up as many rows as the hints need.
local function drawExtras()
    local used = {}
    for _, step in ipairs(draft) do
        used[step.name] = true
        if step.castName then used[step.castName] = true end
    end
    local shown = {}
    for _, spell in ipairs(extras) do
        if not used[spell.name] and #shown < EXTRA_MAX then shown[#shown + 1] = spell end
    end
    local boxHeight = #shown * EXTRA_ROW + 8
    local bottom = #shown > 0 and FOOT + boxHeight + 26 or FOOT
    insets.spell:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PAD, bottom)
    insets.spell.bottom = bottom
    insets.extra:SetHeight(boxHeight)
    insets.extra:SetShown(#shown > 0)
    extraHeading:SetShown(#shown > 0)
    for slot, spell in ipairs(shown) do
        local row = listRow("extra", insets.extra, slot)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * EXTRA_ROW)
        row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * EXTRA_ROW)
        row:SetHeight(EXTRA_ROW - 2)
        row.icon:SetSize(20, 20)
        row.icon:SetTexture(spell.icon or questionIcon)
        row.icon:SetDesaturated(spell.locked == true)
        row.icon:SetAlpha(spell.locked and .6 or 1)
        row.label:SetText(spell.name)
        row.label:SetTextColor(unpack(spell.locked and C.disabled or C.text))
        row.label:SetPoint("RIGHT", row.detail, "LEFT", -6, 0)
        row.detail:SetText(spell.locked and (tr("ab Stufe ", "level ") .. spell.level) or extraLabels[spell.group] or "")
        row.detail:SetTextColor(unpack(spell.locked and C.disabled or C.muted))
        row:SetScript("OnEnter", function(self)
            if not (GameTooltip and GameTooltip.SetSpellByID) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if pcall(GameTooltip.SetSpellByID, GameTooltip, spell.id) then GameTooltip:Show() end
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        -- Drag the spell onto an action bar slot like from the spellbook.
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function()
            if spell.locked or (InCombatLockdown and InCombatLockdown()) then return end
            local pickup = C_Spell and C_Spell.PickupSpell or PickupSpell
            if pickup and pcall(pickup, spell.id) then dragStart() end
        end)
        row:Show()
    end
end

local function drawPreview()
    local rows = capacity(insets.preview, PREVIEW_ROW)
    previewOffset = math.max(0, math.min(previewOffset, math.max(0, #upcoming - rows)))
    for slot = 1, rows do
        local spell = upcoming[previewOffset + slot]
        if spell then
            local row = listRow("preview", insets.preview, slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * PREVIEW_ROW)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * PREVIEW_ROW)
            row:SetHeight(PREVIEW_ROW - 2)
            row.icon:SetTexture(spell.icon or questionIcon)
            row.icon:SetDesaturated(true)
            row.icon:SetAlpha(.6)
            row.label:SetText(spell.name)
            row.label:SetTextColor(unpack(C.disabled))
            row.label:SetPoint("RIGHT", row.detail, "LEFT", -6, 0)
            row.detail:SetText(tr("ab Stufe ", "level ") .. spell.level)
            row.detail:SetTextColor(unpack(C.disabled))
            row:EnableMouse(false)
            row:Show()
        end
    end
    setCount(previewCount, #upcoming, tr("Zauber", "spell"), tr("Zauber", "spells"))
    previewEmpty:SetShown(#upcoming == 0)
end

local function replaceStep(i, changes)
    if not (draft and draft[i]) then return end
    local updated = {}
    for key, value in pairs(draft[i]) do updated[key] = value end
    for key, value in pairs(changes) do updated[key] = value end
    draft[i] = updated
end

local function drawSteps()
    local record = editing and records()[editing]
    local priority = record and priorityNames(record.priority) or {}
    if #priority > 0 then
        local title = record.combatPriority and tr("Priorität im Kampf", "Priority in combat") or tr("Priorität", "Priority")
        priorityText:SetText(title .. " · " .. table.concat(priority, ", "))
        priorityText:Show()
    else
        priorityText:Hide()
    end
    local top = STEP_TOP + (#priority > 0 and 22 or 0)
    if insets.step.top ~= top then
        insets.step:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT_X, -top)
        insets.step.top = top
    end
    local rows = capacity(insets.step, STEP_H)
    rightPage = math.max(0, math.min(rightPage, math.max(0, #draft - rows)))
    for slot = 1, rows do
        local i = rightPage + slot
        local step = draft[i]
        if step then
            local row = stepRow(slot)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 4, -4 - (slot - 1) * STEP_H)
            row:SetPoint("TOPRIGHT", -4, -4 - (slot - 1) * STEP_H)
            row.number:SetText(i)
            row.icon:SetTexture(step.icon or questionIcon)
            local spells = step.macro and blockSpells(step) or {}
            row.label:SetText(#spells > 1 and table.concat(spells, " › ") or step.name)
            row:SetScript("OnEnter", function(self)
                if #spells < 2 then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(tr("Dieser Schritt probiert der Reihe nach:", "This step tries in order:"))
                for position, name in ipairs(spells) do GameTooltip:AddLine(position .. ". " .. name, 1, 1, 1) end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row.count:SetText(stepLabel(step))
            row.count:SetScript("OnClick", function(_, mouse)
                local current = step.oncePerTarget and 6 or (step.repeats or 1)
                local nextMode = (current - 1 + (mouse == "RightButton" and -1 or 1)) % 6 + 1
                replaceStep(i, {oncePerTarget = nextMode == 6, repeats = nextMode == 6 and 1 or nextMode})
                draw()
            end)
            row.mouseover:SetChecked(step.mouseover == true)
            row.mouseover:SetScript("OnClick", function(self)
                if InCombatLockdown() then self:SetChecked(step.mouseover == true) return end
                replaceStep(i, {mouseover = self:GetChecked() == true})
                draw()
            end)
            row.up:SetEnabled(i > 1)
            row.down:SetEnabled(i < #draft)
            if not row.up.auroraGlyph then
                row.up:SetAlpha(i > 1 and 1 or .35)
                row.down:SetAlpha(i < #draft and 1 or .35)
            end
            for button, delta in pairs({[row.up] = -1, [row.down] = 1}) do
                button:SetScript("OnClick", function()
                    local j = i + delta
                    if not (draft and draft[i] and draft[j]) then return end
                    draft[i], draft[j] = draft[j], draft[i]
                    if j <= rightPage then rightPage = j - 1 elseif j > rightPage + rows then rightPage = j - rows end
                    draw()
                end)
            end
            row.remove:SetScript("OnClick", function()
                if not (draft and draft[i]) then return end
                table.remove(draft, i)
                draw()
            end)
            row:Show()
        end
    end
    setCount(stepCount, #draft, tr("Schritt", "step"), tr("Schritte", "steps"))
    local fallback = record and macroSpellName(record.fallback)
    stepHeading:SetText(tr("Reihenfolge", "Order") .. (fallback and tr(" · Assistent als Reserve", " · Assistant fallback") or ""))
    emptyText:SetShown(#draft == 0)
end

-- Only a saved sequence has a macro that can go onto an action bar.
local function drawDragIcon()
    local button, record = panel.dragIcon, editing and records()[editing]
    local steps = record and record.steps or draft
    button.icon:SetTexture(steps and steps[1] and steps[1].icon or questionIcon)
    button.ready = record and Bars.MacroLookup(record.key) and true or false
    button.icon:SetDesaturated(not button.ready)
    button:SetAlpha(button.ready and 1 or .4)
end

local function buildDragIcon()
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(32, 32)
    button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -(HEADER + 5))
    button.iconSlot = true
    button.rim = button:CreateTexture(nil, "BACKGROUND")
    button.rim:SetAllPoints()
    button.rim:SetColorTexture(unpack(C.amber))
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(.08, .92, .08, .92)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(button.icon)
    hover:SetColorTexture(1, 1, 1, .18)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.ready and tr("In die Aktionsleiste ziehen", "Drag to your action bar")
            or tr("Erst speichern", "Save first"), 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        local record = editing and records()[editing]
        local index = record and Bars.MacroLookup(record.key)
        if index then PickupMacro(index); dragStart() end
    end)
    panel.dragIcon = button
    return button
end

draw = function()
    if not panel then return end
    hideAll()
    footer.delete:Hide()
    local editMode = draft ~= nil
    for _, region in ipairs(visible.list) do region:SetShown(not editMode) end
    for _, region in ipairs(visible.edit) do region:SetShown(editMode) end
    hint:SetTextColor(unpack(C.muted))
    if not editMode then
        subtitle:SetText(tr("Deine Zauberfolgen für die Aktionsleisten", "Your spell sequences for the action bars"))
        -- Parent the text to the inset: child frames draw above the panel's own regions.
        emptyText:SetParent(insets.sequence)
        emptyText:ClearAllPoints()
        emptyText:SetPoint("CENTER", insets.sequence, "CENTER")
        emptyText:SetText(tr("Noch keine Folge. Starte mit „+ Neue Folge“.", "No sequence yet. Start with “+ New sequence”."))
        drawList()
        return
    end
    subtitle:SetText(editing and tr("Folge bearbeiten", "Edit sequence") or tr("Neue Folge", "New sequence"))
    emptyText:SetParent(insets.step)
    emptyText:ClearAllPoints()
    emptyText:SetPoint("CENTER", insets.step, "CENTER")
    emptyText:SetText(tr("Links einen Zauber anklicken,\num ihn als Schritt anzuhängen.",
        "Click a spell on the left\nto append it as a step."))
    for mode, b in pairs(modeButtons) do Menu.Select(b, mode == resetMode) end
    footer.delete:SetShown(editing ~= nil)
    -- Standard sequences return automatically after deletion, so the action is really a reset.
    local current = editing and records()[editing]
    footer.delete:SetText(current and current.preset and tr("Zurücksetzen", "Reset") or tr("Löschen", "Delete"))
    if resetMode == "target" then
        hint:SetText(tr("Zielwechsel: Die Folge beginnt bei jedem neuen Ziel wieder bei Schritt 1.",
            "Target: the sequence restarts at step 1 for every new target."))
    elseif resetMode == "combat" then
        hint:SetText(tr("Kampf: Nach Kampfende beginnt die Folge wieder bei Schritt 1.",
            "Combat: the sequence resets to step 1 when combat ends."))
    else
        hint:SetText(tr("Zauber links anklicken · Mausrad scrollt · Reihenfolge rechts anpassen",
            "Click spells on the left · mouse wheel scrolls · adjust the order on the right"))
    end
    drawDragIcon()
    drawExtras()
    drawSpells()
    drawSteps()
    drawPreview()
end

local function build()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(WIDTH, height)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    Menu.Window(panel, HEADER)
    title = Menu.Text(panel, "title")
    title:SetPoint("TOPLEFT", PAD, -12)
    title:SetText("NoRushFlow · Rotation")
    if NATIVE then
        -- Centred in Blizzard's own title bar.
        title:SetFontObject(GameFontNormal)
        title:ClearAllPoints()
        title:SetPoint("TOP", panel, "TOP", 0, -5)
    end
    subtitle = text(panel, "small", C.muted)
    subtitle:SetPoint("TOPLEFT", PAD, -34)
    local close = Menu.Close(CreateFrame("Button", nil, panel, "UIPanelCloseButton"))
    close:SetPoint("TOPRIGHT", NATIVE and 2 or -3, NATIVE and 1 or -3)
    close:SetScript("OnClick", function() panel:Hide() end)
    panel.closeButton = close
    visible = {list = {}, edit = {}}

    -- List mode
    insets.sequence = inset(PAD, HEADER + 34, WIDTH - 2 * PAD)
    scroll(insets.sequence, function(v) leftPage = v end, function() return leftPage end,
        function() return #records() end, 36)
    local listHeading = text(panel, "heading")
    listHeading:SetPoint("BOTTOMLEFT", insets.sequence, "TOPLEFT", 2, 8)
    listHeading:SetText(tr("Meine Folgen", "My sequences"))
    sequenceCount = text(panel, "small", C.muted)
    sequenceCount:SetJustifyH("RIGHT")
    sequenceCount:SetPoint("BOTTOMRIGHT", insets.sequence, "TOPRIGHT", -2, 8)
    local new = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    new:SetSize(190, 30)
    new:SetPoint("BOTTOMLEFT", PAD, 18)
    new:SetText(tr("+ Neue Folge", "+ New sequence"))
    new:SetScript("OnClick", function() searchBox:SetText("") start(nil) end)
    for _, region in ipairs({insets.sequence, listHeading, sequenceCount, new}) do
        visible.list[#visible.list + 1] = region
    end

    -- Edit mode, left column: searchable spell list
    spellHeading = text(panel, "heading")
    spellHeading:SetPoint("TOPLEFT", PAD + 2, -(HEADER + 12))
    spellHeading:SetText(tr("Zauber", "Spells"))
    spellCount = text(panel, "small", C.muted)
    spellCount:SetJustifyH("RIGHT")
    spellCount:SetPoint("TOPRIGHT", panel, "TOPLEFT", PAD + LEFT_W - 2, -(HEADER + 15))
    searchBox = inputBox(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    searchBox:SetPoint("TOPLEFT", PAD + 6, -(HEADER + 34))
    searchBox:SetSize(LEFT_W - 6, 24)
    searchBox:SetAutoFocus(false)
    searchBox:SetMaxLetters(40)
    local searchHint = text(searchBox, "small", C.disabled)
    searchHint:SetPoint("LEFT", 2, 0)
    searchHint:SetText(tr("Suchen …", "Search …"))
    searchBox:SetScript("OnTextChanged", function(self)
        local value = self:GetText() or ""
        searchHint:SetShown(value == "")
        filter, spellOffset = value:lower(), 0
        if draft then draw() end
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local first = filteredSpells()[1]
        if first and draft then
            draft[#draft + 1] = first
            rightPage = math.max(0, #draft - capacity(insets.step, STEP_H))
            draw()
        end
    end)
    insets.spell = inset(PAD, HEADER + 66, LEFT_W)
    scroll(insets.spell, function(v) spellOffset = v end, function() return spellOffset end,
        function() return #filteredSpells() end, ROW_H)

    -- Edit mode, right column: name, restart mode and steps
    local nameLabel = text(panel, "body", C.muted)
    nameLabel:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 16))
    nameLabel:SetText("Name")
    nameBox = inputBox(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    nameBox:SetPoint("TOPLEFT", RIGHT_X + 96, -(HEADER + 10))
    nameBox:SetSize(RIGHT_W - 96 - 40, 24)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(32)
    nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    resetLabel = text(panel, "body", C.muted)
    resetLabel:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 44))
    resetLabel:SetText(tr("Neustart", "Restart"))
    -- The buttons start after the label, however long its translation is.
    local labelWidth = math.max(90, math.ceil((resetLabel.GetStringWidth and resetLabel:GetStringWidth() or 0) + 12))
    local x = RIGHT_X + labelWidth
    for _, option in ipairs({{"none", tr("Aus", "Off"), 70}, {"combat", tr("Kampf", "Combat"), 84},
        {"target", tr("Zielwechsel", "Target"), math.max(70, RIGHT_W - labelWidth - 70 - 84 - 8)}}) do
        local mode = option[1]
        local b = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
        b:SetSize(option[3], 26)
        b:SetPoint("TOPLEFT", x, -(HEADER + 38))
        b:SetText(option[2])
        b:SetScript("OnClick", function()
            if InCombatLockdown() then return end
            resetMode = mode
            draw()
        end)
        modeButtons[mode] = b
        visible.edit[#visible.edit + 1] = b
        x = x + option[3] + 4
    end
    priorityText = text(panel, "body", C.text)
    priorityText:SetPoint("TOPLEFT", RIGHT_X + 2, -(HEADER + 74))
    priorityText:SetWidth(RIGHT_W - 4)
    insets.step = inset(RIGHT_X, STEP_TOP, RIGHT_W)
    scroll(insets.step, function(v) rightPage = v end, function() return rightPage end,
        function() return draft and #draft or 0 end, STEP_H)
    insets.extra = inset(PAD, 0, LEFT_W)
    insets.extra:ClearAllPoints()
    insets.extra:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PAD, FOOT)
    insets.extra:EnableMouseWheel(false)
    extraHeading = text(panel, "small", C.amber)
    extraHeading:SetPoint("BOTTOMLEFT", insets.extra, "TOPLEFT", 2, 4)
    extraHeading:SetText(tr("Extra auf die Leiste (ziehen)", "Extra for your action bar (drag)"))
    insets.preview = inset(RIGHT_X, 0, RIGHT_W)
    insets.preview:ClearAllPoints()
    insets.preview:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", RIGHT_X, FOOT)
    insets.preview:SetHeight(PREVIEW_H)
    insets.preview.fixedRows = math.floor((PREVIEW_H - 8) / PREVIEW_ROW)
    scroll(insets.preview, function(v) previewOffset = v end, function() return previewOffset end,
        function() return #upcoming end, PREVIEW_ROW)
    insets.step:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", RIGHT_X, FOOT + PREVIEW_H + 26)
    insets.step.bottom = FOOT + PREVIEW_H + 26
    previewHeading = text(panel, "small", C.amber)
    previewHeading:SetPoint("BOTTOMLEFT", insets.preview, "TOPLEFT", 2, 4)
    previewHeading:SetText(tr("Kommt später dazu · Standardfolge", "Added later · default sequence"))
    previewCount = text(panel, "small", C.muted)
    previewCount:SetJustifyH("RIGHT")
    previewCount:SetPoint("BOTTOMRIGHT", insets.preview, "TOPRIGHT", -2, 4)
    previewEmpty = text(insets.preview, "small", C.muted)
    previewEmpty:SetPoint("CENTER")
    previewEmpty:SetText(tr("Keine weiteren Zauber vorgesehen.", "No further spells planned."))
    stepHeading = text(panel, "small", C.amber)
    stepHeading:SetPoint("BOTTOMLEFT", insets.step, "TOPLEFT", 2, 4)
    stepHeading:SetWidth(RIGHT_W - 74)
    stepHeading:SetText(tr("Reihenfolge", "Order"))
    stepCount = text(panel, "small", C.muted)
    stepCount:SetJustifyH("RIGHT")
    stepCount:SetPoint("BOTTOMRIGHT", insets.step, "TOPRIGHT", -2, 4)

    footer.delete = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    footer.delete:SetSize(120, 30)
    footer.delete:SetPoint("BOTTOMLEFT", PAD, 18)
    footer.delete:SetText(tr("Löschen", "Delete"))
    footer.delete:SetScript("OnClick", requestDelete)
    footer.back = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    footer.back:SetSize(120, 30)
    footer.back:SetPoint("BOTTOMLEFT", RIGHT_X, 18)
    footer.back:SetText(tr("Zurück", "Back"))
    footer.back:SetScript("OnClick", function() draft = nil leftPage = 0 draw() end)
    footer.save = Menu.Button(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    footer.save:SetSize(RIGHT_W - 128, 30)
    footer.save:SetPoint("BOTTOMRIGHT", -PAD, 18)
    footer.save:SetText(tr("Speichern", "Save"))
    footer.save:SetScript("OnClick", save)
    for _, region in ipairs({spellHeading, spellCount, searchBox, insets.spell, nameLabel, nameBox, resetLabel,
        insets.step, stepHeading, stepCount, priorityText, footer.back, footer.save,
        insets.preview, previewHeading, previewCount, insets.extra, extraHeading, buildDragIcon()}) do
        visible.edit[#visible.edit + 1] = region
    end

    emptyText = text(panel, "body", C.muted)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetWordWrap(true)
    emptyText:SetDrawLayer("OVERLAY", 2)
    hint = text(panel, "small", C.muted)
    hint:SetJustifyH("RIGHT")
    hint:SetPoint("BOTTOMRIGHT", -PAD, 52)
    hint:SetPoint("BOTTOMLEFT", PAD, 52)
    reskin(panel, "window")
end

local tabs={}
local OVERLAY_TOP = 74

local function measure(frame, method)
    local ok, value = pcall(frame[method], frame)
    if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then return value end
end

-- Dock beside the book when there is room (minimised book). If the wide two-page book would push the
-- window off screen, lay it over the right-hand page instead, below the book's title bar, so both fit.
-- The book itself is never resized: changing Blizzard's spellbook from addon code would taint it.
-- The book handed in can be the content frame inside Blizzard's window (PlayerSpellsFrame.SpellBookFrame
-- in Retail and Forever), which starts below the title bar. The docked window matches the whole
-- window instead. Returns how far the window reaches above and below the book, in the book's units.
local function windowReach(book)
    local window = PlayerSpellsFrame and book == PlayerSpellsFrame.SpellBookFrame and PlayerSpellsFrame
    if not window then return 0, 0 end
    local top, bottom = measure(book, "GetTop"), measure(book, "GetBottom")
    local wTop, wBottom = measure(window, "GetTop"), measure(window, "GetBottom")
    if not (top and bottom and wTop and wBottom) then return 0, 0 end
    return math.max(0, math.floor(wTop - top + .5)), math.max(0, math.floor(bottom - wBottom + .5))
end

local function place(book)
    local bookHeight, right = measure(book, "GetHeight"), measure(book, "GetRight")
    local above, below = windowReach(book)
    local screen = measure(UIParent, "GetRight")
    local bookScale, uiScale = measure(book, "GetEffectiveScale") or 1, measure(UIParent, "GetEffectiveScale") or 1
    local fits = right and screen and (right + 6 + WIDTH) * bookScale <= screen * uiScale
    panel:ClearAllPoints()
    if fits or not right or not bookHeight or bookHeight - OVERLAY_TOP - 8 < 420 then
        local full = bookHeight and bookHeight + above + below
        height = full and full > MIN_HEIGHT and math.floor(full) or MIN_HEIGHT
        panel:SetHeight(height)
        -- Beside the whole window (its right edge may lie outside the content frame), top to top.
        local window = (above > 0 or below > 0) and PlayerSpellsFrame or book
        panel:SetPoint("TOPLEFT", window, "TOPRIGHT", 6, 0)
    else
        height = math.floor(bookHeight - OVERLAY_TOP - 8)
        panel:SetHeight(height)
        panel:SetPoint("TOPRIGHT", book, "TOPRIGHT", -8, -OVERLAY_TOP)
    end
end

local function toggle(book, forceShow)
    if InCombatLockdown() or not NRF.char then return end
    if panel and panel:IsShown() then
        -- The command and the menu button always open; only the tab button toggles.
        if forceShow and panel:GetParent()==book then return end
        panel:Hide()
        if not forceShow then return end
    end
    if not panel then build() end
    panel:SetParent(book)
    panel:SetFrameStrata("HIGH")
    panel:SetFrameLevel(book:GetFrameLevel()+30)
    place(book)
    draft,editing,leftPage=nil,nil,0
    filter,spellOffset="",0
    searchBox:SetText("")
    panel:Show()
    draw()
end

local function attach(book)
    if not book or tabs[book] then return end
    local header=book
    if PlayerSpellsFrame and book==PlayerSpellsFrame.SpellBookFrame then header=PlayerSpellsFrame end
    local close=header.CloseButton
    local resize=header.MaximizeMinimizeButton or header.MaximizeMinimizeFrame
    -- The title controls can sit outside the clipped spellbook content frame.
    local owner=close and close:GetParent() or header
    local tab=Menu.Button(CreateFrame("Button",nil,owner,NATIVE and "UIPanelButtonTemplate" or nil))
    tab:SetSize(112,22)
    tab:SetText("Rotation")
    tab:SetFrameStrata(close and close:GetFrameStrata() or header:GetFrameStrata())
    tab:SetFrameLevel(math.max(owner:GetFrameLevel(),close and close:GetFrameLevel() or 0,
        resize and resize:GetFrameLevel() or 0)+2)
    if resize and resize:IsShown() then
        tab:SetPoint("RIGHT",resize,"LEFT",-3,0)
    elseif close then
        tab:SetPoint("RIGHT",close,"LEFT",-30,0)
    else
        tab:SetPoint("TOPRIGHT",header,"TOPRIGHT",-58,-3)
    end
    tab:SetShown(book:IsShown())
    book:HookScript("OnShow",function() tab:Show() end)
    -- Follow Blizzard's own minimise/maximise of the book while the window is open.
    for frame in pairs({[book]=true,[header]=true}) do
        frame:HookScript("OnSizeChanged",function()
            if panel and panel:IsShown() and panel:GetParent()==book and not InCombatLockdown() then
                place(book)
                draw()
            end
        end)
    end
    tab:SetScript("OnClick",function() toggle(book) end)
    book:HookScript("OnHide",function()
        tab:Hide()
        if panel and panel:GetParent()==book then panel:Hide() end
    end)
    tabs[book]=tab
    reskin(tab, "tab")
end

local function attachBooks()
    if InCombatLockdown() then return end
    attach(SpellBookFrame)
    attach(SpellbookFrame)
    attach(SpellBookStandaloneFrame)
    if PlayerSpellsFrame then attach(PlayerSpellsFrame.SpellBookFrame or PlayerSpellsFrame) end
end

function NRF.InitializeRotation()
    local taken=SlashCmdList.NRFROTATION
    if taken and taken~=NRF.rotationClaim then return end
    if SlashCmdList.BUDDYROTATION and taken then
        -- With the rotation claimed early, BuddyRotation stays dormant and only left its empty
        -- placeholder command behind. Drop it so NoRushFlow's own command takes the slot.
        SlashCmdList.BUDDYROTATION=nil
    elseif SlashCmdList.BUDDYROTATION then
        -- An older BuddyRotation claimed the rotation before NoRushFlow could. Two editors would
        -- fight over the same macros, so stay dormant and ask for the update.
        if NRF.DisableOlderBuddy and NRF.DisableOlderBuddy() then
            print(tr("NoRushFlow: Eine ältere BuddyRotation war aktiv und wurde deaktiviert. Nach /reload übernimmt NoRushFlow die Rotationen.",
                "NoRushFlow: An older BuddyRotation was active and has been disabled. After /reload NoRushFlow manages the rotations."))
        else
            print(tr("NoRushFlow: Eine ältere BuddyRotation ist aktiv. Bitte BuddyRotation aktualisieren oder deaktivieren, dann übernimmt NoRushFlow die Rotationen.",
                "NoRushFlow: An older BuddyRotation is active. Update or disable BuddyRotation so NoRushFlow can manage rotations."))
        end
        return
    end
    SLASH_NRFROTATIONQUIET1="/nq"
    SLASH_NRFROTATIONQUIET2="/brq"
    SlashCmdList.NRFROTATIONQUIET=function()
        quietUntil=GetTime()+0.25
    end
    local pendingRestore=InCombatLockdown()
    if not pendingRestore then installRotationErrorFilter() end
    specKey=currentSpec()
    migrateLegacy(false)
    watchBlockKeys()
    restoreSequences()
    -- Bundled defaults per class and spec (NRFRotationPresets.lua).
    if NRF.StartRotationPresets then
        NRF.StartRotationPresets({records=records, sync=sync, serial=serial, setSerial=setSerial,
            ready=function() return migrated == true end})
    end
    attachBooks()
    if hooksecurefunc and ShowUIPanel then
        hooksecurefunc("ShowUIPanel",function(frame)
            attachBooks()
            if not frame or frame:IsForbidden() or InCombatLockdown() then return end
            local label=frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText)
            if label and label.GetText then
                local text=label:GetText()
                if SPELLBOOK and Bars.Public(text) and text==SPELLBOOK then attach(frame) end
            end
        end)
    end
    SLASH_NRFROTATION1="/nrfrotation"
    SLASH_NRFROTATION2="/buddyrotation"
    SlashCmdList.NRFROTATION=function(input)
        local command=type(input)=="string" and input:lower():match("^%s*(%S+)")
        if (command=="vorlage" or command=="defaults") and NRF.ImportRotationPresets then
            return NRF.ImportRotationPresets(input:lower():match("^%s*%S+%s+(%S+)"))
        end
        if InCombatLockdown() then return end
        local function openVisible()
            for book, tab in pairs(tabs) do
                if book:IsShown() or tab:IsVisible() then toggle(book, true) return true end
            end
        end
        local util=PlayerSpellsUtil
        local anyShown=false
        for book in pairs(tabs) do if book:IsShown() then anyShown=true end end
        -- The modern call also switches an open window from the talents tab to the spellbook.
        if util and util.OpenToSpellBookTab then util.OpenToSpellBookTab()
        elseif anyShown then -- already open
        elseif util and util.ToggleSpellBookFrame then util.ToggleSpellBookFrame()
        elseif util and util.ToggleSpellBook then util.ToggleSpellBook()
        elseif ToggleSpellBook then ToggleSpellBook("spell") end
        attachBooks()
        if openVisible() then return end
        -- Blizzard can create or show the spellbook a moment later; try again before giving up.
        if C_Timer and C_Timer.After then
            C_Timer.After(0.15, function()
                if InCombatLockdown() then return end
                attachBooks()
                if not openVisible() then
                    print(tr("NoRushFlow: Zauberbuch nicht gefunden. Bitte mit P öffnen und den Reiter Rotation nutzen.",
                        "NoRushFlow: Spellbook not found. Open it with P and use the Rotation button."))
                end
            end)
        end
    end
    -- Keeps an open editor current after a level up or a talent change.
    local editorPending
    local function refreshEditor()
        editorPending = false
        if not (panel and panel:IsShown() and draft) or InCombatLockdown() then return end
        spells = NRF.GetRotationSpells()
        local record = editing and records()[editing]
        upcoming = upcomingSpells(spells, record and record.preset)
        extras = extraSpells(spells)
        -- Follow an updated default sequence, but never drop changes made in the open draft.
        if record and record.steps ~= loadedSteps and loadedSteps and #draft == #loadedSteps then
            local untouched = true
            for i, step in ipairs(loadedSteps) do untouched = untouched and draft[i] == step end
            if untouched then
                draft, loadedSteps = {}, record.steps
                for i, step in ipairs(record.steps) do draft[i] = step end
            end
        end
        draw()
    end
    local function scheduleEditorRefresh()
        if editorPending or not C_Timer then return end
        editorPending = true
        -- The default sequences update two seconds after these events.
        C_Timer.After(2.5, refreshEditor)
    end
    local editorEvents = {SPELLS_CHANGED = true, PLAYER_LEVEL_UP = true, PLAYER_TALENT_UPDATE = true,
        CHARACTER_POINTS_CHANGED = true, TRAIT_CONFIG_UPDATED = true}
    local events=CreateFrame("Frame")
    for event in pairs(editorEvents) do pcall(events.RegisterEvent, events, event) end
    -- Switching specialization switches to that spec's shared list.
    local function checkSpec(final)
        local key=currentSpec()
        local changed=key~=specKey
        if changed then specKey=key end
        local wasReady=migrated
        migrateLegacy(final)
        if not changed and wasReady==migrated then return end
        draft,editing,leftPage=nil,nil,0
        if InCombatLockdown() then pendingRestore=true
        else restoreSequences() end
        if panel and panel:IsShown() and not InCombatLockdown() then draw() end
        if NRF.RefreshRotationPresets then NRF.RefreshRotationPresets() end
    end
    if C_Timer then C_Timer.After(8, function() checkSpec(true) end) end
    for _, event in ipairs({
        "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE",
    }) do
        pcall(events.RegisterEvent, events, event)
    end
    for _, event in ipairs({
        "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_ENTERING_WORLD",
        "UPDATE_MACROS", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED",
    }) do
        events:RegisterEvent(event)
    end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent",function(_,event)
        if editorEvents[event] then scheduleEditorRefresh() end
        if event=="PLAYER_SPECIALIZATION_CHANGED" or event=="ACTIVE_TALENT_GROUP_CHANGED"
            or event=="PLAYER_TALENT_UPDATE" or event=="PLAYER_ENTERING_WORLD" then
            checkSpec(event=="PLAYER_ENTERING_WORLD")
        end
        if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then queueIconRefresh() end
        if event=="PLAYER_REGEN_DISABLED" then
            if panel then panel:Hide() end
        elseif event=="ADDON_LOADED" or event=="PLAYER_REGEN_ENABLED" then
            if pendingRestore and not InCombatLockdown() then
                installRotationErrorFilter()
                restoreSequences()
                pendingRestore=false
            end
            attachBooks()
        else
            queueIconRefresh()
        end
    end)
end
end)
