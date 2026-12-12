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

local flavor = NRF.Client.Detect(select(4, GetBuildInfo()), WOW_PROJECT_MAINLINE, WOW_PROJECT_ID)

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
    if flavor == "Forever" then
        if NRF.ForeverColors and NRF.AuroraColors then
            local palette = NRF.AuroraColors("aurora")
            for key, c in pairs(NRF.ForeverColors) do palette[key] = {c[1], c[2], c[3], c[4]} end
            return "forever", palette
        end
        return "blizzard"
    end
    local name = NRF.auroraVariant or "aurora"
    return name, NRF.AuroraColors(name)
end

local previous = NRF.Legacy.Names[flavor]

-- /nrf taint [on|off]: switches Blizzard's taint log. With it on, Logs/taint.log names the add-on
-- and the call that blocked a protected action (ADDON_ACTION_BLOCKED), which the error report cannot.
function NRF.TaintLog(args)
    local de = GetLocale() == "deDE"
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    local off = (args or ""):lower():match("^%s*off%s*$") ~= nil
    local ok = type(set) == "function" and pcall(set, "taintLog", off and "0" or "2")
    if not ok then
        print(de and "NoRushFlow: taintLog konnte nicht gesetzt werden." or "NoRushFlow: Could not set taintLog.")
    elseif off then
        print(de and "NoRushFlow: Taint-Protokoll aus." or "NoRushFlow: Taint log off.")
    else
        print(de and "NoRushFlow: Taint-Protokoll an. Mit /reload aktivieren, den Fehler auslösen, danach liegt Logs/taint.log im WoW-Ordner. Mit /nrf taint off wieder ausschalten."
            or "NoRushFlow: Taint log on. Activate it with /reload, trigger the problem, then Logs/taint.log in the WoW folder holds the details. Turn it off with /nrf taint off.")
    end
end

SLASH_NORUSHFLOW1 = "/nrf"
SlashCmdList.NORUSHFLOW = function(input)
    local command, args = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "setup" then command, args = "ui", "on" end
    if command == "taint" then return NRF.TaintLog(args) end
    local id = previous.commands[command]
    if command == "" then id = previous.menuSlash end
    if command == "ui" then id = previous.uiSlash end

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
    SlashCmdList[previous.uiSlash] = function(message)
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

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
    if event ~= "ADDON_LOADED" or name ~= addonName then return end
    self:UnregisterEvent(event)
    NoRushFlowDB, config.account = storage(NoRushFlowDB)
    NoRushFlowCharDB, config.character = storage(NoRushFlowCharDB)
    NRF.Legacy.ImportData(config, previous, version, _G)
    if flavor == "Retail" and NRF.SetAuroraVariant then
        -- Read only: a created table would block the deferred legacy import.
        local ui = config.account.ui
        local variant = type(ui) == "table" and ui.auroraVariant or nil
        -- Aurora Kompakt takes the colours of Aurora Gold (the saved variant itself is not changed).
        local kompakt = NRF.KompaktModel
        if kompakt and kompakt.IsEnabled(ui) then variant = "gold" end
        -- ... and its font (Fira Sans Condensed) everywhere NoRushFlow sets a font (Latin and Cyrillic only).
        NRF.PresetFontFile = kompakt and kompakt.UIFont(ui, GetLocale()) or nil
        NRF.SetAuroraVariant(variant)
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
        if isLoaded("BuddyRotation") then NRF.Legacy.ImportRotation(config, nrf, _G) end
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
                C_Timer.After(0, function() NRF.Legacy.ImportData(config, previous, version, _G) end)
                reportLegacy(legacyTools and previous.NRF[1])
                reportLegacy(oldUI and previous.UI[1])
            elseif saveRotation then
                saveRotation(frame, nextEvent)
            end
        end)
    end
end)
