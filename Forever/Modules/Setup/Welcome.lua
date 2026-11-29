local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local addonName, UI = ...
local L = UI.L
local Style = NRF.NativeMenu(UI.Style)
local headerHeight = 34
local reloadReady

-- Physical game-window dimensions and aspect ratio for future layout selection.
function UI.GetDisplayInfo()
    if type(GetPhysicalScreenSize) ~= "function" then return end
    local width, height = GetPhysicalScreenSize()
    if not UI.Public(width) or not UI.Public(height) then return end
    if type(width) ~= "number" or type(height) ~= "number"
        or width <= 0 or height <= 0 or width % 1 ~= 0 or height % 1 ~= 0 then return end

    local divisor, remainder = width, height
    while remainder ~= 0 do
        divisor, remainder = remainder, divisor % remainder
    end
    return {
        width = width,
        height = height,
        aspectRatio = width / height,
        aspectWidth = width / divisor,
        aspectHeight = height / divisor,
    }
end

-- Layout templates exist for 3440 × 1440 and the two common 16:9 sizes only.
function UI.IsSupportedDisplay(display)
    if not display then return false end
    return (display.width == 3440 and display.height == 1440) or (display.width == 2560 and display.height == 1440)
        or (display.width == 1920 and display.height == 1080)
end

local function updateDescription()
    local panel = UI.welcome
    local spacing = Style.Spacing
    local description = panel.description
    description:ClearAllPoints()
    if reloadReady then
        panel.warning:Hide()
        description:SetPoint("TOPLEFT", panel, "TOPLEFT", spacing.panel, -headerHeight - spacing.gap)
        description:SetText(L["Layout eingerichtet. Zum Abschließen die UI neu laden oder /reload eingeben."])
        return
    end
    panel.warning:Show()
    description:SetPoint("TOPLEFT", panel.warning, "BOTTOMLEFT", 0, -spacing.gap)
    -- The template follows the detected screen automatically; only an unsupported screen is mentioned.
    local note = UI.IsSupportedDisplay(UI.GetDisplayInfo()) and ""
        or L["\n\nDiese Bildschirmauflösung wird nicht unterstützt. Das Layout bleibt unverändert."]
    description:SetText("Version " .. UI.VERSION .. L["\n\nDas Layout ForeverBuddyUI wird durch die mitgelieferte Vorlage ersetzt. Eigene Änderungen an diesem Layout gehen verloren. Andere Layouts bleiben erhalten.\n\nBitte vorher den Bearbeitungsmodus schließen."] .. note)
end

-- Selected interface CVars from the reference character for this client.
local preset = {
    autoLootDefault = "1",
    combinedBags = "1",
    countdownForCooldowns = "1",
    displayFreeBagSlots = "1",
    nameplateShowEnemies = "1",
    nameplateShowFriendlyPlayers = "1",
    nameplateShowOnlyNameForFriendlyPlayerUnits = "1",
    nameplateSize = "2",
    nameplateStyle = "0",
    nameplateUseClassColorForFriendlyPlayerUnitNames = "1",
    showQuestLevel = "1",
    softTargetEnemy = "3",
}

local function skipPreset()
    local character = UI.GetCharacterSettings()
    if character.norushflowPreset == nil then
        character.norushflowPreset = false
    end
end

local function applyPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end

    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    local applied, total = 0, 0
    for name, wanted in pairs(preset) do
        total = total + 1
        local ok, matches = pcall(function()
            local current = get(name)
            if not UI.Public(current) or type(current) ~= "string" then return false end
            if current == wanted then return true end
            set(name, wanted)
            current = get(name)
            return UI.Public(current) and current == wanted
        end)
        if ok and matches then applied = applied + 1 end
    end

    UI.GetCharacterSettings().norushflowPreset = applied > 0
    if applied == total then
        UI.welcome.presetButton:Hide()
        UI.Message(L["Norushflow-Preset übernommen."])
    else
        UI.Message(L["Norushflow-Preset: %d von %d Optionen übernommen. Erneut über das Setup versuchen."]:format(applied, total))
    end
end

local function confirmPreset()
    if InCombatLockdown() then
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end
    StaticPopupDialogs["FOREVERBUDDYUI_NORUSHFLOW_PRESET"] = {
        text = L["Dieses Setup aktiviert die zusätzlichen Aktionsleisten, ersetzt das Layout ForeverBuddyUI und übernimmt das Norushflow-Preset. Dabei werden ausgewählte WoW-Optionen überschrieben. Manche Änderungen können auch andere Charaktere betreffen. Möchtest du fortfahren?"],
        button1 = L["Übernehmen"],
        button2 = L["Abbrechen"],
        OnAccept = function() UI.RunSetup(applyPreset) end,
        OnCancel = function()
            skipPreset()
            UI.welcome.presetButton:Hide()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("FOREVERBUDDYUI_NORUSHFLOW_PRESET")
end

function UI.ShowWelcome(force)
    local db = uiDB
    if not db then return end
    local character = UI.GetCharacterSettings()
    if not force and (character.welcomeVersion == UI.VERSION or db.enabled == false) then return end
    if InCombatLockdown() then return end
    if not UI.welcome then
        local spacing = Style.Spacing
        local width = 452
        local panel = CreateFrame("Frame", nil, UIParent)
        panel:SetSize(width, 376)
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
        panel:SetFrameStrata("DIALOG")
        panel:EnableMouse(true)
        panel:SetClampedToScreen(true)
        Style.Window(panel, headerHeight)
        local title = Style.Text(panel, "heading", Style.Color.gold, "OUTLINE")
        title:SetPoint("TOPLEFT", panel, "TOPLEFT", spacing.panel, -spacing.gap)
        -- The header is too low for the logo; it sits in the free middle of the window.
        local logo = NRF.SetMenuLogo(panel, 128)
        logo:ClearAllPoints()
        logo:SetPoint("CENTER", panel, "CENTER", 0, -6)
        title:SetText(L["NoRushFlow einrichten"])
        local warning = Style.Text(panel, "heading", Style.Color.gold)
        warning:SetPoint("TOPLEFT", panel, "TOPLEFT", spacing.panel, -headerHeight - spacing.gap)
        warning:SetText(L["Vorsicht: Layout wird überschrieben!"])
        local description = Style.Text(panel, "body")
        description:SetWidth(width - 2 * spacing.panel)
        description:SetJustifyH("LEFT")
        description:SetWordWrap(true)
        local setup = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        setup:SetSize(172, 30)
        setup:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -spacing.panel, spacing.panel)
        Style.Button(setup)
        local presetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        presetButton:SetSize(252, 30)
        presetButton:SetPoint("BOTTOM", panel, "BOTTOM", 0, 60)
        presetButton:SetText(L["Setup mit Norushflow-Preset"])
        Style.Button(presetButton)
        presetButton:SetScript("OnClick", confirmPreset)
        panel.presetButton = presetButton
        local questSpace = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        Style.Check(questSpace)
        questSpace:SetSize(26, 26)
        questSpace:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", spacing.panel, 98)
        questSpace.Text:SetText(L["Leertaste bestätigt Quest- und Gesprächsfenster"])
        questSpace:SetChecked(not UI.QuestSpace or UI.QuestSpace.IsEnabled())
        questSpace:SetScript("OnClick", function(self)
            if UI.QuestSpace then UI.QuestSpace.SetEnabled(self:GetChecked()) else uiDB.questSpace = self:GetChecked() and true or false end
        end)
        local close = Style.Close(CreateFrame("Button", nil, panel, "UIPanelCloseButton"))
        close:SetSize(24, 24)
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -spacing.small, -spacing.small)
        close:SetScript("OnClick", function()
            skipPreset()
            panel:Hide()
        end)
        local hint = Style.Text(panel, "small", Style.Color.muted)
        hint:SetPoint("LEFT", panel, "BOTTOMLEFT", spacing.panel, spacing.panel + 15)
        hint:SetText(L["Erneut öffnen: /nrf setup"])
        panel.warning = warning
        panel.description = description
        panel.setupButton = setup
        panel.closeButton = close
        UI.welcome = panel
    end
    reloadReady = nil
    updateDescription()
    local setup = UI.welcome.setupButton
    setup:SetText(L["One Button Setup"])
    setup:SetScript("OnClick", function()
        skipPreset()
        UI.RunSetup()
    end)
    setup:Show()
    if force or character.norushflowPreset == nil then
        UI.welcome.presetButton:Show()
    else
        UI.welcome.presetButton:Hide()
    end
    UI.welcome:Show()
    character.welcomeVersion = UI.VERSION
end

function UI.ShowSetupComplete()
    reloadReady = true
    UI.welcome.presetButton:Hide()
    updateDescription()
    local button = UI.welcome.setupButton
    button:SetText(L["UI neu laden"])
    button:SetScript("OnClick", function()
        if InCombatLockdown() then
            UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
            return
        end
        ReloadUI()
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        C_Timer.After(0, function() UI.ShowWelcome() end)
    elseif event == "DISPLAY_SIZE_CHANGED" then
        if UI.welcome and UI.welcome:IsShown() then updateDescription() end
    else
        UI.ShowWelcome()
    end
end)
end)
