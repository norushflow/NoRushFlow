local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local Style = UI.Style
local Color = Style.Color
function UI.ClickFooterClock(_, mouse)
    if mouse ~= "LeftButton" and mouse ~= "RightButton" then return end
    pcall(function()
        if mouse == "LeftButton" then
            local native = GameTimeFrame
            if not UI.Public(native) then return end
            if native then
                local forbidden = native:IsForbidden()
                if not UI.Public(forbidden) or forbidden then return end
                local click = native:GetScript("OnClick")
                if type(click)=="function" then click(native, "LeftButton"); return end
            end
            if type(ToggleCalendar)=="function" then ToggleCalendar() end
            return
        end
        -- Direkt das Menü öffnen: der native Uhrklick quittiert ggf. nur einen Alarm.
        if not TimeManager_Toggle and C_AddOns and C_AddOns.LoadAddOn and not InCombatLockdown() then
            C_AddOns.LoadAddOn("Blizzard_TimeManager")
        end
        if type(TimeManager_Toggle)=="function" then TimeManager_Toggle() end
    end)
end
-- Blizzards EditMode-SetPoint merkt sich den relativen Rahmen als "Snap".
-- Unsere Anordnung ist kein EditMode-Snap: beim Ausblenden der Ziel-Leiste
-- bricht Blizzard sonst die Verankerung der geschützten Leiste (auch im Kampf),
-- sie bleibt ohne Punkt zurück und UpdateSystemAnchorInfo rechnet mit nil.
local function place(frame, point, relative, relativePoint, x, y)
    frame:ClearAllPoints()
    frame:SetPoint(point, relative, relativePoint, x, y)
    if type(frame.ClearFrameSnap) == "function" then frame:ClearFrameSnap() end
end
-- The running-search eye (QueueStatusButton) sits right of the FPS text instead of behind the portrait.
-- Blizzard re-anchors it whenever the micro menu updates, so it is put back after each of those.
local queueBusy
function UI.PlaceQueueEye()
    local button = _G.QueueStatusButton
    if not button or queueBusy or InCombatLockdown() then return end
    queueBusy = true
    UI.Foreign(button, function(eye)
        local fps = _G.FramerateFrame
        local anchor = fps and (fps.FramerateText or fps) or nil
        local menu = _G.MicroMenuContainer
        eye:SetFrameStrata("HIGH")
        if anchor and fps:IsShown() then
            place(eye, "LEFT", anchor, "RIGHT", 10, 0)
        elseif menu then
            place(eye, "LEFT", menu, "RIGHT", 8, 0)
        end
        if not UI.queueEyeHooked then
            UI.queueEyeHooked = true
            for _, method in ipairs({"UpdatePosition", "SetPoint"}) do
                if type(eye[method]) == "function" then
                    hooksecurefunc(eye, method, function() if UI.started then UI.PlaceQueueEye() end end)
                end
            end
        end
    end)
    queueBusy = nil
end
local function hideNative(frame, vehicle, raid)
    if InCombatLockdown() then return end
    UI.Foreign(frame, function(native)
        local host = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        host:SetAllPoints(UIParent)
        native:SetParent(host)
        RegisterStateDriver(host, "visibility", vehicle and "[vehicleui] show; hide" or raid and "[group:raid] show; hide" or "hide")
    end)
end
-- Das Schließen des Bearbeitungsmodus löst das Layout erneut aus. Ereignis-
-- gesteuert über OnHide statt mit einem dauerhaften 0,5-s-Ticker.
local watchedEditModeFrames = setmetatable({}, {__mode = "k"})
function UI.WatchEditMode()
    UI.Foreign(EditModeManagerFrame, function(frame)
        if watchedEditModeFrames[frame] then return end
        frame:HookScript("OnShow", function()
            if UI.started and UI.InstallSwingTimers then UI.InstallSwingTimers() end
        end)
        frame:HookScript("OnHide", function()
            if UI.started and not InCombatLockdown() then
                UI.ApplyLayout()
                if UI.RefreshMinimap then UI.RefreshMinimap() end
            end
        end)
        watchedEditModeFrames[frame] = true
    end)
end

-- The button, shortcut, highlight, cooldown and range feedback stay native.
-- A single inset and 1-unit outline replace the embossed slot artwork.
local styled = setmetatable({}, {__mode="k"})
local function quietArt(region)
    if region:IsObjectType("Texture") then region:SetAlpha(.04) end
end
local function styleSlot(button)
    local icon = button.icon or button.Icon
    if not icon then return end
    if not styled[button] then
        local bg = button:CreateTexture(nil, "BACKGROUND", nil, -7)
        bg:SetAllPoints()
        bg:SetColorTexture(.025, .055, .065, .42)
        Style.Border(button, {.39,.44,.42,.46}, "OVERLAY", -2)
        styled[button] = true
    end
    local normal = button:GetNormalTexture()
    if normal ~= icon then UI.Foreign(normal, quietArt) end
    if button.SlotArt ~= icon then UI.Foreign(button.SlotArt, quietArt) end
    if button.SlotBackground ~= icon then UI.Foreign(button.SlotBackground, quietArt) end
end

-- Edit Mode scales the 7-slot row independently of UIParent. Measure the
-- centered row so the 20-unit gaps on either side survive wider native slots.
local function rowWidth(first)
    local last = _G.ActionButton7
    if not last or last:IsForbidden() or not first:IsShown() or not last:IsShown() then return end
    local left, right = first:GetLeft(), last:GetRight()
    if not UI.Public(left) or not UI.Public(right) or not left or not right then return end
    left = left * first:GetEffectiveScale() / UIParent:GetEffectiveScale()
    right = right * last:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width = right-left
    if math.abs(left+right-UIParent:GetWidth()) <= 12 and width >= 264 and width <= 410 then
        return width
    end
end

function UI.StyleActionBars()
    if InCombatLockdown() then return end
    if UI.combatAnchor and not UI.cooldownFrames and not uiDB.positions.combatOrigin then
        local ok, width = UI.Foreign(_G.ActionButton1, rowWidth)
        UI.combatAnchor:SetWidth(ok and width or 264)
    end
    for _, prefix in ipairs({"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
        "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button",
        "MultiBar7Button", "PetActionButton", "StanceButton"}) do
        for index=1,12 do UI.Foreign(_G[prefix..index], styleSlot) end
    end
end

-- Keep goal buttons, counters, collapse state and tracker placement native.
-- Use only the header artwork for the quiet top-left edge.
local trackerRules = setmetatable({}, {__mode="k"})
local function trackerHeader(head)
    if head:IsProtected() then return end
    UI.Foreign(head.Text, function(text) text:SetTextColor(unpack(Color.gold)) end)
    UI.Foreign(head.Background, function(bg) bg:SetAlpha(.14) end)
    if not trackerRules[head] then
        local rule = Style.Divider(head, Color.border)
        rule:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 0)
        rule:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
        trackerRules[head] = rule
    end
end

local function styleEdges()
    UI.Foreign(_G.ObjectiveTrackerFrame, function(tracker)
        UI.Foreign(tracker.Header, trackerHeader)
        for _, module in pairs(tracker.modules or {}) do
            if type(module) == "table" then UI.Foreign(module.Header, trackerHeader) end
        end
    end)
    UI.Foreign(_G.MinimapCluster, function(cluster)
        UI.Foreign(cluster.ZoneTextButton, function(button)
            UI.Foreign(button.Text or _G.MinimapZoneText, function(zone)
                Style.Font(zone, 15, "OUTLINE", Color.text)
            end)
        end)
    end)
end

function UI.CreateLayout()
    UI.InstallTooltips()
    UI.footer = UI.Panel(UIParent,1,38)
    UI.footer:SetBackdropColor(unpack(Color.transparent))
    UI.footer:SetBackdropBorderColor(unpack(Color.transparent))
    UI.footer:SetPoint("BOTTOMLEFT")
    UI.footer:SetPoint("BOTTOMRIGHT")
    UI.footer:SetFrameStrata("BACKGROUND")
    UI.clockButton = CreateFrame("Button", nil, UI.footer)
    UI.clockButton:SetSize(72, 28)
    UI.clockButton:SetPoint("CENTER", UI.footer, "CENTER", 0, 0)
    UI.clockButton:SetFrameStrata("MEDIUM")
    UI.clockButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    UI.clockButton:SetScript("OnClick", UI.ClickFooterClock)
    UI.clockButton:SetHighlightTexture(Style.WHITE, "ADD")
    UI.clockButton:GetHighlightTexture():SetVertexColor(unpack(Color.highlight))
    UI.clock = UI.Text(UI.clockButton, 16, "CENTER", nil, 0, 0, Color.text)
    local lastMinute
    -- The minute is the smallest unit shown: check once per second but only
    -- rewrite the text when it actually changes, so the clock never lags.
    local function tickClock()
        local hour, minute = GetGameTime()
        if minute == lastMinute then return end
        lastMinute = minute
        UI.clock:SetFormattedText("%02d:%02d", hour, minute)
    end
    UI.timer = C_Timer.NewTicker(1, tickClock)
    tickClock()
    -- Class resources are drawn by our own widgets; native hierarchy stays intact.
    UI.playerCast = UI.CreateCastBar(UI.playerCastAnchor, "player", 296, 22)
    UI.playerCast:SetPoint("TOP", UI.playerCastAnchor, "TOP", 0, -6)
    UI.targetCast = UI.CreateCastBar(UI.target, "target", 260)
    UI.focusCast = UI.CreateCastBar(UI.focus, "focus", 220)
    for _, boss in ipairs(UI.bosses) do boss.cast = UI.CreateCastBar(boss, boss.unit, 220) end
    UI.CreateHolyPower()
    UI.CreateSoulShards()
    UI.CreateClassPower()
    hideNative(PaladinPowerBarFrame)
    hideNative(PlayerFrame, true)
    hideNative(TargetFrameToT)
    hideNative(TargetFrame)
    hideNative(FocusFrame)
    for i=1,#UI.bosses do hideNative(_G["Boss"..i.."TargetFrame"]) end
    hideNative(PetFrame)
    -- PartyFrame participates in Blizzard EditMode: keep its parent intact.
    -- Own group and raid grids replace the native ones. Keep the native
    -- hierarchy and secure show/hide callbacks untouched; suppress only
    -- rendering and mouse input, outside combat.
    UI.MaskNativeGroupFrames()
    UI.WatchEditMode()
end
function UI.ApplyLayout()
    if InCombatLockdown() then return end
    if UI.InstallSwingTimers then UI.InstallSwingTimers() end
    UI.StyleActionBars()
    styleEdges()
    UI.WatchEditMode()
    if not UI.nativeMaskPending then UI.MaskNativeGroupFrames() end
    UI.PositionUnits()
    if UI.ScheduleCooldowns then UI.ScheduleCooldowns() end
    UI.Foreign(FramerateFrame, function(frame)
        local placed = UI.Foreign(MicroMenuContainer, function(menu)
            place(frame, "LEFT", menu, "RIGHT", 8, 0)
        end)
        if not placed then place(frame, "TOPLEFT", UIParent, "TOPLEFT", 12, -12) end
    end)
    UI.PlaceQueueEye()
    place(UI.playerCastAnchor, "TOP", UI.combatAnchor, "BOTTOM", 0, -10)
    place(UI.targetCast, "BOTTOM", UI.target, "TOP", 0, 5)
    place(UI.focusCast, "TOP", UI.focus, "BOTTOM", 0, -24)
    for _, boss in ipairs(UI.bosses) do place(boss.cast, "TOP", boss, "BOTTOM", 0, -22) end
end

-- Blizzard restores castbar alpha on cast start and during its animations.
-- A permanently hidden secure parent keeps it invisible even after Show/SetAlpha,
-- without changing protected visibility from an addon callback during combat.
local nativeCastHosts = setmetatable({}, {__mode = "k"})
function UI.HideNativePlayerCastBars()
    if InCombatLockdown() then return end
    for _, name in ipairs({"PlayerCastingBarFrame", "CastingBarFrame"}) do
        UI.Foreign(_G[name], function(frame)
            local host = nativeCastHosts[frame]
            if not host then
                host = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
                host:SetAllPoints(UIParent)
                RegisterStateDriver(host, "visibility", "hide")
                nativeCastHosts[frame] = host
            end
            if frame:GetParent() ~= host then frame:SetParent(host) end
        end)
    end
end

function UI.MaskNativeGroupFrames()
    if InCombatLockdown() then return end
    UI.HideNativePlayerCastBars()
    local function mask(frame)
        -- Selection highlights and ready-check icons ignore parent alpha in
        -- Blizzard's template. Restore inheritance for every region and child.
        pcall(function()
            if frame:IsForbidden() then return end
            frame:SetIgnoreParentAlpha(false)
            frame:EnableMouse(false)
            for _, region in ipairs({frame:GetRegions()}) do
                pcall(function()
                    if not region:IsForbidden() then region:SetIgnoreParentAlpha(false) end
                end)
            end
            for _, child in ipairs({frame:GetChildren()}) do mask(child) end
        end)
    end
    local names = {"PlayerCastingBarFrame", "CastingBarFrame"}
    if uiDB.groupFrames ~= false then
        for _, name in ipairs({"PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer", "CompactRaidFrameManager"}) do
            names[#names + 1] = name
        end
    end
    for _, name in ipairs(names) do
        local frame = _G[name]
        if frame then
            pcall(function()
                if frame:IsForbidden() then return end
                frame:SetAlpha(0)
                mask(frame)
            end)
        end
    end
end

-- Roster changes can create native children even when raid membership stays
-- unchanged. Coalesce the pass and run after Blizzard's event handlers.
function UI.QueueNativeGroupMask()
    if UI.nativeMaskPending then return end
    UI.nativeMaskPending = true
    C_Timer.After(0, function()
        UI.nativeMaskPending = nil
        if UI.started then UI.MaskNativeGroupFrames() end
    end)
end
end)
