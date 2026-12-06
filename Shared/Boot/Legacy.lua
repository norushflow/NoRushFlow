local _, NRF = ...

-- Pure import of data from the old standalone add-ons. No WoW calls: the SavedVariables
-- globals are passed in, so the tests can feed their own tables.
local Legacy = {}
NRF.Legacy = Legacy

-- SavedVariables names and slash handler keys of the old add-ons, per client.
Legacy.Names = {
    Retail = {
        NRF = { "AzerothBuddy", "AzerothBuddyDB", "AzerothBuddyCharDB" },
        UI = { "AzerothBuddyUI", "AzerothBuddyUI", "AzerothBuddyUICharDB", "ScreenshotUIDB" },
        uiSlash = { "AZEROTHBUDDYUI", "/abui" },
        menuSlash = "AZEROTHBUDDY",
        commands = {
            chars = "ALTM", bars = "AZEROTHBUDDYBARS", meter = "AZEROTHBUDDYMETERS",
            transmog = "AZEROTHBUDDYTRANSMOG", delves = "TIEFENBEGLEITER", omnium = "AZEROTHBUDDYOMNIUM",
            rotation = "NRFROTATION", rota = "NRFROTATION", ring = "NRFRING", rings = "NRFRING",
            beacon = "NRFBEACON",
        },
        help = "setup · ui · chars · bars · meter · transmog · delves · omnium · rotation · ring · beacon",
    },
    Forever = {
        NRF = { "Foreverbuddy", "ForeverbuddyDB", "ForeverbuddyCharDB" },
        UI = { "Foreverbuddyui", "ForeverbuddyuiDB", "ForeverbuddyuiCharDB" },
        uiSlash = { "FOREVERBUDDYUI", "/fbui" },
        menuSlash = "FOREVERBUDDY",
        commands = {
            chars = "FOREVERBUDDYCHARS", bars = "FOREVERBUDDYBARS", meter = "FOREVERBUDDYMETERS",
            transmog = "FOREVERBUDDYTRANSMOG", mail = "FOREVERBUDDYMAIL",
            consumables = "FOREVERBUDDYCONSUMABLES", rotation = "NRFROTATION", rota = "NRFROTATION", ring = "NRFRING", rings = "NRFRING",
            beacon = "NRFBEACON", lagerfeuer = "NRFCAMPFIRE", campfire = "NRFCAMPFIRE",
        },
        help = "setup · ui · chars · bars · meter · transmog · mail · consumables · rotation · ring · beacon · lagerfeuer",
    },
}

function Legacy.Copy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    for key, entry in pairs(value) do
        result[key] = Legacy.Copy(entry, seen)
    end
    return result
end

-- Copies source into section[key] unless that already holds a table. True if it copied.
function Legacy.Import(section, key, source)
    if type(section[key]) ~= "table" and type(source) == "table" then
        section[key] = Legacy.Copy(source)
        return true
    end
end

-- Imports the old add-on data (buddy and ui, account and character) from the globals table.
function Legacy.ImportData(config, previous, version, globals)
    Legacy.Import(config.account, "buddy", globals[previous.NRF[2]])
    Legacy.Import(config.character, "buddy", globals[previous.NRF[3]])
    local ui = globals[previous.UI[2]]
    if type(ui) ~= "table" and previous.UI[4] then ui = globals[previous.UI[4]] end
    Legacy.Import(config.account, "ui", ui)
    if Legacy.Import(config.character, "ui", globals[previous.UI[3]]) then
        local character = config.character.ui
        if type(character.welcomeVersion) == "string" then character.welcomeVersion = version end
    end
end

-- NoRushFlow's rotation always has priority. Sequences of the standalone BuddyRotation are
-- copied once per macro key into NoRushFlow (its data is only read), so action-bar macros
-- keep working. The copies are migrated into the class and spec store by the rotation module.
function Legacy.ImportRotation(config, nrf, globals)
    local imported = config.character.rotationImported
    if type(imported) ~= "table" then
        imported = {}
        config.character.rotationImported = imported
    end
    local standalone = globals.BuddyRotationCharDB
    if type(standalone) == "table" and type(standalone.rotations) == "table" then
        nrf.char.rotations = type(nrf.char.rotations) == "table" and nrf.char.rotations or {}
        local known = {}
        for _, entry in ipairs(nrf.char.rotations) do
            if entry.key then known[entry.key] = true end
        end
        for _, entry in ipairs(standalone.rotations) do
            local key = entry.key
            if key and not known[key] and not imported[key] then
                nrf.char.rotations[#nrf.char.rotations + 1] = Legacy.Copy(entry)
                known[key] = true
                nrf.char.rotationsMigrated = nil
            end
            if key then imported[key] = true end
        end
        nrf.char.rotationSerial = math.max(nrf.char.rotationSerial or 0, standalone.rotationSerial or 0)
    end
    -- Sequences a test version of BuddyRotation kept per class and spec in its account data.
    local store = type(globals.BuddyRotationDB) == "table" and globals.BuddyRotationDB.rotationStore
    if type(store) == "table" then
        local own = nrf.db.rotationStore
        if type(own) ~= "table" then
            own = {}
            nrf.db.rotationStore = own
        end
        for class, data in pairs(store) do
            if type(data) == "table" and type(data.specs) == "table" then
                local target = type(own[class]) == "table" and own[class] or {serial = 0, specs = {}}
                own[class] = target
                target.specs = type(target.specs) == "table" and target.specs or {}
                local used = {}
                for _, list in pairs(target.specs) do
                    for _, entry in ipairs(list) do used[entry.key or ""] = true end
                end
                for spec, list in pairs(data.specs) do
                    target.specs[spec] = type(target.specs[spec]) == "table" and target.specs[spec] or {}
                    for _, entry in ipairs(type(list) == "table" and list or {}) do
                        local mark = class .. ":" .. tostring(spec) .. ":" .. tostring(entry.key)
                        if entry.key and not used[entry.key] and not imported[mark] then
                            target.specs[spec][#target.specs[spec] + 1] = Legacy.Copy(entry)
                            used[entry.key] = true
                        end
                        if entry.key then imported[mark] = true end
                    end
                end
                target.serial = math.max(target.serial or 0, data.serial or 0)
            end
        end
    end
end
