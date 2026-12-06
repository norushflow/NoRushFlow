local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF = ...
local Brand = NRF.RotationBrand
-- Rotation storage: the records per class and specialization in the account database, their
-- serial counter, signatures and the one-time import of the old per-character list. No UI and no macros.
local Bars = NRF.Bars
-- Rotations are stored per class and specialization in the account database, so every
-- character of the same class and spec shares them. The serial counter is per class because
-- character macros (NRFRotN) are shared by all specs of one character.
local STORE_NONE = "none"
local specKey, migrated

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
                repeat data.serial = data.serial + 1 until not used[Brand.keyPrefix .. data.serial]
                entry.key, entry.body = Brand.keyPrefix .. data.serial, nil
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

local Store = {NONE = STORE_NONE}
NRF.RotationStore = Store
Store.Class, Store.Spec, Store.Records = currentClass, currentSpec, records
Store.Serial, Store.SetSerial = serial, setSerial
Store.Signature, Store.Clone, Store.Migrate = signatureOf, cloneRecord, migrateLegacy
function Store.SpecKey() return specKey end
function Store.SetSpecKey(key) specKey = key end
-- nil until the import ran, false while it waits for the specialization, true afterwards.
function Store.Migrated() return migrated end
end)
