local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local uiCharacter = config.character.ui
local addonName, UI = ...
local L = UI.L
local Style = UI.Style
UI.VERSION = C_AddOns.GetAddOnMetadata(addonName, "Version")
-- Setup acknowledgement belongs to this character, not the account layout.
function UI.GetCharacterSettings()
    return uiCharacter
end
function UI.Public(value)
    return not (issecretvalue and issecretvalue(value))
end
-- Spezialisierungen sind optional; fehlende APIs liefern keine Retail-Annahme.
function UI.GetSpecialization()
    if type(C_SpecializationInfo) ~= "table" or type(C_SpecializationInfo.GetSpecialization) ~= "function" then return nil end
    local ok, spec = pcall(C_SpecializationInfo.GetSpecialization)
    if ok and UI.Public(spec) and type(spec) == "number" then return spec end
end
-- Auch Methoden-/Feldauflösung fremder Frames gehört in den Schutzblock.
function UI.Foreign(frame, action)
    if not UI.Public(frame) or not frame then return false end
    return pcall(function()
        local forbidden = frame:IsForbidden()
        if not UI.Public(forbidden) or forbidden then error("forbidden") end
        return action(frame)
    end)
end
function UI.Text(parent, size, point, relative, x, y, color, flags)
    local text = Style.Text(parent, size, color, flags)
    text:SetPoint(point, relative or parent, point, x or 0, y or 0)
    return text
end
-- Pure Lua frames: no BackdropTemplate OnSizeChanged handler (secret geometry).
function UI.Panel(parent, width, height)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(width, height)
    return Style.Panel(panel)
end
function UI.StyleStatusBar(bar)
    Style.Bar(bar)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(bar)
    background:SetColorTexture(unpack(Style.Color.inset))
end
function UI.Message(text)
    print(Style.Hex(Style.Color.gold) .. "NoRushFlow:|r " .. text)
end
function UI.Anchor(frame, key, point, x, y, relative, relativePoint)
    frame:ClearAllPoints()
    local position = uiDB.positions[key]
    if position then
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", position.x, position.y)
    else
        frame:SetPoint(point, relative or UIParent, relativePoint or point, x, y)
    end
end
local questAnchorPending
local function anchorQuestDialog(dialog)
    UI.Foreign(dialog, function(frame)
        if not frame:IsShown() then return end
        if InCombatLockdown() and frame:IsProtected() then
            questAnchorPending = true
            return
        end
        local inset = -250 / frame:GetScale()
        local horizontalOffset = inset - frame:GetWidth() / 2
        frame:ClearAllPoints()
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", horizontalOffset, inset)
    end)
end

local function anchorOpenQuestDialogs()
    anchorQuestDialog(QuestFrame)
    anchorQuestDialog(GossipFrame)
end

local function watchQuestDialog(dialog)
    UI.Foreign(dialog, function(frame)
        frame:HookScript("OnShow", anchorQuestDialog)
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED",
    "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_ENTERING_WORLD",
    "GROUP_ROSTER_UPDATE", "ADDON_LOADED",
}) do
    events:RegisterEvent(event)
end

-- Blizzard can apply its own Edit-Mode/bar layout after our handler has already
-- run, which leaves the bars misplaced until the next layout pass (previously
-- the end of the first fight). Reapply shortly after zone, scale and roster
-- changes, but only outside combat.
local REAPPLY = {
    PLAYER_ENTERING_WORLD = true,
    UI_SCALE_CHANGED = true,
    DISPLAY_SIZE_CHANGED = true,
}
function UI.ReapplySoon()
    for _, delay in ipairs({0.6, 2}) do
        C_Timer.After(delay, function()
            if UI.started and not InCombatLockdown() then UI.ApplyLayout() end
        end)
    end
end

local raidState, groupUpdatePending
local function inRaid()
    return IsInRaid ~= nil and IsInRaid() == true
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        uiDB.positions = uiDB.positions or {}
        UI.ReportEditLayoutResult()
        if uiDB.enabled == false then return end
        if InCombatLockdown() then UI.pendingStart = true; return end
        UI.Start()
    elseif event == "PLAYER_REGEN_ENABLED" and UI.pendingStart then
        UI.pendingStart = nil
        UI.Start()
    elseif event == "ADDON_LOADED" then
        -- Nachgeladenes Blizzard_EditMode: Schließen-Hook einmalig nachziehen.
        if UI.started then
            UI.WatchEditMode()
            UI.QueueNativeGroupMask()
        end
    elseif UI.started then
        local rosterUpdate = event == "GROUP_ROSTER_UPDATE"
        if InCombatLockdown() then
            -- Unit data and secure visibility still update on their own.
            if rosterUpdate then groupUpdatePending = true end
            return
        end
        if event == "PLAYER_REGEN_ENABLED" and questAnchorPending then
            questAnchorPending = nil
            anchorOpenQuestDialogs()
        end
        local reapply = REAPPLY[event]
        if rosterUpdate or groupUpdatePending then
            UI.QueueNativeGroupMask()
            local raid = inRaid()
            local raidChanged = raid ~= raidState
            raidState = raid
            if groupUpdatePending then
                groupUpdatePending = nil
                UI.RefreshGroupUnits(raid)
            end
            if rosterUpdate and not raidChanged then
                UI.PositionRaid()
                return
            end
            reapply = reapply or raidChanged
        end
        UI.ApplyLayout()
        if reapply then UI.ReapplySoon() end
    end
end)
function UI.Start()
    if UI.started then return end
    if not uiDB.bossFocusLayout018 then
        local bossPosition = uiDB.positions.bosses
        if bossPosition then bossPosition.x = bossPosition.x - 360 end
        uiDB.positions.focus = nil
        uiDB.bossFocusLayout018 = true
    end
    if not uiDB.bossFocusLayout019 then
        for _, key in ipairs({"bosses", "focus"}) do
            local position = uiDB.positions[key]
            if position then position.y = position.y - 100 end
        end
        uiDB.bossFocusLayout019 = true
    end
    if not uiDB.combatLayout024 then
        -- Retain the previous group row's height as the centre layout origin.
        local group = uiDB.positions.group
        if group then
            uiDB.positions.combatOrigin = {x=group.x, y=group.y-7}
        end
        for _, key in ipairs({"player", "target", "group"}) do
            uiDB.positions[key] = nil
        end
        uiDB.combatLayout024 = true
    end
    if not uiDB.upperUnits026 then
        uiDB.positions.player = nil
        uiDB.positions.target = nil
        uiDB.upperUnits026 = true
    end
    if not uiDB.combatOffset028 then
        -- Stored positions are absolute; relative attachments follow the block
        -- automatically and must not receive the offset a second time.
        for _, key in ipairs({"combatOrigin", "player", "target", "group"}) do
            local position = uiDB.positions[key]
            if position then position.y = position.y + 10 end
        end
        uiDB.combatOffset028 = true
    end
    UI.CreateUnits()
    UI.CreateLayout()
    UI.ApplyLayout()
    UI.started = true
    if UI.StartCooldowns then UI.StartCooldowns() end
    if UI.StartVisibility then UI.StartVisibility() end
    if UI.StartChat then UI.StartChat() end
    if UI.StartEdges then UI.StartEdges() end
    if UI.StartGuide then UI.StartGuide() end
    watchQuestDialog(QuestFrame)
    watchQuestDialog(GossipFrame)
    if type(UpdateUIPanelPositions) == "function" then
        hooksecurefunc("UpdateUIPanelPositions", anchorOpenQuestDialogs)
    end
    UI.InstallEquipment()
    if UI.CreateNameplateQuestProgress then UI.CreateNameplateQuestProgress() end
    raidState = inRaid()
    UI.Message(L["Version %s (Forever) geladen. /nrf ui zeigt die Hilfe."]:format(UI.VERSION))
end
-- Only the explicit on command changes Blizzard options.
function UI.EnableActionBars()
    if InCombatLockdown() then return false end
    local ok = pcall(function()
        assert(Settings and Settings.GetValue and Settings.SetValue)
        local current = {}
        for bar=2,4 do
            local value = Settings.GetValue("PROXY_SHOW_ACTIONBAR_"..bar)
            assert(UI.Public(value) and type(value)=="boolean")
            current[bar] = value
        end
        for bar=2,4 do
            if not current[bar] then Settings.SetValue("PROXY_SHOW_ACTIONBAR_"..bar, true) end
        end
        for bar=2,4 do
            local value = Settings.GetValue("PROXY_SHOW_ACTIONBAR_"..bar)
            assert(UI.Public(value) and value==true)
        end
    end)
    if not ok then UI.Message(L["Aktionsleisten konnten nicht aktiviert werden. Bitte die WoW-Optionen prüfen."]) end
    return ok
end
-- Called only from an explicit setup action after displaying the overwrite warning.
function UI.RunSetup(onComplete)
    if InCombatLockdown() then UI.Message(L["Bitte nach dem Kampf erneut versuchen."]); return end
    if UI.editLayoutFinalizing then return end
    if not UI.EnableActionBars() then return end
    local reuse = UI.ReuseSetupLayout()
    if not UI.EnableEditLayout(reuse) then return end
    UI.CompleteEditLayoutSetup(function()
        if InCombatLockdown() then
            UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
            return
        end
        UI.CommitSetupPositions(reuse)
        uiDB.enabled = true
        if NRF.DisableBuddyRotation() then UI.Message(L["BuddyRotation wurde deaktiviert, NoRushFlow enthält die Rotation. Gilt nach /reload."]) end
        if onComplete then onComplete() end
        UI.ApplySetupCooldownMode()
        UI.ShowSetupComplete()
    end)
end

SlashCmdList.NRFUI = function(message)
    if UI.RevealChat then UI.RevealChat() end
    local command = (message or ""):lower():match("^%s*(.-)%s*$")
    if InCombatLockdown() then UI.Message(L["Bitte nach dem Kampf erneut versuchen."]); return end
    if (command == "cdm" or command:match("^cdm%s")) and UI.CooldownCommand then
        UI.CooldownCommand(command:match("^cdm%s*(.*)$"))
    elseif command == "restore" then
        if UI.ActionStorage then UI.ActionStorage.RestoreCharacter(true) end
    elseif command == "ruhe an" or command == "ruhe aus" or command == "quiet on" or command == "quiet off" then
        if UI.SetQuietMode then
            UI.SetQuietMode(command == "ruhe an" or command == "quiet on")
            UI.Message("/nrf ui " .. command)
        end
    elseif command == "zygor an" or command == "zygor aus" or command == "zygor on" or command == "zygor off" then
        if UI.SetGuideMode then
            UI.SetGuideMode(command == "zygor an" or command == "zygor on")
            UI.Message("/nrf ui " .. command)
        end
    elseif command == "quests" and UI.ToggleQuests then
        UI.ToggleQuests()
    elseif command == "flow" and UI.GuideStatus then
        UI.Message(UI.GuideStatus()..(UI.RestStatus and "  ·  "..UI.RestStatus() or ""))
    elseif command == "zygor" and UI.ToggleGuide then
        UI.ToggleGuide()
    elseif command == "layoutstatus" then
        if type(UI.PrintEditLayoutStatus) == "function" then
            UI.PrintEditLayoutStatus()
        else
            UI.Message(L["Layoutstatus: EditLayout.lua fehlt oder ist veraltet. Bitte Addon-Dateien vollständig ersetzen."])
        end
    elseif command == "blizzard" then
        UI.editLayoutPending = nil
        if UI.SuspendCooldowns then UI.SuspendCooldowns() end
        uiDB.enabled = false
        UI.Message(L["Neustart ohne UI-Eingriffe. Danach Blizzard-Bearbeitungsmodus normal öffnen; zurück mit /nrf setup."])
        ReloadUI()
    elseif command == "on" then
        UI.ShowWelcome(true)
    elseif command == "off" then
        UI.editLayoutPending = nil
        if UI.SuspendCooldowns then UI.SuspendCooldowns() end
        uiDB.enabled = false
        ReloadUI()
    elseif not UI.started then
        UI.Message(L["Deaktiviert. Mit /nrf setup einschalten."])
    elseif command == "groupframes off" or command == "groupframes on" then
        local enabled = command == "groupframes on"
        if (uiDB.groupFrames ~= false) ~= enabled then
            uiDB.groupFrames = enabled
            ReloadUI()
        end
    elseif command == "raidtest" or command:match("^raidtest%s") then
        UI.RaidTest(command:match("^raidtest%s*(.*)$"))
    elseif command == "reset" then
        uiDB.positions = {}
        UI.ApplyLayout()
    else
        UI.Message(L["/nrf ui reset · restore · groupframes off/on · raidtest 20 · raidtest off · blizzard · off · on · layoutstatus. Aktionsleisten verwaltet die Blizzard-UI."])
        UI.Message(GetLocale() == "deDE" and "/nrf ui ruhe an|aus · /nrf ui zygor [an|aus]"
            or "/nrf ui quiet on|off · /nrf ui zygor [on|off]")
    end
end
end)
