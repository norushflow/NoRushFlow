local _, NRF = ...
NRF.Register("Retail", "UI", function(...)
local addonName, UI, config = ...
local Style = UI.Style
local castFade = "Interface\\AddOns\\NoRushFlow\\Retail\\Media\\UnitFade.tga"
-- Aurora look like the HUD and XP bar: sunken well, rim, mint cast, light-blue channel, amber empowered.
-- The palette tables follow the chosen variant; the old grey look stays when the skin is off.
local skinOn = not (config and config.account and config.account.ui and config.account.ui.blizzardSkin == false)
local P = NRF.AuroraMenu and NRF.AuroraMenu(Style).Palette
local function tone(key, fallback)
    local color = skinOn and P and P[key]
    return color or fallback
end
local function colors()
    return tone("mint", Style.Color.bronze), tone("info", Style.Color.bronze), tone("amber", Style.Color.bronze)
end
-- Do not instantiate Blizzard's CastingBarMixin in addon execution: it branches
-- on restricted interruptibility/timestamps. Native duration widgets handle time.
function UI.CreateCastBar(parent, unit, width)
    local frame
    if unit == "player" then
        frame = CreateFrame("Frame", nil, parent)
        frame:SetSize(width, 18)
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints(frame)
        background:SetTexture(castFade)
        local well = tone("sunken", nil)
        if well then background:SetVertexColor(well[1], well[2], well[3], 1) end
    else
        frame = UI.Panel(parent, width, 18)
        local well, rim = tone("sunken", nil), tone("rim", nil)
        if well then frame:SetBackdropColor(well[1], well[2], well[3], .94) end
        if rim then frame:SetBackdropBorderColor(rim[1], rim[2], rim[3], rim[4] or 1) end
    end
    frame.unit = unit
    frame.fill = CreateFrame("StatusBar", nil, frame)
    frame.fill:SetPoint("TOPLEFT", 1, -1)
    frame.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.fill:SetStatusBarTexture(Style.WHITE)
    local castColor, channelColor, empowerColor = colors()
    frame.fill:SetStatusBarColor(castColor[1], castColor[2], castColor[3], .95)
    if unit == "player" then
        local mask = frame.fill:CreateMaskTexture()
        mask:SetAllPoints(frame.fill)
        mask:SetTexture(castFade, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        frame.fill:GetStatusBarTexture():AddMaskTexture(mask)
    end
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.fill:GetFrameLevel()+1)
    if skinOn and P then
        -- A thin light edge on top and a spark at the end of the fill.
        local sheen = overlay:CreateTexture(nil, "OVERLAY")
        sheen:SetPoint("TOPLEFT", frame.fill, "TOPLEFT")
        sheen:SetPoint("TOPRIGHT", frame.fill, "TOPRIGHT")
        sheen:SetHeight(1)
        sheen:SetColorTexture(1, 1, 1, .12)
        if unit ~= "player" then -- the player bar fades out at its edges
            local spark = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
            spark:SetColorTexture(1, .98, .88, .85)
            spark:SetSize(2, 18)
            spark:SetPoint("CENTER", frame.fill:GetStatusBarTexture(), "RIGHT", 0, 0)
            frame.spark = spark
        end
    end
    frame.label = UI.Text(overlay, "small", "CENTER", nil, 0, 0, Style.Color.text, "OUTLINE")
    frame.label:SetWidth(width-10)
    frame.label:SetWordWrap(false)
    local function refresh()
        local name, _, _, _, _, _, _, _, _, castBarID = UnitCastingInfo(unit)
        local channel, empowered = false, false
        if not UI.Public(castBarID) then frame:Hide(); return end
        if not castBarID then
            local channelName, _, _, _, _, _, _, _, isEmpowered, _, channelID = UnitChannelInfo(unit)
            if not UI.Public(channelID) or not channelID then frame:Hide(); return end
            name, channel, empowered = channelName, true, UI.Public(isEmpowered) and isEmpowered
        end
        local duration
        if channel then duration = UnitChannelDuration(unit)
        else duration = UnitCastingDuration(unit) end
        -- A stopped cast can disappear between the info and duration calls.
        if UI.Public(duration) and duration == nil then frame:Hide(); return end
        -- A duration may itself be secret. Forward it without a boolean test.
        frame.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate,
            channel and not empowered and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime)
        local color = channel and (empowered and empowerColor or channelColor) or castColor
        frame.fill:SetStatusBarColor(color[1], color[2], color[3], .95)
        frame.label:SetText(name)
        frame:Show()
    end
    for _, event in ipairs({"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP", "UNIT_SPELLCAST_EMPOWER_UPDATE"}) do
        frame:RegisterUnitEvent(event, unit)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    if unit == "target" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then frame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    frame:SetScript("OnEvent", refresh)
    frame.Refresh = refresh
    refresh()
    return frame
end
end)
