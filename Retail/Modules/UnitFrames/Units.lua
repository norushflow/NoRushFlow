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
-- Aurora Kompakt (optional preset): flat bars, Fira text, smaller frames. Off = every branch below is skipped.
local K = UI.Kompakt
local kompakt = K and K.active

-- Use the central font preference while retaining label sizes and health colours.
function UI.UnitText(parent, size, point, x, y, r, g, b)
    local text = parent:CreateFontString(nil, "OVERLAY")
    if kompakt then K.Font(text, size, "") else Style.Font(text, size, "") end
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
    -- Kompakt group cards: the percentage only appears below full health.
    damaged = alphaCurve({{0, 1}, {.995, 0}}),
}
local function bar(parent, x, y, width, height)
    local status = CreateFrame("StatusBar", nil, parent)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    status:SetSize(width, height)
    status:SetMinMaxValues(0, 1)
    return status
end
-- Kompakt group card: a quiet dark card with a thin rim. The health bar is the slim strip along the top
-- edge, a thin power line sits at the bottom; Blizzard's own debuff icons (private auras) use the strip
-- above it. Name on the first row, the percentage only while the unit is damaged.
local function createKompaktGroupMeters(frame, width, height)
    local pal = K.pal
    local plate = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    plate:SetAllPoints(frame)
    plate:SetColorTexture(unpack(pal.plate))
    -- No frame line: the plate alone separates the card (the gold rim of the palette is not for cards).
    -- The card body is a second health bar: it fills from the left in a neutral dark grey (the class colour
    -- only wears the thin strip on top), against the darker plate.
    frame.bodyFill = bar(frame, 1, -6, width-2, height-9)
    frame.bodyFill:SetStatusBarTexture(Style.WHITE)
    frame.bodyFill:SetStatusBarColor(unpack(K.pal.bodyFill))
    frame.health = bar(frame, 1, -1, width-2, 5)
    frame.power = bar(frame, 1, -(height-3), width-2, 2)
    frame.health.trackColor, frame.power.trackColor = {.30, .32, .33, .92}, pal.track
    for _, status in ipairs({frame.health, frame.power}) do
        status:SetStatusBarTexture(Style.WHITE)
        local track = status:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(status)
        track:SetColorTexture(unpack(status.trackColor))
    end
end
function UI.CreateGroupMeters(frame, width, height)
    if kompakt then return createKompaktGroupMeters(frame, width, height) end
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
-- Kompakt, single units: text row on top (level, name, percent) and a flat slim bar below it, without a
-- frame, plate or edge mask. Under the bar a thin power line.
local function createKompaktMeters(frame, width, height)
    local pal = K.pal
    local Model = NRF.KompaktModel
    local healthHeight, powerHeight = Model.BAR_HEIGHT, Model.POWER_HEIGHT
    local top = -(height - healthHeight - 1 - powerHeight)
    frame.health = bar(frame, 0, top, width, healthHeight)
    frame.power = bar(frame, 0, top - healthHeight - 1, width, powerHeight)
    for _, status in ipairs({frame.health, frame.power}) do
        status:SetStatusBarTexture(Style.WHITE)
        local track = status:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints(status)
        track:SetColorTexture(unpack(pal.track))
    end
    frame.kompaktFlat = true
end
local function levelText(frame, unit)
    local level = UnitLevel(unit)
    if not UI.Public(level) or type(level) ~= "number" then frame.level:SetText(""); return end
    frame.level:SetText(level > 0 and tostring(level) or "??")
end
-- Bar colour of a single unit in Kompakt: your own class colour (mint without one), mint for friendly
-- units, class colour for other players, red for attackable units, green for the pet.
local function kompaktColor(unit, color)
    local pal = K.pal
    if unit == "pet" then return pal.pet[1], pal.pet[2], pal.pet[3] end
    if unit == "player" then
        if color then return color.r, color.g, color.b end
        return pal.accent[1], pal.accent[2], pal.accent[3]
    end
    if color then return color.r, color.g, color.b end
    local attack = UnitCanAttack and UnitCanAttack("player", unit)
    local hostile = (UI.Public(attack) and attack) or (not UI.Public(attack) and (unit == "target" or unit == "focus"))
        or unit:match("^boss") ~= nil
    local pick = hostile and pal.hostile or pal.accent
    return pick[1], pick[2], pick[3]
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
        if frame.bodyFill then
            frame.bodyFill:SetMinMaxValues(0, maximum)
            frame.bodyFill:SetValue(health)
        end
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
    if frame.level then levelText(frame, unit) end
    if healthChanged and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        -- Pass the value straight to the widget. Midnight renders protected
        -- numbers there; reading or formatting them ourselves is what is barred.
        local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
        frame.percent:SetFormattedText("%.0f%%", percent)
        if frame.percentDamaged then frame.percent:SetAlpha(UnitHealthPercent(unit, true, frame.percentDamaged)) end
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
    if frame.kompaktFlat then
        local r, g, b = kompaktColor(unit, color)
        frame.health:SetStatusBarColor(r, g, b)
        -- The level wears the colour of the bar (mint for you, red for enemies, class colour for players).
        if frame.level then frame.level:SetTextColor(r, g, b) end
        if unit == "player" then frame.name:SetTextColor(r, g, b) end
    elseif unit == "pet" then
        frame.health:SetStatusBarColor(.04, .6, .08)
    elseif color then
        frame.health:SetStatusBarColor(color.r, color.g, color.b)
    elseif frame.bodyFill then
        -- Kompakt card without a readable class: mint strip.
        frame.health:SetStatusBarColor(K.pal.accent[1], K.pal.accent[2], K.pal.accent[3])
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
    elseif kompakt then
        createKompaktMeters(frame, width, height)
    else
        createIndividualMeters(frame, width, height)
    end
    -- Text belongs to a separate overlay, never anchors to a secret status bar.
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.health:GetFrameLevel()+2)
    if kompakt then
        nameSize = compact and K.Size("group") or nameSize
        percentSize = compact and K.Size("group") or percentSize
    end
    if kompakt and compact then
        -- Card: role mark and name left on the top row, percentage right.
        frame.role = UI.UnitText(overlay, K.Size("group"), "TOPLEFT", 4, -9, unpack(K.pal.muted))
        frame.name = UI.UnitText(overlay, nameSize, "TOPLEFT", 4, -9, unpack(K.pal.ink))
        -- Fixed row height for both texts: an empty role text (damage dealers) has no height of its own, and the
        -- name, anchored to the middle of it, would sit higher (into the class colour strip) than behind "T" or "+".
        local row = math.ceil(K.Size("group") * 1.3)
        for _, text in ipairs({frame.role, frame.name}) do
            text:SetHeight(row)
            text:SetJustifyV("MIDDLE")
        end
        frame.name:ClearAllPoints()
        frame.name:SetPoint("LEFT", frame.role, "RIGHT", 1, 0)
        frame.name:SetPoint("RIGHT", overlay, "RIGHT", -3, 0)
    elseif kompakt then
        -- Level and name share the left of the text row, the percentage sits right.
        frame.level = UI.UnitText(overlay, K.Size("level"), "TOPLEFT", 0, -1, unpack(K.pal.muted))
        frame.name = UI.UnitText(overlay, nameSize, "TOPLEFT", 0, -1, unpack(K.pal.ink))
        frame.name:ClearAllPoints()
        frame.name:SetPoint("LEFT", frame.level, "RIGHT", 5, 0)
        frame.name:SetWidth(width - 62)
    else
        frame.name = UI.UnitText(overlay, nameSize, compact and "CENTER" or "LEFT", compact and 0 or unitInset, 4)
        frame.name:SetWidth(compact and width-6 or width-74)
    end
    frame.name:SetWordWrap(false)
    frame.name:SetJustifyH((compact and not kompakt) and "CENTER" or "LEFT")
    local point = compact and "BOTTOM" or "RIGHT"
    local x, y = compact and 0 or -8, compact and 8 or 4
    if kompakt then
        if compact then point, x, y = "BOTTOMRIGHT", -3, 6 else point, x, y = "TOPRIGHT", 0, -1 end
    end
    local percentColor = compact and {.2, 1, .05} or {.96, .91, .81}
    if kompakt then percentColor = compact and {.86, .93, .88} or K.pal.ink end
    frame.percent = UI.UnitText(overlay, percentSize, point, x, y, unpack(percentColor))
    if kompakt and compact then
        -- Plain text, visible only while damaged (the curve result is the alpha, the value is never read).
        frame.percentDamaged = percentAlpha.damaged
    elseif percentAlpha.warn then
        frame.percentWarn = UI.UnitText(overlay, percentSize, point, x, y, 1, .82, .1)
        frame.percentLow = UI.UnitText(overlay, percentSize, point, x, y, .92, .12, .09)
    end
    if compact then
        if not kompakt then frame.role = UI.UnitText(overlay, 11, "TOPLEFT", 3, 5) end
        if UI.CreateGroupDebuffs(frame) and not kompakt then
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
        if kompakt then
            Style.Border(icon, filter == "HARMFUL" and K.pal.rimHarm or K.pal.rim, "OVERLAY")
        else
            Style.Border(icon, Color.border, "OVERLAY")
        end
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
-- Size and spacing of one group or raid cell at scale 1 (RaidTest draws the same cells).
if kompakt then
    local Model = NRF.KompaktModel
    UI.GroupCell = {width = Model.CARD_WIDTH, height = Model.CARD_HEIGHT, scale = 1,
        stepX = Model.CARD_WIDTH + Model.CARD_GAP, stepY = Model.CARD_HEIGHT + Model.CARD_GAP}
else
    UI.GroupCell = {width = 56, height = 58, scale = 1.5, stepX = 59, stepY = 60}
end
function UI.CreateUnits()
    -- Stable anchor for the three action rows, independent of target visibility.
    UI.combatAnchor = CreateFrame("Frame", nil, UIParent)
    UI.combatAnchor:SetSize(264, 112)
    -- Secure group/raid buttons depend on this static layout frame, never on
    -- the cast bar whose visibility changes during combat.
    UI.playerCastAnchor = CreateFrame("Frame", nil, UIParent)
    UI.playerCastAnchor:SetSize(264, 18)
    -- Kompakt: 300 wide player/target (text row + slim bar, height follows the font), 240 focus/boss,
    -- 150 pet/target of target.
    local bigW, bigH, bigName, bigValue = 300, 46, 20, 19
    local midW, midH, midName, midValue = 240, 38, 15, 14
    local smallW, smallH, smallName, smallValue = 148, 28, 12, 11
    local auraSize, harmfulRow = 15, -22
    if kompakt then
        local Model = NRF.KompaktModel
        -- 12 % of the screen width (the reference: player 34-46 %, target 54-66 %).
        bigW = math.max(260, math.min(360, math.floor(UIParent:GetWidth() * .12 + .5)))
        bigName, bigValue = K.Size("name"), K.Size("value")
        midW, midName, midValue = 240, K.Size("name") - 2, K.Size("value") - 2
        smallW, smallName, smallValue = 150, K.Size("small"), K.Size("small")
        bigH, midH, smallH = Model.UnitHeight(bigName), Model.UnitHeight(midName), Model.UnitHeight(smallName)
        auraSize, harmfulRow = 16, -24
    end
    UI.player = unitFrame("player", bigW, bigH, false, UIParent, bigName, bigValue)
    UI.target = unitFrame("target", bigW, bigH, false, UIParent, bigName, bigValue)
    UI.targettarget = unitFrame("targettarget", smallW, smallH, false, UIParent, smallName, smallValue)
    RegisterStateDriver(UI.targettarget, "visibility", "[petbattle] hide; [@targettarget,exists] show; hide")
    UI.focus = unitFrame("focus", midW, midH, false, UIParent, midName, midValue)
    RegisterStateDriver(UI.focus, "visibility", "[petbattle] hide; [@focus,exists] show; hide")
    addAuras(UI.focus, "focus", 10, auraSize, "HARMFUL", -3)
    UI.bossAnchor = CreateFrame("Frame", nil, UIParent)
    UI.bossAnchor:SetSize(midW, (MAX_BOSS_FRAMES or 5)*88)
    UI.bosses = {}
    for i=1,MAX_BOSS_FRAMES or 5 do
        local unit = "boss"..i
        local boss = unitFrame(unit, midW, midH, false, UI.bossAnchor, midName, midValue)
        boss:SetPoint("TOPLEFT", UI.bossAnchor, "TOPLEFT", 0, -(i-1)*88)
        RegisterStateDriver(boss, "visibility", "[petbattle] hide; [@"..unit..",exists] show; hide")
        addAuras(boss, unit, 10, auraSize, "HARMFUL", -3)
        UI.bosses[i] = boss
    end
    UI.pet = unitFrame("pet", smallW, smallH, false, UIParent, smallName, smallValue)
    RegisterStateDriver(UI.pet, "visibility", "[petbattle] hide; [vehicleui] hide; [@pet,exists] show; hide")
    addAuras(UI.target, "target", 12, auraSize, "HELPFUL", -4, kompakt and 0 or unitInset)
    addAuras(UI.target, "target", 12, auraSize, "HARMFUL", harmfulRow)
    RegisterStateDriver(UI.player, "visibility", "[petbattle] hide; [vehicleui] hide; show")
    RegisterStateDriver(UI.target, "visibility", "[petbattle] hide; [@target,exists] show; hide")
    if uiDB.groupFrames ~= false then
        UI.group = CreateFrame("Frame", "AzerothBuddyUIGroup", UIParent)
        local cell = UI.GroupCell
        UI.group:SetSize(kompakt and cell.width or 441, kompakt and 5*cell.stepY - 3 or 90)
        local units = {"party1", "party2", "party3", "party4", "player"}
        for i, unit in ipairs(units) do
            local frame = unitFrame(unit, cell.width, cell.height, true, UI.group, 10, 11)
            frame:SetScale(cell.scale)
            if kompakt then
                -- One column of five, the player's own card at the bottom.
                frame:SetPoint("TOPLEFT", UI.group, "TOPLEFT", 0, -(i-1)*cell.stepY)
            else
                frame:SetPoint("LEFT", UI.group, "LEFT", (i-1)*59, 0)
            end
            RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid] hide; [group:party,@"..unit..",exists] show; hide")
        end
        -- Own raid grid; debuffs are rendered by Blizzard's private containers,
        -- without per-member aura queries or addon refresh timers.
        UI.raidAnchor = CreateFrame("Frame", "AzerothBuddyUIRaid", UIParent)
        -- Five slots per row, matching the group row, eight rows for 40 players.
        UI.raidAnchor:SetSize((5*cell.stepX-3)*cell.scale, 3*cell.stepY*cell.scale)
        UI.raid = {}
        for i = 1, 40 do
            local unit = "raid"..i
            local frame = unitFrame(unit, cell.width, cell.height, true, UI.raidAnchor, 10, 11)
            frame:SetScale(cell.scale)
            RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid,@"..unit..",exists] show; hide")
            UI.raid[i] = frame
        end
    end
    for _, frame in ipairs(frames) do update(frame) end
end
-- Left edge of the boss timeline (screen units from the left), measured from the real frame (the game sizes it from
-- its view and settings) when it is anchored and big enough; nil when it cannot be measured.
function UI.BossStripEdge()
    local scaleOf = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
    local timeline = _G.EncounterTimeline
    if type(timeline) ~= "table" or type(scaleOf) ~= "number" or scaleOf <= 0 then return end
    for _, frame in ipairs({timeline, timeline.TrackView, timeline.TimerView}) do
        local ok, left, right, scale = pcall(function()
            if type(frame) ~= "table" or frame:IsForbidden() then return end
            return frame:GetLeft(), frame:GetRight(), frame:GetEffectiveScale()
        end)
        if ok and UI.Public(left) and UI.Public(right) and type(left) == "number" and type(right) == "number"
            and type(scale) == "number" and (right - left) * scale / scaleOf > 20 then
            return left * scale / scaleOf
        end
    end
end
-- Extra units the group column moves left (0 when it is clear of the strip). UI.bossStrip keeps what was used.
function UI.BossStripShift(screenWidth)
    local model = NRF.KompaktModel
    local width = UI.player and UI.player.GetWidth and UI.player:GetWidth() or 300
    local cell = UI.GroupCell
    -- Group right edge before any shift: the player's left edge, minus one column step, plus one card.
    local playerLeft = screenWidth / 2 - screenWidth * .04 - width
    local groupRight = playerLeft - cell.stepX + cell.width * cell.scale
    local edge = UI.BossStripEdge()
    local shift = edge and model.GroupShift(groupRight, edge) or model.BOSS_STRIP_FALLBACK
    UI.bossStrip = {edge = edge, measured = edge ~= nil, shift = shift}
    return shift
end
function UI.PositionUnits()
    local h = UIParent:GetHeight()
    -- Align unit centres with the upper action row (38 above block centre).
    -- Each unit frame keeps a 20-point gap to the central action block.
    if kompakt then
        -- Player left and target right of the screen centre (bottoms at 27.5 % of the height), the group
        -- cards stand in one column above the player bar and the raid grid hangs from the same corner.
        local w = UIParent:GetWidth()
        UI.Anchor(UI.combatAnchor, "combatOrigin", "BOTTOM", 0, h*.275)
        UI.Anchor(UI.player, "player", "BOTTOMRIGHT", -w*.04, 0, UI.combatAnchor, "BOTTOM")
        UI.Anchor(UI.target, "target", "BOTTOMLEFT", w*.04, 0, UI.combatAnchor, "BOTTOM")
        if UI.group then
            -- One column above the player bar: left edges aligned, the bottom card just above the pet row.
            -- One card column further left (the raid grid hangs from the same corner and grows left).
            -- The boss timeline strip (left of the player bar) must stay free: the column's right edge ends
            -- 8 units before the strip's left edge (measured when the frame is there, else the default place).
            local shift = UI.BossStripShift(w)
            -- Hand-set offset (/nrf ui kompakt gruppe): x positive = right, y positive = up; raid hangs from the same anchor.
            local offsetX, offsetY = NRF.KompaktModel.GroupOffset(uiDB)
            UI.Anchor(UI.group, "group", "BOTTOMLEFT", -UI.GroupCell.stepX - shift + offsetX, 66 + offsetY, UI.player, "TOPLEFT")
            UI.raidAnchor:ClearAllPoints()
            UI.raidAnchor:SetPoint("TOPRIGHT", UI.group, "TOPRIGHT", 0, 0)
            UI.PositionRaid()
        end
    else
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
    local base = UI.GroupCell.scale
    local scale = count <= 10 and base or base*math.sqrt(10/15)
    if kompakt then
        -- Five cards per column, more columns grow to the left.
        return 1, math.min(5, count), count, math.ceil(count/5), true
    end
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
    if kompakt then return 1 end -- five per column, eight columns still fit left of the player bar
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
            if kompakt then
                -- Column = five slots (one raid group), columns grow left from the right edge.
                frame:SetPoint("TOPRIGHT", UI.raidAnchor, "TOPRIGHT", -math.floor((i-1)/5)*UI.GroupCell.stepX,
                    -((i-1)%5)*UI.GroupCell.stepY)
            else
                frame:SetPoint("TOPLEFT", UI.raidAnchor, "TOPLEFT", ((i-1)%5)*UI.GroupCell.stepX, -math.floor((i-1)/5)*UI.GroupCell.stepY)
            end
        end
    end
    if InCombatLockdown() then return end
    local scale = UI.RaidSlotScale(GetNumGroupMembers())
    if not scale or UI.raidSlotScale == scale then return end
    UI.raidSlotScale = scale
    if kompakt then
        UI.raidAnchor:SetSize(UI.GroupCell.width, 5*UI.GroupCell.stepY-3)
    else
        UI.raidAnchor:SetSize((5*UI.GroupCell.stepX-3)*scale, 270)
    end
    for _, frame in ipairs(UI.raid) do frame:SetScale(scale) end
end
end)
