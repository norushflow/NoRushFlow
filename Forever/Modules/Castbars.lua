local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
-- Do not instantiate Blizzard's CastingBarMixin in addon execution: it branches
-- on restricted interruptibility/timestamps. Native duration widgets handle time.
-- Forever look like the XP bar and the campfire button: dark brown well, bronze rim, gold fill with a warm
-- amber start, green for channels, ember for empowered casts and a thin light spark.
local GOLD, AMBER, EMBER, RIM = {1, .82, .44}, {.93, .58, .34}, {.93, .50, .30}, {.80, .60, .32}
local CHANNEL = {.51, .84, .44}
local function paint(fill, color, from)
    fill:SetStatusBarColor(color[1], color[2], color[3], 1)
    local texture = fill:GetStatusBarTexture()
    if texture and texture.SetGradient and CreateColor then
        local start = from or color
        texture:SetGradient("HORIZONTAL", CreateColor(start[1], start[2], start[3], 1), CreateColor(color[1], color[2], color[3], 1))
    end
end
function UI.CreateCastBar(parent, unit, width, height)
    height = height or 18
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, height)
    Style.Panel(frame)
    frame.unit = unit
    frame.fill = CreateFrame("StatusBar", nil, frame)
    frame.fill:SetPoint("TOPLEFT", 2, -2)
    frame.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    frame.fill:SetStatusBarTexture(Style.WHITE)
    frame.background:SetColorTexture(.048, .035, .024, .94)
    frame:SetBackdropBorderColor(RIM[1], RIM[2], RIM[3], .95)
    paint(frame.fill, GOLD, AMBER)
    local sheen = frame.fill:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT")
    sheen:SetPoint("TOPRIGHT")
    sheen:SetHeight(1)
    sheen:SetColorTexture(1, 1, 1, .14)
    frame.spark = frame.fill:CreateTexture(nil, "OVERLAY", nil, 2)
    frame.spark:SetColorTexture(1, .95, .80, .9)
    frame.spark:SetSize(2, height)
    frame.spark:SetPoint("CENTER", frame.fill:GetStatusBarTexture(), "RIGHT", 0, 0)
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame.fill:GetFrameLevel()+1)
    frame.label = UI.Text(overlay, "small", "CENTER", nil, 0, 0, {1, 1, 1, 1}, "OUTLINE")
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
        if channel and empowered then paint(frame.fill, EMBER, AMBER)
        elseif channel then paint(frame.fill, CHANNEL)
        else paint(frame.fill, GOLD, AMBER) end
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
