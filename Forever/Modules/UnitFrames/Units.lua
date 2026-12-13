local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, _, config = ...
local uiDB = config.account.ui
local _, UI = ...
local Style = UI.Style
local Color = Style.Color
local frames = {}
local partyFrames = {}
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
local partyAlpha = {
    low = alphaCurve({{0, 1}, {.405, 0}}),
    warn = alphaCurve({{0, 0}, {.405, 1}, {.60, 0}}),
    high = alphaCurve({{0, 0}, {.60, 1}}),
}
local percentAlpha = {
    low = alphaCurve({{0, 1}, {.405, 0}}),
    warn = alphaCurve({{0, 0}, {.405, 1}, {.755, 0}}),
    high = alphaCurve({{0, 0}, {.755, 1}}),
}
local function setPercentFont(frame, size)
    Style.Font(frame.percent, size)
    if frame.percentWarn then Style.Font(frame.percentWarn, size) end
    if frame.percentLow then Style.Font(frame.percentLow, size) end
end
local function bar(parent, x, y, width, height)
    local status = CreateFrame("StatusBar", nil, parent)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    status:SetSize(width, height)
    status:SetMinMaxValues(0, 1)
    return status
end
function UI.StyleUnitSurface(frame, status, compact)
    if compact then
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints(frame)
        background:SetColorTexture(Color.background[1], Color.background[2], Color.background[3], .86)
        Style.Border(frame, frame.partyCell and {.75,.84,.83,.16} or nil)
    end
    UI.StyleStatusBar(status)
end

local function relation(unit)
    if unit == "player" or unit == "pet" then return Color.success, "" end
    if unit:match("^boss") then return Color.danger, "" end
    local attack = UnitCanAttack and UnitCanAttack("player", unit)
    if UI.Public(attack) and attack then return Color.danger, "" end
    local friend = UnitIsFriend and UnitIsFriend("player", unit)
    if UI.Public(friend) and friend then return Color.success, "+ " end
    return Color.muted, ""
end

local dark = {.22,.28,.31}
local function classColor(unit)
    if not UnitClass or not RAID_CLASS_COLORS then return end
    if unit == "pet" then unit = "player" end
    if unit ~= "player" and UnitIsPlayer then
        local player = UnitIsPlayer(unit)
        if not UI.Public(player) or not player then return end
    end
    local _, token = UnitClass(unit)
    if UI.Public(token) then return RAID_CLASS_COLORS[token] end
end

local function paint(bar, mode, base, class)
    local r,g,b = unpack(base)
    if class and mode ~= "flow" then r,g,b = class.r,class.g,class.b end
    if mode == "dark" then
        if not bar.flowAccent then
            local line = bar:CreateTexture(nil,"OVERLAY")
            line:SetPoint("TOPLEFT",bar,"TOPLEFT")
            line:SetPoint("TOPRIGHT",bar,"TOPRIGHT")
            line:SetHeight(1)
            bar.flowAccent = line
        end
        bar.flowAccent:SetColorTexture(r,g,b,.9)
        bar.flowAccent:Show()
        bar:SetStatusBarColor(unpack(dark))
    else
        if bar.flowAccent then bar.flowAccent:Hide() end
        bar:SetStatusBarColor(r,g,b)
    end
end

local function currentStyle()
    local key = uiDB.unitFrameStyle
    return (key == "class" or key == "dark") and key or "flow"
end

local function paintUnit(frame, base)
    local mode = base == Color.success and currentStyle() or "flow"
    paint(frame.health,mode,base,mode ~= "flow" and classColor(frame.unit))
end

local samples = {"WARRIOR","MAGE","ROGUE","PRIEST","DRUID"}
function UI.PaintSample(cell, index)
    local class = RAID_CLASS_COLORS and RAID_CLASS_COLORS[samples[(index-1)%5+1]]
    paint(cell.health,currentStyle(),Color.success,class)
end

local pickers = {}
function UI.SetUnitFrameStyle(key)
    if key ~= "flow" and key ~= "class" and key ~= "dark" then return end
    uiDB.unitFrameStyle = key
    for _,frame in ipairs(frames) do
        if UnitExists(frame.unit) then paintUnit(frame,frame.role and Color.success or relation(frame.unit)) end
    end
    for _,name in ipairs({"partyPreview","raidPreview"}) do
        if UI[name] then
            for i,cell in ipairs(UI[name].cells) do UI.PaintSample(cell,i) end
        end
    end
    for _,refresh in ipairs(pickers) do refresh() end
end

-- Setup and the options panel share one account setting and live previews.
function NRF.BuildForeverFramePicker(parent, style, width, centered)
    local function tr(de,en) return GetLocale()=="deDE" and de or NRF.Inline(de,en) end
    local picker = CreateFrame("Frame",nil,parent)
    picker.buttons = {}
    picker:SetSize(width,68)
    local title = style.Text(picker,"body")
    title:SetPoint(centered and "TOP" or "TOPLEFT",0,0)
    if centered then title:SetJustifyH("CENTER") end
    title:SetText(tr("Wie sollen deine Unitframes aussehen?","How should your unit frames look?"))
    local choices = {{"flow","Flow"},{"class",tr("Klassenfarben","Class colours")},{"dark","Dark Mode"}}
    local size = (width-12)/3
    local class = classColor("player") or {r=.41,g=.8,b=.94}
    local function refresh()
        for _,choice in ipairs(choices) do
            choice.mark:SetAlpha(choice[1]==currentStyle() and 1 or 0)
        end
    end
    for i,choice in ipairs(choices) do
        local key = choice[1]
        local button = style.Button(CreateFrame("Button",nil,picker,"UIPanelButtonTemplate"))
        picker.buttons[key] = button
        button:SetSize(size,26)
        button:SetPoint("TOPLEFT",(i-1)*(size+6),-21)
        button:SetText(choice[2])
        button:SetScript("OnClick",function() UI.SetUnitFrameStyle(key) end)
        local preview = CreateFrame("StatusBar",nil,picker)
        preview:SetSize(size-6,8)
        preview:SetPoint("TOP",button,"BOTTOM",0,-2)
        UI.StyleStatusBar(preview)
        preview:SetMinMaxValues(0,100)
        preview:SetValue(82)
        paint(preview,key,Color.success,class)
        local mark = picker:CreateTexture(nil,"OVERLAY")
        mark:SetPoint("TOP",preview,"BOTTOM",0,-3)
        mark:SetSize(24,2)
        mark:SetColorTexture(unpack(Color.gold))
        choice.mark = mark
    end
    pickers[#pickers+1] = refresh
    refresh()
    return picker
end

local function updateIdentity(frame)
    local unit = frame.unit
    frame.name:SetText(UnitName(unit))
    if frame.role then
        local role = UnitGroupRolesAssigned(unit)
        local marker = UI.Public(role) and (role == "TANK" and "T" or role == "HEALER" and "+")
        frame.role:SetText(marker or "")
        if frame.partyCell then frame.name:SetWidth(marker and 51 or 78) end
        paintUnit(frame,Color.success)
        return
    end
    local color, prefix = relation(unit)
    paintUnit(frame,color)
    if frame.level then
        local level = UnitLevel and UnitLevel(unit)
        if UI.Public(level) and type(level) == "number" then
            frame.level:SetText(prefix .. (level > 0 and tostring(level) or "??"))
        else
            frame.level:SetText(prefix)
        end
    end
end
-- The accent and the larger face use exactly the same native health values.
-- Only the preview supplies a fixed band. Live health stays in native widgets.
local function setHealth(frame, hpMax, hp, previewBand)
    frame.health:SetMinMaxValues(0, hpMax)
    frame.health:SetValue(hp)
    if not frame.partyTints then return end
    for key, tint in pairs(frame.partyTints) do
        tint:SetMinMaxValues(0, hpMax)
        tint:SetValue(hp)
        if previewBand then
            tint:SetAlpha(key == previewBand and 1 or 0)
        elseif partyAlpha[key] and UnitHealthPercent then
            tint:SetAlpha(UnitHealthPercent(frame.unit, true, partyAlpha[key]))
        else
            tint:SetAlpha(key == "high" and 1 or 0)
        end
    end
end

local function update(frame, event)
    local unit = frame.unit
    -- The targettarget alias can change between polls; always refresh it fully.
    if unit == "targettarget" then event = nil end
    -- Maximum/resource-type changes still refresh both bars (e.g. shapeshifts).
    local healthChanged = event ~= "UNIT_POWER_UPDATE"
    -- Health and power may be secret in Midnight: pass straight to native widgets.
    if healthChanged then
        local hpMax, hp = UnitHealthMax(unit), UnitHealth(unit)
        setHealth(frame, hpMax, hp)
    end
    if frame.power and event ~= "UNIT_HEALTH" then
        local maximum, current = UnitPowerMax(unit), UnitPower(unit)
        frame.power:SetMinMaxValues(0, maximum)
        frame.power:SetValue(current)
        local _, token = UnitPowerType(unit)
        local mana = UI.Public(token) and token == "MANA"
        local color = UI.Public(token) and not mana and token and PowerBarColor[token]
        if color then frame.power:SetStatusBarColor(color.r, color.g, color.b)
        else frame.power:SetStatusBarColor(unpack(Color.info)) end
        local empty = UI.Public(maximum) and maximum == 0
        frame.power:SetAlpha(empty and 0 or 1)
        if frame.powerText then
            frame.powerText:SetTextColor(unpack(mana and Color.info or Color.muted))
            if empty then
                frame.powerText:SetText("")
            elseif mana and unit == "player" and MANA then
                frame.powerText:SetFormattedText("%d / %d %s", current, maximum, MANA)
            else
                frame.powerText:SetFormattedText("%d / %d", current, maximum)
            end
        end
    end
    if event ~= "UNIT_HEALTH" and event ~= "UNIT_POWER_UPDATE" then updateIdentity(frame) end
    if healthChanged and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        -- Pass the value straight to the widget. Midnight renders protected
        -- numbers there; reading or formatting them ourselves is what is barred.
        local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
        local curves = frame.partyCell and partyAlpha or percentAlpha
        frame.percent:SetFormattedText(frame.partyCell and "%.0f %%" or "%.0f%%", percent)
        if frame.percentWarn and percentAlpha.warn then
            frame.percentWarn:SetFormattedText(frame.partyCell and "! %.0f %%" or frame.role and "! %.0f%%" or "%.0f%%", percent)
            frame.percentLow:SetFormattedText(frame.partyCell and "! %.0f %%" or (frame.role or unit == "player") and "! %.0f%%" or "%.0f%%", percent)
            frame.percentLow:SetAlpha(UnitHealthPercent(unit, true, curves.low))
            frame.percentWarn:SetAlpha(UnitHealthPercent(unit, true, curves.warn))
            frame.percent:SetAlpha(UnitHealthPercent(unit, true, curves.high))
        end
    end
end
-- Text stays above the fills and never anchors to a secret status bar.
local function textLayer(frame)
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.health:GetFrameLevel()+2)
    return overlay
end

-- The preview and secure party buttons use the same face and spacing.
function UI.PartyFace(frame, i, parent, sample)
    frame.partyCell = true
    frame:SetSize(84,56)
    frame:SetPoint("TOPLEFT",parent,"TOPLEFT",(i-1)*88,0)
    frame.health = bar(frame,1,-47,82,8)
    UI.StyleUnitSurface(frame,frame.health,true)
    frame.health:SetStatusBarColor(unpack(Color.success))
    frame.partyTints = {}
    for key, color in pairs({high=Color.success, warn=Color.gold, low=Color.danger}) do
        local tint = bar(frame,1,-1,82,46)
        tint:SetStatusBarTexture(Style.WHITE)
        tint:SetStatusBarColor(color[1],color[2],color[3],key == "high" and .22 or key == "warn" and .32 or .46)
        tint:SetAlpha(0)
        frame.partyTints[key] = tint
    end
    local overlay = textLayer(frame)
    frame.role = UI.Text(overlay,11,"TOPLEFT",nil,9,-7,Color.gold)
    frame.name = UI.Text(overlay,14,"TOP",nil,0,-5,Color.text)
    frame.name:SetWidth(51)
    frame.name:SetJustifyH("CENTER")
    frame.name:SetWordWrap(false)
    if sample then
        local band = sample <= 40 and "low" or sample < 60 and "warn" or "high"
        local color = band == "low" and Color.danger or band == "warn" and Color.gold or Color.text
        frame.percent = UI.Text(overlay,12,"CENTER",nil,0,-5,color)
        frame.percent:SetFormattedText(band == "high" and "%d %%" or "! %d %%",sample)
        setHealth(frame,100,sample,band)
    end
    return overlay
end

local function unitFrame(unit, width, height, compact, parent, partyIndex)
    local frame = CreateFrame("Button", "Foreverbuddyui_"..unit..(compact and "Group" or ""), parent, "SecureUnitButtonTemplate")
    frame.unit = unit
    frame:SetSize(width, height)
    frame:SetAttribute("unit", unit)
    frame:SetAttribute("type1", "target")
    frame:SetAttribute("type2", "togglemenu")
    frame:RegisterForClicks("AnyUp")
    local small = unit == "pet" or unit == "targettarget"
    local primary = unit == "player" or unit == "target"
    local overlay
    if partyIndex then
        overlay = UI.PartyFace(frame,partyIndex,parent)
    elseif compact then
        -- Preserve the full secure hit box and the bottom row for private debuffs.
        frame.health = bar(frame, 1, -30, width-2, 5)
        frame.power = bar(frame, 2, -(height-4), width-4, 2)
    else
        local life = small and 5 or primary and 12 or 9
        local power = small and 2 or 4
        frame.health = bar(frame, 0, life + power + 3 - height, width, life)
        frame.power = bar(frame, 0, power - height, width, power)
    end
    if not partyIndex then
        UI.StyleUnitSurface(frame, frame.health, compact)
        UI.StyleStatusBar(frame.power)
        overlay = textLayer(frame)
    end
    local row = small and 5 or primary and 11 or 9
    local percentPoint = compact and "CENTER" or "RIGHT"
    local percentY = partyIndex and -5 or compact and 8 or row
    local percentSize = partyIndex and 12 or compact and 9 or 19
    frame.percent = UI.Text(overlay, percentSize, percentPoint, nil, 0, percentY, Color.text)
    if percentAlpha.warn then
        frame.percentWarn = UI.Text(overlay, percentSize, percentPoint, nil, 0, percentY, Color.gold)
        frame.percentLow = UI.Text(overlay, percentSize, percentPoint, nil, 0, percentY, Color.danger)
    end
    if partyIndex then
        -- Reserve a separate strip below the click target for private auras.
        local strip = CreateFrame("Frame", nil, frame)
        strip.unit = unit
        strip:SetSize(84,22)
        strip:SetPoint("TOP",frame,"BOTTOM",0,-1)
        UI.CreateGroupDebuffs(strip)
        frame.auraStrip = strip
    elseif compact then
        frame.role = UI.Text(overlay, 9, "TOPLEFT", nil, 3, -3, Color.gold)
        frame.name = UI.Text(overlay, 10, "TOPLEFT", nil, 11, -3)
        frame.name:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", -3, -3)
        frame.name:SetJustifyH("CENTER")
        UI.CreateGroupDebuffs(frame)
    else
        -- Let the native text renderer fit long names between level and power.
        -- Never read a width that could depend on a protected resource value.
        frame.name = UI.Text(overlay, 19, "LEFT", nil, 0, row)
        frame.name:SetJustifyH("LEFT")
        if small then
            frame.name:SetPoint("RIGHT", overlay, "RIGHT", -39, row)
        else
            frame.level = UI.Text(overlay, primary and 14 or 12, "LEFT", nil, 0, row, Color.muted)
            frame.powerText = UI.Text(overlay, primary and 14 or 12, "RIGHT", nil, primary and -74 or -49, row, Color.info)
            frame.powerText:SetWordWrap(false)
            frame.name:ClearAllPoints()
            frame.name:SetPoint("LEFT", frame.level, "RIGHT", 6, 0)
            frame.name:SetPoint("RIGHT", frame.powerText, "LEFT", -8, 0)
        end
    end
    frame.name:SetWordWrap(false)
    frame:SetScript("OnEnter", function(self)
        UI.ShowUnitTooltip(self, compact)
    end)
    frame:SetScript("OnLeave", UI.HideUnitTooltip)
    frame:SetScript("OnEvent", update)
    for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_LEVEL", "UNIT_FACTION"}) do
        frame:RegisterUnitEvent(event, unit)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("GROUP_ROSTER_UPDATE")
    if unit == "target" or unit == "targettarget" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit == "pet" then frame:RegisterUnitEvent("UNIT_PET", "player") end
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
        Style.Border(icon, Style.Color.border, "OVERLAY")
        icon:EnableMouse(true)
        icon:SetScript("OnEnter", function(self)
            if not auraAccessAllowed() then UI.HideUnitTooltip(); return end
            UI.Foreign(GameTooltip, function(tooltip)
                tooltip:SetOwner(self, "ANCHOR_RIGHT")
                tooltip:SetUnitAura(unit, i, filter)
            end)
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
local function createGroupFrames()
    UI.group = CreateFrame("Frame", "ForeverbuddyuiGroup", UIParent, "SecureHandlerStateTemplate")
    UI.group:SetSize(436, 56)
    -- The secure driver controls the row, and each fixed slot follows its unit.
    -- Keep visibility independent of the layout work deferred during combat.
    RegisterStateDriver(UI.group, "visibility",
        "[petbattle][vehicleui][group:raid][@raid1,exists] hide; [group:party][@party1,exists] show; hide")
    local units = {"party1", "party2", "party3", "party4", "player"}
    for i, unit in ipairs(units) do
        local frame = unitFrame(unit, 84, 56, true, UI.group, i)
        frame:SetScript("OnShow", update)
        pcall(frame.RegisterEvent,frame,"PLAYER_ROLES_ASSIGNED")
        RegisterUnitWatch(frame)
        partyFrames[i] = frame
    end
    -- Own raid grid; debuffs are rendered by Blizzard's private containers,
    -- without per-member aura queries or addon refresh timers.
    UI.raidAnchor = CreateFrame("Frame", "ForeverbuddyuiRaid", UIParent)
    UI.raid = {}
    for i = 1, 40 do
        local unit = "raid"..i
        local frame = unitFrame(unit, 56, 58, true, UI.raidAnchor)
        RegisterStateDriver(frame, "visibility", "[petbattle] hide; [vehicleui] hide; [group:raid,@"..unit..",exists] show; hide")
        UI.raid[i] = frame
    end
end

function UI.CreateUnits()
    -- Stable anchor for the three action rows, independent of target visibility.
    UI.combatAnchor = CreateFrame("Frame", nil, UIParent)
    UI.combatAnchor:SetSize(264, 112)
    -- Secure group/raid buttons depend on this static layout frame, never on
    -- the cast bar whose visibility changes during combat.
    UI.playerCastAnchor = CreateFrame("Frame", nil, UIParent)
    UI.playerCastAnchor:SetSize(264, 18)
    UI.player = unitFrame("player", 300, 46, false, UIParent)
    UI.target = unitFrame("target", 300, 46, false, UIParent)
    UI.targettarget = unitFrame("targettarget", 148, 28, false, UIParent)
    Style.Font(UI.targettarget.name, 12)
    setPercentFont(UI.targettarget, 11)
    RegisterStateDriver(UI.targettarget, "visibility", "[petbattle] hide; [@targettarget,exists] show; hide")
    UI.focus = unitFrame("focus", 240, 38, false, UIParent)
    Style.Font(UI.focus.name, 15)
    setPercentFont(UI.focus, 14)
    RegisterStateDriver(UI.focus, "visibility", "[petbattle] hide; [@focus,exists] show; hide")
    addAuras(UI.focus, "focus", 10, 15, "HARMFUL", -3)
    UI.bossAnchor = CreateFrame("Frame", nil, UIParent)
    UI.bossAnchor:SetSize(240, (MAX_BOSS_FRAMES or 5)*88)
    UI.bosses = {}
    for i=1,MAX_BOSS_FRAMES or 5 do
        local unit = "boss"..i
        local boss = unitFrame(unit, 240, 38, false, UI.bossAnchor)
        Style.Font(boss.name, 15)
        setPercentFont(boss, 14)
        boss:SetPoint("TOPLEFT", UI.bossAnchor, "TOPLEFT", 0, -(i-1)*88)
        RegisterStateDriver(boss, "visibility", "[petbattle] hide; [@"..unit..",exists] show; hide")
        addAuras(boss, unit, 10, 15, "HARMFUL", -3)
        UI.bosses[i] = boss
    end
    UI.pet = unitFrame("pet", 148, 28, false, UIParent)
    Style.Font(UI.pet.name, 12)
    setPercentFont(UI.pet, 11)
    RegisterStateDriver(UI.pet, "visibility", "[petbattle] hide; [vehicleui] hide; [@pet,exists] show; hide")
    addAuras(UI.target, "target", 12, 15, "HELPFUL", -4, 8)
    addAuras(UI.target, "target", 12, 15, "HARMFUL", -22, 8)
    RegisterStateDriver(UI.player, "visibility", "[petbattle] hide; [vehicleui] hide; show")
    RegisterStateDriver(UI.target, "visibility", "[petbattle] hide; [@target,exists] show; hide")
    if uiDB.groupFrames ~= false then createGroupFrames() end
    for _, frame in ipairs(frames) do update(frame) end
end
function UI.RefreshGroupUnits(raid)
    for _, frame in ipairs(raid and UI.raid or partyFrames) do update(frame) end
end
function UI.PositionUnits()
    local h = UIParent:GetHeight()
    -- Align unit centres with the upper action row (38 above block centre).
    -- Each unit frame keeps a 20-point gap to the central action block.
    UI.Anchor(UI.combatAnchor, "combatOrigin", "BOTTOM", 0, h*.278-23)
    UI.Anchor(UI.player, "player", "RIGHT", -20, 38, UI.combatAnchor, "LEFT")
    UI.Anchor(UI.target, "target", "LEFT", 20, 38, UI.combatAnchor, "RIGHT")
    if UI.group then
        local custom = uiDB.positions.group or uiDB.positions.combatOrigin
        UI.partyScale = custom and 1 or math.max(.85, math.min(1.35, h/1080))
        UI.group:SetScale(UI.partyScale)
        if UI.partyPreview then UI.partyPreview:SetScale(UI.partyScale) end
        if custom then
            UI.Anchor(UI.group, "group", "TOP", 0, -38, UI.playerCastAnchor, "BOTTOM")
        else
            UI.Anchor(UI.group, "group", "TOP", 0, math.min(h*196/1080,h*.278-70)/UI.partyScale, UIParent, "BOTTOM")
        end
        UI.PositionRaid(true)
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
-- Reserve the complete 5 x 8 grid between the guide and chat, even while
-- solo. A raid formed in combat can then grow to forty without any relayout.
local gridWidth, gridHeight = 5*59-3, 8*60-2
function UI.RaidCell(index)
    return ((index-1)%5)*59, -math.floor((index-1)/5)*60
end
function UI.RaidLayout(count)
    local h, w = UIParent:GetHeight(), UIParent:GetWidth()
    local top = math.min(h*.30, math.max(216, h*.23))
    local left = math.max(12, math.min(36, math.floor(h/30)))
    local available = h - top - h*.20
    -- Leave room for the player's 300-wide frame beside the action grid.
    local width = math.max(gridWidth*.7, w/2 - 132 - 20 - 300 - left - 12)
    local preferred = 1
    if UI.Public(count) and type(count) == "number" then
        if count <= 10 then preferred = 1.5
        elseif count <= 20 then preferred = 1.5*math.sqrt(10/15) end
    end
    local scale = math.min(preferred, available/gridHeight, width/gridWidth)
    return scale, gridWidth*scale, gridHeight*scale, left, -top
end
function UI.PositionRaid(reanchor)
    if not UI.raid or InCombatLockdown() then return end
    if not UI.raidSlotsPlaced then
        for i, frame in ipairs(UI.raid) do
            local x, y = UI.RaidCell(i)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UI.raidAnchor, "TOPLEFT", x, y)
        end
        UI.raidSlotsPlaced = true
    end
    local scale, width, height, x, y = UI.RaidLayout(GetNumGroupMembers())
    if reanchor or UI.raidSlotScale ~= scale then
        UI.raidAnchor:SetSize(width, height)
        UI.Anchor(UI.raidAnchor, "raid", "TOPLEFT", x, y)
    end
    if UI.raidSlotScale ~= scale then
        for _, frame in ipairs(UI.raid) do frame:SetScale(scale) end
        UI.raidSlotScale = scale
    end
end
end)
