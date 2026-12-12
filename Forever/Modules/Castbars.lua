local _, NRF = ...
NRF.Register("Forever", "UI", function(...)
local _, UI = ...
local Style = UI.Style
-- Do not instantiate Blizzard's CastingBarMixin in addon execution: it branches
-- on restricted interruptibility/timestamps. Native duration widgets handle time.
local Color = Style.Color
local function showTime(frame)
    -- Secret remaining times may go straight to a font string, never into Lua arithmetic.
    frame.timeText:SetFormattedText("%.1f s", frame.duration:GetRemainingDuration())
end
local function tick(frame, elapsed)
    frame.elapsed = frame.elapsed + elapsed
    if frame.elapsed < .1 then return end
    frame.elapsed = 0
    if not pcall(showTime, frame) then
        frame.timeText:SetText("")
        frame:SetScript("OnUpdate", nil)
    end
end
function UI.CreateCastBar(parent, unit, width, height, managed)
    local own = unit == "player"
    local track = own and 5 or 4
    local font = own and 15 or 13
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, math.max(height or 0, own and 27 or 23))
    frame.unit = unit
    frame.fill = CreateFrame("StatusBar", nil, frame)
    frame.fill:SetPoint("BOTTOMLEFT")
    frame.fill:SetPoint("BOTTOMRIGHT")
    frame.fill:SetHeight(track)
    UI.StyleStatusBar(frame.fill)
    frame.spark = frame.fill:CreateTexture(nil, "OVERLAY", nil, 2)
    frame.spark:SetColorTexture(unpack(Color.text))
    frame.spark:SetSize(2, track + 4)
    frame.spark:SetPoint("CENTER", frame.fill:GetStatusBarTexture(), "RIGHT", 0, 0)
    frame.label = UI.Text(frame, font, "TOPLEFT", nil, 0, 0, Color.text)
    frame.label:SetWidth(width - 62)
    frame.label:SetWordWrap(false)
    frame.label:SetJustifyH("LEFT")
    frame.timeText = UI.Text(frame, font, "TOPRIGHT", nil, 0, 0, Color.text)
    local function refresh()
        frame:SetScript("OnUpdate", nil)
        frame.duration = nil
        frame.timeText:SetText("")
        local unit = frame.unit
        local name, _, _, _, _, _, _, locked, _, castBarID = UnitCastingInfo(unit)
        local channel, empowered = false, false
        if not UI.Public(castBarID) then frame:Hide(); return end
        if not castBarID then
            local channelName, _, _, _, _, _, channelLocked, _, isEmpowered, _, channelID = UnitChannelInfo(unit)
            if not UI.Public(channelID) or not channelID then frame:Hide(); return end
            locked = channelLocked
            name, channel, empowered = channelName, true, UI.Public(isEmpowered) and isEmpowered
        end
        -- Preserve native shield and alerts for uninterruptible or restricted casts.
        if managed and (not UI.Public(locked) or locked) then frame:Hide(); return end
        local duration
        if channel then duration = UnitChannelDuration(unit)
        else duration = UnitCastingDuration(unit) end
        -- A stopped cast can disappear between the info and duration calls.
        if UI.Public(duration) and duration == nil then frame:Hide(); return end
        -- A duration may itself be secret. Forward it without a boolean test.
        frame.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate,
            channel and not empowered and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime)
        local color = channel and (empowered and Color.danger or Color.success) or Color.gold
        frame.fill:SetStatusBarColor(unpack(color))
        frame.label:SetText(name)
        if UI.Public(duration) then
            frame.duration = duration
            frame.elapsed = 0
            if pcall(showTime, frame) then frame:SetScript("OnUpdate", tick) end
        end
        frame:Show()
    end
    frame.Refresh = refresh
    -- Recycled nameplates share one listener and change unit on each attach.
    if managed then frame:Hide(); return frame end
    for _, event in ipairs({"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP", "UNIT_SPELLCAST_EMPOWER_UPDATE"}) do
        frame:RegisterUnitEvent(event, unit)
    end
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    if unit == "target" then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if unit == "focus" then frame:RegisterEvent("PLAYER_FOCUS_CHANGED") end
    if unit:match("^boss") then frame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
    frame:SetScript("OnEvent", refresh)
    refresh()
    return frame
end
end)
