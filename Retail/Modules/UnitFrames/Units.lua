local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local addonName, UI = ...
local Style = UI.Style
local Color = Style.Color
local media = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\"
local unitFade = media .. "UnitFade.tga"
local unitInset = 8
local frames = {}

-- Use the central font preference while retaining label sizes and health colours.
function UI.UnitText(parent, size, point, x, y, r, g, b)
    local text = parent:CreateFontString(nil, "OVERLAY")
    Style.Font(text, size, "")
    text:SetShadowColor(0, 0, 0, .85)
    text:SetShadowOffset(1, -1)
    text:SetPoint(point, parent, point, x, y)
    text:SetTextColor(r or .92, g or .95, b or 1)
    return text
end

-- Percent colours by remaining health. Health percentages are secret in
-- Midnight, so comparing or formatting them in Lua is barred. Instead each of
-- the three overlapping labels gets a step-curve result as its alpha: the
-- native UnitHealthPercent curve evaluation does the thresholding, the addon
-- never reads the value. Boundaries sit at the display rounding edge so 40 %
-- stays red and 41 % turns yellow.
local function alphaCurve(points)
    if not C_CurveUtil or not C_CurveUtil.CreateCurve or not Enum or not Enum.LuaCurveType then return nil end
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    for _, point in ipairs(points) do curve:AddPoint(point[1], point[2]) end
    return curve
end
local percentAlpha = {
    low = alphaCurve({{0, 1}, {.405, 0}}),
    warn = alphaCurve({{0, 0}, {.405, 1}, {.755, 0}}),
    high = alphaCurve({{0, 0}, {.755, 1}}),
}
local function bar(parent, x, y, width, height)
    local status = CreateFrame("StatusBar", nil, parent)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    status:SetSize(width, height)
    status:SetMinMaxValues(0, 1)
    return status
end
function UI.CreateGroupMeters(frame, width, height)
    frame.health = bar(frame, 2, -2, width-4, height-7)
    frame.power = bar(frame, 2, -(height-4), width-4, 2)
    local groupEdge = media .. "GroupEdge.tga"
    UI.StyleFadedBar(frame.health, true, groupEdge)
    UI.StyleFadedBar(frame.power, true)
end
local function createIndividualMeters(frame, width, height)
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints(frame)
    background:SetTexture(unitFade)

    local meterHeight = height > 30 and 6 or 4
    local meterY = -(height - meterHeight - 4)
    local surface = bar(frame, 0, 0, width, -meterY - 1)
    local surfaceMask = UI.StyleFadedBar(surface)
    local surfaceTrack = surface:CreateTexture(nil, "BACKGROUND")
    surfaceTrack:SetAllPoints(surface)
    surfaceTrack:SetColorTexture(.36, .37, .39, .64)
    surfaceTrack:AddMaskTexture(surfaceMask)
    local gap = 6
    local meterWidth = width - 2 * unitInset - gap
    local powerWidth = math.floor(meterWidth / 4)
    local healthWidth = meterWidth - powerWidth
    frame.healthSurface = surface
    surface:SetStatusBarColor(.055, .06, .07, .9)
    frame.health = bar(frame, unitInset, meterY, healthWidth, meterHeight)
    frame.power = bar(frame, unitInset + healthWidth + gap, meterY, powerWidth, meterHeight)
    UI.StyleFadedBar(frame.health)
    UI.StyleFadedBar(frame.power, true)
end
local function update(frame, event)
    local unit = frame.unit
    -- The targettarget alias can change between polls; always refresh it fully.
    if unit == "targettarget" then event = nil end
    -- Maximum/resource-type changes still refresh both bars (e.g. shapeshifts).
    local healthChanged = event ~= "UNIT_POWER_UPDATE"
    -- Health and power may be secret in Midnight: pass straight to native widgets.
    if healthChanged then
        local maximum, health = UnitHealthMax(unit), UnitHealth(unit)
        frame.health:SetMinMaxValues(0, maximum)
        frame.health:SetValue(health)
        if frame.healthSurface then
            frame.healthSurface:SetMinMaxValues(0, maximum)
            frame.healthSurface:SetValue(health)
        end
    end
    if event ~= "UNIT_HEALTH" then
        frame.power:SetMinMaxValues(0, UnitPowerMax(unit))
        frame.power:SetValue(UnitPower(unit))
    end
    frame.name:SetText(UnitName(unit))
    if healthChanged and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        -- Pass the value straight to the widget. Midnight renders protected
        -- numbers there; reading or formatting them ourselves is what is barred.
        local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
        frame.percent:SetFormattedText("%.0f%%", percent)
        if frame.percentWarn and percentAlpha.warn then
            frame.percentWarn:SetFormattedText("%.0f%%", percent)
            frame.percentLow:SetFormattedText("%.0f%%", percent)
            frame.percentLow:SetAlpha(UnitHealthPercent(unit, true, percentAlpha.low))
            frame.percentWarn:SetAlpha(UnitHealthPercent(unit, true, percentAlpha.warn))
            frame.percent:SetAlpha(UnitHealthPercent(unit, true, percentAlpha.high))
        end
    end
    local _, class = UnitClass(unit)
    local color = UI.Public(class) and class and RAID_CLASS_COLORS[class]
    if unit == "pet" then
        frame.health:SetStatusBarColor(.04, .6, .08)
    elseif color then
        frame.health:SetStatusBarColor(color.r, color.g, color.b)
    elseif unit == "target" or unit == "focus" or unit:match("^boss") then
        frame.health:SetStatusBarColor(.68, .035, .09)
    else
        frame.health:SetStatusBarColor(.13, .57, .7)
    end
    local _, token = UnitPowerType(unit)
    local powerColor = UI.Public(token) and token and PowerBarColor[token]
    if powerColor then frame.power:SetStatusBarColor(powerColor.r, powerColor.g, powerColor.b)
    else frame.power:SetStatusBarColor(.15, .55, 1) end
    if frame.role then
        local role = UnitGroupRolesAssigned(unit)
        if UI.Public(role) then
            frame.role:SetText(role == "TANK" and "T" or role == "HEALER" and "+" or "")
        else frame.role:SetText("") end
    end
end
local function unitFrame(unit, width, height, compact, parent, nameSize, percentSize)
    local frame = CreateFrame("Button", "AzerothBuddyUI_"..unit..(compact and "Group" or ""), parent, "SecureUnitButtonTemplate")
    frame.unit = unit
    frame:SetSize(width, height)
    frame:SetAttribute("unit", unit)
    frame:SetAttribute("type1", "target")
    frame:SetAttribute("type2", "togglemenu")
    frame:RegisterForClicks("AnyUp")
    if compact then
        UI.CreateGroupMeters(frame, width, height)
    else
        createIndividualMeters(frame, width, height)
    end
    -- Text belongs to a separate overlay, never anchors to a secret status bar.
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.health:GetFrameLevel()+2)
    frame.name = UI.UnitText(overlay, nameSize, compact and "CENTER" or "LEFT", compact and 0 or unitInset, 4)
    frame.name:SetWidth(compact and width-6 or width-74)
    frame.name:SetWordWrap(false)
    frame.name:SetJustifyH(compact and "CENTER" or "LEFT")
    local point = compact and "BOTTOM" or "RIGHT"
    local x, y = compact and 0 or -8, compact and 8 or 4
    local percentColor = compact and {.2, 1, .05} or {.96, .91, .81}
    frame.percent = UI.UnitText(overlay, percentSize, point, x, y, unpack(percentColor))
    if percentAlpha.warn then
        frame.percentWarn = UI.UnitText(overlay, percentSize, point, x, y, 1, .82, .1)
        frame.percentLow = UI.UnitText(overlay, percentSize, point, x, y, .92, .12, .09)
    end
    if compact then
        frame.role = UI.UnitText(overlay, 11, "TOPLEFT", 3, 5)
        if UI.CreateGroupDebuffs(frame) then
            -- Keep names/percentages above the native bottom-row debuffs.
            frame.name:ClearAllPoints()
            frame.name:SetPoint("CENTER", overlay, "CENTER", 0, 6)
            for _, text in ipairs({frame.percent, frame.percentWarn, frame.percentLow}) do
                text:ClearAllPoints()
                text:SetPoint("BOTTOM", overlay, "BOTTOM", 0, 17)
            end
        end
    end
    frame:SetScript("OnEnter", function(self)
        UI.ShowUnitTooltip(self, compact)
    end)
    frame:SetScript("OnLeave", UI.HideUnitTooltip)
    frame:SetScript("OnEvent", update)
    for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_CONNECTION"}) do
        frame:RegisterUnitEvent(event, unit)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("GROUP_ROSTER_UPDATE")
    if unit == "target" or unit == "targettarget" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then frame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    if unit == "targettarget" then
        frame:RegisterUnitEvent("UNIT_TARGET", "target")
        -- Ziel-des-Ziels ändert sich auch ohne PLAYER_TARGET_CHANGED. Statt
        -- eines dauerhaften OnUpdate läuft ein 0,2-s-Ticker nur bei sichtbarer
        -- Anzeige; Poll bleibt der testbare Einzelabruf.
        local poll
        local function stopPoll()
            if poll and poll.Cancel then pcall(poll.Cancel, poll) end
            poll = nil
        end
        local function syncPoll()
            if not frame:IsShown() then stopPoll(); return end
            if poll then return end
            poll = C_Timer.NewTicker(.2, function() update(frame) end)
        end
        frame.Poll = function() update(frame) end
        frame.SyncPoll = syncPoll
        frame:SetScript("OnShow", syncPoll)
        frame:SetScript("OnHide", stopPoll)
    end
    frames[#frames+1] = frame
    return frame
end
local function auraAccessAllowed()
    -- Check BEFORE calling the restricted API, not after receiving its result.
    -- On builds without the predicate, do not guess whether access is permitted.
    if InCombatLockdown() then return false end
    if not C_Secrets or not C_Secrets.ShouldAurasBeSecret then return false end
    local restricted = C_Secrets.ShouldAurasBeSecret()
    return UI.Public(restricted) and not restricted
end
local function addAuras(parent, unit, count, size, filter, offset, inset)
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return end
    -- These are unprotected children: aura visibility never controls the unit button.
    local host = CreateFrame("Frame", nil, parent)
    host:SetSize(count*(size+2), size)
    host:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", inset or 0, offset)
    local icons = {}
    for i=1,count do
        local icon = CreateFrame("Frame", nil, host)
        icon:SetSize(size, size)
        icon:SetPoint("LEFT", host, "LEFT", (i-1)*(size+2), 0)
        icon.image = icon:CreateTexture(nil, "ARTWORK")
        icon.image:SetAllPoints()
        icon.image:SetTexCoord(.07, .93, .07, .93)
        Style.Border(icon, Color.border, "OVERLAY")
        icon:EnableMouse(true)
        icon:SetScript("OnEnter", function(self)
            if not auraAccessAllowed() then UI.HideUnitTooltip(self); return end
            UI.ShowAuraTooltip(self, unit, i, filter)
        end)
        icon:SetScript("OnLeave", UI.HideUnitTooltip)
        icons[i] = icon
    end
    local function refresh()
        if not auraAccessAllowed() then
            for _, icon in ipairs(icons) do icon:Hide() end
            return
        end
        for i, icon in ipairs(icons) do
            local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
            if UI.Public(aura) and aura then
                icon.image:SetTexture(aura.icon)
                icon:Show()
            else
                icon:Hide()
            end
        end
    end
    host:RegisterUnitEvent("UNIT_AURA", unit)
    host:RegisterEvent("PLAYER_ENTERING_WORLD")
    host:RegisterEvent("PLAYER_REGEN_DISABLED")
    host:RegisterEvent("PLAYER_REGEN_ENABLED")
    host:RegisterEvent("ENCOUNTER_START")
    host:RegisterEvent("ENCOUNTER_END")
    -- Encounter-/Kampf-/PvP-Einschränkungen können sich ohne UNIT_AURA ändern.
    -- Statt eines dauerhaften OnUpdate löst jedes registrierte Ereignis genau
    -- einen kurzen Nachlauf aus, der sich danach selbst beendet.
    local followUp
    local function onAuraEvent()
        refresh()
        if followUp then return end
        followUp = true
        C_Timer.After(.5, function()
            followUp = nil
            refresh()
        end)
    end
    host.RefreshAuras = refresh
    host:RegisterEvent("GROUP_ROSTER_UPDATE")
    if unit == "target" then host:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then host:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then host:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    host:SetScript("OnEvent", onAuraEvent)
    refresh()
end
function UI.CreateUnits()
    -- Stable anchor for the three action rows, independent of target visibility.
    UI.combatAnchor = CreateFrame("Frame", nil, UIParent)
    UI.combatAnchor:SetSize(264, 112)
    -- Secure group/raid buttons depend on this static layout frame, never on
    -- the cast bar whose visibility changes during combat.
    UI.playerCastAnchor = CreateFrame("Frame", nil, UIParent)
    UI.playerCastAnchor:SetSize(264, 18)
    UI.player = unitFrame("player", 300, 46, false, UIParent, 20, 19)
    UI.target = unitFrame("target", 300, 46, false, UIParent, 20, 19)
    UI.targettarget = unitFrame("targettarget", 148, 28, false, UIParent, 12, 11)
    RegisterStateDriver(UI.targettarget, "visibility", "[petbattle] hide; [@targettarget,exists] show; hide")
    UI.focus = unitFrame("focus", 240, 38, false, UIParent, 15, 14)
    RegisterStateDriver(UI.focus, "visibility", "[petbattle] hide; [@focus,exists] show; hide")
    addAuras(UI.focus, "focus", 10, 15, "HARMFUL", -3)
    UI.bossAnchor = CreateFrame("Frame", nil, UIParent)
    UI.bossAnchor:SetSize(240, (MAX_BOSS_FRAMES or 5)*88)
    UI.bosses = {}
    for i=1,MAX_BOSS_FRAMES or 5 do
        local unit = "boss"..i
        local boss = unitFrame(unit, 240, 38, false, UI.bossAnchor, 15, 14)
        boss:SetPoint("TOPLEFT", UI.bossAnchor, "TOPLEFT", 0, -(i-1)*88)
        RegisterStateDriver(boss, "visibility", "[petbattle] hide; [@"..unit..",exists] show; hide")
        addAuras(boss, unit, 10, 15, "HARMFUL", -3)
        UI.bosses[i] = boss
    end
    UI.pet = unitFrame("pet", 148, 28, false, UIParent, 12, 11)
    RegisterStateDriver(UI.pet, "visibility", "[petbattle] hide; [vehicleui] hide; [@pet,exists] show; hide")
    addAuras(UI.target, "target", 12, 15, "HELPFUL", -4, unitInset)
    addAuras(UI.target, "target", 12, 15, "HARMFUL", -22)
    RegisterStateDriver(UI.player, "visibility", "[petbattle] hide; [vehicleui] hide; show")
    RegisterStateDriver(UI.target, "visibility", "[petbattle] hide; [@target,exists] show; hide")
    if uiDB.groupFrames ~= false then
        UI.group = CreateFrame("Frame", "AzerothBuddyUIGroup", UIParent)
        UI.group:SetSize(441, 90)
        local units = {"party1", "party2", "party3", "party4", "player"}
        for i, unit in ipairs(units) do
            local frame = unitFrame(unit, 56, 58, true, UI.group, 10, 11)
            frame:SetScale(1.5)
            frame:SetPoint("LEFT", UI.group, "LEFT", (i-1)*59, 0)
            RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid] hide; [group:party,@"..unit..",exists] show; hide")
        end
        -- Own raid grid; debuffs are rendered by Blizzard's private containers,
        -- without per-member aura queries or addon refresh timers.
        UI.raidAnchor = CreateFrame("Frame", "AzerothBuddyUIRaid", UIParent)
        -- Five slots per row, matching the group row, eight rows for 40 players.
        UI.raidAnchor:SetSize((5*59-3)*1.5, 3*60*1.5)
        UI.raid = {}
        for i = 1, 40 do
            local unit = "raid"..i
            local frame = unitFrame(unit, 56, 58, true, UI.raidAnchor, 10, 11)
            frame:SetScale(1.5)
            RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid,@"..unit..",exists] show; hide")
            UI.raid[i] = frame
        end
    end
    for _, frame in ipairs(frames) do update(frame) end
end
function UI.PositionUnits()
    local h = UIParent:GetHeight()
    -- Align unit centres with the upper action row (38 above block centre).
    -- Each unit frame keeps a 20-point gap to the central action block.
    UI.Anchor(UI.combatAnchor, "combatOrigin", "BOTTOM", 0, h*.278-23)
    UI.Anchor(UI.player, "player", "RIGHT", -20, 38, UI.combatAnchor, "LEFT")
    UI.Anchor(UI.target, "target", "LEFT", 20, 38, UI.combatAnchor, "RIGHT")
    if UI.group then
        UI.Anchor(UI.group, "group", "TOP", 0, -48, UI.combatAnchor, "BOTTOM")
        -- Raid starts at the group row and adds horizontal rows downwards.
        UI.raidAnchor:ClearAllPoints()
        UI.raidAnchor:SetPoint("TOP", UI.group, "TOP", 0, 0)
        UI.PositionRaid()
    end
    UI.targettarget:ClearAllPoints()
    UI.targettarget:SetPoint("BOTTOMRIGHT", UI.target, "TOPRIGHT", 0, 32)
    UI.Anchor(UI.bossAnchor, "bosses", "TOPRIGHT", -390, -410)
    if uiDB.positions.focus then
        UI.Anchor(UI.focus, "focus", "TOPRIGHT", -390, -314)
    else
        UI.focus:ClearAllPoints()
        UI.focus:SetPoint("BOTTOMLEFT", UI.bossAnchor, "TOPLEFT", 0, 58)
    end
    UI.pet:ClearAllPoints()
    UI.pet:SetPoint("BOTTOMLEFT", UI.player, "TOPLEFT", 0, 32)
end
-- Keep the confirmed large size up to ten and the confirmed 15-player size
-- above ten. Add columns rather than shrinking or exceeding three rows.
function UI.RaidLayout(count)
    if not UI.Public(count) or type(count) ~= "number" then return nil end
    count = math.max(1, math.min(40, math.floor(count)))
    local vertical = count >= 20
    local columns = math.max(5, math.ceil(count/3))
    local rows = math.ceil(count/columns)
    if vertical then
        rows = 3
        columns = math.ceil(count/rows)
    end
    local scale = count <= 10 and 1.5 or 1.5*math.sqrt(10/15)
    return scale, rows, count, columns, vertical
end
function UI.RaidCell(index, vertical, columns, rows)
    if vertical then return math.floor((index-1)/rows), (index-1)%rows end
    return (index-1)%columns, math.floor((index-1)/columns)
end
-- Echte Raid-Slots: feste Zellen je Raid-Index (fünf pro Reihe, eine Reihe je
-- Gruppe), unabhängig von der Gruppengröße. Gesicherte Rahmen lassen sich im
-- Kampf weder verschieben noch skalieren; so erscheint jedes neue Mitglied, das
-- der Sichtbarkeitstreiber einblendet, sofort an seinem festen Platz. Nur die
-- Skalierung folgt außerhalb des Kampfes der Gruppengröße.
function UI.RaidSlotScale(count)
    if not UI.Public(count) or type(count) ~= "number" then return nil end
    count = math.max(1, math.min(40, math.floor(count)))
    if count <= 10 then return 1.5 end
    if count <= 20 then return 1.5*math.sqrt(10/15) end
    if count <= 30 then return 1 end
    return .85
end
function UI.PositionRaid()
    if not UI.raid then return end
    if not UI.raidSlotsPlaced then
        if InCombatLockdown() then return end
        UI.raidSlotsPlaced = true
        for i, frame in ipairs(UI.raid) do
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UI.raidAnchor, "TOPLEFT", ((i-1)%5)*59, -math.floor((i-1)/5)*60)
        end
    end
    if InCombatLockdown() then return end
    local scale = UI.RaidSlotScale(GetNumGroupMembers())
    if not scale or UI.raidSlotScale == scale then return end
    UI.raidSlotScale = scale
    UI.raidAnchor:SetSize((5*59-3)*scale, 270)
    for _, frame in ipairs(UI.raid) do frame:SetScale(scale) end
end
end)
