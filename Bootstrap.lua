local addonName, NRF = ...

function NRF.SetMinimapLogo(button, icon)
    icon:SetTexture("Interface\\AddOns\\" .. addonName .. "\\Shared\\Media\\NoRushFlow.tga")
    local mask = button:CreateMaskTexture()
    mask:SetAllPoints(icon)
    mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    icon:AddMaskTexture(mask)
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
            rotation = "NRFROTATION",
        },
        help = "setup · ui · chars · bars · meter · transmog · delves · omnium · rotation",
    },
    Forever = {
        NRF = { "Foreverbuddy", "ForeverbuddyDB", "ForeverbuddyCharDB" },
        UI = { "Foreverbuddyui", "ForeverbuddyuiDB", "ForeverbuddyuiCharDB" },
        uiSlash = { "FOREVERBUDDYUI", "/fbui" },
        menuSlash = "FOREVERBUDDY",
        commands = {
            chars = "FOREVERBUDDYCHARS", bars = "FOREVERBUDDYBARS", meter = "FOREVERBUDDYMETERS",
            transmog = "FOREVERBUDDYTRANSMOG", mail = "FOREVERBUDDYMAIL",
            consumables = "FOREVERBUDDYCONSUMABLES", rotation = "NRFROTATION",
        },
        help = "setup · ui · chars · bars · meter · transmog · mail · consumables · rotation",
    },
}

local loaders = { NRF = {}, UI = {} }
function NRF.Register(target, component, load)
    if flavor and (target == flavor or target == "Both") then
        local queue = loaders[component]
        queue[#queue + 1] = load
    end
end

if not flavor then return end
NRF.client = flavor
local previous = legacy[flavor]

SLASH_NORUSHFLOW1 = "/nrf"
SlashCmdList.NORUSHFLOW = function(input)
    local command, args = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "setup" then command, args = "ui", "on" end
    local id = previous.commands[command]
    if command == "" then id = previous.menuSlash end
    if command == "ui" then id = previous.uiSlash[1] end

    local handler = id and SlashCmdList[id]
    if id == "NRFROTATION" then handler = handler or SlashCmdList.BUDDYROTATION end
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

local function handOffRotation(nrf)
    local standalone = BuddyRotationCharDB
    if type(standalone) ~= "table" then return end
    local character = nrf.char
    if not config.character.rotationStandalone then
        local byKey = {}
        local rotations = standalone.rotations or {}
        for _, entry in ipairs(rotations) do
            byKey[entry.key] = true
        end
        for _, entry in ipairs(character.rotations or {}) do
            if entry.key and not byKey[entry.key] then
                rotations[#rotations + 1] = copy(entry)
                byKey[entry.key] = true
                standalone.rotationsMigrated = nil
            end
        end
        standalone.rotations = rotations
        standalone.rotationSerial = math.max(standalone.rotationSerial or 0, character.rotationSerial or 0)
    end
    config.character.rotationStandalone = true
    return standalone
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
        ensureSettings("buddy")
        local nrf = { db = config.account.buddy, char = config.character.buddy }
        local rotation = flavor == "Forever" and isLoaded("BuddyRotation") and handOffRotation(nrf)
        if not rotation then config.character.rotationStandalone = nil end
        if rotation then
            -- Mirror the owner's latest state at logout for a later login with only NoRushFlow.
            self:RegisterEvent("PLAYER_LOGOUT")
            self:SetScript("OnEvent", function()
                nrf.char.rotations = copy(rotation.rotations)
                nrf.char.rotationSerial = rotation.rotationSerial
                nrf.char.rotationsMigrated = nil
            end)
        end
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
