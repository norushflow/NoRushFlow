local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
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
function UI.Panel(parent, width, height)
    -- Anchored panels can inherit secret dimensions (especially tooltips).
    -- Solid textures need no size reads or Backdrop OnSizeChanged arithmetic.
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(width, height)
    Style.Panel(panel)
    return panel
end
function UI.StyleStatusBar(bar)
    bar:SetStatusBarTexture(Style.WHITE)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(bar)
    background:SetColorTexture(unpack(Style.Color.inset))
end
local fadeTexture = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\UnitFade.tga"
function UI.StyleFadedBar(status, withTrack, texture)
    texture = texture or fadeTexture
    status:SetStatusBarTexture(Style.WHITE)
    -- The mask stays on the fixed bar geometry as the native fill changes.
    local mask = status:CreateMaskTexture()
    mask:SetAllPoints(status)
    mask:SetTexture(texture, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    status:GetStatusBarTexture():AddMaskTexture(mask)
    if withTrack then
        local track = status:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(status)
        track:SetTexture(texture)
    end
    return mask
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
local questAnchorPending, anchoringQuest
local function anchorQuestDialog(frame)
    if anchoringQuest then return end
    anchoringQuest = true
    UI.Foreign(frame, function(dialog)
        if InCombatLockdown() and dialog:IsProtected() then
            questAnchorPending = true
            return
        end
        local inset = -250 / dialog:GetScale()
        local horizontalOffset = inset - dialog:GetWidth()
        dialog:ClearAllPoints()
        dialog:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", horizontalOffset, inset)
        questAnchorPending = nil
    end)
    anchoringQuest = false
end

local events = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED",
    "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_ENTERING_WORLD",
    "GROUP_ROSTER_UPDATE", "ADDON_LOADED", "EDIT_MODE_LAYOUTS_UPDATED", "PET_BATTLE_CLOSE",
}) do
    events:RegisterEvent(event)
end

-- Blizzard can apply its own Edit-Mode/bar layout after our handler has already
-- run, which leaves the bars misplaced until the next layout pass (previously
-- the end of the first fight). Reapply shortly after zone, scale and roster
-- changes, but only outside combat.
local REAPPLY = {
    PLAYER_ENTERING_WORLD = true,
    GROUP_ROSTER_UPDATE = true,
    UI_SCALE_CHANGED = true,
    DISPLAY_SIZE_CHANGED = true,
    PET_BATTLE_CLOSE = true, -- the game restores its own minimap column after a pet battle
}
function UI.ReapplySoon()
    for _, delay in ipairs({0.6, 2}) do
        C_Timer.After(delay, function()
            if UI.started and not InCombatLockdown() then UI.ApplyLayout() end
        end)
    end
end

local raidState
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        uiDB.positions = uiDB.positions or {}
        uiDB.positions.chat = nil -- Retire only the unused addon chat anchor.
        UI.ReportEditLayoutResult()
        if uiDB.enabled == false then return end
        if InCombatLockdown() then UI.pendingStart = true; return end
        UI.Start()
    elseif event == "PLAYER_REGEN_ENABLED" and UI.pendingStart then
        UI.pendingStart = nil
        UI.Start()
    elseif event == "ADDON_LOADED" then
        -- Nachgeladenes Blizzard_EditMode: Schließen-Hook einmalig nachziehen.
        if UI.started then UI.WatchEditMode() end
    elseif UI.started and not InCombatLockdown() then
        if event == "PLAYER_REGEN_ENABLED" and questAnchorPending then
            anchorQuestDialog(QuestFrame)
            anchorQuestDialog(GossipFrame)
        end
        if event == "GROUP_ROSTER_UPDATE" then
            UI.QueueNativeGroupMask()
            UI.PositionRaid()
            local raid = (IsInRaid and IsInRaid()) and true or false
            if raid == raidState then return end
            raidState = raid
        end
        UI.ApplyLayout()
        if REAPPLY[event] then UI.ReapplySoon() end
    end
end)
function UI.Start()
    if UI.started then return end
    if not uiDB.rightEdge046 then
        uiDB.positions.minimap=nil
        uiDB.rightEdge046=true
    end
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
        for _, key in ipairs({"player", "target", "group", "actions1", "actions2", "actions3"}) do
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
        for _, key in ipairs({"combatOrigin", "player", "target", "group", "actions1", "actions2", "actions3"}) do
            local position = uiDB.positions[key]
            if position then position.y = position.y + 10 end
        end
        uiDB.combatOffset028 = true
    end
    if not uiDB.actionTop047 then
        for _,key in ipairs({"actions1","actions2","actions3"}) do
            local position=uiDB.positions[key]
            if position then position.y=position.y+5 end
        end
        uiDB.actionTop047=true
    end
    UI.CreateUnits()
    if UI.CreateNameplateQuestProgress then UI.CreateNameplateQuestProgress() end
    if UI.CreateNameplates then UI.CreateNameplates() end
    if UI.CreateHelpTips then UI.CreateHelpTips() end
    UI.CreateLayout()
    UI.ApplyLayout()
    UI.started = true
    UI.Foreign(QuestFrame, function(dialog)
        dialog:HookScript("OnShow", anchorQuestDialog)
        -- Blizzard also positions the panel again while it is already open.
        hooksecurefunc(dialog, "SetPoint", anchorQuestDialog)
        anchorQuestDialog(dialog)
    end)
    -- NPC dialogs open at the same place as the quest panel.
    UI.Foreign(GossipFrame, function(dialog)
        dialog:HookScript("OnShow", anchorQuestDialog)
        hooksecurefunc(dialog, "SetPoint", anchorQuestDialog)
        anchorQuestDialog(dialog)
    end)
    UI.InstallEquipment()
    raidState = (IsInRaid and IsInRaid()) and true or false
    UI.Message(L["Version %s geladen. /nrf ui zeigt die Befehle."]:format(UI.VERSION))
end
local waitingForActionBars
local setupExtra -- step run once when the setup completes (the preset), before the reload button
local actionBarFailure = "Aktionsleisten 2 bis 4 wurden nicht bestätigt. Bitte die WoW-Optionen prüfen."

local function finishSetup()
    local viewerDisabled = pcall(function()
        local key = "cooldownViewerEnabled"
        local value = C_CVar.GetCVar(key)
        assert(UI.Public(value) and type(value) == "string")
        if value ~= "0" then
            C_CVar.SetCVar(key, "0")
            value = C_CVar.GetCVar(key)
            assert(UI.Public(value) and value == "0")
        end
    end)
    if not viewerDisabled then UI.Message(L["Abklingzeitmanager konnte nicht deaktiviert werden. Bitte die WoW-Optionen prüfen."]) end
    UI.GetCharacterSettings().welcomeVersion = UI.VERSION
    uiDB.enabled = true
    if NRF.DisableBuddyRotation() then UI.Message(L["BuddyRotation wurde deaktiviert, NoRushFlow enthält die Rotation. Gilt nach /reload."]) end
    local extra = setupExtra
    setupExtra = nil
    if extra then pcall(extra) end
    UI.ShowSetupComplete()
end

local function confirmActionBars(remaining)
    if InCombatLockdown() then
        waitingForActionBars = nil
        UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
        return
    end
    local ok, bar2, bar3, bar4 = pcall(GetActionBarToggles)
    if ok and UI.Public(bar2) and UI.Public(bar3) and UI.Public(bar4)
        and bar2 == true and bar3 == true and bar4 == true then
        waitingForActionBars = nil
        finishSetup()
    elseif remaining > 0 and ok then
        C_Timer.After(0.2, function() confirmActionBars(remaining - 1) end)
    else
        waitingForActionBars = nil
        UI.Message(L[actionBarFailure])
    end
end

-- Called only by the explicit setup button after displaying the overwrite warning.
function UI.RunSetup(onComplete)
    if InCombatLockdown() then UI.Message(L["Bitte nach dem Kampf erneut versuchen."]); return end
    if waitingForActionBars then return end
    setupExtra = nil
    -- The setup builds the NoRushFlow layout ("NoRushFlow"): the only Retail layout.
    local spec = UI.Kompakt and UI.Kompakt.LayoutSpec and UI.Kompakt.LayoutSpec() or nil
    if not UI.EnableEditLayout(spec) then return end
    setupExtra = onComplete
    UI.CompleteEditLayoutSetup(function()
        if InCombatLockdown() then
            UI.Message(L["Bitte nach dem Kampf erneut versuchen."])
            return
        end
        local ok = pcall(function()
            local bar2, bar3, bar4, bar5, bar6, bar7, bar8 = GetActionBarToggles()
            local toggles = {bar2, bar3, bar4, bar5, bar6, bar7, bar8}
            for index = 1, 7 do
                local enabled = toggles[index]
                assert(UI.Public(enabled) and type(enabled) == "boolean")
            end
            if not (bar2 and bar3 and bar4) then
                -- Send all visibility flags together so the server receives one mask.
                SetActionBarToggles(true, true, true, bar5, bar6, bar7, bar8)
            end
        end)
        if not ok then UI.Message(L[actionBarFailure]); return end
        waitingForActionBars = true
        confirmActionBars(10)
    end)
end

SlashCmdList.NRFUI = function(message)
    local command = (message or ""):lower():match("^%s*(.-)%s*$")
    if InCombatLockdown() then UI.Message(L["Bitte nach dem Kampf erneut versuchen."]); return end
    if command == "layoutstatus" then
        UI.PrintEditLayoutStatus()
    elseif command == "kompakt" or command:match("^kompakt%s") then
        UI.Kompakt.Command(command:match("^kompakt%s*(.*)$"))
    elseif command == "presetstatus" then
        UI.PrintPresetStatus()
    elseif command == "blizzard" then
        UI.editLayoutPending = nil
        uiDB.enabled = false
        UI.Message(L["Neustart ohne UI-Eingriffe. Danach Blizzard-Bearbeitungsmodus normal öffnen; zurück mit /nrf setup."])
        ReloadUI()
    elseif command == "on" then
        UI.ShowWelcome(true)
    elseif command == "off" then
        UI.editLayoutPending = nil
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
    elseif command == "skyriding" then
        UI.ToggleSkyridingPreview()
    elseif command == "reset" then
        uiDB.positions = {}
        UI.ApplyLayout()
    else
        UI.Message(L["/nrf ui reset · groupframes off/on · raidtest 20 · raidtest off · blizzard · off · on · layoutstatus · presetstatus."])
        UI.Message("/nrf ui kompakt layout · status · font 10–20")
    end
end
end)
