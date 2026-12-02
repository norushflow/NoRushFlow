local addonName, NRF = ...

function NRF.SetMinimapLogo(button, icon)
    icon:SetTexture("Interface\\AddOns\\" .. addonName .. "\\Shared\\Media\\NoRushFlow.tga")
    local mask = button:CreateMaskTexture()
    mask:SetAllPoints(icon)
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    icon:AddMaskTexture(mask)
end

-- Logo mark without lettering for the /nrf and setup headers; the texture has a transparent backdrop.
function NRF.SetMenuLogo(panel, width, centerY)
    width = width or 64
    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetSize(width, width / 2)
    logo:SetPoint("LEFT", panel, "TOPLEFT", 14, centerY or -36)
    logo:SetTexture("Interface\\AddOns\\" .. addonName .. "\\Shared\\Media\\NoRushFlowMark.tga")
    return logo
end

local _, _, _, interface = GetBuildInfo()
local flavor
if type(interface) == "number" then
    local client = math.floor(interface / 100)
    if client >= 160 and client < 200 then
        flavor = "Forever"
    elseif interface >= 120000 and (not WOW_PROJECT_MAINLINE or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) then
        flavor = "Retail"
    end
end

local legacy = {
    Retail = {
        NRF = { "AzerothBuddy", "AzerothBuddyDB", "AzerothBuddyCharDB" },
        UI = { "AzerothBuddyUI", "AzerothBuddyUI", "AzerothBuddyUICharDB", "ScreenshotUIDB" },
        uiSlash = { "AZEROTHBUDDYUI", "/abui" },
        menuSlash = "AZEROTHBUDDY",
        commands = {
            chars = "ALTM", bars = "AZEROTHBUDDYBARS", meter = "AZEROTHBUDDYMETERS",
            transmog = "AZEROTHBUDDYTRANSMOG", delves = "TIEFENBEGLEITER", omnium = "AZEROTHBUDDYOMNIUM",
            rotation = "NRFROTATION", rota = "NRFROTATION", ring = "NRFRING", rings = "NRFRING",
        },
        help = "setup · ui · chars · bars · meter · transmog · delves · omnium · rotation · ring",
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
        },
        help = "setup · ui · chars · bars · meter · transmog · mail · consumables · rotation · ring",
    },
}

local loaders = { NRF = {}, UI = {} }
local rotationClaim
function NRF.Register(target, component, load)
    if flavor and (target == flavor or target == "Both") then
        local queue = loaders[component]
        queue[#queue + 1] = load
    end
end

if not flavor then return end
NRF.client = flavor

-- Public and read-only: the look the NoRushFlow menus currently have, for other add-ons such as
-- BuddyReport. A new choice in the setup applies after /reload, so this reports the applied one.
function NoRushFlow_GetDesign()
    if flavor == "Forever" then return "blizzard" end
    local name = NRF.auroraVariant or "aurora"
    return name, NRF.AuroraColors(name)
end

local previous = legacy[flavor]

SLASH_NORUSHFLOW1 = "/nrf"
SlashCmdList.NORUSHFLOW = function(input)
    local command, args = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "setup" then command, args = "ui", "on" end
    local id = previous.commands[command]
    if command == "" then id = previous.menuSlash end
    if command == "ui" then id = previous.uiSlash[1] end

    if command == "rotdiag" then
        local diag = NRF.rotationNamespace and NRF.rotationNamespace.RotationDiag
        print("NoRushFlow rotation: " .. (diag and diag() or "module not loaded"))
        return
    end
    local handler = id and SlashCmdList[id]
    if id == "NRFROTATION" and not handler then handler = SlashCmdList.BUDDYROTATION end
    if handler then
        return handler(args)
    end
    if id then
        print(GetLocale() == "deDE" and "NoRushFlow: Funktion derzeit nicht aktiv."
            or "NoRushFlow: This feature is currently inactive.")
        return
    end
    print("/nrf [" .. previous.help .. "]")
end

local config = {}
local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
local function storage(value)
    value = type(value) == "table" and value or {}
    value[flavor] = type(value[flavor]) == "table" and value[flavor] or {}
    return value, value[flavor]
end

local function copy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    for key, entry in pairs(value) do
        result[key] = copy(entry, seen)
    end
    return result
end

local function import(section, key, source)
    if type(section[key]) ~= "table" and type(source) == "table" then
        section[key] = copy(source)
        return true
    end
end

local function importLegacy()
    import(config.account, "buddy", _G[previous.NRF[2]])
    import(config.character, "buddy", _G[previous.NRF[3]])
    local ui = _G[previous.UI[2]]
    if type(ui) ~= "table" and previous.UI[4] then ui = _G[previous.UI[4]] end
    import(config.account, "ui", ui)
    if import(config.character, "ui", _G[previous.UI[3]]) then
        local character = config.character.ui
        if type(character.welcomeVersion) == "string" then character.welcomeVersion = version end
    end
end

local function ensureSettings(key)
    config.account[key] = type(config.account[key]) == "table" and config.account[key] or {}
    config.character[key] = type(config.character[key]) == "table" and config.character[key] or {}
end

local function isLoaded(name)
    local check = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return check and check(name)
end

-- Setup switches the standalone BuddyRotation off: NoRushFlow contains the same rotation module
-- and two editors would fight over the macros. Returns true if an active copy was disabled;
-- the change applies after /reload.
function NRF.DisableBuddyRotation()
    local disable = C_AddOns and C_AddOns.DisableAddOn or DisableAddOn
    if not disable then return false end
    local active = isLoaded("BuddyRotation")
    if not active then
        local state = C_AddOns and C_AddOns.GetAddOnEnableState or GetAddOnEnableState
        local player = UnitName and UnitName("player")
        if state then
            local ok, value = pcall(state, "BuddyRotation", player)
            if not ok or type(value) ~= "number" then ok, value = pcall(state, player, "BuddyRotation") end
            active = ok and type(value) == "number" and value > 0
        end
    end
    if not active then return false end
    disable("BuddyRotation")
    return true
end

local function loadComponent(name, namespace)
    for _, load in ipairs(loaders[name]) do
        load(addonName, namespace, config)
    end
    loaders[name] = {}
end

local function reportLegacy(old)
    if old then
        local format = GetLocale() == "deDE"
            and "NoRushFlow hat %s erkannt. Für den Wechsel das alte Addon in der Addon-Liste deaktivieren und /reload eingeben."
            or "NoRushFlow detected %s. To switch, disable the old addon in the AddOns list and type /reload."
        print(format:format(old))
    end
end

local function startUI()
    ensureSettings("ui")
    if config.account.ui.enabled ~= false then
        loadComponent("UI", {})
        return
    end

    -- Leave all UI code dormant. The original setup opens only if explicitly requested.
    local command, alias = unpack(previous.uiSlash)
    _G["SLASH_" .. command .. "1"] = alias
    SlashCmdList[command] = function(message)
        if InCombatLockdown() then return end
        if (message or ""):lower():match("^%s*on%s*$") then
            local ui = {}
            config.account.ui.positions = config.account.ui.positions or {}
            loadComponent("UI", ui)
            ui.ShowWelcome(true)
        else
            print(GetLocale() == "deDE" and "NoRushFlow UI aus. Setup mit /nrf setup."
                or "NoRushFlow UI off. Open setup with /nrf setup.")
        end
    end
end

-- NoRushFlow's rotation always has priority. Sequences of the standalone BuddyRotation are
-- copied once per macro key into NoRushFlow (its data is only read), so action-bar macros
-- keep working. The copies are migrated into the class and spec store by the rotation module.
local function importStandaloneRotation(nrf)
    local imported = config.character.rotationImported
    if type(imported) ~= "table" then
        imported = {}
        config.character.rotationImported = imported
    end
    local standalone = BuddyRotationCharDB
    if type(standalone) == "table" and type(standalone.rotations) == "table" then
        nrf.char.rotations = type(nrf.char.rotations) == "table" and nrf.char.rotations or {}
        local known = {}
        for _, entry in ipairs(nrf.char.rotations) do
            if entry.key then known[entry.key] = true end
        end
        for _, entry in ipairs(standalone.rotations) do
            local key = entry.key
            if key and not known[key] and not imported[key] then
                nrf.char.rotations[#nrf.char.rotations + 1] = copy(entry)
                known[key] = true
                nrf.char.rotationsMigrated = nil
            end
            if key then imported[key] = true end
        end
        nrf.char.rotationSerial = math.max(nrf.char.rotationSerial or 0, standalone.rotationSerial or 0)
    end
    -- Sequences a test version of BuddyRotation kept per class and spec in its account data.
    local store = type(BuddyRotationDB) == "table" and BuddyRotationDB.rotationStore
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
                            target.specs[spec][#target.specs[spec] + 1] = copy(entry)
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

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
    if event ~= "ADDON_LOADED" or name ~= addonName then return end
    self:UnregisterEvent(event)
    NoRushFlowDB, config.account = storage(NoRushFlowDB)
    NoRushFlowCharDB, config.character = storage(NoRushFlowCharDB)
    importLegacy()
    if flavor == "Retail" and NRF.SetAuroraVariant then
        -- Read only: a created table would block the deferred legacy import.
        local ui = config.account.ui
        NRF.SetAuroraVariant(type(ui) == "table" and ui.auroraVariant or nil)
    end
    local legacyTools = isLoaded(previous.NRF[1])
    local oldUI = isLoaded(previous.UI[1])

    if not oldUI then startUI() end
    if not legacyTools then
        -- Claim the rotation before PLAYER_LOGIN: BuddyRotation loads first and its login handler
        -- stays dormant once the rotation command is taken. NoRushFlow always stays the main addon.
        ensureSettings("buddy")
        local nrf = { db = config.account.buddy, char = config.character.buddy }
        if not SlashCmdList.NRFROTATION then
            -- Until the module has registered its own command, this one starts the rotation on
            -- demand and shows the error instead of staying silent if the start fails.
            nrf.rotationClaim = function(input)
                local start = nrf.InitializeRotation
                local ok, err = true, nil
                if start then ok, err = pcall(start) end
                local handler = SlashCmdList.NRFROTATION
                if handler and handler ~= nrf.rotationClaim then return handler(input) end
                if SlashCmdList.BUDDYROTATION and ok then return SlashCmdList.BUDDYROTATION(input) end
                print("NoRushFlow: Rotation konnte nicht starten. / Rotation failed to start. " .. tostring(ok and "" or err))
            end
            rotationClaim = nrf.rotationClaim
            SlashCmdList.NRFROTATION = rotationClaim
        end
        -- An older BuddyRotation that still got the rotation first is switched off for the next
        -- login, so NoRushFlow is the main addon from then on.
        nrf.DisableOlderBuddy = function()
            local disable = C_AddOns and C_AddOns.DisableAddOn or DisableAddOn
            if disable and isLoaded("BuddyRotation") then
                disable("BuddyRotation")
                return true
            end
        end
        NRF.rotationNamespace = nrf
        if isLoaded("BuddyRotation") then importStandaloneRotation(nrf) end
        loadComponent("NRF", nrf)
        nrf.Initialize()
    end

    if legacyTools or oldUI then
        -- Some older UI versions finish creating their database at PLAYER_LOGIN.
        self:RegisterEvent("PLAYER_LOGIN")
        local saveRotation = self:GetScript("OnEvent")
        self:SetScript("OnEvent", function(frame, nextEvent)
            if nextEvent == "PLAYER_LOGIN" then
                frame:UnregisterEvent(nextEvent)
                C_Timer.After(0, importLegacy)
                reportLegacy(legacyTools and previous.NRF[1])
                reportLegacy(oldUI and previous.UI[1])
            elseif saveRotation then
                saveRotation(frame, nextEvent)
            end
        end)
    end
end)
