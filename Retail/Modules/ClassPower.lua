local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local _, UI = ...
local Style = UI.Style
local defaultColor = {r=.2,g=.55,b=.9}
local bloodColor = {r=.8,g=.16,b=.24}
local unholyColor = {r=.35,g=.8,b=.25}
local frostColor = {r=.3,g=.7,b=1}
local comboColor = {r=1,g=.82,b=.1}
local staggerColor = {r=.35,g=.8,b=.3}

function UI.CreateClassPower()
    local _, class = UnitClass("player")
    if not UI.Public(class) or class == "PALADIN" or class == "WARLOCK" then return end
    local holder = CreateFrame("Frame", "AzerothBuddyUIClassPower", UI.player)
    holder:SetSize(148, 10)
    holder.segments = {}
    for i=1,10 do
        local segment = CreateFrame("StatusBar", nil, holder)
        UI.StyleFadedBar(segment, true)
        holder.segments[i] = segment
    end
    local function layout(count)
        if holder.count == count then return end
        local width = (148-(count-1)*2)/count
        for i, segment in ipairs(holder.segments) do
            if i <= count then
                segment:ClearAllPoints()
                segment:SetPoint("LEFT", holder, "LEFT", (i-1)*(width+2), 0)
                segment:SetSize(width, 8)
                segment:Show()
            else segment:Hide() end
        end
        holder.count = count
    end
    -- Die Leiste bleibt für alle Klassen am Spielerrahmen.
    holder:SetPoint("BOTTOMLEFT", UI.player, "TOPLEFT", Style.Spacing.gap, 5)
    -- Combopunkte zusätzlich als gelbe Punkte mittig am oberen Rand der Ziel-Namensplakette in der Spielwelt.
    local dots, step = nil, 15
    if class == "ROGUE" or class == "DRUID" then
        local circle = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
        local size = 10
        dots = CreateFrame("Frame", nil, UIParent)
        dots:SetSize(step*7, size)
        dots:SetFrameStrata("HIGH")
        dots.items = {}
        for i=1,7 do
            local dot = CreateFrame("StatusBar", nil, dots)
            dot:SetSize(size, size)
            dot:SetStatusBarTexture(Style.WHITE)
            dot:SetStatusBarColor(1, .82, .1)
            local mask = dot:CreateMaskTexture()
            mask:SetAllPoints(dot)
            mask:SetTexture(circle, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            dot:GetStatusBarTexture():AddMaskTexture(mask)
            -- Schwarzer Ring hinter dem Punkt, damit er sich vom Hintergrund abhebt.
            local ringMask = dot:CreateMaskTexture()
            ringMask:SetPoint("TOPLEFT", dot, "TOPLEFT", -2, 2)
            ringMask:SetPoint("BOTTOMRIGHT", dot, "BOTTOMRIGHT", 2, -2)
            ringMask:SetTexture(circle, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            local ring = dot:CreateTexture(nil, "BACKGROUND", nil, -1)
            ring:SetPoint("TOPLEFT", dot, "TOPLEFT", -2, 2)
            ring:SetPoint("BOTTOMRIGHT", dot, "BOTTOMRIGHT", 2, -2)
            ring:SetColorTexture(0, 0, 0, .95)
            ring:AddMaskTexture(ringMask)
            local track = dot:CreateTexture(nil, "BACKGROUND")
            track:SetAllPoints(dot)
            track:SetColorTexture(0, 0, 0, .75)
            track:AddMaskTexture(mask)
            dots.items[i] = dot
        end
        dots:Hide()
    end
    local function attachDots()
        -- Combo points are the player's own: keep them off friendly targets.
        local attack = UnitCanAttack and UnitCanAttack("player", "target")
        if UI.Public(attack) and attack == false then return false end
        local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
        local bar = ok and UI.Public(plate) and plate and not plate:IsForbidden() and plate.UnitFrame
        if not UI.Public(bar) or not bar or bar:IsForbidden() then return false end
        local anchor = UI.Public(bar.healthBar) and bar.healthBar or bar
        dots:ClearAllPoints()
        dots:SetPoint("CENTER", anchor, "TOP", 0, 0)
        return true
    end
    local function showDots(count, value)
        if not dots then return end
        if not count or not C_NamePlate or not attachDots() then dots:Hide(); return end
        local first = -(count-1)*step/2
        for i, dot in ipairs(dots.items) do
            if i <= count then
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", dots, "CENTER", first+(i-1)*step, 0)
                dot:SetMinMaxValues(i-1, i)
                dot:SetValue(value)
                dot:Show()
            else dot:Hide() end
        end
        dots:Show()
    end
    local syncPoll
    local function refresh()
        local spec = C_SpecializationInfo.GetSpecialization()
        if not UI.Public(spec) then spec = nil end
        local mainType, token = UnitPowerType("player")
        local kind, count, mode = nil, 1, "hidden"
        if class == "DEATHKNIGHT" then
            mode, count = "runes", 6
        elseif class == "ROGUE" or (class == "DRUID" and UI.Public(mainType) and mainType == Enum.PowerType.Energy) then
            kind, count, mode = Enum.PowerType.ComboPoints, 5, "points"
        elseif class == "MONK" and spec == 3 then
            kind, count, mode = Enum.PowerType.Chi, 5, "points"
        elseif class == "MONK" and spec == 1 then
            mode = "stagger"
        elseif class == "MAGE" and spec == 1 then
            kind, count, mode = Enum.PowerType.ArcaneCharges, 4, "points"
        elseif class == "EVOKER" then
            kind, count, mode = Enum.PowerType.Essence, 5, "points"
        end
        -- The active resource already has a bar inside the player frame.
        -- Only additional class resources belong above it; re-evaluate on
        -- form/spec changes so the same holder can disappear and return.
        if mode == "hidden" then
            holder.mode, holder.powerType = mode, nil
            holder:Hide()
            showDots()
            syncPoll()
            return
        end
        holder:Show()
        local color = UI.Public(token) and token and PowerBarColor[token] or defaultColor
        if kind then color = PowerBarColor[kind] or RAID_CLASS_COLORS[class] or color end
        if kind == Enum.PowerType.ComboPoints then color = comboColor end
        if mode == "runes" then
            color = spec==1 and bloodColor or spec==3 and unholyColor or frostColor
        elseif mode == "stagger" then color = staggerColor end
        if kind then
            local maximum = UnitPowerMax("player", kind)
            if UI.Public(maximum) and maximum and maximum > 0 then
                count = math.min(10, math.floor(maximum))
                holder.lastCounts = holder.lastCounts or {}
                holder.lastCounts[kind] = count
            elseif holder.lastCounts and holder.lastCounts[kind] then count = holder.lastCounts[kind] end
        end
        layout(count)
        -- Power events fire many times a second; recolour only when colour or count change.
        if holder.tint ~= color or holder.tintCount ~= count then
            for i=1,count do holder.segments[i]:SetStatusBarColor(color.r, color.g, color.b) end
            holder.tint, holder.tintCount = color, count
        end
        holder.mode, holder.powerType = mode, kind
        if mode == "runes" then
            for i=1,6 do
                local segment = holder.segments[i]
                local start, duration, ready = GetRuneCooldown(i)
                segment:SetMinMaxValues(0, 1)
                -- Rune timing is normally public. Never calculate with restricted values.
                if UI.Public(ready) and ready then segment:SetValue(1)
                elseif UI.Public(start) and UI.Public(duration) and start and duration and duration > 0 then
                    segment:SetValue(math.max(0, math.min(1, (GetTime()-start)/duration)))
                else segment:SetValue(0) end
            end
        elseif mode == "points" then
            local value = UnitPower("player", kind)
            -- Essence refill is optional: only combine genuinely public numbers.
            if class == "EVOKER" and UnitPartialPower and UI.Public(value) then
                local partial = UnitPartialPower("player", kind)
                if UI.Public(partial) and partial then value = value + partial/1000 end
            end
            for i=1,count do
                holder.segments[i]:SetMinMaxValues(i-1, i)
                holder.segments[i]:SetValue(value)
            end
            showDots(kind == Enum.PowerType.ComboPoints and count or nil, value)
        elseif mode == "stagger" then
            showDots()
            holder.segments[1]:SetMinMaxValues(0, UnitHealthMax("player"))
            holder.segments[1]:SetValue(UnitStagger("player"))
        end
        syncPoll()
    end
    for _, event in ipairs({"UNIT_POWER_FREQUENT", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_HEALTH"}) do
        holder:RegisterUnitEvent(event, "player")
    end
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "UPDATE_SHAPESHIFT_FORM", "TRAIT_CONFIG_UPDATED"}) do holder:RegisterEvent(event) end
    if class == "ROGUE" or class == "DRUID" or class == "MONK" then
        holder:RegisterEvent("PLAYER_TARGET_CHANGED")
        holder:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        holder:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
        holder:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    if class == "DEATHKNIGHT" then holder:RegisterEvent("RUNE_POWER_UPDATE") end
    holder:SetScript("OnEvent", refresh)
    -- Runen und Essenz ändern sich zeitabhängig. Statt eines dauerhaften
    -- OnUpdate läuft ein Ticker nur bei sichtbarer Anzeige und nur für die
    -- Klassen, die ihn tatsächlich brauchen (Todesritter, Rufer).
    local poll
    local function needsPoll()
        return holder:IsShown() and (holder.mode == "runes" or class == "EVOKER")
    end
    local function stopPoll()
        if poll and poll.Cancel then pcall(poll.Cancel, poll) end
        poll = nil
    end
    function syncPoll()
        if not needsPoll() then stopPoll(); return end
        if poll then return end
        poll = C_Timer.NewTicker(.1, function()
            if not needsPoll() then stopPoll(); return end
            refresh()
        end)
    end
    -- Testbarer Vertrag: ein Abruf entspricht genau einem Tickerlauf.
    holder.Poll = refresh
    holder.SyncPoll = syncPoll
    holder:SetScript("OnShow", syncPoll)
    holder:SetScript("OnHide", stopPoll)
    UI.classPower = holder
    refresh()
end
end)
